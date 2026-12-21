-- =============================================================================
-- PsicoBloom - Migracion 51: Vista previa administrativa de perfil profesional
-- =============================================================================
-- Permite a un administrador activo consultar la presentacion publica de un
-- profesional aunque se encuentre pendiente, rechazado o inactivo, manteniendo
-- restringido el acceso a pacientes y profesionales (SQLSTATE 42501).
-- =============================================================================

BEGIN;

CREATE OR REPLACE FUNCTION public.obtener_vista_previa_profesional_admin(
    p_id_usuario UUID
)
RETURNS TABLE(
    id_usuario UUID,
    id_profesional UUID,
    nombre TEXT,
    apellido TEXT,
    aprobacion TEXT,
    cuenta_activa BOOLEAN,
    especialidad TEXT,
    descripcion TEXT,
    anios_experiencia INTEGER,
    modalidad TEXT,
    direccion_consultorio TEXT,
    latitud DOUBLE PRECISION,
    longitud DOUBLE PRECISION,
    foto_url TEXT,
    calificacion_promedio DOUBLE PRECISION,
    cantidad_calificaciones INTEGER
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_tiene_calificaciones BOOLEAN := to_regclass('psicobloom_interno.calificaciones_profesionales') IS NOT NULL;
    v_promedio DOUBLE PRECISION := NULL;
    v_cantidad INTEGER := 0;
    v_id_prof UUID;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere una cuenta de administrador activa.'
            USING ERRCODE = '42501';
    END IF;

    IF p_id_usuario IS NULL THEN
        RAISE EXCEPTION 'Debes indicar el profesional.'
            USING ERRCODE = '22023';
    END IF;

    SELECT pr.id_profesional
    INTO v_id_prof
    FROM public."Profesionales" pr
    WHERE pr.id_usuario = p_id_usuario
    LIMIT 1;

    IF v_id_prof IS NOT NULL AND v_tiene_calificaciones THEN
        EXECUTE '
            SELECT
                CASE WHEN count(*) > 0 THEN round(avg(cp.estrellas)::numeric, 2)::double precision ELSE NULL END,
                count(*)::integer
            FROM psicobloom_interno.calificaciones_profesionales cp
            WHERE cp.id_profesional = $1
        '
        INTO v_promedio, v_cantidad
        USING v_id_prof;
    END IF;

    RETURN QUERY
    SELECT
        p.id AS id_usuario,
        pr.id_profesional,
        p.nombre,
        p.apellido,
        p.aprobacion::TEXT,
        p.cuenta_activa,
        COALESCE(
            (
                SELECT string_agg(e.nombre, ', ' ORDER BY e.nombre)
                FROM public."ProfesionalEspecialidad" pe
                JOIN public."Especialidades" e ON e.id_especialidad = pe.id_especialidad
                WHERE pe.id_profesional = pr.id_profesional
            ),
            NULLIF(trim(d.especialidad), ''),
            'Psicología General'
        ) AS especialidad,
        pr.descripcion,
        d.anios_experiencia,
        COALESCE(pr.modalidad, 'Presencial') AS modalidad,
        pr.direccion_consultorio,
        pr.latitud::double precision,
        pr.longitud::double precision,
        d.foto_url,
        v_promedio AS calificacion_promedio,
        COALESCE(v_cantidad, 0) AS cantidad_calificaciones
    FROM psicobloom_interno.perfiles_compat p
    JOIN public."Profesionales" pr ON pr.id_usuario = p.id
    LEFT JOIN psicobloom_interno.detalle_profesional d ON d.id = pr.id_profesional
    WHERE p.id = p_id_usuario
      AND p.rol = 'profesional'
    LIMIT 1;
END;
$$;

REVOKE ALL ON FUNCTION public.obtener_vista_previa_profesional_admin(UUID)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.obtener_vista_previa_profesional_admin(UUID)
    TO authenticated;

NOTIFY pgrst, 'reload schema';

COMMIT;
