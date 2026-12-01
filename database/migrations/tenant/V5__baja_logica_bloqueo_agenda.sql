ALTER TABLE bloqueo_agenda
    ADD COLUMN activo boolean NOT NULL DEFAULT true;

CREATE INDEX bloqueo_agenda_veterinario_activo_rango_idx
    ON bloqueo_agenda (veterinario_id, inicio, fin)
    WHERE (activo AND veterinario_id IS NOT NULL);

CREATE INDEX bloqueo_agenda_consultorio_activo_rango_idx
    ON bloqueo_agenda (consultorio_id, inicio, fin)
    WHERE (activo AND consultorio_id IS NOT NULL);
