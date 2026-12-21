-- =============================================================================
-- PsicoBloom - Migracion 55: Ampliacion idempotente de casos de demostracion
-- =============================================================================
-- Dependencias:
--   - psicobloom_interno.demo_registros_senescyt (Script 43)
--   - psicobloom_interno.demo_solicitudes_validacion (Scripts 43 y 53)
--   - psicobloom_interno._trg_demo_auto_evaluar_solicitud (Script 53)
--
-- Caracteristicas de seguridad e idempotencia:
--   - No borra, reinicia ni sobrescribe solicitudes existentes ni correcciones
--     manuales guardadas por el administrador.
--   - Usa identificaciones y numeros de registro ficticios (17990000xx,
--     SEN-DEMO-xxxx) completamente aislados de cuentas reales.
--   - Puede ejecutarse mas de una vez sin duplicar registros.
-- =============================================================================

BEGIN;

INSERT INTO psicobloom_interno.demo_registros_senescyt (
    identificacion,
    nombre_completo,
    numero_registro,
    titulo
)
VALUES
    ('1799000002', 'Diego Armando Salas Quiroz', 'SEN-DEMO-1002', 'Neuropsicólogo Clínico'),
    ('1799000004', 'Esteban Javier Molina Cruz', 'SEN-DEMO-1004', 'Psicólogo Clínico'),
    ('1799000005', 'Andrea Patricia Jiménez Mora', 'SEN-DEMO-1005', 'Psicóloga Educativa'),
    ('1799000006', 'Mateo Sebastián Paredes Ortiz', 'SEN-DEMO-1006', 'Psicólogo Organizacional'),
    ('1799000008', 'Valentina Isabel Ríos Gómez', 'SEN-DEMO-1008', 'Psicoterapeuta Familiar')
ON CONFLICT (identificacion) DO NOTHING;

INSERT INTO psicobloom_interno.demo_solicitudes_validacion (
    codigo_caso,
    identificacion,
    nombre_completo,
    numero_registro,
    titulo,
    estado
)
VALUES
    ('caso_coincidencia_neuro', '1799000002', '  DIEGO ARMANDO   SALAS QUIROZ ', 'sen-demo-1002', 'Neuropsicólogo   Clínico', 'pendiente'),
    ('caso_nombre_distinto', '1799000005', 'Andrea Paola Jiménez Mora', 'SEN-DEMO-1005', 'Psicóloga Educativa', 'pendiente'),
    ('caso_registro_incorrecto', '1799000004', 'Esteban Javier Molina Cruz', 'SEN-DEMO-9004', 'Psicólogo Clínico', 'pendiente'),
    ('caso_titulo_distinto', '1799000006', 'Mateo Sebastián Paredes Ortiz', 'SEN-DEMO-1006', 'Psicólogo Laboral', 'pendiente'),
    ('caso_sin_identificacion', '', 'Sofía Carolina Benítez Jara', 'SEN-DEMO-1008', 'Psicóloga Infantil', 'pendiente'),
    ('caso_multiples_diferencias', '1799000008', 'Valentina Ríos Demo', 'SEN-DEMO-0000', 'Psicóloga General', 'pendiente')
ON CONFLICT (codigo_caso) DO NOTHING;

COMMIT;
