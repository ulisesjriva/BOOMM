-- =============================================================================
-- SCRIPT 42 — VERIFICACION AISLADA DE NOTIFICACION Y FILTRO DE CALIFICACIONES
-- Ejecutar DESPUES de 41_notificacion_y_filtro_calificaciones.sql UNICAMENTE
-- en base de datos local o de pruebas aislada (NUNCA en produccion).
-- =============================================================================
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '30s';

DO $test$
DECLARE
    v_uid_ref UUID := gen_random_uuid();
    v_uid_prof UUID := gen_random_uuid();
    v_uid_pac1 UUID := gen_random_uuid();
    v_uid_pac2 UUID := gen_random_uuid();
    v_clave_ref TEXT := 'ref_previa_' || gen_random_uuid()::text;
    v_id_prof UUID;
    v_id_pac1 UUID;
    v_id_pac2 UUID;
    v_disp_fin1 UUID := gen_random_uuid();
    v_disp_fin2 UUID := gen_random_uuid();
    v_disp_conf UUID := gen_random_uuid();
    v_disp_rech UUID := gen_random_uuid();
    v_disp_canc UUID := gen_random_uuid();
    v_cita_fin1 UUID := gen_random_uuid();
    v_cita_fin2 UUID := gen_random_uuid();
    v_cita_conf UUID := gen_random_uuid();
    v_cita_rech UUID := gen_random_uuid();
    v_cita_canc UUID := gen_random_uuid();
    v_fecha_pasada DATE := (now() AT TIME ZONE 'America/Guayaquil')::date - 1;
    v_fecha_futura DATE := (now() AT TIME ZONE 'America/Guayaquil')::date + 3;
    v_eventos_antes BIGINT;
    v_huella_antes TEXT;
    v_huella_despues TEXT;
    v_conteo BIGINT;
    v_evento RECORD;
    v_finalizada_en TIMESTAMPTZ;
    v_pref_push BOOLEAN;
    v_version_previa TEXT;
BEGIN
    -- Evento ficticio de referencia previo a la huella inicial
    INSERT INTO auth.users (id, email, raw_user_meta_data)
    VALUES (
        v_uid_ref,
        'notif-ref-' || v_uid_ref || '@example.invalid',
        '{"nombre":"Referencia","apellido":"Previa","rol":"paciente"}'::jsonb
    );

    PERFORM psicobloom_interno._encolar_notificacion_push(
        v_clave_ref,
        v_uid_ref,
        'paciente',
        'cita_confirmada',
        FALSE,
        'Evento de referencia previo',
        'Este evento ficticio debe permanecer intacto.',
        jsonb_build_object('origen', 'referencia_script_42')
    );

    SELECT
        count(*),
        COALESCE(
            md5(
                string_agg(
                    e.id_evento::text || '|' || e.clave_deduplicacion || '|' || e.estado || '|' || e.actualizado_en::text,
                    ';' ORDER BY e.id_evento
                )
            ),
            'vacio'
        )
    INTO v_eventos_antes, v_huella_antes
    FROM psicobloom_interno.eventos_notificaciones_push e;

    IF v_eventos_antes < 1 OR v_huella_antes = 'vacio' THEN
        RAISE EXCEPTION 'No se pudo registrar el evento ficticio de referencia antes de la huella inicial.';
    END IF;

    INSERT INTO auth.users (id, email, raw_user_meta_data)
    VALUES
      (v_uid_prof, 'notif-prof-' || v_uid_prof || '@example.invalid', '{"nombre":"Lucia","apellido":"Prueba","rol":"profesional"}'::jsonb),
      (v_uid_pac1, 'notif-pac1-' || v_uid_pac1 || '@example.invalid', '{"nombre":"Ana","apellido":"Prueba","rol":"paciente"}'::jsonb),
      (v_uid_pac2, 'notif-pac2-' || v_uid_pac2 || '@example.invalid', '{"nombre":"Luis","apellido":"Prueba","rol":"paciente"}'::jsonb);

    UPDATE psicobloom_interno.perfiles_compat
    SET aprobacion = 'aprobado', cuenta_activa = TRUE
    WHERE id IN (v_uid_prof, v_uid_pac1, v_uid_pac2);

    SELECT id_profesional INTO v_id_prof FROM public."Profesionales" WHERE id_usuario = v_uid_prof;
    SELECT id_paciente INTO v_id_pac1 FROM public."Pacientes" WHERE id_usuario = v_uid_pac1;
    SELECT id_paciente INTO v_id_pac2 FROM public."Pacientes" WHERE id_usuario = v_uid_pac2;

    -- Configurar pac2 con push desactivado (pac1 queda sin token FCM registrado)
    PERFORM set_config('role', 'authenticated', TRUE);
    PERFORM set_config('request.jwt.claim.sub', v_uid_pac2::text, TRUE);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', TRUE);
    PERFORM public.guardar_preferencias_notificaciones_propias(FALSE, FALSE, FALSE);
    RESET role;

    ALTER TABLE public."Disponibilidad" DISABLE TRIGGER USER;
    ALTER TABLE public."Citas" DISABLE TRIGGER USER;

    INSERT INTO public."Disponibilidad" (id_disponibilidad, id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES
      (v_disp_fin1, v_id_prof, v_fecha_pasada, TIME '09:00', TIME '10:00', 'reservada'),
      (v_disp_fin2, v_id_prof, v_fecha_pasada - 1, TIME '09:00', TIME '10:00', 'reservada'),
      (v_disp_conf, v_id_prof, v_fecha_futura, TIME '09:00', TIME '10:00', 'reservada'),
      (v_disp_rech, v_id_prof, v_fecha_futura, TIME '10:30', TIME '11:30', 'reservada'),
      (v_disp_canc, v_id_prof, v_fecha_futura, TIME '12:00', TIME '13:00', 'reservada');

    INSERT INTO public."Citas" (id_cita, id_paciente, id_profesional, id_disponibilidad, fecha_solicitud, estado)
    VALUES
      (v_cita_fin1, v_id_pac1, v_id_prof, v_disp_fin1, now() - interval '2 days', 'confirmada'),
      (v_cita_fin2, v_id_pac2, v_id_prof, v_disp_fin2, now() - interval '2 days', 'confirmada'),
      (v_cita_conf, v_id_pac1, v_id_prof, v_disp_conf, now() - interval '1 hour', 'pendiente'),
      (v_cita_rech, v_id_pac1, v_id_prof, v_disp_rech, now() - interval '1 hour', 'pendiente'),
      (v_cita_canc, v_id_pac1, v_id_prof, v_disp_canc, now() - interval '1 hour', 'pendiente');

    ALTER TABLE public."Citas" ENABLE TRIGGER USER;
    ALTER TABLE public."Disponibilidad" ENABLE TRIGGER USER;

    -- 1. Probar transiciones existentes: confirmacion, rechazo y cancelacion
    PERFORM set_config('role', 'authenticated', TRUE);
    PERFORM set_config('request.jwt.claim.sub', v_uid_prof::text, TRUE);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', TRUE);

    -- 1a. Confirmacion (pendiente -> confirmada)
    PERFORM public.responder_solicitud_cita_profesional(v_cita_conf, 'confirmada');
    -- 1b. Rechazo (pendiente -> rechazada)
    PERFORM public.responder_solicitud_cita_profesional(v_cita_rech, 'rechazada');
    -- 1c. Confirmar la cita que luego cancelara el paciente
    PERFORM public.responder_solicitud_cita_profesional(v_cita_canc, 'confirmada');

    -- 1d. Finalizar citas pasadas (v_cita_fin1 dos veces para idempotencia)
    PERFORM public.finalizar_cita_profesional(v_cita_fin1);
    PERFORM public.finalizar_cita_profesional(v_cita_fin1);
    PERFORM public.finalizar_cita_profesional(v_cita_fin2);

    -- 1e. Cancelacion por el paciente usando cancelar_cita_con_tratamiento_adelanto
    PERFORM set_config('request.jwt.claim.sub', v_uid_pac1::text, TRUE);
    v_version_previa := public.obtener_gestion_cancelacion(v_cita_canc)->>'version_previa';

    PERFORM public.cancelar_cita_con_tratamiento_adelanto(
        v_cita_canc,
        'Motivo de prueba para verificacion',
        v_version_previa,
        FALSE
    );
    RESET role;

    -- Verificar que los avisos previos de Script 35 siguen generandose correctamente
    SELECT count(*) INTO v_conteo
    FROM psicobloom_interno.eventos_notificaciones_push e
    WHERE e.clave_deduplicacion IN (
        'cita_confirmada_' || v_cita_conf::text,
        'cita_rechazada_' || v_cita_rech::text,
        'cita_cancelada_prof_' || v_cita_canc::text
    );
    IF v_conteo <> 3 THEN
        RAISE EXCEPTION 'Las ramas previas de confirmacion, rechazo o cancelacion no generaron sus 3 avisos (obtuvieron %).', v_conteo;
    END IF;

    -- Verificar que confirmacion, rechazo y cancelacion NO generan aviso para calificar
    SELECT count(*) INTO v_conteo
    FROM psicobloom_interno.eventos_notificaciones_push e
    WHERE e.clave_deduplicacion IN (
        'cita_finalizada_calificar_' || v_cita_conf::text,
        'cita_finalizada_calificar_' || v_cita_rech::text,
        'cita_finalizada_calificar_' || v_cita_canc::text
    );
    IF v_conteo <> 0 THEN
        RAISE EXCEPTION 'Confirmacion, rechazo o cancelacion no deben generar avisos de calificacion.';
    END IF;

    -- 2. Verificar deduplicacion directa de _encolar_notificacion_push (2 llamadas -> 1 fila)
    PERFORM psicobloom_interno._encolar_notificacion_push(
        'prueba_dedup_' || v_cita_fin1::text,
        v_uid_pac1,
        'paciente',
        'prueba_dedup',
        FALSE,
        'Prueba deduplicación',
        'Evento de prueba para verificar restricción única.',
        jsonb_build_object('origen', 'script_42')
    );
    PERFORM psicobloom_interno._encolar_notificacion_push(
        'prueba_dedup_' || v_cita_fin1::text,
        v_uid_pac1,
        'paciente',
        'prueba_dedup',
        FALSE,
        'Prueba deduplicación',
        'Evento de prueba para verificar restricción única.',
        jsonb_build_object('origen', 'script_42')
    );
    SELECT count(*) INTO v_conteo
    FROM psicobloom_interno.eventos_notificaciones_push e
    WHERE e.clave_deduplicacion = 'prueba_dedup_' || v_cita_fin1::text;
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'Se esperaba exactamente 1 fila tras doble llamada a _encolar_notificacion_push, se obtuvieron %.', v_conteo;
    END IF;

    -- 3. Verificar evento de finalizacion para v_cita_fin1 sin datos sensibles
    SELECT count(*) INTO v_conteo
    FROM psicobloom_interno.eventos_notificaciones_push e
    WHERE e.clave_deduplicacion = 'cita_finalizada_calificar_' || v_cita_fin1::text;
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'Se esperaba 1 evento deduplicado al finalizar, se obtuvieron %.', v_conteo;
    END IF;

    SELECT * INTO v_evento
    FROM psicobloom_interno.eventos_notificaciones_push e
    WHERE e.clave_deduplicacion = 'cita_finalizada_calificar_' || v_cita_fin1::text;

    IF v_evento.id_usuario_destino IS DISTINCT FROM v_uid_pac1
       OR v_evento.rol_destino IS DISTINCT FROM 'paciente'
       OR v_evento.tipo_evento IS DISTINCT FROM 'cita_finalizada_calificar'
       OR v_evento.titulo IS DISTINCT FROM '¿Cómo fue tu atención?'
       OR v_evento.cuerpo IS DISTINCT FROM 'Si deseas, puedes compartir tu experiencia con una calificación.'
       OR v_evento.datos_json->>'ruta' IS DISTINCT FROM 'calificar_atencion'
       OR v_evento.datos_json->>'id_cita' IS DISTINCT FROM v_cita_fin1::text THEN
        RAISE EXCEPTION 'Contenido o destinatario incorrecto en evento de notificacion.';
    END IF;

    IF position('Lucia' IN v_evento.cuerpo) > 0 OR position('Lucia' IN v_evento.titulo) > 0 THEN
        RAISE EXCEPTION 'La notificacion externa no debe incluir el nombre del profesional.';
    END IF;

    -- 4. Verificar campana (listar_notificaciones_propias) sin token FCM (pac1) y con push desactivado (pac2)
    PERFORM set_config('role', 'authenticated', TRUE);

    -- 4a. pac1 sin token FCM registrado
    PERFORM set_config('request.jwt.claim.sub', v_uid_pac1::text, TRUE);
    SELECT count(*) INTO v_conteo
    FROM public.listar_notificaciones_propias(30) n
    WHERE n.tipo_evento = 'cita_finalizada_calificar'
      AND n.datos_json->>'id_cita' = v_cita_fin1::text;
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'El paciente sin token FCM debe seguir viendo el aviso en listar_notificaciones_propias.';
    END IF;

    -- 4b. Verificar finalizada_en en listar_citas_paciente_propias para pac1 y aislamiento frente a pac2
    SELECT finalizada_en INTO v_finalizada_en
    FROM public.listar_citas_paciente_propias()
    WHERE id_cita = v_cita_fin1;
    IF NOT FOUND OR v_finalizada_en IS NULL THEN
        RAISE EXCEPTION 'listar_citas_paciente_propias no devolvio finalizada_en para la cita finalizada.';
    END IF;

    -- 4c. pac2 con push_habilitado = FALSE: conserva el aviso en campana pero respeta push_habilitado = FALSE
    PERFORM set_config('request.jwt.claim.sub', v_uid_pac2::text, TRUE);
    SELECT count(*) INTO v_conteo
    FROM public.listar_notificaciones_propias(30) n
    WHERE n.tipo_evento = 'cita_finalizada_calificar'
      AND n.datos_json->>'id_cita' = v_cita_fin2::text;
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'El paciente con push desactivado debe conservar el aviso en listar_notificaciones_propias.';
    END IF;

    SELECT p.push_habilitado INTO v_pref_push
    FROM public.obtener_preferencias_notificaciones_propias() p;
    IF v_pref_push IS DISTINCT FROM FALSE THEN
        RAISE EXCEPTION 'No se respeto push_habilitado = FALSE para pac2.';
    END IF;

    SELECT count(*) INTO v_conteo
    FROM public.listar_citas_paciente_propias()
    WHERE id_cita = v_cita_fin1;
    IF v_conteo <> 0 THEN
        RAISE EXCEPTION 'Otro paciente no debe ver la cita de v_uid_pac1.';
    END IF;
    RESET role;

    -- 5. Verificar que los eventos previos no se modificaron ni eliminaron
    SELECT
        COALESCE(
            md5(
                string_agg(
                    e.id_evento::text || '|' || e.clave_deduplicacion || '|' || e.estado || '|' || e.actualizado_en::text,
                    ';' ORDER BY e.id_evento
                )
            ),
            'vacio'
        )
    INTO v_huella_despues
    FROM psicobloom_interno.eventos_notificaciones_push e
    WHERE e.id_usuario_destino NOT IN (v_uid_prof, v_uid_pac1, v_uid_pac2)
      AND e.clave_deduplicacion NOT LIKE 'alerta_moderacion_pac_%';

    IF v_huella_despues IS DISTINCT FROM v_huella_antes THEN
        RAISE EXCEPTION 'Los eventos previos en eventos_notificaciones_push sufrieron alteraciones.';
    END IF;

    SELECT * INTO v_evento
    FROM psicobloom_interno.eventos_notificaciones_push e
    WHERE e.clave_deduplicacion = v_clave_ref;

    IF NOT FOUND
       OR v_evento.titulo IS DISTINCT FROM 'Evento de referencia previo'
       OR v_evento.cuerpo IS DISTINCT FROM 'Este evento ficticio debe permanecer intacto.'
       OR v_evento.estado IS DISTINCT FROM 'pendiente'
       OR v_evento.datos_json->>'origen' IS DISTINCT FROM 'referencia_script_42' THEN
        RAISE EXCEPTION 'El evento ficticio de referencia cambio o desaparecio.';
    END IF;

    RAISE NOTICE 'Verificacion aislada de Script 41 aprobada antes de ROLLBACK (eventos previos conservados: %, huella: %).', v_eventos_antes, v_huella_antes;
END;
$test$;

ROLLBACK;
