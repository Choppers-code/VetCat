ALTER TABLE cita
    ADD COLUMN IF NOT EXISTS cliente_keycloak_id uuid;

CREATE TABLE IF NOT EXISTS vinculacion_portal (
    id             bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    propietario_id bigint      NOT NULL REFERENCES propietario (id),
    keycloak_id    uuid        NOT NULL,
    vinculado_en   timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT vinculacion_portal_propietario_unico UNIQUE (propietario_id)
);

CREATE INDEX IF NOT EXISTS vinculacion_portal_cuenta_idx
    ON vinculacion_portal (keycloak_id);

CREATE INDEX IF NOT EXISTS cita_cliente_pendiente_idx
    ON cita (cliente_keycloak_id, inicio)
    WHERE estado = 'PENDIENTE';

CREATE TABLE IF NOT EXISTS solicitud_cancelacion_cita (
    id                    bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    cita_id               bigint      NOT NULL REFERENCES cita (id),
    cliente_keycloak_id   uuid        NOT NULL,
    motivo                text        NOT NULL
        CONSTRAINT solicitud_cancelacion_motivo_no_vacio CHECK (btrim(motivo) <> ''),
    estado                varchar(20) NOT NULL DEFAULT 'PENDIENTE'
        CONSTRAINT solicitud_cancelacion_estado_valido
        CHECK (estado IN ('PENDIENTE', 'APROBADA', 'RECHAZADA')),
    resuelta_por          bigint,
    motivo_resolucion     text,
    creada_en             timestamptz NOT NULL DEFAULT now(),
    resuelta_en           timestamptz,
    CONSTRAINT solicitud_cancelacion_resuelta_valida
        CHECK (
            (estado = 'PENDIENTE'
             AND resuelta_por IS NULL
             AND motivo_resolucion IS NULL
             AND resuelta_en IS NULL)
            OR (estado IN ('APROBADA', 'RECHAZADA')
                AND resuelta_por IS NOT NULL
                AND resuelta_en IS NOT NULL)
        )
);

CREATE UNIQUE INDEX IF NOT EXISTS solicitud_cancelacion_pendiente_unica
    ON solicitud_cancelacion_cita (cita_id)
    WHERE estado = 'PENDIENTE';
