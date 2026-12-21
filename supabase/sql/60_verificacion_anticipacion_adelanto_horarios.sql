-- =============================================================================
-- PsicoBloom - Script 60: Verificacion aislada de Script 59 (ROLLBACK)
-- =============================================================================
-- Exclusivo para entornos locales aislados. Revierte todo con ROLLBACK.
-- Comprueba bajo rol authenticated (paciente normal):
--   1. Adelanto obligatorio: rechaza y oculta 2h, 23h59m, 23h59m59s y 24h exactas;
--      la reserva fallida devuelve SQLSTATE 22023 y no crea citas ni altera turnos.
--   2. Adelanto obligatorio: ofrece y acepta 24h+1s, 24h+1m, 25h y 55h.
--   3. Combinacion exacta de 5 turnos (24h-1s, 24h, 24h+1s, 55h, 56h reservado):
--      solo ofrece 24h+1s y 55h, coincidiendo resumen, indicadores, primer turno y agenda.
--   4. Sin adelanto (sin fila de configuracion y con requiere_adelanto = FALSE):
--      un turno libre < 24h (2h) si se ofrece y reserva.
--   5. Ventana movil de 7 dias (+6 incluido en tiene_esta_semana, +7 excluido).
--   6. Regresiones previas de SQL 58: cancelacion, bloqueo, dia no laborable,
--      perfil pendiente/inactivo y usuario no autorizado (42501).
-- =============================================================================

BEGIN;

SET LOCAL statement_timeout = '20s';

DO $test$
DECLARE
    v_pac_uid UUID := gen_random_uuid();
    v_inactivo_uid UUID := gen_random_uuid();
    v_prof_adel_uid UUID := gen_random_uuid();
    v_prof_sin_fila_uid UUID := gen_random_uuid();
    v_prof_adel_falso_uid UUID := gen_random_uuid();
    v_prof_5turnos_uid UUID := gen_random_uuid();
    v_prof_ventana_uid UUID := gen_random_uuid();
    v_prof_pend_uid UUID := gen_random_uuid();
    v_prof_inac_uid UUID := gen_random_uuid();

    v_prof_adel_id UUID;
    v_prof_sin_fila_id UUID;
    v_prof_adel_falso_id UUID;
    v_prof_5turnos_id UUID;
    v_prof_ventana_id UUID;
    v_prof_pend_id UUID;
    v_prof_inac_id UUID;

    v_cobro_adel psicobloom_interno.configuracion_cobro_profesional%ROWTYPE;
    v_cobro_5t psicobloom_interno.configuracion_cobro_profesional%ROWTYPE;
    v_ver_adel TEXT;
    v_ver_5t TEXT;

    -- Hora fija de la transaccion en America/Guayaquil (microsegundos truncados)
    v_now_ec TIMESTAMP WITHOUT TIME ZONE := date_trunc('second', (now() AT TIME ZONE 'America/Guayaquil'));
    v_hoy_ec DATE := (now() AT TIME ZONE 'America/Guayaquil')::DATE;

    v_t_2h TIMESTAMP WITHOUT TIME ZONE;
    v_t_23h59m TIMESTAMP WITHOUT TIME ZONE;
    v_t_23h59m59s TIMESTAMP WITHOUT TIME ZONE;
    v_t_24h TIMESTAMP WITHOUT TIME ZONE;
    v_t_24h1s TIMESTAMP WITHOUT TIME ZONE;
    v_t_24h1m TIMESTAMP WITHOUT TIME ZONE;
    v_t_25h TIMESTAMP WITHOUT TIME ZONE;
    v_t_55h TIMESTAMP WITHOUT TIME ZONE;
    v_t_56h TIMESTAMP WITHOUT TIME ZONE;

    v_slot_2h UUID;
    v_slot_23h59m UUID;
    v_slot_23h59m59s UUID;
    v_slot_24h UUID;
    v_slot_24h1s UUID;
    v_slot_24h1m UUID;
    v_slot_25h UUID;
    v_slot_5_24m1 UUID;
    v_slot_5_24 UUID;
    v_slot_5_24p1 UUID;
    v_slot_5_55 UUID;
    v_slot_5_56 UUID;
    v_slot_sin_fila UUID;
    v_slot_adel_falso UUID;
    v_slot_dia1 UUID;
    v_slot_dia6 UUID;
    v_slot_dia7 UUID;

    v_res RECORD;
    v_agenda_ids UUID[];
    v_cita_id UUID;
    v_version_cancel TEXT;
    v_citas_antes INTEGER;
    v_citas_despues INTEGER;
    v_estado_slot TEXT;
    v_sqlstate TEXT;
    v_msg TEXT;
    v_rechazado BOOLEAN;
BEGIN
    -- Helper de tiempos relativos a la transaccion actual.
    -- Si la ejecucion ocurre entre 23:55 y 23:59:59 de Ecuador, v_t_24h + 1s podria cambiar de dia;
    -- cada hora_fin se acota al mismo dia (<= 23:59:59) para respetar la restriccion de Disponibilidad.
    v_t_2h := v_now_ec + INTERVAL '2 hours';
    v_t_23h59m := v_now_ec + INTERVAL '23 hours 59 minutes';
    v_t_23h59m59s := v_now_ec + INTERVAL '23 hours 59 minutes 59 seconds';
    v_t_24h := v_now_ec + INTERVAL '24 hours';
    v_t_24h1s := v_now_ec + INTERVAL '24 hours 1 second';
    v_t_24h1m := v_now_ec + INTERVAL '24 hours 1 minute';
    v_t_25h := v_now_ec + INTERVAL '25 hours';
    v_t_55h := v_now_ec + INTERVAL '55 hours';
    v_t_56h := v_now_ec + INTERVAL '56 hours';

    -- 1. Crear usuarios sinteticos
    INSERT INTO auth.users (
        id, instance_id, aud, role, email, encrypted_password,
        email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
        created_at, updated_at
    ) VALUES
    (v_pac_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
     'pac60_' || replace(v_pac_uid::text, '-', '') || '@psicobloom.test', 'x', now(),
     '{"provider":"email","providers":["email"]}'::jsonb, '{"nombre":"Paciente","apellido":"Regresion60","rol":"paciente"}'::jsonb, now(), now()),
    (v_inactivo_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
     'inac60_' || replace(v_inactivo_uid::text, '-', '') || '@psicobloom.test', 'x', now(),
     '{"provider":"email","providers":["email"]}'::jsonb, '{"nombre":"Usuario","apellido":"Inactivo60","rol":"paciente"}'::jsonb, now(), now()),
    (v_prof_adel_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
     'prof_adel60_' || replace(v_prof_adel_uid::text, '-', '') || '@psicobloom.test', 'x', now(),
     '{"provider":"email","providers":["email"]}'::jsonb, '{"nombre":"Prof","apellido":"Adelanto60","rol":"profesional"}'::jsonb, now(), now()),
    (v_prof_sin_fila_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
     'prof_sinfila60_' || replace(v_prof_sin_fila_uid::text, '-', '') || '@psicobloom.test', 'x', now(),
     '{"provider":"email","providers":["email"]}'::jsonb, '{"nombre":"Prof","apellido":"SinFila60","rol":"profesional"}'::jsonb, now(), now()),
    (v_prof_adel_falso_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
     'prof_adelfalso60_' || replace(v_prof_adel_falso_uid::text, '-', '') || '@psicobloom.test', 'x', now(),
     '{"provider":"email","providers":["email"]}'::jsonb, '{"nombre":"Prof","apellido":"AdelFalso60","rol":"profesional"}'::jsonb, now(), now()),
    (v_prof_5turnos_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
     'prof_5t60_' || replace(v_prof_5turnos_uid::text, '-', '') || '@psicobloom.test', 'x', now(),
     '{"provider":"email","providers":["email"]}'::jsonb, '{"nombre":"Prof","apellido":"CincoTurnos60","rol":"profesional"}'::jsonb, now(), now()),
    (v_prof_ventana_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
     'prof_vent60_' || replace(v_prof_ventana_uid::text, '-', '') || '@psicobloom.test', 'x', now(),
     '{"provider":"email","providers":["email"]}'::jsonb, '{"nombre":"Prof","apellido":"Ventana7d60","rol":"profesional"}'::jsonb, now(), now()),
    (v_prof_pend_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
     'prof_pend60_' || replace(v_prof_pend_uid::text, '-', '') || '@psicobloom.test', 'x', now(),
     '{"provider":"email","providers":["email"]}'::jsonb, '{"nombre":"Prof","apellido":"Pendiente60","rol":"profesional"}'::jsonb, now(), now()),
    (v_prof_inac_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
     'prof_inac60_' || replace(v_prof_inac_uid::text, '-', '') || '@psicobloom.test', 'x', now(),
     '{"provider":"email","providers":["email"]}'::jsonb, '{"nombre":"Prof","apellido":"Inactivo60","rol":"profesional"}'::jsonb, now(), now());

    UPDATE psicobloom_interno.perfiles_compat
    SET aprobacion = 'aprobado', cuenta_activa = TRUE
    WHERE id IN (v_prof_adel_uid, v_prof_sin_fila_uid, v_prof_adel_falso_uid, v_prof_5turnos_uid, v_prof_ventana_uid);

    UPDATE psicobloom_interno.perfiles_compat SET aprobacion = 'pendiente', cuenta_activa = TRUE WHERE id = v_prof_pend_uid;
    UPDATE psicobloom_interno.perfiles_compat SET aprobacion = 'aprobado', cuenta_activa = FALSE WHERE id = v_prof_inac_uid;
    UPDATE psicobloom_interno.perfiles_compat SET cuenta_activa = FALSE WHERE id = v_inactivo_uid;

    SELECT id_profesional INTO STRICT v_prof_adel_id FROM public."Profesionales" WHERE id_usuario = v_prof_adel_uid;
    SELECT id_profesional INTO STRICT v_prof_sin_fila_id FROM public."Profesionales" WHERE id_usuario = v_prof_sin_fila_uid;
    SELECT id_profesional INTO STRICT v_prof_adel_falso_id FROM public."Profesionales" WHERE id_usuario = v_prof_adel_falso_uid;
    SELECT id_profesional INTO STRICT v_prof_5turnos_id FROM public."Profesionales" WHERE id_usuario = v_prof_5turnos_uid;
    SELECT id_profesional INTO STRICT v_prof_ventana_id FROM public."Profesionales" WHERE id_usuario = v_prof_ventana_uid;
    SELECT id_profesional INTO STRICT v_prof_pend_id FROM public."Profesionales" WHERE id_usuario = v_prof_pend_uid;
    SELECT id_profesional INTO STRICT v_prof_inac_id FROM public."Profesionales" WHERE id_usuario = v_prof_inac_uid;

    -- Configuraciones de cobro
    INSERT INTO psicobloom_interno.configuracion_cobro_profesional (
        id_profesional, requiere_adelanto, moneda, precio_consulta, monto_adelanto,
        ruta_qr_storage, banco_beneficiario, titular_beneficiario
    ) VALUES (
        v_prof_adel_id, TRUE, 'USD', 40.00, 15.00,
        v_prof_adel_uid::text || '/qr_adel60.png', 'Banco Prueba', 'Prof Adelanto60'
    ) RETURNING * INTO v_cobro_adel;
    v_ver_adel := psicobloom_interno._calcular_version_oferta(v_cobro_adel);

    INSERT INTO psicobloom_interno.configuracion_cobro_profesional (
        id_profesional, requiere_adelanto, moneda, precio_consulta, monto_adelanto,
        ruta_qr_storage, banco_beneficiario, titular_beneficiario
    ) VALUES (
        v_prof_5turnos_id, TRUE, 'USD', 35.00, 10.00,
        v_prof_5turnos_uid::text || '/qr_5t60.png', 'Banco Prueba', 'Prof CincoTurnos60'
    ) RETURNING * INTO v_cobro_5t;
    v_ver_5t := psicobloom_interno._calcular_version_oferta(v_cobro_5t);

    -- Fila con requiere_adelanto = FALSE (sin adelanto obligatorio)
    INSERT INTO psicobloom_interno.configuracion_cobro_profesional (
        id_profesional, requiere_adelanto, moneda, precio_consulta
    ) VALUES (
        v_prof_adel_falso_id, FALSE, 'USD', 30.00
    );

    -- =========================================================================
    -- CASO A: Adelanto obligatorio — limites <= 24h (2h, 23h59m, 23h59m59s, 24h)
    -- =========================================================================
    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_adel_id, v_t_2h::date, v_t_2h::time, LEAST((v_t_2h::time + INTERVAL '30 minutes')::time, TIME '23:59:59'), 'disponible')
    RETURNING id_disponibilidad INTO v_slot_2h;

    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_adel_id, v_t_23h59m::date, v_t_23h59m::time, LEAST((v_t_23h59m::time + INTERVAL '30 seconds')::time, TIME '23:59:59'), 'disponible')
    RETURNING id_disponibilidad INTO v_slot_23h59m;

    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_adel_id, v_t_23h59m59s::date, v_t_23h59m59s::time, LEAST((v_t_23h59m59s::time + INTERVAL '1 second')::time, TIME '23:59:59'), 'disponible')
    RETURNING id_disponibilidad INTO v_slot_23h59m59s;

    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_adel_id, v_t_24h::date, v_t_24h::time, LEAST((v_t_24h::time + INTERVAL '1 second')::time, TIME '23:59:59'), 'disponible')
    RETURNING id_disponibilidad INTO v_slot_24h;

    -- Cambiar a paciente normal (authenticated)
    SET LOCAL ROLE authenticated;
    PERFORM set_config('request.jwt.claim.role', 'authenticated', TRUE);
    PERFORM set_config('request.jwt.claim.sub', v_pac_uid::text, TRUE);

    -- Ni resumen ni agenda deben ofrecer ningun cupo
    SELECT * INTO STRICT v_res FROM public.resumen_disponibilidad_directorio() WHERE id_profesional = v_prof_adel_id;
    IF v_res.tiene_horarios_disponibles IS DISTINCT FROM FALSE
       OR v_res.cantidad_horarios_disponibles IS DISTINCT FROM 0
       OR v_res.proximo_horario_fecha IS NOT NULL
       OR v_res.proximo_horario_inicio IS NOT NULL THEN
        RAISE EXCEPTION 'FALLO CASO A (resumen): esperaba 0 cupos <=24h con adelanto, obtuvo %', v_res;
    END IF;

    SELECT COALESCE(ARRAY_AGG(id_disponibilidad), ARRAY[]::UUID[]) INTO v_agenda_ids
    FROM public.listar_horarios_disponibles_profesional(v_prof_adel_id);
    IF cardinality(v_agenda_ids) <> 0 THEN
        RAISE EXCEPTION 'FALLO CASO A (agenda): esperaba 0 cupos <=24h con adelanto, obtuvo %', cardinality(v_agenda_ids);
    END IF;

    -- Verificar rechazo especifico 22023 en los 4 turnos <=24h y que NO deja citas ni modifica turno
    FOREACH v_slot_24h1s IN ARRAY ARRAY[v_slot_2h, v_slot_23h59m, v_slot_23h59m59s, v_slot_24h] LOOP
        RESET ROLE;
        SELECT count(*) INTO v_citas_antes FROM public."Citas" WHERE id_disponibilidad = v_slot_24h1s;
        SET LOCAL ROLE authenticated;
        PERFORM set_config('request.jwt.claim.sub', v_pac_uid::text, TRUE);

        v_rechazado := FALSE;
        BEGIN
            PERFORM public.solicitar_cita_paciente(v_prof_adel_id, v_slot_24h1s, 'clave_rech_' || v_slot_24h1s::text, TRUE, v_ver_adel);
        EXCEPTION WHEN OTHERS THEN
            GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE, v_msg = MESSAGE_TEXT;
            IF v_sqlstate IS DISTINCT FROM '22023' OR v_msg NOT ILIKE '%24 horas%' THEN
                RAISE EXCEPTION 'FALLO CASO A: error inesperado al rechazar <=24h (SQLSTATE=%, msg=%)', v_sqlstate, v_msg;
            END IF;
            v_rechazado := TRUE;
        END;
        IF NOT v_rechazado THEN
            RAISE EXCEPTION 'FALLO CASO A: solicitar_cita_paciente admitio turno <=24h (%)', v_slot_24h1s;
        END IF;

        RESET ROLE;
        SELECT count(*) INTO v_citas_despues FROM public."Citas" WHERE id_disponibilidad = v_slot_24h1s;
        SELECT estado INTO STRICT v_estado_slot FROM public."Disponibilidad" WHERE id_disponibilidad = v_slot_24h1s;
        IF v_citas_despues <> v_citas_antes OR v_estado_slot IS DISTINCT FROM 'disponible' THEN
            RAISE EXCEPTION 'FALLO CASO A: reserva fallida altero estado (citas % -> %, slot=%)', v_citas_antes, v_citas_despues, v_estado_slot;
        END IF;
        SET LOCAL ROLE authenticated;
        PERFORM set_config('request.jwt.claim.sub', v_pac_uid::text, TRUE);
    END LOOP;

    -- =========================================================================
    -- CASO B: Adelanto obligatorio — limites > 24h (24h+1s, 24h+1m y 25h)
    -- =========================================================================
    RESET ROLE;
    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_adel_id, v_t_24h1s::date, v_t_24h1s::time, LEAST((v_t_24h1s::time + INTERVAL '30 seconds')::time, TIME '23:59:59'), 'disponible')
    RETURNING id_disponibilidad INTO v_slot_24h1s;

    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_adel_id, v_t_24h1m::date, v_t_24h1m::time, LEAST((v_t_24h1m::time + INTERVAL '30 minutes')::time, TIME '23:59:59'), 'disponible')
    RETURNING id_disponibilidad INTO v_slot_24h1m;

    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_adel_id, v_t_25h::date, v_t_25h::time, LEAST((v_t_25h::time + INTERVAL '30 minutes')::time, TIME '23:59:59'), 'disponible')
    RETURNING id_disponibilidad INTO v_slot_25h;

    SET LOCAL ROLE authenticated;
    PERFORM set_config('request.jwt.claim.sub', v_pac_uid::text, TRUE);

    SELECT * INTO STRICT v_res FROM public.resumen_disponibilidad_directorio() WHERE id_profesional = v_prof_adel_id;
    SELECT ARRAY_AGG(id_disponibilidad ORDER BY fecha ASC, hora_inicio ASC) INTO v_agenda_ids
    FROM public.listar_horarios_disponibles_profesional(v_prof_adel_id);

    IF v_res.tiene_horarios_disponibles IS DISTINCT FROM TRUE
       OR v_res.cantidad_horarios_disponibles IS DISTINCT FROM 3
       OR v_res.proximo_horario_fecha IS DISTINCT FROM v_t_24h1s::date
       OR v_res.proximo_horario_inicio IS DISTINCT FROM v_t_24h1s::time
       OR v_agenda_ids IS DISTINCT FROM ARRAY[v_slot_24h1s, v_slot_24h1m, v_slot_25h] THEN
        RAISE EXCEPTION 'FALLO CASO B: divergencia en >24h (resumen=%, agenda=%)', v_res, v_agenda_ids;
    END IF;

    -- Reservar 24h+1s y 24h+1m debe aprobar con oferta vigente y condiciones aceptadas
    SELECT id_cita INTO STRICT v_cita_id
    FROM public.solicitar_cita_paciente(v_prof_adel_id, v_slot_24h1s, 'clave_ok_24p1s', TRUE, v_ver_adel);
    IF v_cita_id IS NULL THEN RAISE EXCEPTION 'FALLO CASO B: no creo cita para 24h+1s'; END IF;

    SELECT id_cita INTO STRICT v_cita_id
    FROM public.solicitar_cita_paciente(v_prof_adel_id, v_slot_24h1m, 'clave_ok_24p1m', TRUE, v_ver_adel);
    IF v_cita_id IS NULL THEN RAISE EXCEPTION 'FALLO CASO B: no creo cita para 24h+1m'; END IF;

    -- =========================================================================
    -- CASO C: Combinacion exacta de 5 turnos (24h-1s, 24h, 24h+1s, 55h, 56h res.)
    -- =========================================================================
    RESET ROLE;
    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_5turnos_id, v_t_23h59m59s::date, v_t_23h59m59s::time, LEAST((v_t_23h59m59s::time + INTERVAL '1 second')::time, TIME '23:59:59'), 'disponible')
    RETURNING id_disponibilidad INTO v_slot_5_24m1;

    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_5turnos_id, v_t_24h::date, v_t_24h::time, LEAST((v_t_24h::time + INTERVAL '1 second')::time, TIME '23:59:59'), 'disponible')
    RETURNING id_disponibilidad INTO v_slot_5_24;

    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_5turnos_id, v_t_24h1s::date, v_t_24h1s::time, LEAST((v_t_24h1s::time + INTERVAL '10 minutes')::time, TIME '23:59:59'), 'disponible')
    RETURNING id_disponibilidad INTO v_slot_5_24p1;

    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_5turnos_id, v_t_55h::date, v_t_55h::time, LEAST((v_t_55h::time + INTERVAL '30 minutes')::time, TIME '23:59:59'), 'disponible')
    RETURNING id_disponibilidad INTO v_slot_5_55;

    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_5turnos_id, v_t_56h::date, v_t_56h::time, LEAST((v_t_56h::time + INTERVAL '30 minutes')::time, TIME '23:59:59'), 'disponible')
    RETURNING id_disponibilidad INTO v_slot_5_56;

    SET LOCAL ROLE authenticated;
    PERFORM set_config('request.jwt.claim.sub', v_pac_uid::text, TRUE);
    -- Reservar el de 56h
    PERFORM public.solicitar_cita_paciente(v_prof_5turnos_id, v_slot_5_56, 'clave_5t_56', TRUE, v_ver_5t);

    SELECT * INTO STRICT v_res FROM public.resumen_disponibilidad_directorio() WHERE id_profesional = v_prof_5turnos_id;
    SELECT ARRAY_AGG(id_disponibilidad ORDER BY fecha ASC, hora_inicio ASC) INTO v_agenda_ids
    FROM public.listar_horarios_disponibles_profesional(v_prof_5turnos_id);

    IF v_res.tiene_horarios_disponibles IS DISTINCT FROM TRUE
       OR v_res.cantidad_horarios_disponibles IS DISTINCT FROM 2
       OR v_res.proximo_horario_fecha IS DISTINCT FROM v_t_24h1s::date
       OR v_res.proximo_horario_inicio IS DISTINCT FROM v_t_24h1s::time
       OR v_res.tiene_esta_semana IS DISTINCT FROM TRUE
       OR v_agenda_ids IS DISTINCT FROM ARRAY[v_slot_5_24p1, v_slot_5_55] THEN
        RAISE EXCEPTION 'FALLO CASO C (5 turnos): esperaba exactamente 2 cupos {24h+1s, 55h}; resumen=%, agenda=%', v_res, v_agenda_ids;
    END IF;

    -- =========================================================================
    -- CASO D: Sin adelanto (sin fila de configuracion y con requiere_adelanto=FALSE)
    -- =========================================================================
    RESET ROLE;
    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_sin_fila_id, v_t_2h::date, v_t_2h::time, LEAST((v_t_2h::time + INTERVAL '30 minutes')::time, TIME '23:59:59'), 'disponible')
    RETURNING id_disponibilidad INTO v_slot_sin_fila;

    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_adel_falso_id, v_t_2h::date, v_t_2h::time, LEAST((v_t_2h::time + INTERVAL '30 minutes')::time, TIME '23:59:59'), 'disponible')
    RETURNING id_disponibilidad INTO v_slot_adel_falso;

    SET LOCAL ROLE authenticated;
    PERFORM set_config('request.jwt.claim.sub', v_pac_uid::text, TRUE);

    -- D1: Sin fila de configuracion
    SELECT * INTO STRICT v_res FROM public.resumen_disponibilidad_directorio() WHERE id_profesional = v_prof_sin_fila_id;
    SELECT ARRAY_AGG(id_disponibilidad) INTO v_agenda_ids FROM public.listar_horarios_disponibles_profesional(v_prof_sin_fila_id);
    IF v_res.tiene_horarios_disponibles IS DISTINCT FROM TRUE
       OR v_res.cantidad_horarios_disponibles IS DISTINCT FROM 1
       OR v_agenda_ids IS DISTINCT FROM ARRAY[v_slot_sin_fila] THEN
        RAISE EXCEPTION 'FALLO CASO D1 (sin fila cobro): turno <24h debe ofrecerse (resumen=%, agenda=%)', v_res, v_agenda_ids;
    END IF;
    SELECT id_cita INTO STRICT v_cita_id FROM public.solicitar_cita_paciente(v_prof_sin_fila_id, v_slot_sin_fila, 'clave_d1');

    -- Cancelacion libera el cupo y lo devuelve a resumen y agenda (regresion SQL 58)
    SELECT (public.obtener_gestion_cancelacion(v_cita_id))->>'version_previa' INTO STRICT v_version_cancel;
    PERFORM public.cancelar_cita_con_tratamiento_adelanto(v_cita_id, 'Prueba cancelacion regresion 60', v_version_cancel, FALSE);
    SELECT * INTO STRICT v_res FROM public.resumen_disponibilidad_directorio() WHERE id_profesional = v_prof_sin_fila_id;
    IF v_res.tiene_horarios_disponibles IS DISTINCT FROM TRUE OR v_res.cantidad_horarios_disponibles IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'FALLO D1 (cancelacion): turno cancelado no volvio al resumen';
    END IF;

    -- Bloqueo y dia no laborable ocultan el cupo en resumen y agenda (regresion SQL 58)
    PERFORM set_config('request.jwt.claim.sub', v_prof_sin_fila_uid::text, TRUE);
    PERFORM public.cambiar_estado_disponibilidad_profesional_propia(v_slot_sin_fila, 'bloqueada');
    PERFORM set_config('request.jwt.claim.sub', v_pac_uid::text, TRUE);
    SELECT * INTO STRICT v_res FROM public.resumen_disponibilidad_directorio() WHERE id_profesional = v_prof_sin_fila_id;
    IF v_res.tiene_horarios_disponibles IS DISTINCT FROM FALSE THEN
        RAISE EXCEPTION 'FALLO D1 (bloqueo): turno bloqueado siguio apareciendo en resumen';
    END IF;

    PERFORM set_config('request.jwt.claim.sub', v_prof_sin_fila_uid::text, TRUE);
    PERFORM public.cambiar_estado_disponibilidad_profesional_propia(v_slot_sin_fila, 'disponible');
    PERFORM public.registrar_dia_no_laborable_profesional_propio(v_t_2h::date, 'Dia no laborable prueba 60');
    PERFORM set_config('request.jwt.claim.sub', v_pac_uid::text, TRUE);
    SELECT * INTO STRICT v_res FROM public.resumen_disponibilidad_directorio() WHERE id_profesional = v_prof_sin_fila_id;
    SELECT COALESCE(ARRAY_AGG(id_disponibilidad), ARRAY[]::UUID[]) INTO v_agenda_ids
    FROM public.listar_horarios_disponibles_profesional(v_prof_sin_fila_id);
    IF v_res.tiene_horarios_disponibles IS DISTINCT FROM FALSE OR cardinality(v_agenda_ids) <> 0 THEN
        RAISE EXCEPTION 'FALLO D1 (dia no laborable): turno en dia no laborable siguio visible';
    END IF;

    -- D2: Fila con requiere_adelanto = FALSE
    SELECT * INTO STRICT v_res FROM public.resumen_disponibilidad_directorio() WHERE id_profesional = v_prof_adel_falso_id;
    SELECT ARRAY_AGG(id_disponibilidad) INTO v_agenda_ids FROM public.listar_horarios_disponibles_profesional(v_prof_adel_falso_id);
    IF v_res.tiene_horarios_disponibles IS DISTINCT FROM TRUE
       OR v_res.cantidad_horarios_disponibles IS DISTINCT FROM 1
       OR v_agenda_ids IS DISTINCT FROM ARRAY[v_slot_adel_falso] THEN
        RAISE EXCEPTION 'FALLO CASO D2 (requiere_adelanto=FALSE): turno <24h debe ofrecerse (resumen=%, agenda=%)', v_res, v_agenda_ids;
    END IF;
    PERFORM public.solicitar_cita_paciente(v_prof_adel_falso_id, v_slot_adel_falso, 'clave_d2');

    -- =========================================================================
    -- CASO E: Ventana movil de 7 dias (+1 domingo->lunes, +6 incluido, +7 excluido)
    -- =========================================================================
    RESET ROLE;
    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_ventana_id, v_hoy_ec + 7, TIME '10:00', TIME '11:00', 'disponible')
    RETURNING id_disponibilidad INTO v_slot_dia7;

    SET LOCAL ROLE authenticated;
    PERFORM set_config('request.jwt.claim.sub', v_pac_uid::text, TRUE);
    SELECT * INTO STRICT v_res FROM public.resumen_disponibilidad_directorio() WHERE id_profesional = v_prof_ventana_id;
    IF v_res.tiene_horarios_disponibles IS DISTINCT FROM TRUE OR v_res.tiene_esta_semana IS DISTINCT FROM FALSE THEN
        RAISE EXCEPTION 'FALLO CASO E (+7 dias): esperaba tiene_horarios=TRUE y tiene_esta_semana=FALSE, obtuvo %', v_res;
    END IF;

    RESET ROLE;
    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_ventana_id, v_hoy_ec + 6, TIME '10:00', TIME '11:00', 'disponible')
    RETURNING id_disponibilidad INTO v_slot_dia6;

    SET LOCAL ROLE authenticated;
    PERFORM set_config('request.jwt.claim.sub', v_pac_uid::text, TRUE);
    SELECT * INTO STRICT v_res FROM public.resumen_disponibilidad_directorio() WHERE id_profesional = v_prof_ventana_id;
    IF v_res.tiene_horarios_disponibles IS DISTINCT FROM TRUE
       OR v_res.tiene_esta_semana IS DISTINCT FROM TRUE
       OR v_res.cantidad_horarios_disponibles IS DISTINCT FROM 2 THEN
        RAISE EXCEPTION 'FALLO CASO E (+6 dias): esperaba tiene_esta_semana=TRUE y cantidad=2, obtuvo %', v_res;
    END IF;

    -- Cambio de dia +1 (en domingo->lunes sigue dentro de manana y proximos 7 dias)
    RESET ROLE;
    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_ventana_id, v_hoy_ec + 1, TIME '10:00', TIME '11:00', 'disponible')
    RETURNING id_disponibilidad INTO v_slot_dia1;

    SET LOCAL ROLE authenticated;
    PERFORM set_config('request.jwt.claim.sub', v_pac_uid::text, TRUE);
    SELECT * INTO STRICT v_res FROM public.resumen_disponibilidad_directorio() WHERE id_profesional = v_prof_ventana_id;
    IF v_res.tiene_manana IS DISTINCT FROM TRUE
       OR v_res.tiene_esta_semana IS DISTINCT FROM TRUE
       OR v_res.cantidad_horarios_disponibles IS DISTINCT FROM 3 THEN
        RAISE EXCEPTION 'FALLO CASO E (+1 dia / domingo->lunes): esperaba tiene_manana=TRUE, tiene_esta_semana=TRUE y cantidad=3, obtuvo %', v_res;
    END IF;

    -- =========================================================================
    -- CASO F: Perfiles pendientes/inactivos excluidos y usuario inactivo (42501)
    -- =========================================================================
    IF EXISTS (
        SELECT 1 FROM public.resumen_disponibilidad_directorio()
        WHERE id_profesional IN (v_prof_pend_id, v_prof_inac_id)
    ) THEN
        RAISE EXCEPTION 'FALLO CASO F: profesional pendiente o inactivo aparecio en resumen';
    END IF;

    IF EXISTS (SELECT 1 FROM public.listar_horarios_disponibles_profesional(v_prof_pend_id))
       OR EXISTS (SELECT 1 FROM public.listar_horarios_disponibles_profesional(v_prof_inac_id)) THEN
        RAISE EXCEPTION 'FALLO CASO F: agenda expuso profesional pendiente o inactivo';
    END IF;

    PERFORM set_config('request.jwt.claim.sub', v_inactivo_uid::text, TRUE);
    v_rechazado := FALSE;
    BEGIN
        PERFORM * FROM public.resumen_disponibilidad_directorio();
    EXCEPTION WHEN SQLSTATE '42501' THEN
        v_rechazado := TRUE;
    END;
    IF NOT v_rechazado THEN RAISE EXCEPTION 'FALLO CASO F: cuenta inactiva pudo consultar resumen'; END IF;

    v_rechazado := FALSE;
    BEGIN
        PERFORM * FROM public.listar_horarios_disponibles_profesional(v_prof_adel_id);
    EXCEPTION WHEN SQLSTATE '42501' THEN
        v_rechazado := TRUE;
    END;
    IF NOT v_rechazado THEN RAISE EXCEPTION 'FALLO CASO F: cuenta inactiva pudo consultar agenda'; END IF;

    RAISE NOTICE '[OK SCRIPT 60] Verificacion transaccional completa aprobada: 24h (<=24h rechazado/oculto, >24h ofrecido/aceptado), 5 turnos exactos, sin adelanto (sin fila y FALSE), ventana +6/+7 dias, cancelacion/bloqueo/no-laborable y seguridad 42501.';
END;
$test$;

ROLLBACK;
