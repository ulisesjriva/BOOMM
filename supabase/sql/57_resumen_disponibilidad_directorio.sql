-- =============================================================================
-- PsicoBloom - Migracion 57: Resumen de disponibilidad real para el directorio
-- =============================================================================
-- Proposito (RF-04 / PF-03):
--   Permitir filtrar profesionales aprobados y activos por disponibilidad real
--   de turnos futuros libres (Hoy, Manana, Esta semana, Con horarios
--   disponibles), sin exponer datos privados de citas ni pacientes.
--
-- Dependencias:
--   - psicobloom_interno.perfiles_compat
--   - public."Profesionales"
--   - public."Disponibilidad"
--   - public."Citas"
--   - public._rol_activo()
--   - public._es_dia_no_laborable_profesional(UUID, DATE) (Script 14)
-- =============================================================================

BEGIN;

CREATE OR REPLACE FUNCTION public.resumen_disponibilidad_directorio()
RETURNS TABLE(
    id_profesional UUID,
    id_usuario UUID,
    tiene_horarios_disponibles BOOLEAN,
    tiene_hoy BOOLEAN,
    tiene_manana BOOLEAN,
    tiene_esta_semana BOOLEAN,
    cantidad_horarios_disponibles INTEGER,
    proximo_horario_fecha DATE,
    proximo_horario_inicio TIME WITHOUT TIME ZONE
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_ahora_ecuador TIMESTAMP WITHOUT TIME ZONE := (now() AT TIME ZONE 'America/Guayaquil');
    v_hoy_ecuador DATE := (now() AT TIME ZONE 'America/Guayaquil')::DATE;
BEGIN
    IF public._rol_activo() IS NULL THEN
        RAISE EXCEPTION 'Se requiere una cuenta activa para consultar la disponibilidad del directorio.'
            USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    WITH horarios_libres AS (
        SELECT
            d.id_profesional,
            d.fecha,
            d.hora_inicio
        FROM public."Disponibilidad" d
        JOIN public."Profesionales" pr ON pr.id_profesional = d.id_profesional
        JOIN psicobloom_interno.perfiles_compat p ON p.id = pr.id_usuario
        WHERE p.rol = 'profesional'
          AND p.aprobacion = 'aprobado'
          AND p.cuenta_activa = TRUE
          AND d.estado = 'disponible'
          AND NOT public._es_dia_no_laborable_profesional(d.id_profesional, d.fecha)
          AND (d.fecha + d.hora_inicio) > v_ahora_ecuador
          AND NOT EXISTS (
              SELECT 1
              FROM public."Citas" c
              WHERE c.id_disponibilidad = d.id_disponibilidad
                AND c.estado IN ('pendiente', 'confirmada')
          )
    ),
    agregado AS (
        SELECT
            h.id_profesional,
            COUNT(*)::INTEGER AS cantidad,
            BOOL_OR(h.fecha = v_hoy_ecuador) AS hay_hoy,
            BOOL_OR(h.fecha = v_hoy_ecuador + 1) AS hay_manana,
            BOOL_OR(h.fecha BETWEEN v_hoy_ecuador AND v_hoy_ecuador + 6) AS hay_semana,
            (ARRAY_AGG(h.fecha ORDER BY h.fecha ASC, h.hora_inicio ASC))[1] AS primera_fecha,
            (ARRAY_AGG(h.hora_inicio ORDER BY h.fecha ASC, h.hora_inicio ASC))[1] AS primera_hora
        FROM horarios_libres h
        GROUP BY h.id_profesional
    )
    SELECT
        pr.id_profesional,
        pr.id_usuario,
        COALESCE(a.cantidad, 0) > 0 AS tiene_horarios_disponibles,
        COALESCE(a.hay_hoy, FALSE) AS tiene_hoy,
        COALESCE(a.hay_manana, FALSE) AS tiene_manana,
        COALESCE(a.hay_semana, FALSE) AS tiene_esta_semana,
        COALESCE(a.cantidad, 0) AS cantidad_horarios_disponibles,
        a.primera_fecha AS proximo_horario_fecha,
        a.primera_hora AS proximo_horario_inicio
    FROM psicobloom_interno.perfiles_compat p
    JOIN public."Profesionales" pr ON pr.id_usuario = p.id
    LEFT JOIN agregado a ON a.id_profesional = pr.id_profesional
    WHERE p.rol = 'profesional'
      AND p.aprobacion = 'aprobado'
      AND p.cuenta_activa = TRUE
    ORDER BY pr.id_profesional;
END;
$$;

REVOKE ALL ON FUNCTION public.resumen_disponibilidad_directorio()
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.resumen_disponibilidad_directorio()
    TO authenticated;

COMMIT;

NOTIFY pgrst, 'reload schema';
