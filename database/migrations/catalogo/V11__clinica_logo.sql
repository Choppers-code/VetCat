-- Logo de la clínica (CON-010). Vive en la base: no hay almacenamiento de
-- objetos (ADR-0009) y es la única imagen del sistema.
--
-- El tope y el tipo se comprueban también en la base: el servicio valida para
-- dar un 422 legible, pero la regla no puede depender de él.

ALTER TABLE catalogo.clinica
    ADD COLUMN logo       bytea,
    ADD COLUMN logo_tipo  varchar(20);

ALTER TABLE catalogo.clinica
    ADD CONSTRAINT clinica_logo_tamano
        CHECK (logo IS NULL OR octet_length(logo) <= 512000),
    ADD CONSTRAINT clinica_logo_tipo_valido
        CHECK (logo_tipo IS NULL OR logo_tipo IN ('image/png', 'image/jpeg')),
    ADD CONSTRAINT clinica_logo_coherente
        CHECK ((logo IS NULL) = (logo_tipo IS NULL));

COMMENT ON COLUMN catalogo.clinica.logo IS
    'PNG o JPG de hasta 500 KB para los documentos (CON-010). NULL si no tiene.';
COMMENT ON COLUMN catalogo.clinica.logo_tipo IS
    'Tipo del logo: image/png o image/jpeg. Coherente con la presencia del logo.';
