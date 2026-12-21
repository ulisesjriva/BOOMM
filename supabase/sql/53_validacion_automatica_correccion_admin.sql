-- =============================================================================
-- PsicoBloom - Migracion 53: Correccion administrativa de acciones automaticas
-- =============================================================================
-- Dependencias:
--   - psicobloom_interno.demo_solicitudes_validacion (Script 43)
--   - psicobloom_interno.demo_configuracion_validacion (Script 43)
--   - psicobloom_interno.auditoria_administracion
--   - public._rol_activo()
-- =============================================================================

BEGIN;

ALTER TABLE psicobloom_interno.demo_solicitudes_validacion
    ADD COLUMN IF NOT EXISTS estado_original TEXT,
    ADD COLUMN IF NOT EXISTS decision_manual_aplicada BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS estado_manual TEXT,
    ADD COLUMN IF NOT EXISTS motivo_manual TEXT,
    ADD COLUMN IF NOT EXISTS corregida_por UUID REFERENCES public."Usuarios"(id_usuario),
    ADD COLUMN IF NOT EXISTS corregida_en TIMESTAMPTZ;

CREATE OR REPLACE FUNCTION psicobloom_interno._trg_demo_auto_evaluar_solicitud()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_activa BOOLEAN := FALSE;
BEGIN
    SELECT c.auto_aprobacion_activa
    INTO v_activa
    FROM psicobloom_interno.demo_configuracion_validacion c
    WHERE c.id = 1;

    IF v_activa = TRUE
       AND NEW.estado = 'pendiente'
       AND COALESCE(NEW.decision_manual_aplicada, FALSE) = FALSE THEN
        PERFORM psicobloom_interno._evaluar_solicitud_demo_individual(NEW.id_solicitud);
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.obtener_estado_validacion_demo()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_activa BOOLEAN := FALSE;
    v_solicitudes JSONB;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere una cuenta de administrador activa.'
            USING ERRCODE = '42501';
    END IF;

    SELECT c.auto_aprobacion_activa
    INTO v_activa
    FROM psicobloom_interno.demo_configuracion_validacion c
    WHERE c.id = 1;

    SELECT COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'id_solicitud', s.id_solicitud,
                'codigo_caso', s.codigo_caso,
                'identificacion', COALESCE(s.identificacion, ''),
                'nombre_completo', COALESCE(s.nombre_completo, ''),
                'numero_registro', COALESCE(s.numero_registro, ''),
                'titulo', COALESCE(s.titulo, ''),
                'estado', s.estado,
                'estado_original', s.estado_original,
                'decision_manual_aplicada', s.decision_manual_aplicada,
                'estado_manual', s.estado_manual,
                'motivo_manual', s.motivo_manual,
                'corregida_por', s.corregida_por,
                'corregida_en', s.corregida_en,
                'nombre_admin_corrector', COALESCE(NULLIF(trim(pa.nombre || ' ' || pa.apellido), ''), ''),
                'campos_con_diferencia', to_jsonb(s.campos_con_diferencia),
                'motivos_revision', to_jsonb(s.motivos_revision),
                'evaluada_en', s.evaluada_en,
                'creado_en', s.creado_en
            )
            ORDER BY s.creado_en ASC, s.id_solicitud ASC
        ),
        '[]'::jsonb
    )
    INTO v_solicitudes
    FROM psicobloom_interno.demo_solicitudes_validacion s
    LEFT JOIN psicobloom_interno.perfiles_compat pa ON pa.id = s.corregida_por;

    RETURN jsonb_build_object(
        'auto_aprobacion_activa', COALESCE(v_activa, FALSE),
        'solicitudes', v_solicitudes
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.cambiar_validacion_automatica_demo(
    p_activa BOOLEAN
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_sol RECORD;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Solo un administrador activo puede controlar la validación automática.'
            USING ERRCODE = '42501';
    END IF;

    IF p_activa IS NULL THEN
        RAISE EXCEPTION 'Debes indicar el estado del interruptor.'
            USING ERRCODE = '22023';
    END IF;

    UPDATE psicobloom_interno.demo_configuracion_validacion
    SET auto_aprobacion_activa = p_activa,
        actualizado_en = clock_timestamp(),
        actualizado_por = auth.uid()
    WHERE id = 1;

    -- Solo evalua solicitudes pendientes que no tengan decision manual previa
    IF p_activa THEN
        FOR v_sol IN
            SELECT s.id_solicitud
            FROM psicobloom_interno.demo_solicitudes_validacion s
            WHERE s.estado = 'pendiente'
              AND COALESCE(s.decision_manual_aplicada, FALSE) = FALSE
            ORDER BY s.creado_en ASC
        LOOP
            PERFORM psicobloom_interno._evaluar_solicitud_demo_individual(v_sol.id_solicitud);
        END LOOP;
    END IF;

    INSERT INTO psicobloom_interno.auditoria_administracion (
        id_administrador,
        accion,
        entidad,
        id_objetivo,
        detalle,
        motivo
    )
    VALUES (
        auth.uid(),
        CASE
            WHEN p_activa THEN 'Activación validación automática'
            ELSE 'Desactivación validación automática'
        END,
        'DemostracionValidacion',
        auth.uid(),
        CASE
            WHEN p_activa THEN 'Se activó la validación automática de solicitudes.'
            ELSE 'Se desactivó la validación automática de solicitudes.'
        END,
        'Configuración de validación automática'
    );

    RETURN public.obtener_estado_validacion_demo();
END;
$$;

CREATE OR REPLACE FUNCTION public.corregir_resultado_validacion_automatica_admin(
    p_id_solicitud UUID,
    p_nuevo_estado TEXT,
    p_motivo TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_sol RECORD;
    v_estado_limpio TEXT := trim(COALESCE(p_nuevo_estado, ''));
    v_motivo_limpio TEXT := trim(COALESCE(p_motivo, ''));
    v_ahora TIMESTAMPTZ := clock_timestamp();
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere una cuenta de administrador activa para corregir resultados.'
            USING ERRCODE = '42501';
    END IF;

    IF p_id_solicitud IS NULL THEN
        RAISE EXCEPTION 'Debes seleccionar un registro válido.'
            USING ERRCODE = '22023';
    END IF;

    IF v_estado_limpio NOT IN ('Aprobada en demostración', 'Requiere revisión', 'pendiente') THEN
        RAISE EXCEPTION 'Estado de corrección no válido.'
            USING ERRCODE = '22023';
    END IF;

    IF length(v_motivo_limpio) < 5 THEN
        RAISE EXCEPTION 'Ingresa un motivo de al menos 5 caracteres.'
            USING ERRCODE = '22023';
    END IF;

    SELECT *
    INTO v_sol
    FROM psicobloom_interno.demo_solicitudes_validacion s
    WHERE s.id_solicitud = p_id_solicitud
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No se encontró el registro indicado.'
            USING ERRCODE = '22023';
    END IF;

    UPDATE psicobloom_interno.demo_solicitudes_validacion s
    SET estado_original = COALESCE(s.estado_original, s.estado),
        estado = v_estado_limpio,
        decision_manual_aplicada = TRUE,
        estado_manual = v_estado_limpio,
        motivo_manual = v_motivo_limpio,
        corregida_por = auth.uid(),
        corregida_en = v_ahora
    WHERE s.id_solicitud = p_id_solicitud;

    INSERT INTO psicobloom_interno.auditoria_administracion (
        id_administrador,
        accion,
        entidad,
        id_objetivo,
        detalle,
        motivo
    )
    VALUES (
        auth.uid(),
        'Corrección manual de validación automática',
        'DemostracionValidacion',
        p_id_solicitud,
        'Se corrigió "' || COALESCE(v_sol.nombre_completo, 'Solicitud') || '" de ' ||
            COALESCE(v_sol.estado_original, v_sol.estado) || ' a ' || v_estado_limpio || '.',
        v_motivo_limpio
    );

    RETURN public.obtener_estado_validacion_demo();
END;
$$;

REVOKE ALL ON FUNCTION public.corregir_resultado_validacion_automatica_admin(UUID, TEXT, TEXT)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.corregir_resultado_validacion_automatica_admin(UUID, TEXT, TEXT)
    TO authenticated;

NOTIFY pgrst, 'reload schema';

COMMIT;
