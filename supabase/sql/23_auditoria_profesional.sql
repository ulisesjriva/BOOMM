-- =============================================================================
-- SCRIPT 23 — HISTORIAL DE AUDITORÍA PARA PROFESIONALES (VISTA ADMIN)
-- Proyecto: PsicoBloom
-- Ejecutar en: Supabase > SQL Editor como postgres
-- Proposito: Permitir al administrador consultar el historial completo de cambios
-- realizados sobre un profesional (ediciones, aprobaciones, cambios de estado, etc.)
-- =============================================================================
BEGIN;

-- ---------------------------------------------------------------------------
-- RPC: obtener_historial_auditoria_profesional
-- Devuelve todas las entradas de auditoría relacionadas con un profesional
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.obtener_historial_auditoria_profesional(
    p_usuario_id UUID,
    p_limite INTEGER DEFAULT 50,
    p_offset INTEGER DEFAULT 0
)
RETURNS TABLE(
    id_auditoria UUID,
    id_administrador UUID,
    nombre_administrador TEXT,
    accion TEXT,
    entidad TEXT,
    id_objetivo UUID,
    detalle TEXT,
    creado_en TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    -- Validar rol de administrador activo
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.' USING ERRCODE = '42501';
    END IF;

    IF p_usuario_id IS NULL THEN
        RAISE EXCEPTION 'Selecciona un usuario válido.' USING ERRCODE = '22023';
    END IF;

    RETURN QUERY
    SELECT
        a.id_auditoria,
        a.id_administrador,
        COALESCE(
            trim(p_adm.nombre || ' ' || p_adm.apellido),
            a.id_administrador::TEXT
        ) AS nombre_administrador,
        a.accion,
        a.entidad,
        a.id_objetivo,
        a.detalle,
        a.creado_en
    FROM psicobloom_interno.auditoria_administracion a
    LEFT JOIN psicobloom_interno.perfiles_compat p_adm ON p_adm.id = a.id_administrador
    WHERE a.id_objetivo = p_usuario_id
       OR a.entidad = 'Profesionales'
    ORDER BY a.creado_en DESC
    LIMIT GREATEST(1, LEAST(p_limite, 100))
    OFFSET GREATEST(0, p_offset);
END;
$$;

-- ---------------------------------------------------------------------------
-- PRIVILEGIOS
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.obtener_historial_auditoria_profesional(UUID, INTEGER, INTEGER)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.obtener_historial_auditoria_profesional(UUID, INTEGER, INTEGER)
TO authenticated;

COMMIT;