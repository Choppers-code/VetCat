-- Mascota del cargo: una aplicación de vacuna no tiene consulta y el
-- propietario puede tener varias mascotas, así que recepción necesita saber a
-- cuál corresponde el borrador que deja el veterinario (VAC-006, FAC-002).
-- Es opcional: un ticket de mostrador sigue sin mascota.
ALTER TABLE ticket
    ADD COLUMN mascota_id bigint REFERENCES mascota (id);

CREATE INDEX ticket_mascota_idx ON ticket (mascota_id)
    WHERE mascota_id IS NOT NULL;

COMMENT ON COLUMN ticket.mascota_id IS
    'Mascota del cargo cuando no hay consulta que la identifique; opcional (VAC-006).';
