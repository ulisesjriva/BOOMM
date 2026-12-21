-- =============================================================================
-- PsicoBloom - Migracion 45: Historial de acciones administrativas y de cuenta
-- =============================================================================
-- Incluye unicamente:
--   1. public.listar_historial_estado_cuenta_administracion (por cuenta o global
--      de desactivaciones/reactivaciones).
--   2. public.listar_acciones_administrativas_admin (historial general de todas
--      las acciones registradas en psicobloom_interno.auditoria_administracion).
-- Requisitos previos en instalaciones nuevas:
--   - public._rol_activo()
--   - psicobloom_interno.auditoria_administracion
--   - psicobloom_interno.perfiles_compat
-- =============================================================================

BEGIN;

CREATE OR REPLACE FUNCTION public.listar_historial_estado_cuenta_administracion(
    p_usuario_id UUID DEFAULT NULL,
    p_limite INTEGER DEFAULT 50
)
RETURNS TABLE(
    id_auditoria UUID,
    id_usuario_afectado UUID,
    nombre_usuario_afectado TEXT,
    correo_usuario_afectado TEXT,
    accion TEXT,
    motivo TEXT,
    detalle TEXT,
    id_administrador UUID,
    nombre_administrador TEXT,
    fecha_evento TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_limite INTEGER := GREATEST(1, LEAST(COALESCE(p_limite, 50), 200));
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.' USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        a.id_auditoria,
        a.id_objetivo AS id_usuario_afectado,
        COALESCE(NULLIF(trim(pu.nombre || ' ' || pu.apellido), ''), 'Cuenta eliminada') AS nombre_usuario_afectado,
        COALESCE(pu.correo, '') AS correo_usuario_afectado,
        a.accion,
        COALESCE(NULLIF(trim(COALESCE(a.motivo, '')), ''), a.detalle) AS motivo,
        a.detalle,
        a.id_administrador,
        COALESCE(NULLIF(trim(pa.nombre || ' ' || pa.apellido), ''), 'Administrador') AS nombre_administrador,
        a.creado_en AS fecha_evento
    FROM psicobloom_interno.auditoria_administracion a
    LEFT JOIN psicobloom_interno.perfiles_compat pu ON pu.id = a.id_objetivo
    LEFT JOIN psicobloom_interno.perfiles_compat pa ON pa.id = a.id_administrador
    WHERE a.entidad = 'Usuarios'
      AND a.accion IN ('Cuenta deshabilitada', 'Cuenta reactivada')
      AND (p_usuario_id IS NULL OR a.id_objetivo = p_usuario_id)
    ORDER BY a.creado_en DESC, a.id_auditoria DESC
    LIMIT v_limite;
END;
$$;

REVOKE ALL ON FUNCTION public.listar_historial_estado_cuenta_administracion(UUID, INTEGER)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.listar_historial_estado_cuenta_administracion(UUID, INTEGER)
    TO authenticated;

CREATE OR REPLACE FUNCTION public.listar_acciones_administrativas_admin(
    p_limite INTEGER DEFAULT 100
)
RETURNS TABLE(
    id_auditoria UUID,
    id_usuario_afectado UUID,
    nombre_usuario_afectado TEXT,
    correo_usuario_afectado TEXT,
    entidad TEXT,
    accion TEXT,
    motivo TEXT,
    detalle TEXT,
    id_administrador UUID,
    nombre_administrador TEXT,
    fecha_evento TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_limite INTEGER := GREATEST(1, LEAST(COALESCE(p_limite, 100), 200));
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.' USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        a.id_auditoria,
        a.id_objetivo AS id_usuario_afectado,
        COALESCE(NULLIF(trim(pu.nombre || ' ' || pu.apellido), ''), 'Sistema / Cuenta') AS nombre_usuario_afectado,
        COALESCE(pu.correo, '') AS correo_usuario_afectado,
        a.entidad,
        a.accion,
        COALESCE(NULLIF(trim(COALESCE(a.motivo, '')), ''), a.detalle) AS motivo,
        a.detalle,
        a.id_administrador,
        COALESCE(NULLIF(trim(pa.nombre || ' ' || pa.apellido), ''), 'Administrador') AS nombre_administrador,
        a.creado_en AS fecha_evento
    FROM psicobloom_interno.auditoria_administracion a
    LEFT JOIN psicobloom_interno.perfiles_compat pu ON pu.id = a.id_objetivo
    LEFT JOIN psicobloom_interno.perfiles_compat pa ON pa.id = a.id_administrador
    ORDER BY a.creado_en DESC, a.id_auditoria DESC
    LIMIT v_limite;
END;
$$;

REVOKE ALL ON FUNCTION public.listar_acciones_administrativas_admin(INTEGER)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.listar_acciones_administrativas_admin(INTEGER)
    TO authenticated;

NOTIFY pgrst, 'reload schema';

COMMIT;
