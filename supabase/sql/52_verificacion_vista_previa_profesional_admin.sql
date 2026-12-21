-- =============================================================================
-- PsicoBloom - Verificacion aislada del Script 51 (Vista previa profesional)
-- Exclusivo para entorno aislado. Revierte todo con ROLLBACK.
-- =============================================================================

BEGIN;

SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

DO $test$
DECLARE
    v_uid_admin UUID := gen_random_uuid();
    v_uid_admin_inact UUID := gen_random_uuid();
    v_uid_pac UUID := gen_random_uuid();
    v_uid_prof_aprob UUID := gen_random_uuid();
    v_uid_prof_pend UUID := gen_random_uuid();
    v_uid_prof_inact UUID := gen_random_uuid();
    v_rol_admin UUID;
    v_fila RECORD;
    v_conteo INTEGER := 0;
    v_sqlstate TEXT;
BEGIN
    SELECT id_rol INTO STRICT v_rol_admin FROM public."Roles" WHERE nombre_rol = 'administrador';

    INSERT INTO auth.users (
        id, instance_id, aud, role, email, encrypted_password, email_confirmed_at,
        raw_app_meta_data, raw_user_meta_data, created_at, updated_at
    )
    VALUES
        (v_uid_admin, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'admin-vp-' || v_uid_admin || '@example.invalid', 'x', now(),
         '{"provider":"email","providers":["email"]}'::jsonb,
         '{"nombre":"Admin","apellido":"Vista","rol":"paciente"}'::jsonb, now(), now()),
        (v_uid_admin_inact, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'admin-in-vp-' || v_uid_admin_inact || '@example.invalid', 'x', now(),
         '{"provider":"email","providers":["email"]}'::jsonb,
         '{"nombre":"Admin","apellido":"Inactivo","rol":"paciente"}'::jsonb, now(), now()),
        (v_uid_pac, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'pac-vp-' || v_uid_pac || '@example.invalid', 'x', now(),
         '{"provider":"email","providers":["email"]}'::jsonb,
         '{"nombre":"Pac","apellido":"Vista","rol":"paciente"}'::jsonb, now(), now()),
        (v_uid_prof_aprob, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'prof-ap-' || v_uid_prof_aprob || '@example.invalid', 'x', now(),
         '{"provider":"email","providers":["email"]}'::jsonb,
         '{"nombre":"Ana","apellido":"Aprobada","rol":"profesional"}'::jsonb, now(), now()),
        (v_uid_prof_pend, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'prof-pe-' || v_uid_prof_pend || '@example.invalid', 'x', now(),
         '{"provider":"email","providers":["email"]}'::jsonb,
         '{"nombre":"Luis","apellido":"Pendiente","rol":"profesional"}'::jsonb, now(), now()),
        (v_uid_prof_inact, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'prof-in-' || v_uid_prof_inact || '@example.invalid', 'x', now(),
         '{"provider":"email","providers":["email"]}'::jsonb,
         '{"nombre":"Sofi","apellido":"Inactiva","rol":"profesional"}'::jsonb, now(), now());

    UPDATE public."Usuarios" SET id_rol = v_rol_admin, activo = TRUE WHERE id_usuario = v_uid_admin;
    DELETE FROM public."Pacientes" WHERE id_usuario = v_uid_admin;
    INSERT INTO public."Administradores" (id_administrador, id_usuario) VALUES (v_uid_admin, v_uid_admin) ON CONFLICT DO NOTHING;

    UPDATE public."Usuarios" SET id_rol = v_rol_admin, activo = FALSE WHERE id_usuario = v_uid_admin_inact;
    DELETE FROM public."Pacientes" WHERE id_usuario = v_uid_admin_inact;
    INSERT INTO public."Administradores" (id_administrador, id_usuario) VALUES (v_uid_admin_inact, v_uid_admin_inact) ON CONFLICT DO NOTHING;

    UPDATE psicobloom_interno.perfiles_compat SET aprobacion = 'aprobado', cuenta_activa = TRUE WHERE id = v_uid_prof_aprob;
    UPDATE psicobloom_interno.perfiles_compat SET aprobacion = 'pendiente', cuenta_activa = TRUE WHERE id = v_uid_prof_pend;
    UPDATE psicobloom_interno.perfiles_compat SET aprobacion = 'aprobado', cuenta_activa = FALSE WHERE id = v_uid_prof_inact;

    UPDATE public."Profesionales" SET latitud = -1.6701, longitud = -78.6471 WHERE id_usuario = v_uid_prof_pend;

    -- 1. Rechazar anon / sin autenticar, paciente, profesional activo, profesional inactivo y admin inactivo
    PERFORM set_config('role', 'anon', TRUE);
    PERFORM set_config('request.jwt.claim.role', 'anon', TRUE);
    PERFORM set_config('request.jwt.claim.sub', '', TRUE);
    BEGIN
        PERFORM * FROM public.obtener_vista_previa_profesional_admin(v_uid_prof_pend);
        RAISE EXCEPTION 'Anonimo no debe poder ejecutar obtener_vista_previa_profesional_admin.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    PERFORM set_config('role', 'authenticated', TRUE);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', TRUE);
    PERFORM set_config('request.jwt.claim.sub', v_uid_pac::text, TRUE);
    BEGIN
        PERFORM * FROM public.obtener_vista_previa_profesional_admin(v_uid_prof_pend);
        RAISE EXCEPTION 'Un paciente no debe poder usar obtener_vista_previa_profesional_admin.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    PERFORM set_config('request.jwt.claim.sub', v_uid_prof_aprob::text, TRUE);
    BEGIN
        PERFORM * FROM public.obtener_vista_previa_profesional_admin(v_uid_prof_pend);
        RAISE EXCEPTION 'Un profesional activo no debe poder usar obtener_vista_previa_profesional_admin.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    PERFORM set_config('request.jwt.claim.sub', v_uid_prof_inact::text, TRUE);
    BEGIN
        PERFORM * FROM public.obtener_vista_previa_profesional_admin(v_uid_prof_pend);
        RAISE EXCEPTION 'Un profesional desactivado no debe poder usar obtener_vista_previa_profesional_admin.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    PERFORM set_config('request.jwt.claim.sub', v_uid_admin_inact::text, TRUE);
    BEGIN
        PERFORM * FROM public.obtener_vista_previa_profesional_admin(v_uid_prof_pend);
        RAISE EXCEPTION 'Un administrador desactivado no debe poder usar obtener_vista_previa_profesional_admin.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    -- 2. Administrador autorizado accede a aprobado, pendiente e inactivo
    PERFORM set_config('request.jwt.claim.sub', v_uid_admin::text, TRUE);

    SELECT * INTO v_fila FROM public.obtener_vista_previa_profesional_admin(v_uid_prof_aprob);
    IF NOT FOUND OR v_fila.aprobacion IS DISTINCT FROM 'aprobado' OR v_fila.cuenta_activa IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION 'No cargo vista previa de profesional aprobado.';
    END IF;

    SELECT * INTO v_fila FROM public.obtener_vista_previa_profesional_admin(v_uid_prof_pend);
    IF NOT FOUND OR v_fila.aprobacion IS DISTINCT FROM 'pendiente' OR v_fila.latitud IS NULL THEN
        RAISE EXCEPTION 'No cargo vista previa de profesional pendiente con sus coordenadas.';
    END IF;

    SELECT * INTO v_fila FROM public.obtener_vista_previa_profesional_admin(v_uid_prof_inact);
    IF NOT FOUND OR v_fila.cuenta_activa IS DISTINCT FROM FALSE THEN
        RAISE EXCEPTION 'No cargo vista previa de profesional inactivo.';
    END IF;

    -- 3. Profesional inexistente devuelve 0 filas sin error
    SELECT count(*) INTO v_conteo FROM public.obtener_vista_previa_profesional_admin(gen_random_uuid());
    IF v_conteo IS DISTINCT FROM 0 THEN
        RAISE EXCEPTION 'Un UUID inexistente debe devolver 0 filas.';
    END IF;

    RAISE NOTICE 'Verificacion aislada de Script 51 aprobada antes de ROLLBACK.';
END;
$test$;

ROLLBACK;
