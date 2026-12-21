-- =============================================================================
-- PsicoBloom - Verificacion aislada del Script 53
-- Exclusivo para entorno aislado. Revierte todo con ROLLBACK.
-- =============================================================================

BEGIN;

SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

DO $test$
DECLARE
    v_uid_admin UUID := gen_random_uuid();
    v_uid_pac UUID := gen_random_uuid();
    v_rol_admin UUID;
    v_res JSONB;
    v_id_sol UUID;
    v_sqlstate TEXT;
    v_item JSONB;
BEGIN
    SELECT id_rol INTO STRICT v_rol_admin FROM public."Roles" WHERE nombre_rol = 'administrador';

    INSERT INTO auth.users (
        id, instance_id, aud, role, email, encrypted_password, email_confirmed_at,
        raw_app_meta_data, raw_user_meta_data, created_at, updated_at
    )
    VALUES
        (v_uid_admin, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'admin-53-' || v_uid_admin || '@example.invalid', 'x', now(),
         '{"provider":"email","providers":["email"]}'::jsonb,
         '{"nombre":"Admin","apellido":"Correccion","rol":"paciente"}'::jsonb, now(), now()),
        (v_uid_pac, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'pac-53-' || v_uid_pac || '@example.invalid', 'x', now(),
         '{"provider":"email","providers":["email"]}'::jsonb,
         '{"nombre":"Pac","apellido":"Correccion","rol":"paciente"}'::jsonb, now(), now());

    UPDATE public."Usuarios" SET id_rol = v_rol_admin, activo = TRUE WHERE id_usuario = v_uid_admin;
    DELETE FROM public."Pacientes" WHERE id_usuario = v_uid_admin;
    INSERT INTO public."Administradores" (id_administrador, id_usuario) VALUES (v_uid_admin, v_uid_admin) ON CONFLICT DO NOTHING;

    -- 1. Activar validacion automatica como admin
    PERFORM set_config('role', 'authenticated', TRUE);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', TRUE);
    PERFORM set_config('request.jwt.claim.sub', v_uid_admin::text, TRUE);

    v_res := public.reiniciar_casos_demo_validacion();
    v_res := public.cambiar_validacion_automatica_demo(TRUE);

    SELECT (s->>'id_solicitud')::uuid INTO STRICT v_id_sol
    FROM jsonb_array_elements(v_res->'solicitudes') s
    WHERE s->>'codigo_caso' = 'caso_otra_persona'
    LIMIT 1;

    -- 2. Paciente no debe poder corregir
    PERFORM set_config('request.jwt.claim.sub', v_uid_pac::text, TRUE);
    BEGIN
        PERFORM public.corregir_resultado_validacion_automatica_admin(v_id_sol, 'Aprobada en demostración', 'Intento paciente');
        RAISE EXCEPTION 'Paciente no debe corregir resultados.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    -- 3. Administrador corrige a 'pendiente' conservando estado_original y decision manual
    PERFORM set_config('request.jwt.claim.sub', v_uid_admin::text, TRUE);
    v_res := public.corregir_resultado_validacion_automatica_admin(
        v_id_sol,
        'pendiente',
        'Requiere verificación documental adicional'
    );

    -- Desactivar y volver a activar NO debe sobrescribir la decision manual aunque este en 'pendiente'
    v_res := public.cambiar_validacion_automatica_demo(FALSE);
    v_res := public.cambiar_validacion_automatica_demo(TRUE);

    SELECT s INTO STRICT v_item
    FROM jsonb_array_elements(v_res->'solicitudes') s
    WHERE (s->>'id_solicitud')::uuid = v_id_sol;

    IF (v_item->>'estado') IS DISTINCT FROM 'pendiente'
       OR COALESCE((v_item->>'decision_manual_aplicada')::boolean, FALSE) IS DISTINCT FROM TRUE
       OR (v_item->>'estado_original') IS DISTINCT FROM 'Requiere revisión'
       OR (v_item->>'motivo_manual') IS DISTINCT FROM 'Requiere verificación documental adicional' THEN
        RAISE EXCEPTION 'La correccion manual o el estado original no se conservaron: %', v_item;
    END IF;

    RAISE NOTICE 'Verificacion aislada de Script 53 aprobada antes de ROLLBACK.';
END;
$test$;

ROLLBACK;
