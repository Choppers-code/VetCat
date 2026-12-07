-- Referencia del movimiento de inventario: liga la venta y su devolución con el ticket
-- que las originó (INV-003 e INV-005). Se conserva aunque el ticket se cancele.
ALTER TABLE movimiento_inventario
    ADD COLUMN referencia varchar(100);

CREATE INDEX movimiento_inventario_referencia_idx
    ON movimiento_inventario (referencia)
    WHERE referencia IS NOT NULL;
