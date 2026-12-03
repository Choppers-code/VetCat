-- Códigos de vinculación del portal del cliente (IDA-008, specs/009-portal).
--
-- La clínica genera el código desde la ficha del propietario; el cliente lo
-- canjea con una cuenta que todavía no pertenece a la clínica, así que la
-- búsqueda tiene que poder resolver la clínica solo con el código. Por eso la
-- tabla vive en el catálogo y no en el esquema de cada clínica.
--
-- Solo se guarda el resumen SHA-256: un volcado de la base no revela códigos
-- que sigan vigentes. La unicidad del resumen hace que el código sea único en
-- toda la plataforma.

CREATE TABLE catalogo.codigo_vinculacion (
    id             bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    clinica_id     bigint      NOT NULL REFERENCES catalogo.clinica (id),
    propietario_id bigint      NOT NULL,
    codigo_hash    varchar(64) NOT NULL,
    creado_por     uuid        NOT NULL,
    creado_en      timestamptz NOT NULL DEFAULT now(),
    expira_en      timestamptz NOT NULL,
    usado_en       timestamptz,
    usado_por      uuid,
    CONSTRAINT codigo_vinculacion_hash_unico UNIQUE (codigo_hash),
    CONSTRAINT codigo_vinculacion_hash_valido CHECK (codigo_hash ~ '^[0-9a-f]{64}$'),
    CONSTRAINT codigo_vinculacion_caducidad_valida CHECK (expira_en >= creado_en),
    CONSTRAINT codigo_vinculacion_uso_coherente CHECK ((usado_en IS NULL) = (usado_por IS NULL))
);

CREATE INDEX codigo_vinculacion_propietario_idx
    ON catalogo.codigo_vinculacion (clinica_id, propietario_id);

COMMENT ON TABLE catalogo.codigo_vinculacion IS
    'Código de un solo uso con el que un cliente vincula su cuenta a una ficha de propietario. Caduca a los 2 días.';
COMMENT ON COLUMN catalogo.codigo_vinculacion.codigo_hash IS
    'SHA-256 en hexadecimal del código normalizado; el código en claro no se guarda.';
COMMENT ON COLUMN catalogo.codigo_vinculacion.propietario_id IS
    'Propietario del esquema de la clínica; sin clave foránea porque está en otro esquema.';
