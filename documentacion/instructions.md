# Instrucciones de Implementación: Laboratorio Controlado de Vulnerabilidades Web (OWASP Top 10:2025)

Este documento define las especificaciones técnicas, arquitectónicas y funcionales para construir desde cero un laboratorio local y aislado de seguridad web. Tu objetivo como agente de IA es implementar el entorno completo, las dos versiones de la aplicación (vulnerable y corregida), el registro npm simulado y los scripts de verificación/ataque.

---

## 1. Contexto y Reglas Estrictas de Seguridad

* **Propósito:** Entorno educativo controlado para reproducir, documentar y corregir 3 categorías del **OWASP Top 10:2025** (Web) siguiendo la metodología **PTES**.
* **Aislamiento obligatorio:**
  * Todas las redes de Docker de ejecución deben ser internas (`internal: true`, sin salida a internet).
  * Los puertos expuestos al host deben vincularse **exclusivamente a `127.0.0.1`** (nunca `0.0.0.0`).
  * Todos los datos (usuarios, correos, contraseñas, productos, pedidos) deben ser **100% ficticios**.
  * El payload del paquete npm comprometido debe ser **inofensivo y demostrativo** (por ejemplo, un `console.warn` visible o un banner/alteración del DOM que demuestre ejecución de código no autorizado sin dañar el host).
* **Reproducibilidad:** El laboratorio debe poder levantarse, destruirse y recrearse limpio desde cero con comandos simples de Docker Compose.

---

## 2. Arquitectura del Sistema (5 Contenedores, 3 Redes)

El proyecto simula una tienda en línea sencilla construida con **Python (Flask)**, **MySQL 8** y un registro **npm propio (Verdaccio)**.

### 2.1. Servicios / Contenedores

1. **`vulnerable` (App Flask Vulnerable)**
   * **Puerto host:** `127.0.0.1:5001` -> puerto interno `5000`.
   * **Base de datos:** `tienda_vuln`.
   * **Build de dependencias JS:** Usa `npm install` apuntando al registro interno (`http://registro:4873`), sin verificación estricta de integridad.
2. **`secure` (App Flask Corregida)**
   * **Puerto host:** `127.0.0.1:5002` -> puerto interno `5000`.
   * **Base de datos:** `tienda_secure`.
   * **Build de dependencias JS:** Usa `npm ci` con un `package-lock.json` que fija el hash de integridad del paquete legítimo. Si el paquete en `registro` cambia, el build **debe fallar** con error de integridad (`EINTEGRITY`).
3. **`db` (MySQL 8)**
   * Contiene dos bases de datos independientes: `tienda_vuln` y `tienda_secure`.
   * Ambas deben inicializarse automáticamente (vía `/docker-entrypoint-initdb.d/`) con el mismo esquema y datos ficticios.
   * **Tablas requeridas:** `usuarios`, `productos`, `pedidos`.
4. **`proveedor-legitimo` (Verdaccio - Registro npm propio)**
   * Activo por defecto.
   * **Alias de red:** `registro`.
   * Contiene la versión original y legítima de un paquete npm propio usado en el frontend de la tienda (ej. `@tienda/ui-helper@1.0.0`).
5. **`proveedor-comprometido` (Verdaccio - Registro npm comprometido)**
   * Inactivo por defecto (gestionar mediante `profiles` en Docker Compose o un script de *swap* que detenga `proveedor-legitimo` y levante `proveedor-comprometido`).
   * **Alias de red:** `registro` (mismo alias para que las apps no distingan cuál está activo sin cambiar su código).
   * Contiene el **mismo paquete y el mismo número de versión** (`@tienda/ui-helper@1.0.0`), pero con contenido modificado (payload demostrativo inyectado).

### 2.2. Redes Docker (Aisladas)

* `net_app`: Red para los servicios de aplicación (`vulnerable`, `secure`).
* `net_db` (`internal: true`): Red privada entre las aplicaciones Flask y `db`.
* `net_registro` (`internal: true`): Red privada para el registro npm (`registro`) y la instalación de dependencias.

> **Nota técnica para el agente sobre tiempo de build:** Como la instalación de `npm install` / `npm ci` ocurre en *tiempo de build* (o en una fase previa controlada de empaquetado de assets) y debe resolver el alias `registro`, diseña el flujo de Docker Compose / scripts de build de forma que el build de `vulnerable` y `secure` pueda conectarse a la red `net_registro` donde corre Verdaccio (por ejemplo, usando `network` en `build:` o un contenedor/script de build conectado a `net_registro`), manteniendo el aislamiento de internet.

---

## 3. Pila Tecnológica

* **Backend:** Python 3.x + Flask + Jinja2.
* **Base de datos:** MySQL 8 + `mysql-connector-python`.
* **Hashing de contraseñas:** `bcrypt` (implementado en ambas versiones como buena práctica general; las vulnerabilidades no recaen sobre criptografía).
* **Frontend / Cadena de suministro:** HTML + Jinja2 + paquete JS instalado vía Node.js / `npm` desde Verdaccio y servido desde `static/`.
* **Contenedores:** Docker y Docker Compose (YAML).
* **Herramientas de prueba y verificación:** `curl`, Python (`requests`), `npm` / `npm ci`, consola del navegador.

---

## 4. Diseño de la Aplicación Base (Tienda en Línea)

Ambas versiones (`vulnerable` y `secure`) deben compartir la misma interfaz, rutas y estructura de datos para permitir una comparación directa antes y después.

### 4.1. Esquema de Base de Datos (Datos Ficticios)
* **`usuarios`**: `id`, `username`, `email`, `password_hash` (bcrypt), `rol` (`'cliente'` o `'admin'`).
  * Sembrar al menos 3 usuarios ficticios: un `admin` y dos usuarios comunes (`cliente1`, `cliente2`).
* **`productos`**: `id`, `nombre`, `descripcion`, `precio`, `stock`.
  * Sembrar al menos 5 productos ficticios.
* **`pedidos`**: `id`, `usuario_id` (FK), `producto_id` (FK), `cantidad`, `total`, `direccion_envio`, `fecha`.
  * Sembrar pedidos asociados a distintos usuarios con IDs secuenciales (`1, 2, 3...`) para facilitar la demostración de enumeración.

### 4.2. Rutas Mínimas Requeridas
* `GET /` — Catálogo de productos y formulario de **búsqueda** (`?q=...`).
* `GET/POST /login` — Formulario de inicio de sesión.
* `GET /logout` — Cerrar sesión.
* `GET /pedidos` — Lista de pedidos del usuario autenticado.
* `GET /pedido/<int:pedido_id>` — Detalle de un pedido específico.
* `GET /admin` — Panel de administración (muestra listado de usuarios y todos los pedidos).

---

## 5. Especificación de las 3 Vulnerabilidades y sus Correcciones

### 5.1. A05:2025 — Injection (SQL Injection)
* **CWE principal:** `CWE-89`.
* **Comportamiento en `vulnerable` (puerto 5001):**
  1. **Login (`/login`):** Construir la consulta SQL concatenando directamente el campo de usuario/correo (y/o saltándose la verificación de contraseña cuando la consulta inyectada devuelve un registro) para permitir *authentication bypass* (ej. `' OR '1'='1' -- `).
  2. **Búsqueda (`/?q=...`):** Construir el `SELECT ... WHERE nombre LIKE '%{q}%'` mediante concatenación directa, permitiendo inyección `UNION SELECT` para extraer datos de otras tablas (como `usuarios`).
* **Corrección en `secure` (puerto 5002):**
  * Usar estrictamente **consultas parametrizadas** (`cursor.execute(query, (param,))`) en todas las interacciones con MySQL. Nunca interpolar entradas del usuario en cadenas SQL.

### 5.2. A01:2025 — Broken Access Control
* **CWE principales:** `CWE-639` (IDOR), `CWE-862` (Missing Authorization), `CWE-284`.
* **Comportamiento en `vulnerable` (puerto 5001):**
  1. **IDOR en `/pedido/<pedido_id>`:** Verifica únicamente que el usuario haya iniciado sesión, pero **no valida** que `pedido.usuario_id == session['user_id']`. Un cliente común puede enumerar `/pedido/1`, `/pedido/2`, etc. y leer pedidos ajenos.
  2. **Acceso indebido a `/admin`:** Permite el acceso a cualquier usuario autenticado (o sin validar `session['rol'] == 'admin'`) simplemente navegando a `/admin`.
* **Corrección en `secure` (puerto 5002):**
  * Aplicar control de acceso en el servidor y **negar por defecto** (retornar HTTP `403 Forbidden`).
  * En `/pedido/<pedido_id>`: validar que el pedido pertenezca al usuario en sesión (o que el usuario sea `admin`).
  * En `/admin`: crear un decorador `@admin_required` que valide autenticación y `session['rol'] == 'admin'`.

### 5.3. A03:2025 — Software Supply Chain Failures
* **CWE principales:** `CWE-1395`, `CWE-1104`, `CWE-1329`.
* **Comportamiento en `vulnerable` (puerto 5001):**
  * La app consume un paquete JS desde `http://registro:4873` (ej. `@tienda/ui-helper@1.0.0`) y copia el archivo resultante a `static/js/`.
  * Durante el build usa `npm install` sin validar hashes contra un lockfile estricto.
  * Al hacer el *swap* de `proveedor-legitimo` a `proveedor-comprometido` y reconstruir (`--no-cache`), el contenedor instala silenciosamente el paquete alterado y ejecuta el payload demostrativo en el navegador.
* **Corrección en `secure` (puerto 5002):**
  * Incluye un `package-lock.json` generado contra `proveedor-legitimo` con el hash de integridad SHA-512 exacto del paquete legítimo.
  * Durante el build usa `npm ci` (sin permitir desajustes de integridad).
  * Al hacer el *swap* a `proveedor-comprometido` y reconstruir, `npm ci` detecta la diferencia de hash y **aborta el build**, impidiendo que el código comprometido llegue a la aplicación.

---

## 6. Estructura Sugerida del Repositorio

```text
laboratorio-owasp-2025/
├── docker-compose.yml
├── README.md                       # Guía de operación rápida (levantar, resetear, swap)
├── db/
│   └── init.sql                    # Crea tienda_vuln, tienda_secure, tablas y datos ficticios
├── registro/
│   ├── verdaccio-config.yaml       # Configuración offline/local de Verdaccio
│   ├── Dockerfile.legitimo         # Imagen con el paquete legítimo pre-publicado
│   ├── Dockerfile.comprometido     # Imagen con el paquete alterado pre-publicado
│   ├── pkg-legitimo/               # Código fuente del paquete @tienda/ui-helper (1.0.0)
│   └── pkg-comprometido/           # Mismo nombre y versión (1.0.0) con payload demostrativo
├── app-vulnerable/
│   ├── Dockerfile                  # Usa npm install sin verificar integridad
│   ├── requirements.txt            # Flask, mysql-connector-python, bcrypt
│   ├── package.json                # Apunta a @tienda/ui-helper@1.0.0
│   ├── .npmrc                      # registry=http://registro:4873/
│   ├── app.py
│   └── templates/
├── app-secure/
│   ├── Dockerfile                  # Usa npm ci (verifica integridad estricta)
│   ├── requirements.txt
│   ├── package.json
│   ├── package-lock.json           # Lockfile con hash SHA-512 del paquete legítimo
│   ├── .npmrc                      # registry=http://registro:4873/
│   ├── app.py
│   └── templates/
└── scripts/
    ├── reset_lab.sh                # Destruye volúmenes y levanta todo limpio
    ├── swap_registry.sh            # Intercambia proveedor-legitimo <-> proveedor-comprometido
    ├── test_a05_sqli.sh            # Pruebas curl (vulnerable vs secure)
    ├── test_a01_bac.py             # Script Python (requests) para IDOR y /admin
    └── test_a03_supply_chain.sh    # Demostración de swap, comparación de hashes y fallo de npm ci
```

---

## 7. Plan de Implementación Paso a Paso

Ejecuta la construcción en este orden y verifica cada fase antes de pasar a la siguiente:

1. **Infraestructura y Base de Datos:**
   * Crear `db/init.sql` con las bases `tienda_vuln` y `tienda_secure`, tablas y datos ficticios (hashes bcrypt válidos y conocidos para pruebas, documentados en `README.md`).
   * Configurar `docker-compose.yml` con las 3 redes aisladas y puertos en `127.0.0.1`.
2. **Registro npm Propio (Verdaccio):**
   * Crear los dos paquetes (`pkg-legitimo` y `pkg-comprometido`) con el mismo nombre y versión `1.0.0`.
   * Construir `Dockerfile.legitimo` y `Dockerfile.comprometido` para que ambos sirvan su respectivo paquete sin requerir internet ni pasos manuales al levantar el contenedor.
   * Configurar el alias de red `registro` y el script `scripts/swap_registry.sh`.
3. **Aplicación Base y Versión Vulnerable (`app-vulnerable`):**
   * Implementar Flask + Jinja2 + conexión a `tienda_vuln`.
   * Integrar las vulnerabilidades A05 (SQLi en login y búsqueda), A01 (IDOR en `/pedido/<id>` y `/admin` sin control de rol) y A03 (`npm install` sin lockfile estricto).
4. **Versión Corregida (`app-secure`):**
   * Replicar la aplicación conectada a `tienda_secure`.
   * Aplicar consultas parametrizadas (A05), validación de propiedad de recurso y decorador de rol con `403` por defecto (A01), y `package-lock.json` + `npm ci` (A03).
5. **Scripts de Prueba y Evidencia (Alineados a PTES):**
   * Crear `test_a05_sqli.sh` usando `curl` contra `:5001` (debe explotar) y `:5002` (debe bloquear).
   * Crear `test_a01_bac.py` usando `requests` para iniciar sesión como cliente común, enumerar `/pedido/<id>` y acceder a `/admin` en ambos puertos.
   * Crear `test_a03_supply_chain.sh` para mostrar hashes antes/después del swap, reconstruir `vulnerable` (éxito con payload) y reconstruir `secure` (fallo controlado por `npm ci`).
6. **Documentación Operativa (`README.md`):**
   * Incluir credenciales ficticias de prueba, comandos exactos para levantar/resetear el laboratorio y pasos para reproducir cada una de las 3 demostraciones.

---

## 8. Criterios de Aceptación

* [ ] `docker compose up -d` levanta `db`, `proveedor-legitimo`, `vulnerable` (127.0.0.1:5001) y `secure` (127.0.0.1:5002) limpiamente.
* [ ] Ningún puerto está expuesto fuera de `127.0.0.1` y las redes internas no tienen acceso a internet.
* [ ] **A05:** SQLi funciona en login y búsqueda en `:5001` y es bloqueado en `:5002`.
* [ ] **A01:** Un usuario común puede ver pedidos ajenos y entrar a `/admin` en `:5001`, pero recibe `403 Forbidden` en `:5002`.
* [ ] **A03:** Tras hacer *swap* a `proveedor-comprometido` y reconstruir, `vulnerable` construye e incluye el payload alterado, mientras que `secure` falla el build por verificación de integridad en `npm ci`.
* [ ] Todos los scripts de prueba en `scripts/` son reproducibles y generan salidas claras para el informe final (PTES).