CREATE TABLE inventario_producto (
    concepto_id       bigint PRIMARY KEY,
    unidad            varchar(30) NOT NULL
        CONSTRAINT inventario_producto_unidad_no_vacia CHECK (btrim(unidad) <> ''),
    stock_minimo      integer     NOT NULL DEFAULT 0
        CONSTRAINT inventario_producto_minimo_no_negativo CHECK (stock_minimo >= 0),
    tiene_caducidad   boolean     NOT NULL DEFAULT false,
    creado_en         timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE inventario_producto IS
    'Configuración de inventario para un concepto PRODUCTO; el concepto pertenece al catálogo de la clínica.';

CREATE TABLE entrada_inventario (
    id                 bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    concepto_id        bigint      NOT NULL REFERENCES inventario_producto (concepto_id),
    fecha_caducidad    date,
    cantidad_recibida  integer     NOT NULL,
    restante           integer     NOT NULL,
    registrada_por     uuid        NOT NULL,
    registrada_en      timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT entrada_inventario_cantidad_positiva CHECK (cantidad_recibida > 0),
    CONSTRAINT entrada_inventario_restante_valido
        CHECK (restante >= 0 AND restante <= cantidad_recibida)
);

CREATE INDEX entrada_inventario_fifo_idx
    ON entrada_inventario (concepto_id, fecha_caducidad, registrada_en, id)
    WHERE restante > 0;

CREATE TABLE movimiento_inventario (
    id              bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    concepto_id     bigint      NOT NULL REFERENCES inventario_producto (concepto_id),
    entrada_id      bigint REFERENCES entrada_inventario (id),
    tipo            varchar(20) NOT NULL
        CONSTRAINT movimiento_inventario_tipo_valido
        CHECK (tipo IN ('ENTRADA', 'VENTA', 'DEVOLUCION', 'AJUSTE')),
    cantidad        integer     NOT NULL
        CONSTRAINT movimiento_inventario_cantidad_valida
        CHECK (
            cantidad <> 0
            AND (tipo NOT IN ('ENTRADA', 'DEVOLUCION') OR cantidad > 0)
            AND (tipo <> 'VENTA' OR cantidad < 0)
        ),
    saldo           integer     NOT NULL
        CONSTRAINT movimiento_inventario_saldo_no_negativo CHECK (saldo >= 0),
    autor_keycloak_id uuid       NOT NULL,
    motivo          text,
    ocurrido_en     timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT movimiento_inventario_ajuste_con_motivo
        CHECK (tipo <> 'AJUSTE' OR (motivo IS NOT NULL AND btrim(motivo) <> ''))
);

CREATE INDEX movimiento_inventario_historial_idx
    ON movimiento_inventario (concepto_id, ocurrido_en DESC, id DESC);

CREATE FUNCTION inventario_movimiento_inmutable() RETURNS trigger AS $$
BEGIN
    RAISE EXCEPTION 'El movimiento de inventario es inmutable: % no está permitido', TG_OP
        USING ERRCODE = 'check_violation';
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER movimiento_inventario_inmutable
    BEFORE UPDATE OR DELETE ON movimiento_inventario
    FOR EACH ROW EXECUTE FUNCTION inventario_movimiento_inmutable();

CREATE TRIGGER movimiento_inventario_sin_truncate
    BEFORE TRUNCATE ON movimiento_inventario
    FOR EACH STATEMENT EXECUTE FUNCTION inventario_movimiento_inmutable();
