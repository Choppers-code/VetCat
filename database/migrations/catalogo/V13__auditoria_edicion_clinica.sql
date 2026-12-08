-- La edición de los datos administrativos de una clínica (CLI-003) se audita con su
-- propia acción, para no confundirla con un cambio de estado o de plan.

ALTER TABLE catalogo.auditoria_plataforma
    DROP CONSTRAINT auditoria_accion_valida;

ALTER TABLE catalogo.auditoria_plataforma
    ADD CONSTRAINT auditoria_accion_valida CHECK (accion IN (
        'ALTA_CLINICA', 'EDICION_CLINICA', 'CAMBIO_PLAN', 'CAMBIO_ESTADO_CLINICA',
        'ALTA_PLAN', 'CAMBIO_PLAN_CATALOGO', 'PAGO_REGISTRADO'
    ));
