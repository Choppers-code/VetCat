-- Nombre visible de la persona en la clínica, para documentos como la receta (EXP-009, #408).
-- Las filas anteriores quedan en NULL; el documento puede mostrar la línea de firma sin nombre.
ALTER TABLE catalogo.usuario_clinica
    ADD COLUMN nombre varchar(120);

COMMENT ON COLUMN catalogo.usuario_clinica.nombre IS
    'Nombre de la persona en la clínica; puede faltar en filas anteriores a V12.';
