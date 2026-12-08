-- Bandeja de avisos por usuario y clínica (NOT-004). Una fila por aviso; el esquema es el de
-- la clínica activa y el usuario sale del token, nunca de la petición.
CREATE TABLE notificacion (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    usuario_keycloak_id uuid NOT NULL,
    tipo varchar(40) NOT NULL,
    titulo varchar(120) NOT NULL,
    texto varchar(500) NOT NULL,
    referencia_tipo varchar(40),
    referencia_id bigint,
    clave_dedupe varchar(120),
    leida_en timestamptz,
    creada_en timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT notificacion_texto_no_vacio CHECK (btrim(titulo) <> '' AND btrim(texto) <> ''),
    CONSTRAINT notificacion_referencia_completa
        CHECK ((referencia_tipo IS NULL) = (referencia_id IS NULL))
);

-- Bandeja: los avisos de un usuario, del más reciente al más antiguo.
CREATE INDEX notificacion_bandeja_idx
    ON notificacion (usuario_keycloak_id, creada_en DESC, id DESC);
-- Contador y "marcar todas": solo las no leídas.
CREATE INDEX notificacion_no_leidas_idx
    ON notificacion (usuario_keycloak_id) WHERE leida_en IS NULL;
-- Retención: la limpieza barre por fecha.
CREATE INDEX notificacion_retencion_idx ON notificacion (creada_en);
-- Un mismo evento no genera dos avisos para el mismo usuario (NOT-007).
CREATE UNIQUE INDEX notificacion_dedupe_idx
    ON notificacion (usuario_keycloak_id, clave_dedupe) WHERE clave_dedupe IS NOT NULL;
