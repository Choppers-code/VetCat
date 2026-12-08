-- Origen del cargo: distingue el borrador que dejó una aplicación de vacuna
-- (VAC-006) del que abrió recepción a mano (FAC-002). Sin esta marca habría
-- que adivinarlo por el concepto, que puede compartirse entre una vacuna y un
-- ticket de mostrador, y el origen cambiaría si el catálogo se edita después.
ALTER TABLE ticket
    ADD COLUMN origen varchar(20) NOT NULL DEFAULT 'RECEPCION'
        CONSTRAINT ticket_origen_valido CHECK (origen IN ('RECEPCION', 'VACUNA'));

COMMENT ON COLUMN ticket.origen IS
    'Quién generó el borrador: recepción (mostrador o consulta) o la aplicación de una vacuna (VAC-006).';
