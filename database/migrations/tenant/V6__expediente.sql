-- Expediente clínico (docs/requerimientos/07_EXP_expediente.md, EXP-001 a EXP-009).
--
-- Una consulta es una cabecera con estado; su contenido vive en versiones que
-- solo se añaden. La base impide cambiar o borrar una versión, sus tablas hijas
-- y la auditoría: validarlo solo en el servicio dejaría abierta la edición por
-- SQL, y el requerimiento pide que el registro clínico no se sobrescriba.

CREATE TABLE consulta (
    id                      bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    mascota_id              bigint      NOT NULL REFERENCES mascota (id),
    cita_id                 bigint      REFERENCES cita (id),
    veterinario_keycloak_id uuid        NOT NULL,
    estado                  varchar(20) NOT NULL DEFAULT 'ABIERTA'
        CONSTRAINT consulta_estado_valido CHECK (estado IN ('ABIERTA', 'CERRADA')),
    abierta_en              timestamptz NOT NULL DEFAULT now(),
    cerrada_en              timestamptz,
    CONSTRAINT consulta_cita_unica UNIQUE (cita_id),
    CONSTRAINT consulta_cierre_coherente
        CHECK (
            (estado = 'CERRADA' AND cerrada_en IS NOT NULL)
            OR (estado = 'ABIERTA' AND cerrada_en IS NULL)
        )
);

CREATE INDEX consulta_mascota_idx ON consulta (mascota_id, abierta_en DESC);

COMMENT ON TABLE consulta IS
    'Cabecera de la consulta: una por cita como máximo (EXP-001) y varias sin cita por mascota (EXP-003). El contenido está en consulta_version.';
COMMENT ON COLUMN consulta.veterinario_keycloak_id IS
    'Autor de la consulta por su identificador de Keycloak: sobrevive a que se le quite un rol en la clínica.';

CREATE TABLE consulta_version (
    id                bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    consulta_id       bigint       NOT NULL REFERENCES consulta (id),
    numero            integer      NOT NULL,
    autor_keycloak_id uuid         NOT NULL,
    creada_en         timestamptz  NOT NULL DEFAULT now(),
    motivo            text,
    peso_kg           numeric(5,2),
    temperatura_c     numeric(4,1),
    anamnesis         text,
    exploracion       text,
    CONSTRAINT consulta_version_numero_unico UNIQUE (consulta_id, numero),
    CONSTRAINT consulta_version_numero_positivo CHECK (numero > 0),
    CONSTRAINT consulta_version_peso_positivo CHECK (peso_kg IS NULL OR peso_kg > 0),
    CONSTRAINT consulta_version_temperatura_positiva
        CHECK (temperatura_c IS NULL OR temperatura_c > 0)
);

COMMENT ON TABLE consulta_version IS
    'Cada guardado deja una versión nueva; ninguna se modifica ni se borra (EXP-002 y EXP-006).';

CREATE TABLE diagnostico (
    id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    version_id bigint NOT NULL REFERENCES consulta_version (id),
    texto      text   NOT NULL,
    CONSTRAINT diagnostico_texto_no_vacio CHECK (btrim(texto) <> '')
);

CREATE INDEX diagnostico_version_idx ON diagnostico (version_id);

CREATE TABLE tratamiento (
    id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    version_id bigint NOT NULL REFERENCES consulta_version (id),
    texto      text   NOT NULL,
    CONSTRAINT tratamiento_texto_no_vacio CHECK (btrim(texto) <> '')
);

CREATE INDEX tratamiento_version_idx ON tratamiento (version_id);

CREATE TABLE nota (
    id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    version_id bigint NOT NULL REFERENCES consulta_version (id),
    texto      text   NOT NULL,
    CONSTRAINT nota_texto_no_vacio CHECK (btrim(texto) <> '')
);

CREATE INDEX nota_version_idx ON nota (version_id);

CREATE TABLE receta_medicamento (
    id           bigint       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    version_id   bigint       NOT NULL REFERENCES consulta_version (id),
    orden        integer      NOT NULL,
    nombre       varchar(200) NOT NULL,
    dosis        varchar(100) NOT NULL,
    frecuencia   varchar(100) NOT NULL,
    duracion     varchar(100) NOT NULL,
    indicaciones text,
    CONSTRAINT receta_medicamento_orden_unico UNIQUE (version_id, orden),
    CONSTRAINT receta_medicamento_orden_positivo CHECK (orden > 0),
    CONSTRAINT receta_medicamento_nombre_no_vacio CHECK (btrim(nombre) <> ''),
    CONSTRAINT receta_medicamento_dosis_no_vacia CHECK (btrim(dosis) <> ''),
    CONSTRAINT receta_medicamento_frecuencia_no_vacia CHECK (btrim(frecuencia) <> ''),
    CONSTRAINT receta_medicamento_duracion_no_vacia CHECK (btrim(duracion) <> '')
);

CREATE INDEX receta_medicamento_version_idx ON receta_medicamento (version_id);

COMMENT ON TABLE receta_medicamento IS
    'Medicamentos de una versión de la consulta (EXP-004); el PDF se arma al momento y no se guarda.';

-- La auditoría es del esquema de la clínica y genérica: caja e inventario la
-- reutilizan. Solo se inserta (RNF-AUD-002).
CREATE TABLE auditoria (
    id                bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    actor_keycloak_id uuid        NOT NULL,
    ocurrida_en       timestamptz NOT NULL DEFAULT now(),
    accion            varchar(40) NOT NULL,
    entidad           varchar(40) NOT NULL,
    entidad_id        bigint      NOT NULL,
    CONSTRAINT auditoria_accion_no_vacia CHECK (btrim(accion) <> ''),
    CONSTRAINT auditoria_entidad_no_vacia CHECK (btrim(entidad) <> '')
);

CREATE INDEX auditoria_entidad_idx ON auditoria (entidad, entidad_id, ocurrida_en DESC);

COMMENT ON TABLE auditoria IS
    'Quién leyó o cambió qué, dentro de la clínica. Solo inserción: no se corrige ni se borra.';

-- Un solo disparador para todo lo inmutable del expediente: cambiar el mensaje
-- según la operación y la tabla deja el error legible en la prueba y en la API.
CREATE FUNCTION expediente_inmutable() RETURNS trigger AS $$
BEGIN
    RAISE EXCEPTION 'El expediente clínico es inmutable: % sobre % no está permitido',
        TG_OP, TG_TABLE_NAME
        USING ERRCODE = 'check_violation';
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER consulta_version_inmutable
    BEFORE UPDATE OR DELETE ON consulta_version
    FOR EACH ROW EXECUTE FUNCTION expediente_inmutable();

CREATE TRIGGER diagnostico_inmutable
    BEFORE UPDATE OR DELETE ON diagnostico
    FOR EACH ROW EXECUTE FUNCTION expediente_inmutable();

CREATE TRIGGER tratamiento_inmutable
    BEFORE UPDATE OR DELETE ON tratamiento
    FOR EACH ROW EXECUTE FUNCTION expediente_inmutable();

CREATE TRIGGER nota_inmutable
    BEFORE UPDATE OR DELETE ON nota
    FOR EACH ROW EXECUTE FUNCTION expediente_inmutable();

CREATE TRIGGER receta_medicamento_inmutable
    BEFORE UPDATE OR DELETE ON receta_medicamento
    FOR EACH ROW EXECUTE FUNCTION expediente_inmutable();

CREATE TRIGGER auditoria_inmutable
    BEFORE UPDATE OR DELETE ON auditoria
    FOR EACH ROW EXECUTE FUNCTION expediente_inmutable();

-- Una consulta nunca se borra: conserva el registro de la atención (EXP-006).
CREATE TRIGGER consulta_sin_borrado
    BEFORE DELETE ON consulta
    FOR EACH ROW EXECUTE FUNCTION expediente_inmutable();

-- La cabecera solo cambia para cerrar la consulta: no se reabre ni se mueve de
-- mascota, cita, veterinario o fecha de apertura (EXP-005 y EXP-006).
CREATE FUNCTION consulta_transicion_valida() RETURNS trigger AS $$
BEGIN
    IF NEW.mascota_id IS DISTINCT FROM OLD.mascota_id
        OR NEW.cita_id IS DISTINCT FROM OLD.cita_id
        OR NEW.veterinario_keycloak_id IS DISTINCT FROM OLD.veterinario_keycloak_id
        OR NEW.abierta_en IS DISTINCT FROM OLD.abierta_en THEN
        RAISE EXCEPTION 'La consulta no cambia de mascota, cita, veterinario ni fecha de apertura'
            USING ERRCODE = 'check_violation';
    END IF;
    IF OLD.estado = 'CERRADA' THEN
        RAISE EXCEPTION 'Una consulta cerrada no se modifica ni se reabre'
            USING ERRCODE = 'check_violation';
    END IF;
    IF NEW.estado IS DISTINCT FROM 'CERRADA' THEN
        RAISE EXCEPTION 'La consulta solo pasa de ABIERTA a CERRADA'
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER consulta_transicion_valida
    BEFORE UPDATE ON consulta
    FOR EACH ROW EXECUTE FUNCTION consulta_transicion_valida();
