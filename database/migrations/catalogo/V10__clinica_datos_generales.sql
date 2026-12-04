-- Datos generales de la clínica (CON-001): dirección y horario de atención.
--
-- La zona horaria no entra aquí: la fija el super_admin (CLI-003) y el
-- clinica_admin solo la ve. Nombre, correo y teléfono ya existen en V3.

ALTER TABLE catalogo.clinica
    ADD COLUMN direccion         text,
    ADD COLUMN horario_atencion  text;

ALTER TABLE catalogo.clinica
    ADD CONSTRAINT clinica_direccion_no_vacia
        CHECK (direccion IS NULL OR btrim(direccion) <> ''),
    ADD CONSTRAINT clinica_horario_no_vacio
        CHECK (horario_atencion IS NULL OR btrim(horario_atencion) <> '');

COMMENT ON COLUMN catalogo.clinica.direccion IS
    'Dirección de la clínica para documentos y comprobantes (CON-001).';
COMMENT ON COLUMN catalogo.clinica.horario_atencion IS
    'Horario de atención en texto libre; no sustituye los horarios de los consultorios.';
