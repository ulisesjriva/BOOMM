-- =============================================================================
-- SCRIPT 44 — VERIFICACION AISLADA DE ROLES ADMIN Y VALIDACION DEMOSTRACION
-- Ejecutar DESPUES de 43_admin_roles_y_validacion_demo.sql UNICAMENTE
-- en base de datos local o de pruebas aislada (NUNCA en produccion).
-- =============================================================================
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';

DO $test$
DECLARE
    v_uid_admin UUID := gen_random_uuid();
    v_uid_pac_nuevo UUID := gen_random_uuid();
    v_uid_pac_no_verif UUID := gen_random_uuid();
    v_uid_pac_con_cita UUID := gen_random_uuid();
    v_uid_prof UUID := gen_random_uuid();
    v_id_pac_con_cita UUID;
    v_id_prof UUID;
    v_disp UUID := gen_random_uuid();
    v_cita UUID := gen_random_uuid();
    v_huella_prof_antes TEXT;
    v_huella_prof_despues TEXT;
    v_eval RECORD;
    v_res JSONB;
    v_conteo BIGINT;
    v_rol_nuevo TEXT;
    v_sqlstate TEXT;
BEGIN
    SELECT COALESCE(
        md5(string_agg(p.id::text || '|' || p.rol::text || '|' || p.aprobacion::text || '|' || p.cuenta_activa::text, ';' ORDER BY p.id)),
        'vacio'
    )
    INTO v_huella_prof_antes
    FROM psicobloom_interno.perfiles_compat p;

    -- 1. Crear fixtures aislados (admin, paciente nuevo verificado, no verificado, paciente con cita, profesional)
    INSERT INTO auth.users (id, email, raw_user_meta_data, email_confirmed_at)
    VALUES
      (v_uid_admin, 'adm-' || v_uid_admin || '@example.invalid', '{"nombre":"Admin","apellido":"Prueba","rol":"administrador"}'::jsonb, now()),
      (v_uid_pac_nuevo, 'pac-nuevo-' || v_uid_pac_nuevo || '@example.invalid', '{"nombre":"Nuevo","apellido":"Paciente","rol":"paciente"}'::jsonb, now()),
      (v_uid_pac_no_verif, 'pac-noverif-' || v_uid_pac_no_verif || '@example.invalid', '{"nombre":"Sin","apellido":"Verificar","rol":"paciente"}'::jsonb, NULL),
      (v_uid_pac_con_cita, 'pac-cita-' || v_uid_pac_con_cita || '@example.invalid', '{"nombre":"Con","apellido":"Cita","rol":"paciente"}'::jsonb, now()),
      (v_uid_prof, 'prof-' || v_uid_prof || '@example.invalid', '{"nombre":"Dra","apellido":"Demo","rol":"profesional"}'::jsonb, now());

    UPDATE psicobloom_interno.perfiles_compat
    SET aprobacion = 'aprobado', cuenta_activa = TRUE
    WHERE id IN (v_uid_pac_nuevo, v_uid_pac_no_verif, v_uid_pac_con_cita, v_uid_prof);

    UPDATE psicobloom_interno.perfiles_compat
    SET rol = 'administrador', aprobacion = 'aprobado', cuenta_activa = TRUE
    WHERE id = v_uid_admin;

    INSERT INTO public."Administradores" (id_administrador, id_usuario)
    VALUES (v_uid_admin, v_uid_admin)
    ON CONFLICT (id_usuario) DO NOTHING;

    SELECT id_paciente INTO v_id_pac_con_cita FROM public."Pacientes" WHERE id_usuario = v_uid_pac_con_cita;
    SELECT id_profesional INTO v_id_prof FROM public."Profesionales" WHERE id_usuario = v_uid_prof;

    -- Crear cita historica para v_uid_pac_con_cita
    ALTER TABLE public."Disponibilidad" DISABLE TRIGGER USER;
    ALTER TABLE public."Citas" DISABLE TRIGGER USER;
    INSERT INTO public."Disponibilidad" (id_disponibilidad, id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_disp, v_id_prof, (now() AT TIME ZONE 'America/Guayaquil')::date + 2, TIME '09:00', TIME '10:00', 'reservada');
    INSERT INTO public."Citas" (id_cita, id_paciente, id_profesional, id_disponibilidad, fecha_solicitud, estado)
    VALUES (v_cita, v_id_pac_con_cita, v_id_prof, v_disp, now(), 'pendiente');
    ALTER TABLE public."Citas" ENABLE TRIGGER USER;
    ALTER TABLE public."Disponibilidad" ENABLE TRIGGER USER;

    -- 2. Verificar proteccion del ultimo administrador activo si solo existe v_uid_admin activo
    SELECT count(*) INTO v_conteo
    FROM psicobloom_interno.perfiles_compat p
    WHERE p.rol = 'administrador' AND p.cuenta_activa = TRUE;

    IF v_conteo = 1 THEN
        BEGIN
            UPDATE public."Usuarios" SET activo = FALSE WHERE id_usuario = v_uid_admin;
            RAISE EXCEPTION 'Debio bloquear desactivar al ultimo administrador activo.';
        EXCEPTION
            WHEN OTHERS THEN
                GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
                IF v_sqlstate IS DISTINCT FROM '42501' THEN
                    RAISE EXCEPTION 'Se esperaba SQLSTATE 42501 al desactivar ultimo admin, fue %.', v_sqlstate;
                END IF;
        END;

        BEGIN
            DELETE FROM public."Administradores" WHERE id_usuario = v_uid_admin;
            RAISE EXCEPTION 'Debio bloquear eliminar al ultimo administrador activo.';
        EXCEPTION
            WHEN OTHERS THEN
                GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
                IF v_sqlstate IS DISTINCT FROM '42501' THEN
                    RAISE EXCEPTION 'Se esperaba SQLSTATE 42501 al eliminar ultimo admin, fue %.', v_sqlstate;
                END IF;
        END;

        BEGIN
            UPDATE public."Administradores"
            SET id_usuario = v_uid_pac_nuevo
            WHERE id_usuario = v_uid_admin;
            RAISE EXCEPTION 'Debio bloquear modificar id_usuario del ultimo administrador activo.';
        EXCEPTION
            WHEN OTHERS THEN
                GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
                IF v_sqlstate IS DISTINCT FROM '42501' THEN
                    RAISE EXCEPTION 'Se esperaba SQLSTATE 42501 al modificar id_usuario del ultimo admin, fue %.', v_sqlstate;
                END IF;
        END;

        BEGIN
            UPDATE public."Usuarios"
            SET id_rol = (SELECT id_rol FROM public."Roles" WHERE nombre_rol = 'paciente' LIMIT 1)
            WHERE id_usuario = v_uid_admin;
            RAISE EXCEPTION 'Debio bloquear cambiar el rol del ultimo administrador activo.';
        EXCEPTION
            WHEN OTHERS THEN
                GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
                IF v_sqlstate IS DISTINCT FROM '42501' THEN
                    RAISE EXCEPTION 'Se esperaba SQLSTATE 42501 al cambiar rol del ultimo admin, fue %.', v_sqlstate;
                END IF;
        END;
    END IF;

    -- 3. Denegar acceso a paciente y profesional
    PERFORM set_config('role', 'authenticated', TRUE);
    PERFORM set_config('request.jwt.claim.sub', v_uid_pac_nuevo::text, TRUE);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', TRUE);

    BEGIN
        PERFORM public.buscar_cuenta_para_admin_por_correo('cualquiera@example.invalid');
        RAISE EXCEPTION 'Paciente no debe poder buscar cuentas para admin.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    BEGIN
        PERFORM public.cambiar_validacion_automatica_demo(TRUE);
        RAISE EXCEPTION 'Paciente no debe poder controlar validacion demo.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    PERFORM set_config('request.jwt.claim.sub', v_uid_prof::text, TRUE);
    BEGIN
        PERFORM public.asignar_rol_administrador(v_uid_pac_nuevo);
        RAISE EXCEPTION 'Profesional no debe poder asignar administradores.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    -- 4. Como administrador: validar cuentas no elegibles
    PERFORM set_config('request.jwt.claim.sub', v_uid_admin::text, TRUE);

    SELECT * INTO v_eval FROM public.buscar_cuenta_para_admin_por_correo('pac-noverif-' || v_uid_pac_no_verif || '@example.invalid');
    IF NOT v_eval.encontrado OR v_eval.es_elegible THEN
        RAISE EXCEPTION 'Cuenta sin correo verificado no debe ser elegible.';
    END IF;

    RESET role;
    IF to_regclass('psicobloom_interno.calificaciones_profesionales') IS NOT NULL
       AND to_regclass('psicobloom_interno.calificaciones_citas_usadas') IS NOT NULL THEN
        INSERT INTO psicobloom_interno.calificaciones_profesionales (
            id_calificacion, id_paciente, id_profesional, id_ultima_cita, ultima_cita_atendida_en, estrellas
        )
        VALUES (
            v_disp, v_id_pac_con_cita, v_id_prof, v_cita, now(), 5
        )
        ON CONFLICT DO NOTHING;

        INSERT INTO psicobloom_interno.calificaciones_citas_usadas (
            id_cita, id_calificacion, id_paciente, id_profesional, estrellas_enviadas
        )
        VALUES (
            v_cita, v_disp, v_id_pac_con_cita, v_id_prof, 5
        )
        ON CONFLICT DO NOTHING;
    END IF;
    SET LOCAL ROLE authenticated;

    SELECT * INTO v_eval FROM public.buscar_cuenta_para_admin_por_correo('pac-cita-' || v_uid_pac_con_cita || '@example.invalid');
    IF NOT v_eval.encontrado OR v_eval.es_elegible THEN
        RAISE EXCEPTION 'Paciente con historial/citas o calificaciones usadas no debe ser elegible.';
    END IF;

    BEGIN
        PERFORM public.asignar_rol_administrador(v_uid_pac_con_cita);
        RAISE EXCEPTION 'No debe permitir asignar rol administrador a paciente con historial.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '23P01' THEN RAISE; END IF;
    END;

    SELECT * INTO v_eval FROM public.buscar_cuenta_para_admin_por_correo('prof-' || v_uid_prof || '@example.invalid');
    IF NOT v_eval.encontrado OR v_eval.es_elegible THEN
        RAISE EXCEPTION 'Cuenta profesional no debe ser elegible.';
    END IF;

    BEGIN
        PERFORM public.asignar_rol_administrador(v_uid_admin);
        RAISE EXCEPTION 'No debe permitir autoasignacion.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    -- 5. Asignacion valida a paciente nuevo y verificacion de rol + auditoria
    SELECT * INTO v_eval FROM public.buscar_cuenta_para_admin_por_correo('pac-nuevo-' || v_uid_pac_nuevo || '@example.invalid');
    IF NOT v_eval.encontrado OR NOT v_eval.es_elegible THEN
        RAISE EXCEPTION 'Paciente nuevo verificado sin actividad debio ser elegible (motivo: %).', v_eval.motivo_no_elegible;
    END IF;

    v_res := public.asignar_rol_administrador(v_uid_pac_nuevo);
    IF COALESCE((v_res->>'ok')::boolean, FALSE) IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION 'asignar_rol_administrador no devolvio ok = true.';
    END IF;

    RESET role;
    SELECT count(*) INTO v_conteo FROM public."Pacientes" WHERE id_usuario = v_uid_pac_nuevo;
    IF v_conteo IS DISTINCT FROM 0 THEN
        RAISE EXCEPTION 'Debio retirarse la fila vacia de subtipo en Pacientes.';
    END IF;
    SELECT count(*) INTO v_conteo FROM public."Administradores" WHERE id_usuario = v_uid_pac_nuevo;
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'Debio crearse la fila de subtipo en Administradores.';
    END IF;
    SELECT count(*) INTO v_conteo
    FROM psicobloom_interno.auditoria_administracion aa
    WHERE aa.id_objetivo = v_uid_pac_nuevo
      AND aa.id_administrador = v_uid_admin
      AND aa.accion = 'Asignación de rol administrador';
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'No se registro el evento de auditoria al asignar administrador.';
    END IF;
    SET LOCAL ROLE authenticated;

    -- 5b. Verificar consulta de acciones administrativas y rechazo a no-admin
    SELECT count(*) INTO v_conteo
    FROM public.listar_acciones_administrativas_admin(50) laa
    WHERE laa.id_usuario_afectado = v_uid_pac_nuevo
      AND laa.accion = 'Asignación de rol administrador';
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'listar_acciones_administrativas_admin debio devolver el evento de asignacion.';
    END IF;

    PERFORM public.listar_historial_estado_cuenta_administracion(NULL, 50);

    PERFORM set_config('request.jwt.claim.sub', v_uid_prof::text, TRUE);
    BEGIN
        PERFORM public.listar_acciones_administrativas_admin(10);
        RAISE EXCEPTION 'Profesional no debe consultar historial administrativo global.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;
    PERFORM set_config('request.jwt.claim.sub', v_uid_admin::text, TRUE);

    -- Nuevo inicio de sesion de la cuenta destinataria verifica rol administrador
    PERFORM set_config('request.jwt.claim.sub', v_uid_pac_nuevo::text, TRUE);
    SELECT p.rol::text INTO v_rol_nuevo FROM public.perfil_del_usuario_actual() p;
    IF v_rol_nuevo IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'El perfil del usuario convertido debio ser administrador, fue %.', v_rol_nuevo;
    END IF;

    -- 6. Validacion automatica en demostracion (4 casos + nueva solicitud automatica)
    PERFORM set_config('request.jwt.claim.sub', v_uid_admin::text, TRUE);
    v_res := public.reiniciar_casos_demo_validacion();
    v_res := public.cambiar_validacion_automatica_demo(TRUE);

    IF COALESCE((v_res->>'auto_aprobacion_activa')::boolean, FALSE) IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION 'El interruptor demo debio quedar activado.';
    END IF;

    SELECT count(*) INTO v_conteo
    FROM jsonb_array_elements(v_res->'solicitudes') s
    WHERE s->>'codigo_caso' = 'caso_coincidencia' AND s->>'estado' = 'Aprobada en demostración';
    IF v_conteo <> 1 THEN
        RAISE EXCEPTION 'caso_coincidencia debio quedar Aprobada en demostración.';
    END IF;

    SELECT count(*) INTO v_conteo
    FROM jsonb_array_elements(v_res->'solicitudes') s
    WHERE s->>'codigo_caso' IN ('caso_otra_persona', 'caso_inexistente', 'caso_incompleto')
      AND s->>'estado' = 'Requiere revisión';
    IF v_conteo <> 3 THEN
        RAISE EXCEPTION 'Los otros 3 casos demo debieron quedar en Requiere revisión.';
    END IF;

    -- Nueva solicitud mientras esta activado se procesa automaticamente por trigger
    v_res := public.crear_solicitud_demo_validacion(
        '1710000001',
        '  maría elena torres paredes ',
        'SEN-PSI-1001',
        'psicóloga clínica'
    );
    SELECT count(*) INTO v_conteo
    FROM jsonb_array_elements(v_res->'solicitudes') s
    WHERE s->>'estado' = 'Aprobada en demostración';
    IF v_conteo <> 2 THEN
        RAISE EXCEPTION 'La nueva solicitud ficticia debio aprobarse automaticamente en demostracion.';
    END IF;

    v_res := public.cambiar_validacion_automatica_demo(FALSE);
    IF COALESCE((v_res->>'auto_aprobacion_activa')::boolean, TRUE) IS DISTINCT FROM FALSE THEN
        RAISE EXCEPTION 'El interruptor demo debio desactivarse.';
    END IF;

    RESET role;

    -- 7. Confirmar ausencia de cambios en profesionales y pacientes reales preexistentes
    SELECT COALESCE(
        md5(string_agg(p.id::text || '|' || p.rol::text || '|' || p.aprobacion::text || '|' || p.cuenta_activa::text, ';' ORDER BY p.id)),
        'vacio'
    )
    INTO v_huella_prof_despues
    FROM psicobloom_interno.perfiles_compat p
    WHERE p.id NOT IN (v_uid_admin, v_uid_pac_nuevo, v_uid_pac_no_verif, v_uid_pac_con_cita, v_uid_prof);

    IF v_huella_prof_despues IS DISTINCT FROM v_huella_prof_antes THEN
        RAISE EXCEPTION 'Los profesionales reales sufrieron alteraciones inesperadas.';
    END IF;

    RAISE NOTICE 'Verificacion aislada de Script 43 (roles admin y demo) aprobada antes de ROLLBACK.';
END;
$test$;

ROLLBACK;
