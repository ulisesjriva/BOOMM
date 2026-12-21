-- =============================================================================
-- PsicoBloom - Verificacion aislada del Script 49 (Gestion Admin <-> Paciente)
-- Exclusivo para entorno aislado. Revierte todo con ROLLBACK.
-- =============================================================================

BEGIN;

SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

DO $test$
DECLARE
    v_uid_admin UUID := gen_random_uuid();
    v_uid_pac_nuevo UUID := gen_random_uuid();
    v_uid_pac_inactivo UUID := gen_random_uuid();
    v_uid_prof UUID := gen_random_uuid();
    v_rol_admin UUID;
    v_rol_pac UUID;
    v_rol_prof UUID;
    v_res JSONB;
    v_rol_actual TEXT;
    v_conteo INTEGER := 0;
    v_sqlstate TEXT;
BEGIN
    SELECT id_rol INTO STRICT v_rol_admin FROM public."Roles" WHERE nombre_rol = 'administrador';
    SELECT id_rol INTO STRICT v_rol_pac FROM public."Roles" WHERE nombre_rol = 'paciente';
    SELECT id_rol INTO STRICT v_rol_prof FROM public."Roles" WHERE nombre_rol = 'profesional';

    INSERT INTO auth.users (
        id, instance_id, aud, role, email, encrypted_password, email_confirmed_at,
        raw_app_meta_data, raw_user_meta_data, created_at, updated_at
    )
    VALUES
        (v_uid_admin, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'admin1-' || v_uid_admin || '@example.invalid', 'x', now(),
         '{"provider":"email","providers":["email"]}'::jsonb,
         '{"nombre":"Admin","apellido":"Uno","rol":"paciente"}'::jsonb, now(), now()),
        (v_uid_pac_nuevo, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'pac-conv-' || v_uid_pac_nuevo || '@example.invalid', 'x', now(),
         '{"provider":"email","providers":["email"]}'::jsonb,
         '{"nombre":"Elena","apellido":"Conv","rol":"paciente"}'::jsonb, now(), now()),
        (v_uid_pac_inactivo, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'admin-inact-' || v_uid_pac_inactivo || '@example.invalid', 'x', now(),
         '{"provider":"email","providers":["email"]}'::jsonb,
         '{"nombre":"Admin","apellido":"Inactivo","rol":"paciente"}'::jsonb, now(), now()),
        (v_uid_prof, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'prof-roles-' || v_uid_prof || '@example.invalid', 'x', now(),
         '{"provider":"email","providers":["email"]}'::jsonb,
         '{"nombre":"Carlos","apellido":"Prof","rol":"profesional"}'::jsonb, now(), now());

    UPDATE public."Usuarios" SET id_rol = v_rol_admin, activo = TRUE WHERE id_usuario = v_uid_admin;
    DELETE FROM public."Pacientes" WHERE id_usuario = v_uid_admin;
    INSERT INTO public."Administradores" (id_administrador, id_usuario, fecha_asignacion, fecha_retiro)
    VALUES (v_uid_admin, v_uid_admin, now() - interval '5 days', NULL)
    ON CONFLICT (id_usuario) DO UPDATE SET fecha_retiro = NULL;

    -- Admin inactivo para probar rechazo
    UPDATE public."Usuarios" SET id_rol = v_rol_admin, activo = FALSE WHERE id_usuario = v_uid_pac_inactivo;
    DELETE FROM public."Pacientes" WHERE id_usuario = v_uid_pac_inactivo;
    INSERT INTO public."Administradores" (id_administrador, id_usuario, fecha_asignacion, fecha_retiro)
    VALUES (v_uid_pac_inactivo, v_uid_pac_inactivo, now() - interval '5 days', NULL)
    ON CONFLICT (id_usuario) DO UPDATE SET fecha_retiro = NULL;

    -- 1. Rechazar paciente, profesional y admin inactivo al gestionar roles
    PERFORM set_config('role', 'authenticated', TRUE);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', TRUE);

    PERFORM set_config('request.jwt.claim.sub', v_uid_pac_nuevo::text, TRUE);
    BEGIN
        PERFORM public.cambiar_administrador_a_paciente(v_uid_admin);
        RAISE EXCEPTION 'Paciente no debe poder cambiar roles.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    PERFORM set_config('request.jwt.claim.sub', v_uid_prof::text, TRUE);
    BEGIN
        PERFORM public.cambiar_administrador_a_paciente(v_uid_admin);
        RAISE EXCEPTION 'Profesional no debe poder cambiar roles.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    PERFORM set_config('request.jwt.claim.sub', v_uid_pac_inactivo::text, TRUE);
    BEGIN
        PERFORM public.asignar_rol_administrador(v_uid_pac_nuevo);
        RAISE EXCEPTION 'Administrador inactivo no debe poder asignar roles.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    -- 2. Prohibir cambiar el propio rol
    PERFORM set_config('request.jwt.claim.sub', v_uid_admin::text, TRUE);
    BEGIN
        PERFORM public.cambiar_administrador_a_paciente(v_uid_admin);
        RAISE EXCEPTION 'Administrador no debe poder cambiar su propio rol.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    -- 3. Asignar rol administrador a v_uid_pac_nuevo
    v_res := public.asignar_rol_administrador(v_uid_pac_nuevo);
    IF COALESCE((v_res->>'ok')::boolean, FALSE) IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION 'No se pudo asignar rol administrador.';
    END IF;

    -- Registrar una accion administrativa ejecutada por v_uid_pac_nuevo mientras era administrador
    RESET role;
    INSERT INTO psicobloom_interno.auditoria_administracion (
        id_administrador, accion, entidad, id_objetivo, detalle, motivo, creado_en
    )
    VALUES (
        v_uid_pac_nuevo, 'Cuenta deshabilitada', 'Usuarios', v_uid_pac_inactivo,
        'Accion ejecutada por v_uid_pac_nuevo en periodo admin', 'Prueba historica', clock_timestamp()
    );
    SET LOCAL ROLE authenticated;

    -- 4. Cambiar a v_uid_pac_nuevo de administrador a paciente
    PERFORM set_config('request.jwt.claim.sub', v_uid_admin::text, TRUE);
    v_res := public.cambiar_administrador_a_paciente(v_uid_pac_nuevo);
    IF (v_res->>'rol_nuevo') IS DISTINCT FROM 'paciente' THEN
        RAISE EXCEPTION 'Debio cambiar a paciente.';
    END IF;

    -- Verificar conservacion de Usuarios, Pacientes, Administradores (con fecha_retiro) y auditoria
    RESET role;
    SELECT count(*) INTO v_conteo FROM public."Pacientes" WHERE id_usuario = v_uid_pac_nuevo;
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'Debio existir fila en Pacientes tras convertir a paciente.';
    END IF;
    SELECT count(*) INTO v_conteo FROM public."Administradores" WHERE id_usuario = v_uid_pac_nuevo AND fecha_retiro IS NOT NULL;
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'Debio conservarse la fila historica en Administradores con fecha_retiro.';
    END IF;
    SELECT count(*) INTO v_conteo
    FROM psicobloom_interno.auditoria_administracion
    WHERE id_objetivo = v_uid_pac_nuevo AND accion = 'Cambio de administrador a paciente';
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'No se registro auditoria de Cambio de administrador a paciente.';
    END IF;
    SET LOCAL ROLE authenticated;

    -- 5. Perdida efectiva de permisos con sesion anterior de v_uid_pac_nuevo
    PERFORM set_config('request.jwt.claim.sub', v_uid_pac_nuevo::text, TRUE);
    SELECT p.rol::text INTO v_rol_actual FROM public.perfil_del_usuario_actual() p;
    IF v_rol_actual IS DISTINCT FROM 'paciente' THEN
        RAISE EXCEPTION 'El rol efectivo debio ser paciente, fue %.', v_rol_actual;
    END IF;
    BEGIN
        PERFORM public.listar_administradores_admin();
        RAISE EXCEPTION 'Usuario convertido a paciente no debe poder usar RPCs administrativas.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    -- 6. Reasignacion de ex-administrador (paciente -> admin -> paciente -> admin) y conservacion de 2 periodos
    PERFORM set_config('request.jwt.claim.sub', v_uid_admin::text, TRUE);
    SELECT count(*) INTO v_conteo
    FROM public.buscar_cuenta_para_admin_por_correo('pac-conv-' || v_uid_pac_nuevo || '@example.invalid') b
    WHERE b.es_elegible = TRUE;
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'Ex-administrador convertido a paciente sin actividad incompatible debio ser elegible para reasignacion.';
    END IF;

    v_res := public.asignar_rol_administrador(v_uid_pac_nuevo);
    IF COALESCE((v_res->>'ok')::boolean, FALSE) IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION 'No se pudo reasignar rol administrador al ex-administrador.';
    END IF;

    RESET role;
    SELECT count(*) INTO v_conteo
    FROM psicobloom_interno.periodos_administrador p
    WHERE p.id_usuario = v_uid_pac_nuevo;
    IF v_conteo IS DISTINCT FROM 2 THEN
        RAISE EXCEPTION 'Debieron conservarse 2 periodos de administracion (fue %).', v_conteo;
    END IF;

    SELECT count(*) INTO v_conteo
    FROM psicobloom_interno.periodos_administrador p
    WHERE p.id_usuario = v_uid_pac_nuevo AND p.fecha_retiro IS NOT NULL;
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'El primer periodo debio permanecer cerrado con su fecha_retiro intacta.';
    END IF;

    SELECT count(*) INTO v_conteo
    FROM psicobloom_interno.periodos_administrador p
    WHERE p.id_usuario = v_uid_pac_nuevo AND p.fecha_retiro IS NULL;
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'El segundo periodo debio quedar abierto.';
    END IF;
    SET LOCAL ROLE authenticated;

    -- 7. Clasificacion historica: acciones previas de ambos periodos siguen en 'administradores'
    SELECT count(*) INTO v_conteo
    FROM public.listar_acciones_administrativas_paginado_admin(NULL, 'administradores', NULL, NULL, NULL, NULL, 50)
    WHERE id_usuario_afectado = v_uid_pac_nuevo
      AND accion IN ('Asignación de rol administrador', 'Cambio de administrador a paciente');
    IF v_conteo < 3 THEN
        RAISE EXCEPTION 'El historial de administradores debio conservar los eventos de ambos periodos (conteo=%).', v_conteo;
    END IF;

    -- Volver a cambiar a paciente antes de probar proteccion de ultimo administrador
    PERFORM public.cambiar_administrador_a_paciente(v_uid_pac_nuevo);

    -- 8. Proteccion del ultimo administrador activo si solo queda v_uid_admin
    RESET role;
    SELECT count(*) INTO v_conteo
    FROM public."Usuarios" u
    JOIN public."Administradores" a ON a.id_usuario = u.id_usuario
    JOIN public."Roles" r ON r.id_rol = u.id_rol
    WHERE r.nombre_rol = 'administrador' AND u.activo = TRUE AND a.fecha_retiro IS NULL;

    IF v_conteo = 1 THEN
        BEGIN
            UPDATE public."Administradores" SET fecha_retiro = now() WHERE id_usuario = v_uid_admin;
            RAISE EXCEPTION 'Debio bloquear retirar al ultimo administrador activo.';
        EXCEPTION WHEN OTHERS THEN
            GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
            IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
        END;
    END IF;

    RAISE NOTICE 'Verificacion aislada de Script 49 aprobada antes de ROLLBACK.';
END;
$test$;

ROLLBACK;
