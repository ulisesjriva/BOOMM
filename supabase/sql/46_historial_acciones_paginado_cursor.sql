-- =============================================================================
-- PsicoBloom - Migracion 46: Historial de acciones administrativas paginado
-- =============================================================================
-- Agrega:
--   1. Indices compuestos para orden estable (creado_en DESC, id_auditoria DESC)
--      y filtro por entidad en psicobloom_interno.auditoria_administracion.
--   2. RPC public.listar_acciones_administrativas_paginado_admin con:
--      - Validacion estricta de administrador activo.
--      - Busqueda por nombre o correo de la cuenta afectada sobre todo el historial.
--      - Filtro por categoria (todas, profesionales, cuentas, administradores,
--        demostracion) sin ocultar acciones desconocidas en "todas".
--      - Filtro por rango TIMESTAMPTZ [p_desde, p_hasta_exclusiva) calculado para
--        America/Guayaquil.
--      - Paginacion estable por cursor compuesto (creado_en DESC, id_auditoria DESC).
-- Conserva intactas las RPCs existentes del script 45.
-- =============================================================================

BEGIN;

CREATE INDEX IF NOT EXISTS idx_auditoria_administracion_cursor
    ON psicobloom_interno.auditoria_administracion (creado_en DESC, id_auditoria DESC);

CREATE INDEX IF NOT EXISTS idx_auditoria_administracion_entidad_cursor
    ON psicobloom_interno.auditoria_administracion (entidad, creado_en DESC, id_auditoria DESC);

CREATE OR REPLACE FUNCTION public.listar_acciones_administrativas_paginado_admin(
    p_busqueda TEXT DEFAULT NULL,
    p_categoria TEXT DEFAULT 'todas',
    p_desde TIMESTAMPTZ DEFAULT NULL,
    p_hasta_exclusiva TIMESTAMPTZ DEFAULT NULL,
    p_cursor_fecha TIMESTAMPTZ DEFAULT NULL,
    p_cursor_id UUID DEFAULT NULL,
    p_limite INTEGER DEFAULT 20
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
    v_limite INTEGER := GREATEST(1, LEAST(COALESCE(p_limite, 20), 100));
    v_categoria TEXT := lower(trim(COALESCE(p_categoria, 'todas')));
    v_busqueda TEXT := trim(COALESCE(p_busqueda, ''));
    v_busqueda_like TEXT := '';
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.' USING ERRCODE = '42501';
    END IF;

    IF v_categoria = '' THEN
        v_categoria := 'todas';
    END IF;

    IF v_categoria NOT IN ('todas', 'profesionales', 'cuentas', 'administradores', 'demostracion') THEN
        RAISE EXCEPTION 'Categoría de historial no válida.' USING ERRCODE = '22023';
    END IF;

    IF (p_cursor_fecha IS NULL) <> (p_cursor_id IS NULL) THEN
        RAISE EXCEPTION 'El cursor de paginación requiere fecha e identificador.' USING ERRCODE = '22023';
    END IF;

    IF v_busqueda <> '' THEN
        v_busqueda_like := '%' ||
            replace(
                replace(
                    replace(v_busqueda, '\', '\\'),
                    '%',
                    '\%'
                ),
                '_',
                '\_'
            ) || '%';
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
    WHERE (p_desde IS NULL OR a.creado_en >= p_desde)
      AND (p_hasta_exclusiva IS NULL OR a.creado_en < p_hasta_exclusiva)
      AND (
          v_categoria = 'todas'
          OR (v_categoria = 'profesionales' AND lower(trim(a.entidad)) = 'profesionales')
          OR (v_categoria = 'cuentas' AND lower(trim(a.entidad)) = 'usuarios')
          OR (v_categoria = 'administradores' AND lower(trim(a.entidad)) = 'administradores')
          OR (
              v_categoria = 'demostracion'
              AND lower(trim(a.entidad)) IN ('demostracionvalidacion', 'demostracion', 'validacion demostracion')
          )
      )
      AND (
          v_busqueda = ''
          OR COALESCE(trim(pu.nombre || ' ' || pu.apellido), '') ILIKE v_busqueda_like ESCAPE '\'
          OR COALESCE(pu.correo, '') ILIKE v_busqueda_like ESCAPE '\'
      )
      AND (
          p_cursor_fecha IS NULL
          OR a.creado_en < p_cursor_fecha
          OR (a.creado_en = p_cursor_fecha AND a.id_auditoria < p_cursor_id)
      )
    ORDER BY a.creado_en DESC, a.id_auditoria DESC
    LIMIT v_limite;
END;
$$;

REVOKE ALL ON FUNCTION public.listar_acciones_administrativas_paginado_admin(
    TEXT, TEXT, TIMESTAMPTZ, TIMESTAMPTZ, TIMESTAMPTZ, UUID, INTEGER
) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.listar_acciones_administrativas_paginado_admin(
    TEXT, TEXT, TIMESTAMPTZ, TIMESTAMPTZ, TIMESTAMPTZ, UUID, INTEGER
) TO authenticated;

NOTIFY pgrst, 'reload schema';

COMMIT;
