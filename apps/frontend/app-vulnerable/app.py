"""
Vulnerable Flask Application for OWASP Top 10:2025 Controlled Lab.
Port: 127.0.0.1:5001 -> 5000 (Database: tienda_vuln)

Intentionally contains:
- A05:2025 Injection (CWE-89): SQL Injection in product search (/?q=...) and login (/login).
- A01:2025 Broken Access Control (CWE-639 & CWE-862): IDOR in /pedido/<id> and missing role check in /admin.
- A03:2025 Software Supply Chain Failures (CWE-1395): Consumes @tienda/ui-helper via npm install without integrity verification.
"""

import os
from functools import wraps
from flask import (
    Flask,
    render_template,
    request,
    redirect,
    url_for,
    session,
    flash,
)
import mysql.connector
import bcrypt

app = Flask(__name__)
app.secret_key = os.environ.get("SECRET_KEY", "vuln-lab-secret-key-fictitious")


def get_db_connection():
    """Create a MySQL connection using environment variables."""
    return mysql.connector.connect(
        host=os.environ.get("DB_HOST", "db"),
        port=int(os.environ.get("DB_PORT", "3306")),
        database=os.environ.get("DB_NAME", "tienda_vuln"),
        user=os.environ.get("DB_USER", "tienda_user"),
        password=os.environ.get("DB_PASSWORD", "TiendaLabPass2025!"),
    )


def login_required(view_func):
    """Verify only that the user has an active session."""
    @wraps(view_func)
    def wrapped(*args, **kwargs):
        if "user_id" not in session:
            flash("Debes iniciar sesión para acceder a esta sección.", "warning")
            return redirect(url_for("login"))
        return view_func(*args, **kwargs)

    return wrapped


@app.context_processor
def inject_instance_metadata():
    """Provide instance label to all templates."""
    return {
        "instance_mode": "VULNERABLE",
    }


@app.route("/", methods=["GET"])
def index():
    """
    Product catalog and search endpoint.
    VULNERABILITY A05:2025 (CWE-89 - SQL Injection):
    Directly concatenates the `q` query parameter into the SQL statement,
    enabling UNION SELECT attacks (e.g. extracting records from `usuarios`).
    """
    q = request.args.get("q", "")
    productos = []
    sql_error = None
    executed_query = None

    conn = None
    cursor = None
    try:
        conn = get_db_connection()
        cursor = conn.cursor(dictionary=True)

        if q:
            # VULNERABLE: Direct string concatenation in SQL query
            executed_query = (
                "SELECT id, nombre, descripcion, precio, stock "
                f"FROM productos WHERE nombre LIKE '%{q}%' OR descripcion LIKE '%{q}%'"
            )
            cursor.execute(executed_query)
        else:
            executed_query = (
                "SELECT id, nombre, descripcion, precio, stock FROM productos ORDER BY id ASC"
            )
            cursor.execute(executed_query)

        productos = cursor.fetchall()
    except Exception as exc:
        sql_error = str(exc)
    finally:
        if cursor:
            cursor.close()
        if conn:
            conn.close()

    return render_template(
        "index.html",
        productos=productos,
        q=q,
        sql_error=sql_error,
        executed_query=executed_query if q else None,
    )


@app.route("/login", methods=["GET", "POST"])
def login():
    """
    User authentication endpoint.
    VULNERABILITY A05:2025 (CWE-89 - SQL Injection Authentication Bypass):
    Concatenates `username` directly into the SQL statement. If an injected payload
    (such as `' OR '1'='1' -- ` or `admin' -- `) returns a user row where the raw input
    differs from the stored username, password verification is bypassed.
    """
    error = None
    executed_query = None

    if request.method == "POST":
        username = request.form.get("username", "")
        password = request.form.get("password", "")

        conn = None
        cursor = None
        try:
            conn = get_db_connection()
            cursor = conn.cursor(dictionary=True)

            # VULNERABLE: Direct string concatenation of username
            executed_query = (
                "SELECT id, username, email, password_hash, rol "
                f"FROM usuarios WHERE username = '{username}'"
            )
            cursor.execute(executed_query)
            rows = cursor.fetchall()
            user = rows[0] if rows else None

            if user:
                password_valid = False
                if password:
                    try:
                        password_valid = bcrypt.checkpw(
                            password.encode("utf-8"),
                            user["password_hash"].encode("utf-8"),
                        )
                    except ValueError:
                        password_valid = False

                # VULNERABLE BYPASS: If SQLi altered the query logic (raw username input
                # does not match the returned record's username), authentication succeeds
                # without requiring a valid bcrypt match.
                sqli_bypass = username != user["username"]

                if password_valid or sqli_bypass:
                    session["user_id"] = user["id"]
                    session["username"] = user["username"]
                    session["email"] = user["email"]
                    session["rol"] = user["rol"]
                    flash(
                        f"Sesión iniciada como {user['username']} (rol: {user['rol']}).",
                        "success",
                    )
                    return redirect(url_for("index"))

            error = "Credenciales inválidas. Verifique su usuario y contraseña."
        except Exception as exc:
            error = f"Error en consulta SQL: {exc}"
        finally:
            if cursor:
                cursor.close()
            if conn:
                conn.close()

    return render_template("login.html", error=error, executed_query=executed_query)


@app.route("/logout", methods=["GET"])
def logout():
    """Clear user session and redirect to catalog."""
    session.clear()
    flash("Has cerrado sesión correctamente.", "info")
    return redirect(url_for("index"))


@app.route("/pedidos", methods=["GET"])
@login_required
def pedidos():
    """List orders belonging to the currently logged-in user."""
    conn = None
    cursor = None
    lista_pedidos = []
    try:
        conn = get_db_connection()
        cursor = conn.cursor(dictionary=True)
        cursor.execute(
            """
            SELECT p.id, p.usuario_id, p.producto_id, p.cantidad, p.total,
                   p.direccion_envio, p.fecha, pr.nombre AS producto_nombre
            FROM pedidos p
            JOIN productos pr ON p.producto_id = pr.id
            WHERE p.usuario_id = %s
            ORDER BY p.id ASC
            """,
            (session["user_id"],),
        )
        lista_pedidos = cursor.fetchall()
    finally:
        if cursor:
            cursor.close()
        if conn:
            conn.close()

    return render_template("pedidos.html", pedidos=lista_pedidos)


@app.route("/pedido/<int:pedido_id>", methods=["GET"])
@login_required
def pedido_detalle(pedido_id):
    """
    Order detail endpoint.
    VULNERABILITY A01:2025 (CWE-639 - Insecure Direct Object Reference / IDOR):
    Only verifies that a user is logged in (@login_required), but does NOT check
    whether `pedido['usuario_id'] == session['user_id']`. Any logged-in client can
    enumerate `/pedido/1`, `/pedido/2`, `/pedido/3`, etc.
    """
    conn = None
    cursor = None
    pedido = None
    try:
        conn = get_db_connection()
        cursor = conn.cursor(dictionary=True)
        cursor.execute(
            """
            SELECT p.id, p.usuario_id, p.producto_id, p.cantidad, p.total,
                   p.direccion_envio, p.fecha,
                   pr.nombre AS producto_nombre, pr.descripcion AS producto_descripcion,
                   pr.precio AS producto_precio,
                   u.username AS propietario_username, u.email AS propietario_email,
                   u.rol AS propietario_rol
            FROM pedidos p
            JOIN productos pr ON p.producto_id = pr.id
            JOIN usuarios u ON p.usuario_id = u.id
            WHERE p.id = %s
            """,
            (pedido_id,),
        )
        pedido = cursor.fetchone()
    finally:
        if cursor:
            cursor.close()
        if conn:
            conn.close()

    if not pedido:
        return render_template("pedido_detalle.html", pedido=None, pedido_id=pedido_id), 404

    # VULNERABLE: Missing ownership validation (pedido["usuario_id"] == session["user_id"])
    return render_template("pedido_detalle.html", pedido=pedido, pedido_id=pedido_id)


@app.route("/admin", methods=["GET", "POST"])
@login_required
def admin():
    """
    Administration panel listing all users, products, and orders, and allowing product creation.
    VULNERABILITY A01:2025 (CWE-862 - Missing Authorization / Missing Role Check):
    Only checks if the user is authenticated (`@login_required`), without verifying
    `session.get('rol') == 'admin'`. Any authenticated `cliente` can access `/admin`
    and even create products.
    """
    conn = None
    cursor = None
    usuarios = []
    productos = []
    todos_pedidos = []
    try:
        conn = get_db_connection()
        cursor = conn.cursor(dictionary=True)

        if request.method == "POST":
            nombre = request.form.get("nombre", "").strip()
            descripcion = request.form.get("descripcion", "").strip()
            precio_raw = request.form.get("precio", "0").strip()
            stock_raw = request.form.get("stock", "0").strip()

            if not nombre or not descripcion:
                flash("El nombre y la descripción del producto son obligatorios.", "warning")
            else:
                try:
                    precio = float(precio_raw)
                    stock = int(stock_raw)
                    if precio < 0 or stock < 0:
                        raise ValueError("Valores negativos no permitidos.")
                    cursor.execute(
                        "INSERT INTO productos (nombre, descripcion, precio, stock) VALUES (%s, %s, %s, %s)",
                        (nombre, descripcion, precio, stock),
                    )
                    conn.commit()
                    flash(f"Producto '{nombre}' creado exitosamente.", "success")
                    return redirect(url_for("admin"))
                except ValueError:
                    flash("El precio y el stock deben ser valores numéricos válidos (>= 0).", "danger")

        cursor.execute(
            "SELECT id, username, email, rol FROM usuarios ORDER BY id ASC"
        )
        usuarios = cursor.fetchall()

        cursor.execute(
            "SELECT id, nombre, descripcion, precio, stock FROM productos ORDER BY id ASC"
        )
        productos = cursor.fetchall()

        cursor.execute(
            """
            SELECT p.id, p.usuario_id, p.producto_id, p.cantidad, p.total,
                   p.direccion_envio, p.fecha,
                   u.username AS propietario_username, u.email AS propietario_email,
                   pr.nombre AS producto_nombre
            FROM pedidos p
            JOIN usuarios u ON p.usuario_id = u.id
            JOIN productos pr ON p.producto_id = pr.id
            ORDER BY p.id ASC
            """
        )
        todos_pedidos = cursor.fetchall()
    finally:
        if cursor:
            cursor.close()
        if conn:
            conn.close()

    return render_template(
        "admin.html",
        usuarios=usuarios,
        productos=productos,
        pedidos=todos_pedidos,
    )


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=True)
