-- =============================================================================
-- 02_seed.sql
-- Seed data for OWASP Top 10:2025 Controlled Lab
-- All accounts, emails, credentials, products, and orders are 100% fictitious.
--
-- Plaintext test passwords (hashed with bcrypt, 12 rounds):
--   admin    -> AdminLab2025!
--   cliente1 -> Cliente1Pass!
--   cliente2 -> Cliente2Pass!
-- =============================================================================

SET NAMES utf8mb4;

-- =============================================================================
-- 1. Seed Data for tienda_vuln
-- =============================================================================
USE tienda_vuln;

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
(4, 2, 4, 2, 56.00, 'Av. Libertador, Edif. Sol, Piso 3, Apto 3B (Ficticia)', '2026-11-16 17:45:00'),
(5, 3, 3, 1, 32.90, 'Calle Los Pinos, Casa 42, Sector Norte (Ficticia)', '2026-11-18 16:20:00');

-- =============================================================================
-- 2. Seed Data for tienda_secure (Exact Mirror)
-- =============================================================================
USE tienda_secure;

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
(4, 2, 4, 2, 56.00, 'Av. Libertador, Edif. Sol, Piso 3, Apto 3B (Ficticia)', '2026-11-16 17:45:00'),
(5, 3, 3, 1, 32.90, 'Calle Los Pinos, Casa 42, Sector Norte (Ficticia)', '2026-11-18 16:20:00');
