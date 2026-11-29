-- Database initialization script for OWASP Top 10:2025 Controlled Lab
-- All accounts, emails, credentials, products, and orders are 100% fictitious.
-- Plaintext test passwords (hashed below with bcrypt, 12 rounds):
--   admin    -> AdminLab2025!
--   cliente1 -> Cliente1Pass!
--   cliente2 -> Cliente2Pass!

SET NAMES utf8mb4;

-- =============================================================================
-- 1. Databases and Application User
-- =============================================================================
CREATE DATABASE IF NOT EXISTS tienda_vuln
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

CREATE DATABASE IF NOT EXISTS tienda_secure
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

CREATE USER IF NOT EXISTS 'tienda_user'@'%' IDENTIFIED BY 'TiendaLabPass2025!';
GRANT ALL PRIVILEGES ON tienda_vuln.* TO 'tienda_user'@'%';
GRANT ALL PRIVILEGES ON tienda_secure.* TO 'tienda_user'@'%';
FLUSH PRIVILEGES;

-- =============================================================================
-- 2. Schema and Seed Data: tienda_vuln
-- =============================================================================
USE tienda_vuln;

CREATE TABLE IF NOT EXISTS usuarios (
    id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    email VARCHAR(100) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    rol ENUM('cliente', 'admin') NOT NULL DEFAULT 'cliente'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS productos (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(120) NOT NULL,
    descripcion TEXT NOT NULL,
    precio DECIMAL(10, 2) NOT NULL,
    stock INT NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS pedidos (
    id INT AUTO_INCREMENT PRIMARY KEY,
    usuario_id INT NOT NULL,
    producto_id INT NOT NULL,
    cantidad INT NOT NULL,
    total DECIMAL(10, 2) NOT NULL,
    direccion_envio VARCHAR(255) NOT NULL,
    fecha DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_vuln_pedidos_usuario FOREIGN KEY (usuario_id) REFERENCES usuarios(id) ON DELETE CASCADE,
    CONSTRAINT fk_vuln_pedidos_producto FOREIGN KEY (producto_id) REFERENCES productos(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO usuarios (id, username, email, password_hash, rol) VALUES
(1, 'admin', 'admin@tienda-ficticia.local', '$2b$12$6a9Y8MPQFdJ8okPvmQfB1.btZXdBvt2l7TwOPNPFRoL0Vb2Hc61fG', 'admin'),
(2, 'cliente1', 'ana.perez@ejemplo-lab.local', '$2b$12$SQ5qE882aJygEAhzNRSH7.ftRYc9NWatjd4XzOorX8rs2VS2WJm/.', 'cliente'),
(3, 'cliente2', 'carlos.gomez@ejemplo-lab.local', '$2b$12$TljYF9SjjSIVD3.bW0577.L.6krYFsEUcCCDn9HWprAxcNZ.8./8y', 'cliente');

INSERT INTO productos (id, nombre, descripcion, precio, stock) VALUES
(1, 'Teclado Mecánico TKL', 'Teclado mecánico con switches táctiles y retroiluminación blanca.', 65.00, 18),
(2, 'Monitor IPS 24 Pulgadas', 'Monitor Full HD 1080p con panel IPS y tasa de refresco de 75Hz.', 145.50, 10),
(3, 'Mouse Inalámbrico Ergonómico', 'Mouse óptico recargable con sensor de alta precisión.', 32.90, 35),
(4, 'Hub USB-C Multipuerto', 'Adaptador 7 en 1 con HDMI 4K, USB 3.0 y lector SD.', 28.00, 42),
(5, 'Auriculares de Estudio Cerrados', 'Auriculares circumaurales con aislamiento pasivo y cable desmontable.', 89.99, 14);

INSERT INTO pedidos (id, usuario_id, producto_id, cantidad, total, direccion_envio, fecha) VALUES
(1, 2, 1, 1, 65.00, 'Av. Libertador, Edif. Sol, Piso 3, Apto 3B (Ficticia)', '2026-11-10 09:30:00'),
(2, 3, 2, 2, 291.00, 'Calle Los Pinos, Casa 42, Sector Norte (Ficticia)', '2026-11-12 14:15:00'),
(3, 1, 5, 1, 89.99, 'Oficina Central de Administración, Piso 8, Cubículo 801 (Ficticia)', '2026-11-14 11:00:00'),
(4, 2, 4, 2, 56.00, 'Av. Libertador, Edif. Sol, Piso 3, Apto 3B (Ficticia)', '2026-11-16 17:45:00');

-- =============================================================================
-- 3. Schema and Seed Data: tienda_secure (Exact Mirror)
-- =============================================================================
USE tienda_secure;

CREATE TABLE IF NOT EXISTS usuarios (
    id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    email VARCHAR(100) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    rol ENUM('cliente', 'admin') NOT NULL DEFAULT 'cliente'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS productos (
    id INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(120) NOT NULL,
    descripcion TEXT NOT NULL,
    precio DECIMAL(10, 2) NOT NULL,
    stock INT NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS pedidos (
    id INT AUTO_INCREMENT PRIMARY KEY,
    usuario_id INT NOT NULL,
    producto_id INT NOT NULL,
    cantidad INT NOT NULL,
    total DECIMAL(10, 2) NOT NULL,
    direccion_envio VARCHAR(255) NOT NULL,
    fecha DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_secure_pedidos_usuario FOREIGN KEY (usuario_id) REFERENCES usuarios(id) ON DELETE CASCADE,
    CONSTRAINT fk_secure_pedidos_producto FOREIGN KEY (producto_id) REFERENCES productos(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO usuarios (id, username, email, password_hash, rol) VALUES
(1, 'admin', 'admin@tienda-ficticia.local', '$2b$12$6a9Y8MPQFdJ8okPvmQfB1.btZXdBvt2l7TwOPNPFRoL0Vb2Hc61fG', 'admin'),
(2, 'cliente1', 'ana.perez@ejemplo-lab.local', '$2b$12$SQ5qE882aJygEAhzNRSH7.ftRYc9NWatjd4XzOorX8rs2VS2WJm/.', 'cliente'),
(3, 'cliente2', 'carlos.gomez@ejemplo-lab.local', '$2b$12$TljYF9SjjSIVD3.bW0577.L.6krYFsEUcCCDn9HWprAxcNZ.8./8y', 'cliente');

INSERT INTO productos (id, nombre, descripcion, precio, stock) VALUES
(1, 'Teclado Mecánico TKL', 'Teclado mecánico con switches táctiles y retroiluminación blanca.', 65.00, 18),
(2, 'Monitor IPS 24 Pulgadas', 'Monitor Full HD 1080p con panel IPS y tasa de refresco de 75Hz.', 145.50, 10),
(3, 'Mouse Inalámbrico Ergonómico', 'Mouse óptico recargable con sensor de alta precisión.', 32.90, 35),
(4, 'Hub USB-C Multipuerto', 'Adaptador 7 en 1 con HDMI 4K, USB 3.0 y lector SD.', 28.00, 42),
(5, 'Auriculares de Estudio Cerrados', 'Auriculares circumaurales con aislamiento pasivo y cable desmontable.', 89.99, 14);

INSERT INTO pedidos (id, usuario_id, producto_id, cantidad, total, direccion_envio, fecha) VALUES
(1, 2, 1, 1, 65.00, 'Av. Libertador, Edif. Sol, Piso 3, Apto 3B (Ficticia)', '2026-11-10 09:30:00'),
(2, 3, 2, 2, 291.00, 'Calle Los Pinos, Casa 42, Sector Norte (Ficticia)', '2026-11-12 14:15:00'),
(3, 1, 5, 1, 89.99, 'Oficina Central de Administración, Piso 8, Cubículo 801 (Ficticia)', '2026-11-14 11:00:00'),
(4, 2, 4, 2, 56.00, 'Av. Libertador, Edif. Sol, Piso 3, Apto 3B (Ficticia)', '2026-11-16 17:45:00');
