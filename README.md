# Laboratorio Controlado de Vulnerabilidades Web (OWASP Top 10:2025)

Entorno educativo, local y 100% aislado en Docker para reproducir, documentar y corregir tres categorías del **OWASP Top 10:2025 (Web)** siguiendo la metodología **PTES** (*Penetration Testing Execution Standard*):

1. **A05:2025 — Injection** (`CWE-89`: SQL Injection en autenticación y buscador).
2. **A01:2025 — Broken Access Control** (`CWE-639` IDOR en pedidos y `CWE-862` acceso sin autorización a `/admin`).
3. **A03:2025 — Software Supply Chain Failures** (`CWE-1395` / `CWE-1329`: compromiso de dependencia npm en registro interno Verdaccio, comparando `npm install` vs `npm ci`).

---

## 1. Links de Acceso Directo (Laboratorio Activo)

Una vez levantados los contenedores, accede desde el navegador de tu equipo a las dos instancias de **TiendaLab CiberUCAB**:

* **TiendaLab CiberUCAB — Instancia `VULNERABLE` (`:5001`):**
  * Catálogo y Buscador: [http://127.0.0.1:5001/](http://127.0.0.1:5001/)
  * Inicio de Sesión: [http://127.0.0.1:5001/login](http://127.0.0.1:5001/login)
  * Mis Pedidos: [http://127.0.0.1:5001/pedidos](http://127.0.0.1:5001/pedidos)
  * Panel de Administración (y creación de productos): [http://127.0.0.1:5001/admin](http://127.0.0.1:5001/admin)
* **TiendaLab CiberUCAB — Instancia `SEGURA` (`:5002`):**
  * Catálogo y Buscador: [http://127.0.0.1:5002/](http://127.0.0.1:5002/)
  * Inicio de Sesión: [http://127.0.0.1:5002/login](http://127.0.0.1:5002/login)
  * Mis Pedidos: [http://127.0.0.1:5002/pedidos](http://127.0.0.1:5002/pedidos)
  * Panel de Administración (protegido por rol `admin`): [http://127.0.0.1:5002/admin](http://127.0.0.1:5002/admin)

> Para la guía paso a paso de pruebas rápidas manuales desde el navegador, consulta [`documentacion/guia-pruebas-rapidas.pdf`](documentacion/guia-pruebas-rapidas.pdf).

---

## 2. Reglas de Aislamiento y Seguridad

* **Redes internas (`internal: true`):** Las redes de base de datos (`net_db`) y de registro de paquetes (`net_registro`) no tienen salida a internet.
* **Exposición solo en loopback:** Los puertos de las aplicaciones se vinculan únicamente a `127.0.0.1` (`127.0.0.1:5001` y `127.0.0.1:5002`), impidiendo conexiones desde fuera del equipo anfitrión.
* **Datos 100% ficticios:** Usuarios, correos, contraseñas, direcciones, productos y pedidos son sintéticos y exclusivos para pruebas locales.

---

## 3. Estructura del Proyecto

Todo el código que consume `docker-compose.yml` para construir o inicializar los contenedores vive dentro de `./apps/`, separando cada unidad de imagen en su propia carpeta:

```text
.
├── docker-compose.yml                  # Orquestación de los 5 contenedores y 3 redes aisladas
├── README.md                           # Guía operativa del laboratorio
├── apps/
│   ├── db/
│   │   ├── 01_schema.sql               # Crea tienda_vuln, tienda_secure, usuario y tablas
│   │   └── 02_seed.sql                 # Inserta usuarios, productos y pedidos ficticios
│   ├── frontend/
│   │   ├── app-vulnerable/             # Imagen Flask vulnerable (127.0.0.1:5001) -> usa npm install
│   │   │   ├── Dockerfile
│   │   │   ├── static/js/
│   │   │   └── templates/
│   │   └── app-secure/                 # Imagen Flask corregida (127.0.0.1:5002) -> usa npm ci + lockfile
│   │       ├── Dockerfile
│   │       ├── static/js/
│   │       └── templates/
│   └── supply-chain/
│       ├── pkg-legitimo/               # Imagen Verdaccio (proveedor-legitimo) con paquete limpio v1.0.0
│       │   └── Dockerfile
│       └── pkg-comprometido/           # Imagen Verdaccio (proveedor-comprometido) con payload v1.0.0
│           └── Dockerfile
├── documentacion/
│   ├── CESIN, PITA, REYES - AnteproyectoCiber.pdf
│   ├── instructions.md
│   ├── arquitectura-contenedores.html  # Diagramas visuales del estado base, transición y post-swap
│   ├── guia-pruebas-rapidas.pdf        # Guía rápida de pruebas manuales y links de acceso
│   ├── guia-uso-scripts.pdf            # Explicación detallada del uso de los scripts en ./scripts/
│   └── guion-video-demo.pdf            # Guion paso a paso para video demostrativo completo
└── scripts/                            # Scripts de operación y pruebas PTES
    ├── reset_lab.sh                    # Destruye volúmenes y levanta el entorno limpio
    ├── swap_registry.sh                # Intercambia proveedor-legitimo <-> proveedor-comprometido
    ├── test_a05_sqli.sh                # Pruebas curl de SQL Injection (A05:2025)
    ├── test_a01_bac.py                 # Pruebas Python (requests) de IDOR y /admin (A01:2025)
    └── test_a03_supply_chain.sh        # Demostración de swap, payload y fallo EINTEGRITY (A03:2025)
```

---

## 4. Arquitectura de Contenedores y Redes

| Servicio (`docker-compose.yml`) | Contenedor | Contexto en `./apps/` | Redes | Acceso / Alias | Estado Inicial |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `vulnerable` | `lab_app_vulnerable` | `./apps/frontend/app-vulnerable` | `net_app`, `net_db`, `net_registro` | `http://127.0.0.1:5001` | Activo |
| `secure` | `lab_app_secure` | `./apps/frontend/app-secure` | `net_app`, `net_db`, `net_registro` | `http://127.0.0.1:5002` | Activo |
| `db` | `lab_db` | `./apps/db/` (`01_schema.sql`, `02_seed.sql`) | `net_db` (`internal: true`) | `db:3306` | Activo |
| `proveedor-legitimo` | `lab_proveedor_legitimo` | `./apps/supply-chain/pkg-legitimo` | `net_registro` (`internal: true`) | Alias DNS: `registro:4873` | Activo |
| `proveedor-comprometido` | `lab_proveedor_comprometido` | `./apps/supply-chain/pkg-comprometido` | `net_registro` (`internal: true`) | Alias DNS: `registro:4873` | Inactivo (`profile: comprometido`) |

> Para ver los diagramas detallados del flujo de contenedores antes, durante y después del reemplazo de la cadena de suministro, abre [`documentacion/arquitectura-contenedores.html`](documentacion/arquitectura-contenedores.html) en tu navegador.

---

## 5. Cómo Arrancar y Operar el Laboratorio

### 4.1. Levantar el entorno base (Estado Limpio)
Construye las imágenes desde `./apps/` y levanta `db`, `proveedor-legitimo`, `vulnerable` y `secure`:

```bash
docker compose up -d --build
```

* **Tienda Vulnerable:** `http://127.0.0.1:5001`
* **Tienda Corregida (Secure):** `http://127.0.0.1:5002`

### 4.2. Verificar el estado de los contenedores
```bash
docker compose ps
```

### 4.3. Reiniciar el laboratorio desde cero (Reset limpio de BD y volúmenes)
Destruye los contenedores y el volumen `db_data` para volver a sembrar `tienda_vuln` y `tienda_secure` limpias desde `./apps/db/` (`01_schema.sql` y `02_seed.sql`):

```bash
docker compose down -v
docker compose up -d --build
```

### 4.4. Simulación de Supply Chain (Swap de proveedor npm)
1. **Activar el proveedor comprometido bajo el alias `registro`:**
   ```bash
   docker compose stop proveedor-legitimo
   docker compose --profile comprometido up -d proveedor-comprometido
   ```
2. **Reconstruir las aplicaciones contra el registro comprometido:**
   * `vulnerable` instalará el paquete adulterado sin validar hash:
     ```bash
     docker compose build --no-cache vulnerable && docker compose up -d vulnerable
     ```
   * `secure` verificará el hash SHA-512 con `npm ci` y abortará la construcción (`EINTEGRITY`):
     ```bash
     docker compose build --no-cache secure
     ```
3. **Restaurar el proveedor legítimo:**
   ```bash
   docker compose --profile comprometido stop proveedor-comprometido
   docker compose up -d proveedor-legitimo
   ```

---

## 6. Scripts Automatizados (Operación y Pruebas PTES)

Todos los scripts están listos para ejecutarse desde la raíz del proyecto:

```bash
# Reiniciar todo el laboratorio desde cero (BD limpia + proveedor legítimo)
./scripts/reset_lab.sh

# Ejecutar pruebas automatizadas por categoría OWASP Top 10:2025
./scripts/test_a05_sqli.sh
python3 ./scripts/test_a01_bac.py
./scripts/test_a03_supply_chain.sh

# Intercambiar manualmente el registro npm (legitimo | comprometido)
./scripts/swap_registry.sh comprometido
./scripts/swap_registry.sh legitimo
```

> Para la explicación detallada de qué hace cada script y cómo interpretar su salida, consulta [`documentacion/guia-uso-scripts.pdf`](documentacion/guia-uso-scripts.pdf).

---

## 7. Credenciales Ficticias de Prueba (Base de Datos)

Ambas bases de datos (`tienda_vuln` y `tienda_secure`) se inicializan con los mismos usuarios de prueba (contraseñas hasheadas con `bcrypt` de 12 rondas en `./apps/db/02_seed.sql`):

| ID | Usuario (`username`) | Correo Ficticio (`email`) | Contraseña en Texto Plano | Rol (`rol`) |
| :---: | :--- | :--- | :--- | :---: |
| `1` | `admin` | `admin@tienda-ficticia.local` | `AdminLab2025!` | `admin` |
| `2` | `cliente1` | `ana.perez@ejemplo-lab.local` | `Cliente1Pass!` | `cliente` |
| `3` | `cliente2` | `carlos.gomez@ejemplo-lab.local` | `Cliente2Pass!` | `cliente` |
