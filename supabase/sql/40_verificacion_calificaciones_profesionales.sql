-- =============================================================================
-- SCRIPT 40 — VERIFICACION AISLADA DE CALIFICACIONES Y FINALIZACION DE CITAS
-- Ejecutar DESPUES de 39_calificaciones_profesionales.sql UNICAMENTE en una
-- base de datos local o de pruebas aislada (NUNCA en produccion).
--
-- Caracteristicas:
--   - Crea sus propios usuarios, pacientes, profesionales, horarios y citas
--     de prueba dentro de BEGIN ... ROLLBACK; no depende de datos reales.
--   - Desactiva temporalmente triggers de usuario solo para insertar fixtures
--     historicos y los reactiva antes de iniciar todas las aserciones.
--   - Verifica SQLSTATE exacto en cada rechazo (sin WHEN OTHERS generico).
-- =============================================================================
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '45s';

DO $test$
DECLARE
    v_uid_prof1 UUID := gen_random_uuid();
    v_uid_prof2 UUID := gen_random_uuid();
    v_uid_pac1 UUID := gen_random_uuid();
    v_uid_pac2 UUID := gen_random_uuid();
    v_uid_admin UUID := gen_random_uuid();

    v_id_prof1 UUID;
    v_id_prof2 UUID;
    v_id_pac1 UUID;
    v_id_pac2 UUID;

    v_id_disp_pas1 UUID;
    v_id_disp_pas2 UUID;
    v_id_disp_pas3 UUID;
    v_id_disp_pac2 UUID;
    v_id_disp_fut UUID;
    v_id_disp_pend UUID;
    v_id_disp_canc UUID;
    v_id_disp_rech UUID;

    v_id_cita_antigua UUID;
    v_id_cita_media UUID;
    v_id_cita_reciente UUID;
    v_id_cita_pac2 UUID;
    v_id_cita_futura UUID;
    v_id_cita_pendiente UUID;
    v_id_cita_cancelada UUID;
    v_id_cita_rechazada UUID;

    v_fecha_pas1 DATE := (now() AT TIME ZONE 'America/Guayaquil')::date - 6;
    v_fecha_pas2 DATE := (now() AT TIME ZONE 'America/Guayaquil')::date - 4;
    v_fecha_pas3 DATE := (now() AT TIME ZONE 'America/Guayaquil')::date - 2;
    v_fecha_fut DATE := (now() AT TIME ZONE 'America/Guayaquil')::date + 10;

    v_res JSONB;
    v_promedio NUMERIC(3,2);
    v_cantidad BIGINT;
    v_ya_fin BOOLEAN;
    v_fin_en_1 TIMESTAMPTZ;
    v_fin_por_1 UUID;
    v_fin_en_2 TIMESTAMPTZ;
    v_fin_por_2 UUID;
    v_estado_disp TEXT;
    v_estrellas_lista SMALLINT;
    v_citas_calificables UUID[];
    v_uid_iter UUID;
    v_sqlstate TEXT;
BEGIN
    -- -------------------------------------------------------------------------
    -- 0. FIXTURES PROPIOS AISLADOS (solo en entorno aislado; revertidos al final)
    --    Crea usuarios via auth.users para activar los triggers reales del
    --    proyecto (Usuarios, Pacientes, Profesionales, Administradores) y usa
    --    psicobloom_interno.perfiles_compat para rol/aprobacion de prueba.
    -- -------------------------------------------------------------------------
    INSERT INTO auth.users (id, email, raw_user_meta_data)
    VALUES
        (v_uid_prof1, 'test.prof1.' || v_uid_prof1 || '@example.invalid', jsonb_build_object('nombre', 'Elena', 'apellido', 'PruebaUno', 'rol', 'profesional')),
        (v_uid_prof2, 'test.prof2.' || v_uid_prof2 || '@example.invalid', jsonb_build_object('nombre', 'Mario', 'apellido', 'PruebaDos', 'rol', 'profesional')),
        (v_uid_pac1,  'test.pac1.'  || v_uid_pac1  || '@example.invalid', jsonb_build_object('nombre', 'Ana', 'apellido', 'PacienteUno', 'rol', 'paciente')),
        (v_uid_pac2,  'test.pac2.'  || v_uid_pac2  || '@example.invalid', jsonb_build_object('nombre', 'Luis', 'apellido', 'PacienteDos', 'rol', 'paciente')),
        (v_uid_admin, 'test.adm.'   || v_uid_admin || '@example.invalid', jsonb_build_object('nombre', 'Admin', 'apellido', 'Prueba', 'rol', 'paciente'));

    UPDATE psicobloom_interno.perfiles_compat
    SET rol = 'administrador'
    WHERE id = v_uid_admin;

    UPDATE psicobloom_interno.perfiles_compat
    SET aprobacion = 'aprobado'
    WHERE id IN (v_uid_prof1, v_uid_prof2);

    SELECT id_paciente INTO v_id_pac1 FROM public."Pacientes" WHERE id_usuario = v_uid_pac1;
    SELECT id_paciente INTO v_id_pac2 FROM public."Pacientes" WHERE id_usuario = v_uid_pac2;
    SELECT id_profesional INTO v_id_prof1 FROM public."Profesionales" WHERE id_usuario = v_uid_prof1;
    SELECT id_profesional INTO v_id_prof2 FROM public."Profesionales" WHERE id_usuario = v_uid_prof2;

    IF v_id_pac1 IS NULL OR v_id_pac2 IS NULL OR v_id_prof1 IS NULL OR v_id_prof2 IS NULL THEN
        RAISE EXCEPTION 'Los triggers de registro no crearon los registros esperados en Pacientes o Profesionales.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM psicobloom_interno.perfiles_compat WHERE id = v_uid_admin AND rol = 'administrador' AND cuenta_activa)
       OR NOT public._profesional_es_publicable(v_id_prof1)
       OR NOT public._profesional_es_publicable(v_id_prof2)
       OR NOT public._paciente_esta_activo(v_id_pac1)
       OR NOT public._paciente_esta_activo(v_id_pac2) THEN
        RAISE EXCEPTION 'Los helpers del proyecto no reconocen activos/aprobados a los cinco usuarios de prueba.';
    END IF;

    FOR v_uid_iter, v_estado_disp IN
        VALUES
            (v_uid_prof1, 'profesional'),
            (v_uid_prof2, 'profesional'),
            (v_uid_pac1,  'paciente'),
            (v_uid_pac2,  'paciente'),
            (v_uid_admin, 'administrador')
    LOOP
        PERFORM set_config('request.jwt.claim.sub', v_uid_iter::text, TRUE);
        PERFORM set_config('request.jwt.claim.role', 'authenticated', TRUE);
        PERFORM set_config('request.jwt.claims', json_build_object('sub', v_uid_iter, 'role', 'authenticated')::text, TRUE);
        SET LOCAL ROLE authenticated;
        IF public._rol_activo()::text IS DISTINCT FROM v_estado_disp THEN
            RESET ROLE;
            RAISE EXCEPTION 'El helper _rol_activo() no devolvio % para el usuario %.', v_estado_disp, v_uid_iter;
        END IF;
        RESET ROLE;
    END LOOP;

    -- Desactiva triggers de usuario solo para insertar citas historicas de prueba.
    ALTER TABLE public."Disponibilidad" DISABLE TRIGGER USER;
    ALTER TABLE public."Citas" DISABLE TRIGGER USER;

    INSERT INTO public."Disponibilidad"(id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_id_prof1, v_fecha_pas1, '09:00', '10:00', 'reservada')
    RETURNING id_disponibilidad INTO v_id_disp_pas1;

    INSERT INTO public."Disponibilidad"(id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_id_prof1, v_fecha_pas2, '10:00', '11:00', 'reservada')
    RETURNING id_disponibilidad INTO v_id_disp_pas2;

    INSERT INTO public."Disponibilidad"(id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_id_prof1, v_fecha_pas3, '11:00', '12:00', 'reservada')
    RETURNING id_disponibilidad INTO v_id_disp_pas3;

    INSERT INTO public."Disponibilidad"(id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_id_prof1, v_fecha_pas3, '13:00', '14:00', 'reservada')
    RETURNING id_disponibilidad INTO v_id_disp_pac2;

    INSERT INTO public."Disponibilidad"(id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_id_prof1, v_fecha_fut, '10:00', '11:00', 'reservada')
    RETURNING id_disponibilidad INTO v_id_disp_fut;

    INSERT INTO public."Disponibilidad"(id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_id_prof1, v_fecha_fut + 1, '12:00', '13:00', 'reservada')
    RETURNING id_disponibilidad INTO v_id_disp_pend;

    INSERT INTO public."Disponibilidad"(id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_id_prof1, v_fecha_pas1, '15:00', '16:00', 'disponible')
    RETURNING id_disponibilidad INTO v_id_disp_canc;

    INSERT INTO public."Disponibilidad"(id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_id_prof1, v_fecha_pas1, '16:00', '17:00', 'disponible')
    RETURNING id_disponibilidad INTO v_id_disp_rech;

    INSERT INTO public."Citas"(id_paciente, id_profesional, id_disponibilidad, estado)
    VALUES (v_id_pac1, v_id_prof1, v_id_disp_pas1, 'confirmada')
    RETURNING id_cita INTO v_id_cita_antigua;

    INSERT INTO public."Citas"(id_paciente, id_profesional, id_disponibilidad, estado)
    VALUES (v_id_pac1, v_id_prof1, v_id_disp_pas2, 'confirmada')
    RETURNING id_cita INTO v_id_cita_media;

    INSERT INTO public."Citas"(id_paciente, id_profesional, id_disponibilidad, estado)
    VALUES (v_id_pac1, v_id_prof1, v_id_disp_pas3, 'confirmada')
    RETURNING id_cita INTO v_id_cita_reciente;

    INSERT INTO public."Citas"(id_paciente, id_profesional, id_disponibilidad, estado)
    VALUES (v_id_pac2, v_id_prof1, v_id_disp_pac2, 'confirmada')
    RETURNING id_cita INTO v_id_cita_pac2;

    INSERT INTO public."Citas"(id_paciente, id_profesional, id_disponibilidad, estado)
    VALUES (v_id_pac1, v_id_prof1, v_id_disp_fut, 'confirmada')
    RETURNING id_cita INTO v_id_cita_futura;

    INSERT INTO public."Citas"(id_paciente, id_profesional, id_disponibilidad, estado)
    VALUES (v_id_pac2, v_id_prof1, v_id_disp_pend, 'pendiente')
    RETURNING id_cita INTO v_id_cita_pendiente;

    INSERT INTO public."Citas"(id_paciente, id_profesional, id_disponibilidad, estado)
    VALUES (v_id_pac1, v_id_prof1, v_id_disp_canc, 'cancelada')
    RETURNING id_cita INTO v_id_cita_cancelada;

    INSERT INTO public."Citas"(id_paciente, id_profesional, id_disponibilidad, estado)
    VALUES (v_id_pac1, v_id_prof1, v_id_disp_rech, 'rechazada')
    RETURNING id_cita INTO v_id_cita_rechazada;

    ALTER TABLE public."Citas" ENABLE TRIGGER USER;
    ALTER TABLE public."Disponibilidad" ENABLE TRIGGER USER;

    -- -------------------------------------------------------------------------
    -- 1. LECTURA INICIAL AUTENTICADA: sin valoraciones => promedio NULL, cantidad 0
    -- -------------------------------------------------------------------------
    PERFORM set_config('request.jwt.claim.sub', v_uid_pac1::text, TRUE);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', TRUE);
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_uid_pac1, 'role', 'authenticated')::text, TRUE);
    SET LOCAL ROLE authenticated;

    SELECT r.promedio_calificacion, r.cantidad_calificaciones
    INTO v_promedio, v_cantidad
    FROM public.resumen_calificaciones_profesionales() r
    WHERE r.id_profesional = v_id_prof1;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'El profesional publicable debe aparecer en resumen_calificaciones_profesionales().';
    END IF;
    IF v_cantidad IS DISTINCT FROM 0 OR v_promedio IS NOT NULL THEN
        RAISE EXCEPTION 'Sin valoraciones debio ser cantidad=0 y promedio=NULL (obtenido: % / %).', v_cantidad, v_promedio;
    END IF;
    RESET ROLE;

    -- -------------------------------------------------------------------------
    -- 2. FINALIZACION: rechazos por tiempo/estado/rol + idempotencia + auditoria
    -- -------------------------------------------------------------------------
    PERFORM set_config('request.jwt.claim.sub', v_uid_prof1::text, TRUE);
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_uid_prof1, 'role', 'authenticated')::text, TRUE);
    SET LOCAL ROLE authenticated;

    v_sqlstate := NULL;
    BEGIN
        PERFORM * FROM public.finalizar_cita_profesional(v_id_cita_futura);
    EXCEPTION WHEN OTHERS THEN
        v_sqlstate := SQLSTATE;
    END;
    IF v_sqlstate IS DISTINCT FROM '22023' THEN
        RAISE EXCEPTION 'Finalizar cita futura debio lanzar 22023 (obtenido: %).', v_sqlstate;
    END IF;

    FOREACH v_uid_iter IN ARRAY ARRAY[v_id_cita_pendiente, v_id_cita_cancelada, v_id_cita_rechazada] LOOP
        v_sqlstate := NULL;
        BEGIN
            PERFORM * FROM public.finalizar_cita_profesional(v_uid_iter);
        EXCEPTION WHEN OTHERS THEN
            v_sqlstate := SQLSTATE;
        END;
        IF v_sqlstate IS DISTINCT FROM '23P01' THEN
            RAISE EXCEPTION 'Finalizar cita no confirmada (%) debio lanzar 23P01 (obtenido: %).', v_uid_iter, v_sqlstate;
        END IF;
    END LOOP;
    RESET ROLE;

    -- Profesional ajeno, paciente y admin rechazados con 42501.
    FOREACH v_uid_iter IN ARRAY ARRAY[v_uid_prof2, v_uid_pac1, v_uid_admin] LOOP
        PERFORM set_config('request.jwt.claim.sub', v_uid_iter::text, TRUE);
        PERFORM set_config('request.jwt.claims', json_build_object('sub', v_uid_iter, 'role', 'authenticated')::text, TRUE);
        SET LOCAL ROLE authenticated;
        v_sqlstate := NULL;
        BEGIN
            PERFORM * FROM public.finalizar_cita_profesional(v_id_cita_media);
        EXCEPTION WHEN OTHERS THEN
            v_sqlstate := SQLSTATE;
        END;
        RESET ROLE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN
            RAISE EXCEPTION 'Usuario no titular (%) al finalizar debio lanzar 42501 (obtenido: %).', v_uid_iter, v_sqlstate;
        END IF;
    END LOOP;

    -- Finalizacion valida + idempotencia conservando auditoria y horario 'reservada'.
    PERFORM set_config('request.jwt.claim.sub', v_uid_prof1::text, TRUE);
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_uid_prof1, 'role', 'authenticated')::text, TRUE);
    SET LOCAL ROLE authenticated;

    SELECT f.finalizada_en, f.finalizada_por, f.ya_finalizada
    INTO v_fin_en_1, v_fin_por_1, v_ya_fin
    FROM public.finalizar_cita_profesional(v_id_cita_media) f;
    IF NOT FOUND OR v_ya_fin IS DISTINCT FROM FALSE OR v_fin_en_1 IS NULL OR v_fin_por_1 IS DISTINCT FROM v_uid_prof1 THEN
        RAISE EXCEPTION 'La primera finalizacion debio registrar auditoria y ya_finalizada=FALSE.';
    END IF;

    SELECT f.finalizada_en, f.finalizada_por, f.ya_finalizada
    INTO v_fin_en_2, v_fin_por_2, v_ya_fin
    FROM public.finalizar_cita_profesional(v_id_cita_media) f;
    IF NOT FOUND OR v_ya_fin IS DISTINCT FROM TRUE
       OR v_fin_en_2 IS DISTINCT FROM v_fin_en_1
       OR v_fin_por_2 IS DISTINCT FROM v_fin_por_1 THEN
        RAISE EXCEPTION 'Repetir finalizacion debe ser idempotente sin alterar finalizada_en ni finalizada_por.';
    END IF;
    RESET ROLE;

    SELECT d.estado INTO v_estado_disp
    FROM public."Disponibilidad" d WHERE d.id_disponibilidad = v_id_disp_pas2;
    IF v_estado_disp IS DISTINCT FROM 'reservada' THEN
        RAISE EXCEPTION 'Finalizar la cita no debe liberar el horario (estado actual: %).', v_estado_disp;
    END IF;

    -- -------------------------------------------------------------------------
    -- 3. LISTADO PREVIO DEL PACIENTE Y RECHAZOS DE CALIFICACION
    -- -------------------------------------------------------------------------
    PERFORM set_config('request.jwt.claim.sub', v_uid_pac1::text, TRUE);
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_uid_pac1, 'role', 'authenticated')::text, TRUE);
    SET LOCAL ROLE authenticated;

    SELECT l.estrellas, l.citas_calificables
    INTO v_estrellas_lista, v_citas_calificables
    FROM public.listar_calificaciones_paciente_propias() l
    WHERE l.id_profesional = v_id_prof1;
    IF NOT FOUND OR v_estrellas_lista IS NOT NULL
       OR NOT (v_id_cita_media = ANY (v_citas_calificables)) THEN
        RAISE EXCEPTION 'Antes de calificar debio listar estrellas NULL y v_id_cita_media calificable.';
    END IF;

    -- Rechaza citas no finalizadas (confirmada futura, cancelada, rechazada) con 23P01.
    FOREACH v_uid_iter IN ARRAY ARRAY[v_id_cita_antigua, v_id_cita_cancelada, v_id_cita_rechazada] LOOP
        v_sqlstate := NULL;
        BEGIN
            PERFORM public.calificar_cita_profesional(v_uid_iter, 4::SMALLINT);
        EXCEPTION WHEN OTHERS THEN
            v_sqlstate := SQLSTATE;
        END;
        IF v_sqlstate IS DISTINCT FROM '23P01' THEN
            RAISE EXCEPTION 'Calificar cita no finalizada (%) debio lanzar 23P01 (obtenido: %).', v_uid_iter, v_sqlstate;
        END IF;
    END LOOP;

    -- Rechaza valores invalidos y nulos (0, 6, NULL) con 22023.
    FOREACH v_estrellas_lista IN ARRAY ARRAY[0::SMALLINT, 6::SMALLINT, NULL::SMALLINT] LOOP
        v_sqlstate := NULL;
        BEGIN
            PERFORM public.calificar_cita_profesional(v_id_cita_media, v_estrellas_lista);
        EXCEPTION WHEN OTHERS THEN
            v_sqlstate := SQLSTATE;
        END;
        IF v_sqlstate IS DISTINCT FROM '22023' THEN
            RAISE EXCEPTION 'Estrellas invalidas (%) debieron lanzar 22023 (obtenido: %).', v_estrellas_lista, v_sqlstate;
        END IF;
    END LOOP;
    RESET ROLE;

    -- Paciente ajeno, profesional y admin intentando calificar => 42501.
    FOREACH v_uid_iter IN ARRAY ARRAY[v_uid_pac2, v_uid_prof1, v_uid_admin] LOOP
        PERFORM set_config('request.jwt.claim.sub', v_uid_iter::text, TRUE);
        PERFORM set_config('request.jwt.claims', json_build_object('sub', v_uid_iter, 'role', 'authenticated')::text, TRUE);
        SET LOCAL ROLE authenticated;
        v_sqlstate := NULL;
        BEGIN
            PERFORM public.calificar_cita_profesional(v_id_cita_media, 5::SMALLINT);
        EXCEPTION WHEN OTHERS THEN
            v_sqlstate := SQLSTATE;
        END;
        RESET ROLE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN
            RAISE EXCEPTION 'Rol o paciente no autorizado (%) al calificar debio lanzar 42501 (obtenido: %).', v_uid_iter, v_sqlstate;
        END IF;
    END LOOP;

    -- -------------------------------------------------------------------------
    -- 4. PRIMER ENVIO, REUTILIZACION, ACTUALIZACION Y EXCLUSION DE CITA ANTERIOR
    -- -------------------------------------------------------------------------
    PERFORM set_config('request.jwt.claim.sub', v_uid_pac1::text, TRUE);
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_uid_pac1, 'role', 'authenticated')::text, TRUE);
    SET LOCAL ROLE authenticated;

    v_res := public.calificar_cita_profesional(v_id_cita_media, 5::SMALLINT);
    IF (v_res->>'estrellas')::INTEGER IS DISTINCT FROM 5
       OR (v_res->>'actualizada')::BOOLEAN IS DISTINCT FROM FALSE THEN
        RAISE EXCEPTION 'El primer envio debio registrar 5 estrellas y actualizada=FALSE.';
    END IF;

    -- Reutilizar la misma cita => 23505.
    v_sqlstate := NULL;
    BEGIN
        PERFORM public.calificar_cita_profesional(v_id_cita_media, 1::SMALLINT);
    EXCEPTION WHEN OTHERS THEN
        v_sqlstate := SQLSTATE;
    END;
    IF v_sqlstate IS DISTINCT FROM '23505' THEN
        RAISE EXCEPTION 'Reutilizar la misma cita debio lanzar 23505 (obtenido: %).', v_sqlstate;
    END IF;

    -- listar_calificaciones_paciente_propias tras calificar: estrellas=5 y sin citas calificables.
    SELECT l.estrellas, l.citas_calificables
    INTO v_estrellas_lista, v_citas_calificables
    FROM public.listar_calificaciones_paciente_propias() l
    WHERE l.id_profesional = v_id_prof1;
    IF NOT FOUND OR v_estrellas_lista IS DISTINCT FROM 5 OR cardinality(v_citas_calificables) IS DISTINCT FROM 0 THEN
        RAISE EXCEPTION 'Tras calificar debio reflejar estrellas=5 y 0 citas calificables.';
    END IF;
    RESET ROLE;

    -- Finalizar cita reciente (posterior) y cita antigua (anterior) de pac1, y cita de pac2.
    PERFORM set_config('request.jwt.claim.sub', v_uid_prof1::text, TRUE);
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_uid_prof1, 'role', 'authenticated')::text, TRUE);
    SET LOCAL ROLE authenticated;
    PERFORM * FROM public.finalizar_cita_profesional(v_id_cita_reciente);
    PERFORM * FROM public.finalizar_cita_profesional(v_id_cita_antigua);
    PERFORM * FROM public.finalizar_cita_profesional(v_id_cita_pac2);
    RESET ROLE;

    PERFORM set_config('request.jwt.claim.sub', v_uid_pac1::text, TRUE);
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_uid_pac1, 'role', 'authenticated')::text, TRUE);
    SET LOCAL ROLE authenticated;

    -- Cita reciente si debe aparecer como calificable, y cita antigua / usada NO.
    SELECT l.citas_calificables
    INTO v_citas_calificables
    FROM public.listar_calificaciones_paciente_propias() l
    WHERE l.id_profesional = v_id_prof1;
    IF NOT FOUND OR v_citas_calificables IS NULL THEN
        RAISE EXCEPTION 'listar_calificaciones_paciente_propias() debio devolver fila y arreglo no nulo para v_id_prof1.';
    END IF;
    IF NOT (v_id_cita_reciente = ANY (v_citas_calificables))
       OR (v_id_cita_antigua = ANY (v_citas_calificables))
       OR (v_id_cita_media = ANY (v_citas_calificables)) THEN
        RAISE EXCEPTION 'Solo la cita reciente debe aparecer como calificable, nunca la anterior ni la usada.';
    END IF;

    -- Actualizar con cita reciente (5 -> 3): cantidad sigue siendo 1 y promedio 3.00.
    v_res := public.calificar_cita_profesional(v_id_cita_reciente, 3::SMALLINT);
    IF (v_res->>'estrellas')::INTEGER IS DISTINCT FROM 3 OR (v_res->>'actualizada')::BOOLEAN IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION 'La cita reciente debio actualizar a 3 estrellas.';
    END IF;

    -- Intentar sobrescribir desde cita anterior => 23P01.
    v_sqlstate := NULL;
    BEGIN
        PERFORM public.calificar_cita_profesional(v_id_cita_antigua, 2::SMALLINT);
    EXCEPTION WHEN OTHERS THEN
        v_sqlstate := SQLSTATE;
    END;
    IF v_sqlstate IS DISTINCT FROM '23P01' THEN
        RAISE EXCEPTION 'Sobrescribir desde cita anterior debio lanzar 23P01 (obtenido: %).', v_sqlstate;
    END IF;

    SELECT r.promedio_calificacion, r.cantidad_calificaciones
    INTO v_promedio, v_cantidad
    FROM public.resumen_calificaciones_profesionales() r
    WHERE r.id_profesional = v_id_prof1;
    IF NOT FOUND OR v_cantidad IS DISTINCT FROM 1 OR v_promedio IS DISTINCT FROM 3.00 THEN
        RAISE EXCEPTION 'Tras actualizar valoracion unica debio quedar cantidad=1 y promedio=3.00 (obtenido: % / %).', v_cantidad, v_promedio;
    END IF;
    RESET ROLE;

    -- Segundo paciente califica con 4 estrellas => promedio = (3+4)/2 = 3.50, cantidad = 2.
    PERFORM set_config('request.jwt.claim.sub', v_uid_pac2::text, TRUE);
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_uid_pac2, 'role', 'authenticated')::text, TRUE);
    SET LOCAL ROLE authenticated;
    v_res := public.calificar_cita_profesional(v_id_cita_pac2, 4::SMALLINT);

    SELECT r.promedio_calificacion, r.cantidad_calificaciones
    INTO v_promedio, v_cantidad
    FROM public.resumen_calificaciones_profesionales() r
    WHERE r.id_profesional = v_id_prof1;
    IF NOT FOUND OR v_cantidad IS DISTINCT FROM 2 OR v_promedio IS DISTINCT FROM 3.50 THEN
        RAISE EXCEPTION 'Con dos pacientes (3 y 4) debio resultar cantidad=2 y promedio=3.50 (obtenido: % / %).', v_cantidad, v_promedio;
    END IF;

    -- -------------------------------------------------------------------------
    -- 5. PRIVACIDAD, PERMISOS DIRECTOS DE LECTURA/ESCRITURA Y ROL ANON
    -- -------------------------------------------------------------------------
    v_sqlstate := NULL;
    BEGIN
        PERFORM 1 FROM psicobloom_interno.calificaciones_profesionales LIMIT 1;
    EXCEPTION WHEN OTHERS THEN
        v_sqlstate := SQLSTATE;
    END;
    IF v_sqlstate IS DISTINCT FROM '42501' THEN
        RAISE EXCEPTION 'Lectura directa de calificaciones_profesionales debio lanzar 42501 (obtenido: %).', v_sqlstate;
    END IF;

    v_sqlstate := NULL;
    BEGIN
        INSERT INTO psicobloom_interno.calificaciones_profesionales (id_paciente, id_profesional, id_ultima_cita, ultima_cita_atendida_en, estrellas)
        VALUES (v_id_pac1, v_id_prof2, v_id_cita_reciente, now()::timestamp, 5);
    EXCEPTION WHEN OTHERS THEN
        v_sqlstate := SQLSTATE;
    END;
    IF v_sqlstate IS DISTINCT FROM '42501' THEN
        RAISE EXCEPTION 'Escritura directa en calificaciones_profesionales debio lanzar 42501 (obtenido: %).', v_sqlstate;
    END IF;

    v_sqlstate := NULL;
    BEGIN
        DELETE FROM psicobloom_interno.calificaciones_citas_usadas;
    EXCEPTION WHEN OTHERS THEN
        v_sqlstate := SQLSTATE;
    END;
    IF v_sqlstate IS DISTINCT FROM '42501' THEN
        RAISE EXCEPTION 'Borrado directo en calificaciones_citas_usadas debio lanzar 42501 (obtenido: %).', v_sqlstate;
    END IF;
    RESET ROLE;

    PERFORM set_config('request.jwt.claim.sub', '', TRUE);
    PERFORM set_config('request.jwt.claim.role', 'anon', TRUE);
    PERFORM set_config('request.jwt.claims', '{"role":"anon"}'::text, TRUE);
    SET LOCAL ROLE anon;

    v_sqlstate := NULL;
    BEGIN
        PERFORM * FROM public.resumen_calificaciones_profesionales();
    EXCEPTION WHEN OTHERS THEN
        v_sqlstate := SQLSTATE;
    END;
    RESET ROLE;
    IF v_sqlstate IS DISTINCT FROM '42501' THEN
        RAISE EXCEPTION 'anon no debe consultar resumen_calificaciones_profesionales (obtenido: %).', v_sqlstate;
    END IF;

    RAISE NOTICE 'Verificacion aislada de calificaciones completada correctamente antes del ROLLBACK.';
END;
$test$;

ROLLBACK;
