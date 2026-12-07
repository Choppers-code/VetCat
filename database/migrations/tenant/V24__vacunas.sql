CREATE TABLE vacuna_catalogo (
    id             bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre         varchar(120) NOT NULL,
    especie        varchar(20)  NOT NULL,
    intervalo_dias integer     NOT NULL,
    activo         boolean     NOT NULL DEFAULT true,
    concepto_id    bigint,
    creado_en      timestamptz NOT NULL DEFAULT now(),
    actualizado_en timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT vacuna_catalogo_nombre_no_vacio CHECK (btrim(nombre) <> ''),
    CONSTRAINT vacuna_catalogo_especie_valida
        CHECK (especie IN ('PERRO', 'GATO', 'AVE', 'ROEDOR', 'REPTIL', 'OTRA')),
    CONSTRAINT vacuna_catalogo_intervalo_positivo CHECK (intervalo_dias > 0),
    CONSTRAINT vacuna_catalogo_concepto_fk
        FOREIGN KEY (concepto_id) REFERENCES concepto (id)
);

CREATE INDEX vacuna_catalogo_activo_idx
    ON vacuna_catalogo (especie, nombre)
    WHERE activo;

CREATE TABLE vacuna_aplicada (
    id                       bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    mascota_id               bigint      NOT NULL,
    vacuna_id                bigint      NOT NULL,
    fecha_aplicacion         date        NOT NULL,
    proxima_dosis_calculada  date        NOT NULL,
    proxima_dosis            date        NOT NULL,
    proxima_dosis_ajustada   boolean     NOT NULL DEFAULT false,
    lote                     varchar(100),
    observaciones            text,
    veterinario_id           bigint      NOT NULL,
    version                  integer     NOT NULL DEFAULT 1,
    creada_en                timestamptz NOT NULL DEFAULT now(),
    actualizada_en           timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT vacuna_aplicada_mascota_fk
        FOREIGN KEY (mascota_id) REFERENCES mascota (id),
    CONSTRAINT vacuna_aplicada_vacuna_fk
        FOREIGN KEY (vacuna_id) REFERENCES vacuna_catalogo (id),
    CONSTRAINT vacuna_aplicada_proxima_dosis_calculada_posterior
        CHECK (proxima_dosis_calculada > fecha_aplicacion),
    CONSTRAINT vacuna_aplicada_proxima_dosis_posterior
        CHECK (proxima_dosis > fecha_aplicacion),
    CONSTRAINT vacuna_aplicada_fecha_efectiva_coherente
        CHECK (proxima_dosis_ajustada OR proxima_dosis = proxima_dosis_calculada),
    CONSTRAINT vacuna_aplicada_version_positiva CHECK (version > 0)
);

CREATE INDEX vacuna_aplicada_mascota_historial_idx
    ON vacuna_aplicada (mascota_id, vacuna_id, fecha_aplicacion DESC, id DESC);

CREATE INDEX vacuna_aplicada_vigencia_idx
    ON vacuna_aplicada (vacuna_id, mascota_id, fecha_aplicacion DESC, id DESC);

CREATE TABLE vacuna_aplicada_version (
    vacuna_aplicada_id       bigint      NOT NULL,
    numero                   integer     NOT NULL,
    fecha_aplicacion         date        NOT NULL,
    proxima_dosis_calculada  date        NOT NULL,
    proxima_dosis            date        NOT NULL,
    proxima_dosis_ajustada   boolean     NOT NULL,
    lote                     varchar(100),
    observaciones            text,
    veterinario_id           bigint      NOT NULL,
    autor_keycloak_id        uuid        NOT NULL,
    creada_en                timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (vacuna_aplicada_id, numero),
    CONSTRAINT vacuna_aplicada_version_aplicacion_fk
        FOREIGN KEY (vacuna_aplicada_id) REFERENCES vacuna_aplicada (id),
    CONSTRAINT vacuna_aplicada_version_numero_positivo CHECK (numero > 0),
    CONSTRAINT vacuna_aplicada_version_calculada_posterior
        CHECK (proxima_dosis_calculada > fecha_aplicacion),
    CONSTRAINT vacuna_aplicada_version_proxima_posterior
        CHECK (proxima_dosis > fecha_aplicacion),
    CONSTRAINT vacuna_aplicada_version_fecha_efectiva_coherente
        CHECK (proxima_dosis_ajustada OR proxima_dosis = proxima_dosis_calculada)
);

CREATE INDEX vacuna_aplicada_version_historial_idx
    ON vacuna_aplicada_version (vacuna_aplicada_id, numero DESC);
