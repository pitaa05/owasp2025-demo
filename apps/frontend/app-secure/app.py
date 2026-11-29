"""
Secure Flask Application for OWASP Top 10:2025 Controlled Lab.
Port: 127.0.0.1:5002 -> 5000 (Database: tienda_secure)

Implements security controls remediating:
- A05:2025 Injection (CWE-89): 100% parameterized SQL queries (`%s`) and strict bcrypt verification.
- A01:2025 Broken Access Control (CWE-639 & CWE-862): Deny-by-default (`403 Forbidden`), resource ownership validation in `/pedido/<id>`, and `@admin_required` role enforcement in `/admin`.
- A03:2025 Software Supply Chain Failures (CWE-1395): Enforces `npm ci` against a pinned SHA-512 hash in `package-lock.json`.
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
app.secret_key = os.environ.get("SECRET_KEY", "secure-lab-secret-key-fictitious")


def get_db_connection():
    """Create a MySQL connection using environment variables."""
    return mysql.connector.connect(
        host=os.environ.get("DB_HOST", "db"),
        port=int(os.environ.get("DB_PORT", "3306")),
        database=os.environ.get("DB_NAME", "tienda_secure"),
        user=os.environ.get("DB_USER", "tienda_user"),
        password=os.environ.get("DB_PASSWORD", "TiendaLabPass2025!"),
    )


def login_required(view_func):
    """Require an active authenticated user session."""
    @wraps(view_func)
    def wrapped(*args, **kwargs):
        if "user_id" not in session:
            flash("Debes iniciar sesión para acceder a esta sección.", "warning")
            return redirect(url_for("login"))
        return view_func(*args, **kwargs)

    return wrapped


def admin_required(view_func):
    """
    FIX A01:2025 (CWE-862 - Role-Based Access Control):
    Verify authentication AND explicitly check that `session.get('rol') == 'admin'`.
    Deny by default with HTTP 403 Forbidden when the role is insufficient.
    """
    @wraps(view_func)
    def wrapped(*args, **kwargs):
        if "user_id" not in session:
            flash("Debes iniciar sesión para acceder a esta sección.", "warning")
            return redirect(url_for("login"))
        if session.get("rol") != "admin":
            return (
                render_template(
                    "403.html",
                    reason="Acceso denegado: Se requiere el rol 'admin' para acceder al panel de administración.",
                ),
                403,
            )
        return view_func(*args, **kwargs)

    return wrapped


@app.context_processor
def inject_instance_metadata():
    """Provide instance label to all templates."""
    return {
        "instance_mode": "SEGURA",
    }


@app.route("/", methods=["GET"])
def index():
    """
    Product catalog and search endpoint.
    FIX A05:2025 (CWE-89 - Parameterized Queries):
    Uses `%s` placeholders so user input in `q` is treated strictly as a literal value
    by the MySQL driver, neutralizing UNION SELECT and boolean injections.
    """
    q = request.args.get("q", "").strip()
    productos = []
    sql_error = None

    conn = None
    cursor = None
    try:
        conn = get_db_connection()
        cursor = conn.cursor(dictionary=True)

        if q:
            like_param = f"%{q}%"
            cursor.execute(
                """
                SELECT id, nombre, descripcion, precio, stock
                FROM productos
                WHERE nombre LIKE %s OR descripcion LIKE %s
                ORDER BY id ASC
                """,
                (like_param, like_param),
            )
        else:
            cursor.execute(
                "SELECT id, nombre, descripcion, precio, stock FROM productos ORDER BY id ASC"
            )

        productos = cursor.fetchall()
    except Exception:
        sql_error = "Ocurrió un error al procesar la consulta de catálogo."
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
        executed_query=None,
    )


@app.route("/login", methods=["GET", "POST"])
def login():
    """
    User authentication endpoint.
    FIX A05:2025 (CWE-89 - Parameterized Login & Mandatory Bcrypt Verification):
    Queries user by exact parameterized `username = %s` and unconditionally verifies
    the submitted password with `bcrypt.checkpw`. Never bypasses password check.
    """
    error = None

    if request.method == "POST":
        username = request.form.get("username", "").strip()
        password = request.form.get("password", "")

        conn = None
        cursor = None
        try:
            conn = get_db_connection()
            cursor = conn.cursor(dictionary=True)

            # SECURE: Parameterized SQL query prevents authentication bypass via SQLi
            cursor.execute(
                "SELECT id, username, email, password_hash, rol FROM usuarios WHERE username = %s",
                (username,),
            )
            user = cursor.fetchone()

            if user and password:
                password_valid = bcrypt.checkpw(
                    password.encode("utf-8"),
                    user["password_hash"].encode("utf-8"),
                )
                if password_valid:
                    session.clear()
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
        except Exception:
            error = "No fue posible procesar la solicitud de autenticación."
        finally:
            if cursor:
                cursor.close()
            if conn:
                conn.close()

    return render_template("login.html", error=error, executed_query=None)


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
    FIX A01:2025 (CWE-639 - Object-Level Authorization / IDOR Mitigation):
    Explicitly verifies that `pedido['usuario_id'] == session['user_id']`
    OR `session.get('rol') == 'admin'`. Returns HTTP 403 Forbidden otherwise.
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

    # SECURE: Enforce resource ownership or admin privilege (Deny by default -> 403)
    if pedido["usuario_id"] != session.get("user_id") and session.get("rol") != "admin":
        return (
            render_template(
                "403.html",
                reason=f"Acceso denegado (403 Forbidden): No tienes permisos para consultar el pedido #{pedido_id}, ya que pertenece a otro usuario.",
            ),
            403,
        )

    return render_template("pedido_detalle.html", pedido=pedido, pedido_id=pedido_id)


@app.route("/admin", methods=["GET", "POST"])
@admin_required
def admin():
    """
    Administration panel listing all users, products, and orders, and allowing product creation.
    FIX A01:2025 (CWE-862 - Protected by @admin_required):
    Only accessible to authenticated users with `session['rol'] == 'admin'`.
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
    app.run(host="0.0.0.0", port=5000, debug=False)
