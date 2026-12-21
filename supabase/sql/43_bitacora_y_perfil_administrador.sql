-- =============================================================================
-- PSICOBLOOM - 43_bitacora_y_perfil_administrador.sql
-- =============================================================================
-- Propósito:
--   1. Agregar public.actualizar_perfil_administrador(p_nombre, p_apellido)
--      con validación estricta de rol administrador activo y trazabilidad
--      en psicobloom_interno.auditoria_administracion (ISO 27001 / LOPDP).
--   2. Agregar public.listar_actividad_administracion(p_tipo, p_pagina, p_tamano)
--      para consultar la bitácora unificada y paginada de eventos recientes
--      (registros profesionales, solicitudes de cita y auditoría).
--   3. Ampliar public.resumen_administracion() de 8 a 15 eventos recientes
--      (3 páginas completas de 5 en 5 en Inicio) conservando exactamente el
--      mismo contrato JSON y compatibilidad con los scripts anteriores.
--
-- Script idempotente y seguro: no elimina tablas ni altera columnas existentes.
-- =============================================================================

BEGIN;

-- ---------------------------------------------------------------------------
-- 1. ACTUALIZACION DE PERFIL PROPIO DEL ADMINISTRADOR (AUDITADA)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.actualizar_perfil_administrador(
    p_nombre TEXT,
    p_apellido TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_nombre TEXT := trim(COALESCE(p_nombre, ''));
    v_apellido TEXT := trim(COALESCE(p_apellido, ''));
    v_filas INTEGER := 0;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere una cuenta de administrador activa.'
            USING ERRCODE = '42501';
    END IF;

    IF char_length(v_nombre) < 2 OR char_length(v_apellido) < 2 THEN
        RAISE EXCEPTION 'Nombre y apellido deben tener al menos 2 caracteres.'
            USING ERRCODE = '22023';
    END IF;

    IF char_length(v_nombre) > 80 OR char_length(v_apellido) > 80 THEN
        RAISE EXCEPTION 'Nombre y apellido no pueden superar los 80 caracteres.'
            USING ERRCODE = '22023';
    END IF;

    UPDATE psicobloom_interno.perfiles_compat
    SET nombre = v_nombre,
        apellido = v_apellido
    WHERE id = auth.uid()
      AND rol = 'administrador'
      AND cuenta_activa = TRUE;

    GET DIAGNOSTICS v_filas = ROW_COUNT;

    IF v_filas <> 1 THEN
        RAISE EXCEPTION 'No se pudo actualizar el perfil del administrador.'
            USING ERRCODE = '22023';
    END IF;

    INSERT INTO psicobloom_interno.auditoria_administracion (
        id_administrador, accion, entidad, id_objetivo, detalle
    )
    VALUES (
        auth.uid(),
        'Perfil administrador actualizado',
        'Usuarios',
        auth.uid(),
        'Actualizó su nombre administrativo a ' || v_nombre || ' ' || v_apellido
    );
END;
$$;

-- ---------------------------------------------------------------------------
-- 2. BITACORA UNIFICADA Y PAGINADA DE ACTIVIDAD ADMINISTRATIVA
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.listar_actividad_administracion(
    p_tipo TEXT DEFAULT 'todos',
    p_pagina INTEGER DEFAULT 0,
    p_tamano INTEGER DEFAULT 25
)
RETURNS TABLE(
    tipo TEXT,
    titulo TEXT,
    detalle TEXT,
    fecha TIMESTAMPTZ,
    total_registros BIGINT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_tipo TEXT := lower(trim(COALESCE(p_tipo, 'todos')));
    v_pagina INTEGER := GREATEST(0, COALESCE(p_pagina, 0));
    v_tamano INTEGER := GREATEST(1, LEAST(COALESCE(p_tamano, 25), 100));
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.'
            USING ERRCODE = '42501';
    END IF;

    IF v_tipo NOT IN ('todos', 'nuevo_profesional', 'solicitud_cita', 'auditoria') THEN
        v_tipo := 'todos';
    END IF;

    RETURN QUERY
    WITH eventos AS (
        SELECT
            'nuevo_profesional'::TEXT AS ev_tipo,
            'Nuevo profesional registrado'::TEXT AS ev_titulo,
            trim(p.nombre || ' ' || p.apellido) || ' se registró como profesional' AS ev_detalle,
            p.creado_en AS ev_fecha
        FROM psicobloom_interno.perfiles_compat p
        WHERE p.rol = 'profesional'
          AND p.creado_en IS NOT NULL
          AND (v_tipo = 'todos' OR v_tipo = 'nuevo_profesional')

        UNION ALL

        SELECT
            'solicitud_cita'::TEXT AS ev_tipo,
            'Solicitud de cita'::TEXT AS ev_titulo,
            trim(pp.nombre || ' ' || pp.apellido) || ' solicitó una cita con ' ||
                trim(ppr.nombre || ' ' || ppr.apellido) AS ev_detalle,
            c.fecha_solicitud AS ev_fecha
        FROM public."Citas" c
        JOIN public."Pacientes" pa ON pa.id_paciente = c.id_paciente
        JOIN psicobloom_interno.perfiles_compat pp ON pp.id = pa.id_usuario
        JOIN public."Profesionales" pr ON pr.id_profesional = c.id_profesional
        JOIN psicobloom_interno.perfiles_compat ppr ON ppr.id = pr.id_usuario
        WHERE c.fecha_solicitud IS NOT NULL
          AND (v_tipo = 'todos' OR v_tipo = 'solicitud_cita')

        UNION ALL

        SELECT
            'auditoria'::TEXT AS ev_tipo,
            COALESCE(NULLIF(trim(a.accion), ''), 'Auditoría administrativa') AS ev_titulo,
            COALESCE(a.detalle, '') AS ev_detalle,
            a.creado_en AS ev_fecha
        FROM psicobloom_interno.auditoria_administracion a
        WHERE a.creado_en IS NOT NULL
          AND (v_tipo = 'todos' OR v_tipo = 'auditoria')
    )
    SELECT
        e.ev_tipo AS tipo,
        e.ev_titulo AS titulo,
        e.ev_detalle AS detalle,
        e.ev_fecha AS fecha,
        count(*) OVER() AS total_registros
    FROM eventos e
    ORDER BY e.ev_fecha DESC
    OFFSET v_pagina * v_tamano
    LIMIT v_tamano;
END;
$$;

-- ---------------------------------------------------------------------------
-- 3. AMPLIAR resumen_administracion() A 15 EVENTOS RECIENTES (3 PAGINAS DE 5)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.resumen_administracion()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_usuarios BIGINT := 0;
    v_prof_activos_aprobados BIGINT := 0;
    v_prof_pendientes BIGINT := 0;
    v_citas_pendientes BIGINT := 0;
    v_citas_confirmadas BIGINT := 0;
    v_citas_canceladas BIGINT := 0;
    v_citas_rechazadas BIGINT := 0;
    v_citas_finalizadas BIGINT := 0;
    v_actividad JSONB := '[]'::jsonb;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.' USING ERRCODE = '42501';
    END IF;

    SELECT
        count(*) FILTER (WHERE p.rol IN ('paciente', 'profesional')),
        count(*) FILTER (WHERE p.rol = 'profesional' AND p.aprobacion = 'aprobado' AND p.cuenta_activa = TRUE),
        count(*) FILTER (WHERE p.rol = 'profesional' AND p.aprobacion = 'pendiente' AND p.cuenta_activa = TRUE)
    INTO v_usuarios, v_prof_activos_aprobados, v_prof_pendientes
    FROM psicobloom_interno.perfiles_compat p;

    SELECT
        count(*) FILTER (WHERE c.estado = 'pendiente'),
        count(*) FILTER (WHERE c.estado = 'confirmada'),
        count(*) FILTER (WHERE c.estado = 'cancelada'),
        count(*) FILTER (WHERE c.estado = 'rechazada'),
        count(*) FILTER (WHERE c.estado = 'finalizada')
    INTO v_citas_pendientes, v_citas_confirmadas, v_citas_canceladas, v_citas_rechazadas, v_citas_finalizadas
    FROM public."Citas" c;

    SELECT COALESCE(jsonb_agg(item ORDER BY item.fecha DESC), '[]'::jsonb)
    INTO v_actividad
    FROM (
        SELECT * FROM (
            SELECT
                'nuevo_profesional'::TEXT AS tipo,
                'Nuevo profesional registrado'::TEXT AS titulo,
                trim(p.nombre || ' ' || p.apellido) || ' se registró como profesional' AS detalle,
                p.creado_en AS fecha
            FROM psicobloom_interno.perfiles_compat p
            WHERE p.rol = 'profesional' AND p.creado_en IS NOT NULL
            ORDER BY p.creado_en DESC
            LIMIT 8
        ) q1
        UNION ALL
        SELECT * FROM (
            SELECT
                'solicitud_cita'::TEXT AS tipo,
                'Solicitud de cita'::TEXT AS titulo,
                trim(pp.nombre || ' ' || pp.apellido) || ' solicitó una cita con ' || trim(ppr.nombre || ' ' || ppr.apellido) AS detalle,
                c.fecha_solicitud AS fecha
            FROM public."Citas" c
            JOIN public."Pacientes" pa ON pa.id_paciente = c.id_paciente
            JOIN psicobloom_interno.perfiles_compat pp ON pp.id = pa.id_usuario
            JOIN public."Profesionales" pr ON pr.id_profesional = c.id_profesional
            JOIN psicobloom_interno.perfiles_compat ppr ON ppr.id = pr.id_usuario
            WHERE c.fecha_solicitud IS NOT NULL
            ORDER BY c.fecha_solicitud DESC
            LIMIT 8
        ) q2
        UNION ALL
        SELECT * FROM (
            SELECT
                'auditoria'::TEXT AS tipo,
                a.accion AS titulo,
                a.detalle AS detalle,
                a.creado_en AS fecha
            FROM psicobloom_interno.auditoria_administracion a
            WHERE a.creado_en IS NOT NULL
            ORDER BY a.creado_en DESC
            LIMIT 8
        ) q3
        ORDER BY fecha DESC
        LIMIT 15
    ) item;

    RETURN jsonb_build_object(
        'usuarios_registrados', v_usuarios,
        'profesionales_activos_aprobados', v_prof_activos_aprobados,
        'profesionales_pendientes', v_prof_pendientes,
        'citas_pendientes', v_citas_pendientes,
        'citas_confirmadas', v_citas_confirmadas,
        'citas_canceladas', v_citas_canceladas,
        'citas_rechazadas', v_citas_rechazadas,
        'citas_finalizadas', v_citas_finalizadas,
        'total_citas', v_citas_pendientes + v_citas_confirmadas + v_citas_canceladas + v_citas_rechazadas + v_citas_finalizadas,
        'actividad_reciente', v_actividad
    );
END;
$$;

-- ---------------------------------------------------------------------------
-- 4. PRIVILEGIOS MINIMOS DE EJECUCION
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION
    public.actualizar_perfil_administrador(TEXT, TEXT),
    public.listar_actividad_administracion(TEXT, INTEGER, INTEGER),
    public.resumen_administracion()
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.actualizar_perfil_administrador(TEXT, TEXT),
    public.listar_actividad_administracion(TEXT, INTEGER, INTEGER),
    public.resumen_administracion()
TO authenticated;

COMMIT;
