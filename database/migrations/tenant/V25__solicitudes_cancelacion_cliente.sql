ALTER TABLE cita
    ADD COLUMN cliente_keycloak_id uuid;

CREATE TABLE vinculacion_portal (
    id             bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    propietario_id bigint NOT NULL REFERENCES propietario (id),
    keycloak_id    uuid   NOT NULL,
    estado         varchar(20) NOT NULL DEFAULT 'ACTIVA'
        CONSTRAINT vinculacion_portal_estado_valido
        CHECK (estado IN ('ACTIVA', 'INACTIVA')),
    creada_en      timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT vinculacion_portal_unica UNIQUE (propietario_id, keycloak_id)
);

CREATE INDEX vinculacion_portal_cliente_idx
    ON vinculacion_portal (keycloak_id)
    WHERE estado = 'ACTIVA';

CREATE INDEX cita_cliente_pendiente_idx
    ON cita (cliente_keycloak_id, inicio)
    WHERE estado = 'PENDIENTE';

CREATE TABLE solicitud_cancelacion_cita (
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

CREATE UNIQUE INDEX solicitud_cancelacion_pendiente_unica
    ON solicitud_cancelacion_cita (cita_id)
    WHERE estado = 'PENDIENTE';
