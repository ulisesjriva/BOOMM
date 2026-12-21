-- =============================================================================
-- PsicoBloom - Script 58: Verificacion aislada de Script 57 (ROLLBACK)
-- =============================================================================
-- Prueba positiva y negativa con rol authenticated (no privilegiado) sobre:
--   - Profesional aprobado con turno futuro libre vs profesional sin cupos.
--   - Exclusion de profesional pendiente e inactivo.
--   - Actualizacion al reservar, cancelar, bloquear y marcar dia no laborable.
--   - Rechazo a cuenta inactiva.
-- =============================================================================

BEGIN;

SET LOCAL statement_timeout = '15s';

DO $$
DECLARE
    v_pac_uid UUID := gen_random_uuid();
    v_inactivo_uid UUID := gen_random_uuid();
    v_prof_con_uid UUID := gen_random_uuid();
    v_prof_sin_uid UUID := gen_random_uuid();
    v_prof_pend_uid UUID := gen_random_uuid();
    v_prof_con_id UUID;
    v_prof_sin_id UUID;
    v_prof_pend_id UUID;
    v_manana DATE := ((now() AT TIME ZONE 'America/Guayaquil')::DATE + 1);
    v_disp_id UUID;
    v_cita_id UUID;
    v_fila RECORD;
    v_rechazado BOOLEAN := FALSE;
BEGIN
    -- 1. Crear usuarios sinteticos (se revierten al final con ROLLBACK)
    INSERT INTO auth.users (
        id, instance_id, aud, role, email, encrypted_password,
        email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
        created_at, updated_at
    ) VALUES
    (
        v_pac_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
        'pac_disp58_' || replace(v_pac_uid::text, '-', '') || '@psicobloom.test',
        '$2a$10$7EqJtq98hPqEX7fNZaFWoO5O5vR5v5R5v5R5v5R5v5R5v5R5v5R5u',
        now(), '{"provider":"email","providers":["email"]}'::jsonb,
        '{"nombre":"Paciente","apellido":"DispPrueba","rol":"paciente"}'::jsonb, now(), now()
    ),
    (
        v_inactivo_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
        'inac_disp58_' || replace(v_inactivo_uid::text, '-', '') || '@psicobloom.test',
        '$2a$10$7EqJtq98hPqEX7fNZaFWoO5O5vR5v5R5v5R5v5R5v5R5v5R5v5R5u',
        now(), '{"provider":"email","providers":["email"]}'::jsonb,
        '{"nombre":"Usuario","apellido":"Inactivo","rol":"paciente"}'::jsonb, now(), now()
    ),
    (
        v_prof_con_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
        'prof_con58_' || replace(v_prof_con_uid::text, '-', '') || '@psicobloom.test',
        '$2a$10$7EqJtq98hPqEX7fNZaFWoO5O5vR5v5R5v5R5v5R5v5R5v5R5v5R5u',
        now(), '{"provider":"email","providers":["email"]}'::jsonb,
        '{"nombre":"Profesional","apellido":"ConCupo","rol":"profesional"}'::jsonb, now(), now()
    ),
    (
        v_prof_sin_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
        'prof_sin58_' || replace(v_prof_sin_uid::text, '-', '') || '@psicobloom.test',
        '$2a$10$7EqJtq98hPqEX7fNZaFWoO5O5vR5v5R5v5R5v5R5v5R5v5R5v5R5u',
        now(), '{"provider":"email","providers":["email"]}'::jsonb,
        '{"nombre":"Profesional","apellido":"SinCupo","rol":"profesional"}'::jsonb, now(), now()
    ),
    (
        v_prof_pend_uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
        'prof_pend58_' || replace(v_prof_pend_uid::text, '-', '') || '@psicobloom.test',
        '$2a$10$7EqJtq98hPqEX7fNZaFWoO5O5vR5v5R5v5R5v5R5v5R5v5R5v5R5u',
        now(), '{"provider":"email","providers":["email"]}'::jsonb,
        '{"nombre":"Profesional","apellido":"Pendiente","rol":"profesional"}'::jsonb, now(), now()
    );

    UPDATE psicobloom_interno.perfiles_compat
    SET aprobacion = 'aprobado', cuenta_activa = TRUE
    WHERE id IN (v_prof_con_uid, v_prof_sin_uid);

    UPDATE psicobloom_interno.perfiles_compat
    SET aprobacion = 'pendiente', cuenta_activa = TRUE
    WHERE id = v_prof_pend_uid;

    UPDATE psicobloom_interno.perfiles_compat
    SET cuenta_activa = FALSE
    WHERE id = v_inactivo_uid;

    SELECT id_profesional INTO v_prof_con_id FROM public."Profesionales" WHERE id_usuario = v_prof_con_uid;
    SELECT id_profesional INTO v_prof_sin_id FROM public."Profesionales" WHERE id_usuario = v_prof_sin_uid;
    SELECT id_profesional INTO v_prof_pend_id FROM public."Profesionales" WHERE id_usuario = v_prof_pend_uid;

    IF v_prof_con_id IS NULL OR v_prof_sin_id IS NULL OR v_prof_pend_id IS NULL THEN
        RAISE EXCEPTION 'No se crearon los perfiles profesionales esperados.';
    END IF;

    -- 2. Crear un turno futuro libre para prof_con y prof_pend (sin cupos para prof_sin)
    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_con_id, v_manana, '10:00:00', '11:00:00', 'disponible')
    RETURNING id_disponibilidad INTO v_disp_id;

    INSERT INTO public."Disponibilidad" (id_profesional, fecha, hora_inicio, hora_fin, estado)
    VALUES (v_prof_pend_id, v_manana, '11:00:00', '12:00:00', 'disponible');

    -- 3. Probar como usuario inactivo con rol authenticated (debe rechazar 42501)
    EXECUTE 'SET LOCAL ROLE authenticated';
    PERFORM set_config('request.jwt.claim.sub', v_inactivo_uid::text, true);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', true);
    BEGIN
        PERFORM * FROM public.resumen_disponibilidad_directorio();
    EXCEPTION WHEN SQLSTATE '42501' THEN
        v_rechazado := TRUE;
    END;
    IF NOT v_rechazado THEN
        RAISE EXCEPTION 'Cuenta inactiva no fue rechazada en resumen_disponibilidad_directorio().';
    END IF;

    -- 4. Probar como paciente activo con rol authenticated
    PERFORM set_config('request.jwt.claim.sub', v_pac_uid::text, true);

    -- Profesional pendiente NO debe aparecer
    IF EXISTS (
        SELECT 1 FROM public.resumen_disponibilidad_directorio() r
        WHERE r.id_profesional = v_prof_pend_id
    ) THEN
        RAISE EXCEPTION 'Un profesional pendiente aparecio en resumen_disponibilidad_directorio().';
    END IF;

    -- Profesional con cupo manana
    SELECT * INTO v_fila FROM public.resumen_disponibilidad_directorio() r
    WHERE r.id_profesional = v_prof_con_id;
    IF NOT FOUND OR v_fila.tiene_horarios_disponibles IS DISTINCT FROM TRUE
       OR v_fila.tiene_manana IS DISTINCT FROM TRUE
       OR v_fila.tiene_esta_semana IS DISTINCT FROM TRUE
       OR v_fila.cantidad_horarios_disponibles IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'Resumen inicial inesperado para prof_con: %', v_fila;
    END IF;

    -- Profesional sin cupos
    SELECT * INTO v_fila FROM public.resumen_disponibilidad_directorio() r
    WHERE r.id_profesional = v_prof_sin_id;
    IF NOT FOUND OR v_fila.tiene_horarios_disponibles IS DISTINCT FROM FALSE
       OR v_fila.cantidad_horarios_disponibles IS DISTINCT FROM 0 THEN
        RAISE EXCEPTION 'Resumen inicial inesperado para prof_sin: %', v_fila;
    END IF;

    -- 5. Reservar el ultimo cupo -> debe pasar a sin horarios disponibles
    SELECT c.id_cita INTO v_cita_id
    FROM public.solicitar_cita_paciente(v_prof_con_id, v_disp_id) c;

    SELECT * INTO v_fila FROM public.resumen_disponibilidad_directorio() r
    WHERE r.id_profesional = v_prof_con_id;
    IF v_fila.tiene_horarios_disponibles IS DISTINCT FROM FALSE
       OR v_fila.cantidad_horarios_disponibles IS DISTINCT FROM 0 THEN
        RAISE EXCEPTION 'Tras reservar el ultimo cupo, prof_con siguio disponible: %', v_fila;
    END IF;

    -- 6. Cancelar la cita -> debe volver a tener 1 cupo disponible
    PERFORM public.cancelar_cita_con_tratamiento_adelanto(
        v_cita_id,
        'Cancelacion de prueba de cupo',
        (public.obtener_gestion_cancelacion(v_cita_id)->>'version_previa'),
        FALSE
    );

    SELECT * INTO v_fila FROM public.resumen_disponibilidad_directorio() r
    WHERE r.id_profesional = v_prof_con_id;
    IF v_fila.tiene_horarios_disponibles IS DISTINCT FROM TRUE
       OR v_fila.cantidad_horarios_disponibles IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'Tras cancelar la cita, prof_con no recupero su cupo: %', v_fila;
    END IF;

    -- 7. Profesional bloquea el ultimo cupo -> debe pasar a sin horarios disponibles
    PERFORM set_config('request.jwt.claim.sub', v_prof_con_uid::text, true);
    PERFORM public.cambiar_estado_disponibilidad_profesional_propia(v_disp_id, 'bloqueada');

    PERFORM set_config('request.jwt.claim.sub', v_pac_uid::text, true);
    SELECT * INTO v_fila FROM public.resumen_disponibilidad_directorio() r
    WHERE r.id_profesional = v_prof_con_id;
    IF v_fila.tiene_horarios_disponibles IS DISTINCT FROM FALSE
       OR v_fila.cantidad_horarios_disponibles IS DISTINCT FROM 0 THEN
        RAISE EXCEPTION 'Tras bloquear el ultimo cupo, prof_con siguio disponible: %', v_fila;
    END IF;

    -- 8. Desbloquear y marcar dia no laborable -> debe seguir sin horarios disponibles
    PERFORM set_config('request.jwt.claim.sub', v_prof_con_uid::text, true);
    PERFORM public.cambiar_estado_disponibilidad_profesional_propia(v_disp_id, 'disponible');
    PERFORM public.registrar_dia_no_laborable_profesional_propio(v_manana, 'Congreso clinico');

    PERFORM set_config('request.jwt.claim.sub', v_pac_uid::text, true);
    SELECT * INTO v_fila FROM public.resumen_disponibilidad_directorio() r
    WHERE r.id_profesional = v_prof_con_id;
    IF v_fila.tiene_horarios_disponibles IS DISTINCT FROM FALSE
       OR v_fila.cantidad_horarios_disponibles IS DISTINCT FROM 0 THEN
        RAISE EXCEPTION 'Con dia no laborable activo, prof_con siguio disponible: %', v_fila;
    END IF;

    EXECUTE 'RESET ROLE';
    RAISE NOTICE 'Verificacion aislada de Script 57 aprobada (disponibilidad real, reservar, cancelar, bloquear y dia no laborable) antes de ROLLBACK.';
END $$;

ROLLBACK;
