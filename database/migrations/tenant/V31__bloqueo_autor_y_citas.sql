-- CON-009: el bloqueo guarda a su autor y cada cita que canceló queda ligada a él.
-- creado_por es una membresía de catalogo.usuario_clinica (sin FK entre esquemas, como cita).
-- Las filas anteriores a esta migración quedan con NULL: no se puede reconstruir el autor.

ALTER TABLE bloqueo_agenda
    ADD COLUMN creado_por bigint;

ALTER TABLE cita
    ADD COLUMN bloqueo_id bigint REFERENCES bloqueo_agenda (id);

CREATE INDEX cita_bloqueo_idx
    ON cita (bloqueo_id)
    WHERE bloqueo_id IS NOT NULL;
