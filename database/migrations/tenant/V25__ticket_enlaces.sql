-- Enlaces opcionales del ticket: propietario y consulta (FAC-002).
-- Un ticket de mostrador puede no tener ninguno; si liga consulta, la recepción solo
-- obtiene los conceptos anotados para cobro, no datos clínicos.
ALTER TABLE ticket
    ADD COLUMN propietario_id bigint REFERENCES propietario (id),
    ADD COLUMN consulta_id bigint REFERENCES consulta (id);

CREATE INDEX ticket_propietario_idx ON ticket (propietario_id)
    WHERE propietario_id IS NOT NULL;

CREATE INDEX ticket_creado_en_idx ON ticket (creado_en);
