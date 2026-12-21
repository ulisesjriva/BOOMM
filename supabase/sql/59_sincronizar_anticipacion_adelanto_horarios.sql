-- =============================================================================
-- PsicoBloom - Migracion 59: Sincronizar regla de anticipacion (>24h con
--              adelanto) en resumen del directorio y horarios del paciente
-- =============================================================================
-- Propuesta incremental despues de SQL 57.
-- Referencias: SQL 57, SQL 14 y SQL 26 de BOOMM.
-- Conserva las firmas, permisos, solicitud de citas y flujo de adelantos.
-- Valida las huellas SHA-256 de las funciones vigentes antes de aplicar cambios.
-- =============================================================================

BEGIN;
SET LOCAL search_path = pg_catalog, pg_temp;
SET LOCAL lock_timeout = '3s';

DO $validar$
DECLARE
    f record;
    huella text;
BEGIN
    FOR f IN SELECT * FROM (VALUES
        ('public.resumen_disponibilidad_directorio()', '36c8a75abd979e3fc5a49030caa39b5f0f1fe1c27815ce239b7f18edc11ba09a', 'b2c743d58db1717b19dda2cb90c673a55cbab657c8eee27c20d0042582346825'),
        ('public.listar_horarios_disponibles_profesional(uuid)', '9a15dbb5f8fa5e7addec2cfda6cc0ac1811f0c9b2c25709e082bf1aab770f711', '60a4c5721b4b07acdf2634cbe372f516dcfaacd80c71d0673e292a01a3392a66'),
        ('public.solicitar_cita_paciente(uuid,uuid,text,boolean,text)', 'e927d6d342db5115c4cbb96cd0307f1778616b05462f7bc2390daad9c893d249', 'e927d6d342db5115c4cbb96cd0307f1778616b05462f7bc2390daad9c893d249')
    ) AS s(firma, referencia, ajustada)
    LOOP
        SELECT encode(sha256(convert_to(btrim(replace(p.prosrc, E'\r', ''), E' \t\n'), 'UTF8')), 'hex')
          INTO huella FROM pg_catalog.pg_proc AS p
         WHERE p.oid = to_regprocedure(f.firma);
        IF huella IS NULL OR huella NOT IN (f.referencia, f.ajustada) THEN
            RAISE EXCEPTION 'La función % falta o difiere de la referencia. Revisar la definición local antes de adaptar la propuesta.', f.firma;
        END IF;
    END LOOP;

    IF NOT EXISTS (
        SELECT 1 FROM pg_catalog.pg_attribute
        WHERE attrelid = to_regclass('psicobloom_interno.configuracion_cobro_profesional')
          AND attname = 'requiere_adelanto' AND atttypid = 'boolean'::regtype AND NOT attisdropped
    ) OR NOT EXISTS (
        SELECT 1 FROM pg_catalog.pg_attribute
        WHERE attrelid = to_regclass('psicobloom_interno.configuracion_cobro_profesional')
          AND attname = 'id_profesional' AND atttypid = 'uuid'::regtype AND NOT attisdropped
    ) THEN
        RAISE EXCEPTION 'Revisar la tabla de configuración de cobro del SQL 22.';
    END IF;
END;
$validar$;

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
          -- SQL 26 exige más de 24 h si la solicitud requiere adelanto.
          AND (
              ((d.fecha + d.hora_inicio) AT TIME ZONE 'America/Guayaquil')
                  > now() + INTERVAL '24 hours'
              OR NOT EXISTS (
                  SELECT 1
                  FROM psicobloom_interno.configuracion_cobro_profesional AS config_cobro
                  WHERE config_cobro.id_profesional = d.id_profesional
                    AND config_cobro.requiere_adelanto IS TRUE
              )
          )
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

CREATE OR REPLACE FUNCTION public.listar_horarios_disponibles_profesional(
    p_id_profesional UUID
)
RETURNS TABLE(
    id_disponibilidad UUID,
    id_profesional UUID,
    fecha DATE,
    hora_inicio TIME WITHOUT TIME ZONE,
    hora_fin TIME WITHOUT TIME ZONE,
    estado TEXT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_id_profesional UUID;
    v_ahora_ecuador TIMESTAMP WITHOUT TIME ZONE := (now() AT TIME ZONE 'America/Guayaquil');
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'paciente' THEN
        RAISE EXCEPTION 'Se requiere una cuenta de paciente activa para consultar horarios disponibles.' USING ERRCODE = '42501';
    END IF;

    IF p_id_profesional IS NULL THEN
        RAISE EXCEPTION 'Debes indicar el profesional cuyos horarios deseas consultar.' USING ERRCODE = '22023';
    END IF;

    SELECT pr.id_profesional
    INTO v_id_profesional
    FROM public."Profesionales" pr
    WHERE pr.id_profesional = p_id_profesional
       OR pr.id_usuario = p_id_profesional;

    IF v_id_profesional IS NULL OR NOT public._profesional_es_publicable(v_id_profesional) THEN
        RETURN;
    END IF;

    RETURN QUERY
    SELECT
        d.id_disponibilidad,
        d.id_profesional,
        d.fecha,
        d.hora_inicio,
        d.hora_fin,
        d.estado
    FROM public."Disponibilidad" d
    WHERE d.id_profesional = v_id_profesional
      AND d.estado = 'disponible'
      AND NOT public._es_dia_no_laborable_profesional(d.id_profesional, d.fecha)
      AND (d.fecha + d.hora_inicio) > v_ahora_ecuador
      -- SQL 26 exige más de 24 h si la solicitud requiere adelanto.
      AND (
          ((d.fecha + d.hora_inicio) AT TIME ZONE 'America/Guayaquil')
              > now() + INTERVAL '24 hours'
          OR NOT EXISTS (
              SELECT 1
              FROM psicobloom_interno.configuracion_cobro_profesional AS config_cobro
              WHERE config_cobro.id_profesional = d.id_profesional
                AND config_cobro.requiere_adelanto IS TRUE
          )
      )
      AND NOT EXISTS (
          SELECT 1
          FROM public."Citas" c
          WHERE c.id_disponibilidad = d.id_disponibilidad
            AND c.estado IN ('pendiente', 'confirmada')
      )
    ORDER BY d.fecha ASC, d.hora_inicio ASC;
END;
$$;

-- Reafirmar permisos explicitos de Scripts 14 y 57 (evita heredar GRANT a anon
-- por default privileges de Supabase al restaurar esquemas).
REVOKE ALL ON FUNCTION
    public.resumen_disponibilidad_directorio(),
    public.listar_horarios_disponibles_profesional(UUID)
    FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.resumen_disponibilidad_directorio(),
    public.listar_horarios_disponibles_profesional(UUID)
    TO authenticated;

-- Abortar si el control de acceso a cualquiera de las dos RPC difiere de la referencia.
DO $permisos$
DECLARE
    f regprocedure;
BEGIN
    FOREACH f IN ARRAY ARRAY[
        'public.resumen_disponibilidad_directorio()'::regprocedure,
        'public.listar_horarios_disponibles_profesional(uuid)'::regprocedure
    ] LOOP
        IF has_function_privilege('anon', f::oid, 'EXECUTE')
           OR NOT has_function_privilege('authenticated', f::oid, 'EXECUTE') THEN
            RAISE EXCEPTION 'Revisar permisos de % antes de aplicar la propuesta.', f;
        END IF;
    END LOOP;
END;
$permisos$;
COMMIT;

NOTIFY pgrst, 'reload schema';
