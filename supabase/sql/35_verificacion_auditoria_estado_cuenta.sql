-- =============================================================================
-- SCRIPT 35 — VERIFICACION DE AUDITORIA DE MOTIVOS DE ESTADO DE CUENTA
-- Ejecutar en Supabase > SQL Editor despues de 34_auditoria_motivos_estado_cuenta.sql.
-- Finaliza con ROLLBACK para no alterar datos reales.
-- =============================================================================
BEGIN;

DO $$
DECLARE
    v_admin_id UUID;
    v_objetivo_id UUID;
    v_total_eventos INTEGER;
    v_motivo_desactivacion CONSTANT TEXT := 'Incumplimiento reiterado de normas de uso en prueba.';
    v_motivo_reactivacion CONSTANT TEXT := 'Regularizacion verificada por administracion en prueba.';
BEGIN
    -- 1. Verifica que la tabla interna no tenga permisos directos para anon/authenticated
    IF has_table_privilege('anon', 'psicobloom_interno.auditoria_administracion', 'SELECT')
       OR has_table_privilege('authenticated', 'psicobloom_interno.auditoria_administracion', 'SELECT') THEN
        RAISE EXCEPTION 'FALLO SEGURIDAD: auditoria_administracion no debe ser legible directamente.';
    END IF;

    -- 2. Verifica que anon no pueda ejecutar las RPC
    IF has_function_privilege('anon', 'public.cambiar_estado_cuenta(UUID, BOOLEAN, TEXT)', 'EXECUTE')
       OR has_function_privilege('anon', 'public.listar_historial_estado_cuenta_administracion(UUID, INTEGER)', 'EXECUTE') THEN
        RAISE EXCEPTION 'FALLO SEGURIDAD: anon no debe tener EXECUTE sobre RPC administrativas.';
    END IF;

    SELECT id INTO v_admin_id
    FROM psicobloom_interno.perfiles_compat
    WHERE rol = 'administrador' AND cuenta_activa = TRUE
    LIMIT 1;

    SELECT id INTO v_objetivo_id
    FROM psicobloom_interno.perfiles_compat
    WHERE rol IN ('paciente', 'profesional') AND cuenta_activa = TRUE
    LIMIT 1;

    IF v_admin_id IS NULL OR v_objetivo_id IS NULL THEN
        RAISE NOTICE 'No hay admin y usuario activo suficientes para prueba funcional en este entorno.';
        RETURN;
    END IF;

    -- 3. Verifica rechazo a usuario no administrador
    PERFORM set_config('request.jwt.claim.sub', v_objetivo_id::TEXT, TRUE);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', TRUE);
    BEGIN
        PERFORM public.listar_historial_estado_cuenta_administracion(v_objetivo_id, 10);
        RAISE EXCEPTION 'FALLO SEGURIDAD: un usuario no administrador pudo leer el historial.';
    EXCEPTION WHEN SQLSTATE '42501' THEN
        NULL; -- Esperado
    END;

    -- 4. Como administrador activo, verifica rechazo a motivo vacio/corto
    PERFORM set_config('request.jwt.claim.sub', v_admin_id::TEXT, TRUE);
    BEGIN
        PERFORM public.cambiar_estado_cuenta(v_objetivo_id, FALSE, '   ');
        RAISE EXCEPTION 'FALLO VALIDACION: se permitio un motivo vacio.';
    EXCEPTION WHEN SQLSTATE '22023' THEN
        NULL; -- Esperado
    END;

    -- 5. Desactiva y luego reactiva, verificando persistencia de ambos motivos
    PERFORM public.cambiar_estado_cuenta(v_objetivo_id, FALSE, v_motivo_desactivacion);
    PERFORM public.cambiar_estado_cuenta(v_objetivo_id, TRUE, v_motivo_reactivacion);

    SELECT count(*)
    INTO v_total_eventos
    FROM public.listar_historial_estado_cuenta_administracion(v_objetivo_id, 20) h
    WHERE h.motivo IN (v_motivo_desactivacion, v_motivo_reactivacion)
      AND h.id_administrador = v_admin_id
      AND h.fecha_evento IS NOT NULL;

    IF v_total_eventos < 2 THEN
        RAISE EXCEPTION 'FALLO PERSISTENCIA: se esperaban ambos motivos en el historial, encontrados=%', v_total_eventos;
    END IF;

    RAISE NOTICE 'OK: Verificacion 35 superada (seguridad, validacion y persistencia de historial).';
END;
$$;

ROLLBACK;
