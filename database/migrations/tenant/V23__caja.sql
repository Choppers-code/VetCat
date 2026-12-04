-- Caja: conceptos, tickets, líneas, pago y turno (docs/requerimientos/05_FAC_facturacion.md).
--
-- El dinero va en NUMERIC(12,2), nunca en coma flotante. El folio es único por
-- clínica y no se reutiliza; el ticket emitido no se edita y el cancelado conserva
-- su folio. Es venta interna en efectivo: no es factura fiscal.

CREATE TABLE concepto (
    id             bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre         varchar(120) NOT NULL,
    tipo           varchar(20)  NOT NULL
        CONSTRAINT concepto_tipo_valido CHECK (tipo IN ('SERVICIO', 'PRODUCTO')),
    precio         numeric(12,2) NOT NULL,
    activo         boolean      NOT NULL DEFAULT true,
    creado_en      timestamptz  NOT NULL DEFAULT now(),
    actualizado_en timestamptz  NOT NULL DEFAULT now(),
    CONSTRAINT concepto_nombre_no_vacio CHECK (btrim(nombre) <> ''),
    CONSTRAINT concepto_precio_no_negativo CHECK (precio >= 0),
    CONSTRAINT concepto_nombre_unico UNIQUE (nombre)
);

COMMENT ON TABLE concepto IS
    'Catálogo de conceptos de la clínica. Con ventas se desactiva, no se borra (FAC-001).';

CREATE TABLE ticket (
    id                 bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    folio              bigint,
    estado             varchar(20) NOT NULL DEFAULT 'BORRADOR'
        CONSTRAINT ticket_estado_valido CHECK (estado IN ('BORRADOR', 'PAGADO', 'CANCELADO')),
    total              numeric(12,2) NOT NULL DEFAULT 0,
    creado_en          timestamptz NOT NULL DEFAULT now(),
    emitido_en         timestamptz,
    cancelado_en       timestamptz,
    cancelado_por      uuid,
    motivo_cancelacion text,
    CONSTRAINT ticket_folio_unico UNIQUE (folio),
    CONSTRAINT ticket_total_no_negativo CHECK (total >= 0),
    CONSTRAINT ticket_folio_coherente
        CHECK (
            (estado = 'BORRADOR' AND folio IS NULL AND emitido_en IS NULL)
            OR (estado IN ('PAGADO', 'CANCELADO') AND folio IS NOT NULL AND emitido_en IS NOT NULL)
        ),
    CONSTRAINT ticket_cancelacion_coherente
        CHECK (
            (estado <> 'CANCELADO' AND cancelado_en IS NULL AND cancelado_por IS NULL
                AND motivo_cancelacion IS NULL)
            OR (estado = 'CANCELADO' AND cancelado_en IS NOT NULL AND cancelado_por IS NOT NULL
                AND btrim(motivo_cancelacion) <> '')
        )
);

COMMENT ON TABLE ticket IS
    'Venta interna. Borrador sin folio; al emitir recibe el siguiente folio de la clínica y deja de editarse (FAC-002 a FAC-006).';

CREATE TABLE linea_ticket (
    id               bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ticket_id        bigint       NOT NULL REFERENCES ticket (id),
    concepto_id      bigint       NOT NULL REFERENCES concepto (id),
    nombre           varchar(120) NOT NULL,
    cantidad         integer      NOT NULL,
    precio_unitario  numeric(12,2) NOT NULL,
    subtotal         numeric(12,2) NOT NULL,
    CONSTRAINT linea_nombre_no_vacio CHECK (btrim(nombre) <> ''),
    CONSTRAINT linea_cantidad_positiva CHECK (cantidad > 0),
    CONSTRAINT linea_precio_no_negativo CHECK (precio_unitario >= 0),
    CONSTRAINT linea_subtotal_no_negativo CHECK (subtotal >= 0)
);

CREATE INDEX linea_ticket_ticket_idx ON linea_ticket (ticket_id);

COMMENT ON TABLE linea_ticket IS
    'Copia el nombre y el precio del concepto al vender: el catálogo puede cambiar después (FAC-003).';

CREATE TABLE pago (
    id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ticket_id   bigint        NOT NULL REFERENCES ticket (id),
    recibido    numeric(12,2) NOT NULL,
    cambio      numeric(12,2) NOT NULL,
    turno_id    bigint,
    pagado_en   timestamptz   NOT NULL DEFAULT now(),
    CONSTRAINT pago_ticket_unico UNIQUE (ticket_id),
    CONSTRAINT pago_recibido_no_negativo CHECK (recibido >= 0),
    CONSTRAINT pago_cambio_no_negativo CHECK (cambio >= 0)
);

COMMENT ON TABLE pago IS
    'Un solo pago, en efectivo, por ticket (FAC-004).';

CREATE TABLE turno_caja (
    id           bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    abierto_en   timestamptz   NOT NULL DEFAULT now(),
    abierto_por  uuid          NOT NULL,
    fondo        numeric(12,2) NOT NULL DEFAULT 0,
    cerrado_en   timestamptz,
    cerrado_por  uuid,
    contado      numeric(12,2),
    esperado     numeric(12,2),
    diferencia   numeric(12,2),
    CONSTRAINT turno_fondo_no_negativo CHECK (fondo >= 0),
    CONSTRAINT turno_cierre_coherente
        CHECK (
            (cerrado_en IS NULL AND cerrado_por IS NULL AND contado IS NULL
                AND esperado IS NULL AND diferencia IS NULL)
            OR (cerrado_en IS NOT NULL AND cerrado_por IS NOT NULL AND contado IS NOT NULL
                AND esperado IS NOT NULL AND diferencia IS NOT NULL)
        )
);

ALTER TABLE pago
    ADD CONSTRAINT pago_turno_fk FOREIGN KEY (turno_id) REFERENCES turno_caja (id);

CREATE INDEX turno_caja_abierto_idx ON turno_caja (cerrado_en) WHERE cerrado_en IS NULL;

COMMENT ON TABLE turno_caja IS
    'Turno y arqueo de caja; solo puede haber uno abierto por clínica (FAC-009 y FAC-010).';

-- Un turno abierto por clínica.
CREATE UNIQUE INDEX turno_caja_uno_abierto ON turno_caja ((cerrado_en IS NULL))
    WHERE cerrado_en IS NULL;

-- El ticket emitido no se edita: solo pasa de BORRADOR a PAGADO o de PAGADO a CANCELADO.
CREATE FUNCTION ticket_transicion_valida() RETURNS trigger AS $$
BEGIN
    IF OLD.estado <> 'BORRADOR' AND (
        NEW.folio IS DISTINCT FROM OLD.folio
        OR NEW.total IS DISTINCT FROM OLD.total
        OR NEW.emitido_en IS DISTINCT FROM OLD.emitido_en) THEN
        RAISE EXCEPTION 'El ticket emitido no se edita' USING ERRCODE = 'check_violation';
    END IF;
    IF OLD.estado = 'CANCELADO' THEN
        RAISE EXCEPTION 'El ticket cancelado no se modifica' USING ERRCODE = 'check_violation';
    END IF;
    IF OLD.estado = 'PAGADO' AND NEW.estado NOT IN ('PAGADO', 'CANCELADO') THEN
        RAISE EXCEPTION 'Un ticket pagado solo se cancela' USING ERRCODE = 'check_violation';
    END IF;
    IF OLD.estado = 'BORRADOR' AND NEW.estado NOT IN ('BORRADOR', 'PAGADO') THEN
        RAISE EXCEPTION 'Un borrador solo se emite' USING ERRCODE = 'check_violation';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER ticket_transicion_valida
    BEFORE UPDATE ON ticket
    FOR EACH ROW EXECUTE FUNCTION ticket_transicion_valida();

-- Las líneas solo cambian mientras el ticket es borrador.
CREATE FUNCTION linea_solo_en_borrador() RETURNS trigger AS $$
DECLARE
    estado_ticket varchar(20);
BEGIN
    EXECUTE format('SELECT estado FROM %I.ticket WHERE id = $1 FOR UPDATE', TG_TABLE_SCHEMA)
        INTO estado_ticket USING COALESCE(NEW.ticket_id, OLD.ticket_id);
    IF estado_ticket <> 'BORRADOR' THEN
        RAISE EXCEPTION 'Las líneas de un ticket emitido no cambian'
            USING ERRCODE = 'check_violation';
    END IF;
    RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER linea_solo_en_borrador
    BEFORE INSERT OR UPDATE OR DELETE ON linea_ticket
    FOR EACH ROW EXECUTE FUNCTION linea_solo_en_borrador();
