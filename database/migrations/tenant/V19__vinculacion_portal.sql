-- Vinculación de una cuenta de cliente con una ficha de propietario (IDA-008,
-- specs/009-portal). Bloque de migraciones del portal: 19 a 21.
--
-- Un propietario admite una sola cuenta (UNIQUE); una cuenta puede vincularse
-- a varios propietarios, y a los de otras clínicas en sus propios esquemas.
-- La baja de un propietario conserva la vinculación: al reactivarlo, el
-- cliente recupera sus mascotas.

CREATE TABLE vinculacion_portal (
    id             bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    propietario_id bigint      NOT NULL REFERENCES propietario (id),
    keycloak_id    uuid        NOT NULL,
    vinculado_en   timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT vinculacion_portal_propietario_unico UNIQUE (propietario_id)
);

CREATE INDEX vinculacion_portal_cuenta_idx ON vinculacion_portal (keycloak_id);

COMMENT ON TABLE vinculacion_portal IS
    'Cuenta de cliente vinculada a una ficha de propietario. Una sola cuenta por propietario.';
