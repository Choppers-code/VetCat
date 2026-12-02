-- Índice de vigencia por clínica (specs/002-planes/plan.md, PLA-006 y PLA-007).
--
-- La vigencia se deriva del último pago: max(periodo_hasta) por clínica. El
-- índice sirve el ORDER BY periodo_hasta DESC LIMIT 1 que lee el último pago y
-- el max() que usa la suspensión automática, sin recorrer la tabla entera.

CREATE INDEX pago_plan_vigencia
    ON catalogo.pago_plan (clinica_id, periodo_hasta DESC);
