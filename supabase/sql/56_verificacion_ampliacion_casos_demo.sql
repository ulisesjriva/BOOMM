-- =============================================================================
-- PsicoBloom - Script 56: Verificacion aislada de Script 55 (ROLLBACK)
-- =============================================================================
-- Uso exclusivo en entorno local/pruebas. No ejecutar en produccion.
-- =============================================================================

BEGIN;

SET LOCAL statement_timeout = '15s';

DO $$
DECLARE
    v_admin_uid UUID := gen_random_uuid();
    v_sol_otra UUID;
    v_sol_inex UUID;
    v_sol_incomp UUID;
    v_total INTEGER;
    v_profesionales_antes INTEGER;
    v_profesionales_despues INTEGER;
    v_estado TEXT;
    v_campos TEXT[];
BEGIN
    SELECT count(*) INTO v_profesionales_antes FROM public."Profesionales";

    INSERT INTO auth.users (
        id, instance_id, aud, role, email, encrypted_password,
        email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
        created_at, updated_at
    )
    VALUES (
        v_admin_uid,
        '00000000-0000-0000-0000-000000000000',
        'authenticated',
        'authenticated',
        'admin_demo55_' || replace(v_admin_uid::text, '-', '') || '@psicobloom.test',
        '$2a$10$7EqJtq98hPqEX7fNZaFWoO5O5vR5v5R5v5R5v5R5v5R5v5R5v5R5u',
        now(),
        '{"provider":"email","providers":["email"]}'::jsonb,
        '{"nombre":"Admin","apellido":"Ampliacion Demo","rol":"administrador"}'::jsonb,
        now(),
        now()
    );

    UPDATE psicobloom_interno.perfiles_compat
    SET rol = 'administrador',
        cuenta_activa = TRUE,
        aprobacion = 'aprobado'
    WHERE id = v_admin_uid;

    PERFORM set_config('request.jwt.claim.sub', v_admin_uid::text, true);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', true);

    -- Simular correcciones manuales previas del usuario en los 3 casos existentes
    SELECT id_solicitud INTO v_sol_otra FROM psicobloom_interno.demo_solicitudes_validacion WHERE codigo_caso = 'caso_otra_persona';
    SELECT id_solicitud INTO v_sol_inex FROM psicobloom_interno.demo_solicitudes_validacion WHERE codigo_caso = 'caso_inexistente';
    SELECT id_solicitud INTO v_sol_incomp FROM psicobloom_interno.demo_solicitudes_validacion WHERE codigo_caso = 'caso_incompleto';

    IF v_sol_otra IS NULL OR v_sol_inex IS NULL OR v_sol_incomp IS NULL THEN
        RAISE EXCEPTION 'Faltan los casos base del Script 43.';
    END IF;

    PERFORM public.corregir_resultado_validacion_automatica_admin(v_sol_otra, 'Aprobada en demostración', 'Correccion manual previa de Carlos');
    PERFORM public.corregir_resultado_validacion_automatica_admin(v_sol_inex, 'Requiere revisión', 'Sin referencia oficial previa');
    PERFORM public.corregir_resultado_validacion_automatica_admin(v_sol_incomp, 'pendiente', 'Esperando respaldo de Lucia');

    -- Primera y segunda ejecucion idempotente de los nuevos registros (sin borrar ni sobrescribir existentes)
    FOR i IN 1..2 LOOP
        INSERT INTO psicobloom_interno.demo_registros_senescyt (identificacion, nombre_completo, numero_registro, titulo)
        VALUES
            ('1799000002', 'Diego Armando Salas Quiroz', 'SEN-DEMO-1002', 'Neuropsicólogo Clínico'),
            ('1799000004', 'Esteban Javier Molina Cruz', 'SEN-DEMO-1004', 'Psicólogo Clínico'),
            ('1799000005', 'Andrea Patricia Jiménez Mora', 'SEN-DEMO-1005', 'Psicóloga Educativa'),
            ('1799000006', 'Mateo Sebastián Paredes Ortiz', 'SEN-DEMO-1006', 'Psicólogo Organizacional'),
            ('1799000008', 'Valentina Isabel Ríos Gómez', 'SEN-DEMO-1008', 'Psicoterapeuta Familiar')
        ON CONFLICT (identificacion) DO NOTHING;

        INSERT INTO psicobloom_interno.demo_solicitudes_validacion (codigo_caso, identificacion, nombre_completo, numero_registro, titulo, estado)
        VALUES
            ('caso_coincidencia_neuro', '1799000002', '  DIEGO ARMANDO   SALAS QUIROZ ', 'sen-demo-1002', 'Neuropsicólogo   Clínico', 'pendiente'),
            ('caso_nombre_distinto', '1799000005', 'Andrea Paola Jiménez Mora', 'SEN-DEMO-1005', 'Psicóloga Educativa', 'pendiente'),
            ('caso_registro_incorrecto', '1799000004', 'Esteban Javier Molina Cruz', 'SEN-DEMO-9004', 'Psicólogo Clínico', 'pendiente'),
            ('caso_titulo_distinto', '1799000006', 'Mateo Sebastián Paredes Ortiz', 'SEN-DEMO-1006', 'Psicólogo Laboral', 'pendiente'),
            ('caso_sin_identificacion', '', 'Sofía Carolina Benítez Jara', 'SEN-DEMO-1008', 'Psicóloga Infantil', 'pendiente'),
            ('caso_multiples_diferencias', '1799000008', 'Valentina Ríos Demo', 'SEN-DEMO-0000', 'Psicóloga General', 'pendiente')
        ON CONFLICT (codigo_caso) DO NOTHING;
    END LOOP;

    SELECT count(*) INTO v_total FROM psicobloom_interno.demo_solicitudes_validacion;
    IF v_total <> 10 THEN
        RAISE EXCEPTION 'Se esperaban exactamente 10 solicitudes de demostracion, encontradas: %', v_total;
    END IF;

    -- Activar validacion automatica para evaluar los nuevos casos
    PERFORM public.cambiar_validacion_automatica_demo(TRUE);

    -- Verificar que las 3 correcciones manuales previas se conservaron intactas
    SELECT estado INTO v_estado FROM psicobloom_interno.demo_solicitudes_validacion WHERE id_solicitud = v_sol_otra;
    IF v_estado IS DISTINCT FROM 'Aprobada en demostración' THEN
        RAISE EXCEPTION 'Se perdio la correccion manual de Carlos: %', v_estado;
    END IF;
    SELECT estado INTO v_estado FROM psicobloom_interno.demo_solicitudes_validacion WHERE id_solicitud = v_sol_inex;
    IF v_estado IS DISTINCT FROM 'Requiere revisión' THEN
        RAISE EXCEPTION 'Se perdio la correccion manual de Persona Ficticia: %', v_estado;
    END IF;
    SELECT estado INTO v_estado FROM psicobloom_interno.demo_solicitudes_validacion WHERE id_solicitud = v_sol_incomp;
    IF v_estado IS DISTINCT FROM 'pendiente' THEN
        RAISE EXCEPTION 'Se perdio la correccion manual de Lucia: %', v_estado;
    END IF;

    -- Verificar resultados esperados de los 6 nuevos casos
    SELECT estado, campos_con_diferencia INTO v_estado, v_campos FROM psicobloom_interno.demo_solicitudes_validacion WHERE codigo_caso = 'caso_coincidencia_neuro';
    IF v_estado IS DISTINCT FROM 'Aprobada en demostración' OR cardinality(v_campos) <> 0 THEN
        RAISE EXCEPTION 'caso_coincidencia_neuro inesperado: % %', v_estado, v_campos;
    END IF;

    SELECT estado, campos_con_diferencia INTO v_estado, v_campos FROM psicobloom_interno.demo_solicitudes_validacion WHERE codigo_caso = 'caso_nombre_distinto';
    IF v_estado IS DISTINCT FROM 'Requiere revisión' OR v_campos IS DISTINCT FROM ARRAY['nombre'] THEN
        RAISE EXCEPTION 'caso_nombre_distinto inesperado: % %', v_estado, v_campos;
    END IF;

    SELECT estado, campos_con_diferencia INTO v_estado, v_campos FROM psicobloom_interno.demo_solicitudes_validacion WHERE codigo_caso = 'caso_registro_incorrecto';
    IF v_estado IS DISTINCT FROM 'Requiere revisión' OR v_campos IS DISTINCT FROM ARRAY['numero_registro'] THEN
        RAISE EXCEPTION 'caso_registro_incorrecto inesperado: % %', v_estado, v_campos;
    END IF;

    SELECT estado, campos_con_diferencia INTO v_estado, v_campos FROM psicobloom_interno.demo_solicitudes_validacion WHERE codigo_caso = 'caso_titulo_distinto';
    IF v_estado IS DISTINCT FROM 'Requiere revisión' OR v_campos IS DISTINCT FROM ARRAY['titulo'] THEN
        RAISE EXCEPTION 'caso_titulo_distinto inesperado: % %', v_estado, v_campos;
    END IF;

    SELECT estado, campos_con_diferencia INTO v_estado, v_campos FROM psicobloom_interno.demo_solicitudes_validacion WHERE codigo_caso = 'caso_sin_identificacion';
    IF v_estado IS DISTINCT FROM 'Requiere revisión' OR v_campos IS DISTINCT FROM ARRAY['identificacion'] THEN
        RAISE EXCEPTION 'caso_sin_identificacion inesperado: % %', v_estado, v_campos;
    END IF;

    SELECT estado, campos_con_diferencia INTO v_estado, v_campos FROM psicobloom_interno.demo_solicitudes_validacion WHERE codigo_caso = 'caso_multiples_diferencias';
    IF v_estado IS DISTINCT FROM 'Requiere revisión' OR v_campos IS DISTINCT FROM ARRAY['nombre', 'numero_registro', 'titulo'] THEN
        RAISE EXCEPTION 'caso_multiples_diferencias inesperado: % %', v_estado, v_campos;
    END IF;

    SELECT count(*) INTO v_profesionales_despues FROM public."Profesionales";
    IF v_profesionales_antes <> v_profesionales_despues THEN
        RAISE EXCEPTION 'Se altero public.Profesionales!';
    END IF;

    RAISE NOTICE 'Verificacion aislada de Script 55 aprobada (10 casos, idempotencia y preservacion de correcciones) antes de ROLLBACK.';
END $$;

ROLLBACK;
