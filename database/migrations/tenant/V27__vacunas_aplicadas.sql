-- Aplicaciones de vacunas: intervalo usado en el cálculo y versiones inmutables
-- (VAC-002 a VAC-004; las correcciones siguen el modelo de EXP-006).
--
-- El intervalo se copia del catálogo al aplicar: editar la vacuna no cambia
-- aplicaciones ya guardadas ni sus correcciones. La versión 1 y cada corrección
-- viven en vacuna_aplicada_version, que solo admite inserciones.

ALTER TABLE vacuna_aplicada
    ADD COLUMN intervalo_dias integer;

UPDATE vacuna_aplicada a
SET intervalo_dias = v.intervalo_dias
FROM vacuna_catalogo v
WHERE v.id = a.vacuna_id;

ALTER TABLE vacuna_aplicada
    ALTER COLUMN intervalo_dias SET NOT NULL,
    ADD CONSTRAINT vacuna_aplicada_intervalo_positivo CHECK (intervalo_dias > 0),
    ADD CONSTRAINT vacuna_aplicada_calculo_coherente
        CHECK (proxima_dosis_calculada = fecha_aplicacion + intervalo_dias);

-- La tabla de versiones usa id sustituto y número único por aplicación, como
-- consulta_version: la fila se localiza por id y el consecutivo lo protege el UNIQUE.
ALTER TABLE vacuna_aplicada_version
    ADD COLUMN id bigint GENERATED ALWAYS AS IDENTITY,
    ADD COLUMN intervalo_dias integer,
    DROP CONSTRAINT vacuna_aplicada_version_pkey,
    ADD PRIMARY KEY (id),
    ADD CONSTRAINT vacuna_aplicada_version_numero_unico UNIQUE (vacuna_aplicada_id, numero);

UPDATE vacuna_aplicada_version v
SET intervalo_dias = a.intervalo_dias
FROM vacuna_aplicada a
WHERE a.id = v.vacuna_aplicada_id;

ALTER TABLE vacuna_aplicada_version
    ALTER COLUMN intervalo_dias SET NOT NULL,
    ADD CONSTRAINT vacuna_aplicada_version_intervalo_positivo CHECK (intervalo_dias > 0),
    ADD CONSTRAINT vacuna_aplicada_version_calculo_coherente
        CHECK (proxima_dosis_calculada = fecha_aplicacion + intervalo_dias);

COMMENT ON COLUMN vacuna_aplicada.intervalo_dias IS
    'Intervalo del catálogo al aplicar; una edición posterior del catálogo no lo cambia.';
COMMENT ON COLUMN vacuna_aplicada_version.intervalo_dias IS
    'Intervalo con el que se calculó esta versión: la corrección recalcula con él, no con el catálogo.';

CREATE FUNCTION vacuna_aplicada_version_inmutable() RETURNS trigger AS $$
BEGIN
    RAISE EXCEPTION 'Las versiones de una aplicación de vacuna son inmutables: % no está permitido',
        TG_OP
        USING ERRCODE = 'check_violation';
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER vacuna_aplicada_version_inmutable
    BEFORE UPDATE OR DELETE ON vacuna_aplicada_version
    FOR EACH ROW EXECUTE FUNCTION vacuna_aplicada_version_inmutable();
