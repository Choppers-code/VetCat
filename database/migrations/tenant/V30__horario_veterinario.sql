-- Horario laboral semanal por veterinario (CON-006). `ext` ya contiene btree_gist.
-- El veterinario es una membresía de catalogo.usuario_clinica; como en cita, no hay FK entre
-- esquemas porque cada clínica vive en su propio esquema y el catálogo es global.

CREATE TABLE horario_veterinario (
    id             bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    veterinario_id bigint      NOT NULL,
    dia_semana     smallint    NOT NULL,
    inicio         time        NOT NULL,
    fin            time        NOT NULL,
    activo         boolean     NOT NULL DEFAULT true,
    creado_en      timestamptz NOT NULL DEFAULT now(),
    actualizado_en timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT horario_veterinario_dia_valido CHECK (dia_semana BETWEEN 1 AND 7),
    CONSTRAINT horario_veterinario_rango_valido CHECK (fin > inicio),
    CONSTRAINT horario_veterinario_sin_solapes
        EXCLUDE USING gist (
            veterinario_id WITH =,
            dia_semana WITH =,
            tsrange(
                timestamp '2000-01-01' + inicio,
                timestamp '2000-01-01' + fin,
                '[)'
            ) WITH &&
        )
        WHERE (activo)
);

CREATE INDEX horario_veterinario_activo_idx
    ON horario_veterinario (veterinario_id, dia_semana)
    WHERE activo;
