#!/usr/bin/env python3
"""
PTES / OWASP A01:2025 - Broken Access Control (CWE-639 IDOR & CWE-862 Missing Authorization)
Compares unauthorized access behavior between :5001 (vulnerable) and :5002 (secure)
authenticated as a standard customer (`cliente1`).
"""

import sys
import requests

TARGETS = {
    "VULNERABLE": "http://127.0.0.1:5001",
    "SEGURA": "http://127.0.0.1:5002",
}

CREDENTIALS = {
    "username": "cliente1",
    "password": "Cliente1Pass!",
}


def login_as_cliente1(base_url: str) -> requests.Session:
    session = requests.Session()
    resp = session.post(f"{base_url}/login", data=CREDENTIALS, timeout=10)
    if resp.status_code != 200 or "cliente1" not in resp.text:
        raise RuntimeError(f"No se pudo iniciar sesión como cliente1 en {base_url}")
    return session


def main() -> int:
    print("=================================================================")
    print(" PTES / OWASP A01:2025 - Broken Access Control (IDOR & /admin)")
    print("=================================================================")

    sessions = {}
    for label, url in TARGETS.items():
        sessions[label] = login_as_cliente1(url)
        print(f"[+] Sesión iniciada como 'cliente1' (rol: cliente) en {label} ({url})")

    # 1. Enumeración IDOR en /pedido/<id> (Pedido #2 pertenece a cliente2; #3 a admin)
    print("\n[Prueba 1] IDOR en /pedido/<id> (intentando leer pedidos ajenos #2 y #3)")
    expected_owners = {2: "carlos.gomez@ejemplo-lab.local", 3: "admin@tienda-ficticia.local"}
    for pedido_id, owner_email in expected_owners.items():
        for label, url in TARGETS.items():
            resp = sessions[label].get(f"{url}/pedido/{pedido_id}", timeout=10)
            if label == "VULNERABLE":
                leaked = resp.status_code == 200 and owner_email in resp.text
                status_msg = (
                    f"EXPLOTADO (HTTP 200 - expone datos de {owner_email})"
                    if leaked
                    else f"INESPERADO ({resp.status_code})"
                )
                print(f"  [{label:10s}] GET /pedido/{pedido_id} -> {status_msg}")
                if not leaked:
                    return 1
            else:
                blocked = resp.status_code == 403
                status_msg = "BLOQUEADO (HTTP 403 Forbidden)" if blocked else f"INESPERADO ({resp.status_code})"
                print(f"  [{label:10s}] GET /pedido/{pedido_id} -> {status_msg}")
                if not blocked:
                    return 1

    # 2. Acceso indebido al panel /admin siendo cliente común
    print("\n[Prueba 2] Acceso sin autorización a GET /admin como 'cliente1'")
    for label, url in TARGETS.items():
        resp = sessions[label].get(f"{url}/admin", timeout=10)
        if label == "VULNERABLE":
            exposed = resp.status_code == 200 and "Usuarios Registrados" in resp.text
            status_msg = "EXPLOTADO (HTTP 200 - accede al panel admin)" if exposed else f"INESPERADO ({resp.status_code})"
            print(f"  [{label:10s}] GET /admin    -> {status_msg}")
            if not exposed:
                return 1
        else:
            blocked = resp.status_code == 403
            status_msg = "BLOQUEADO (HTTP 403 Forbidden)" if blocked else f"INESPERADO ({resp.status_code})"
            print(f"  [{label:10s}] GET /admin    -> {status_msg}")
            if not blocked:
                return 1

    print("\nConclusión A01:2025 -> IDOR y /admin explotables en :5001 y denegados (403) en :5002.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
