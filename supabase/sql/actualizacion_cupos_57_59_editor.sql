-- =============================================================================
-- PsicoBloom | Actualización revisable de cupos (secuencia 57 + 59) para SQL Editor
-- =============================================================================
-- Propósito:
--   Instalar/actualizar en UNA sola transacción atómica:
--     1) public.resumen_disponibilidad_directorio()  (origen SQL 57 + filtro >24h SQL 59)
--     2) public.listar_horarios_disponibles_profesional(UUID) (origen SQL 14 + filtro >24h SQL 59)
--
-- Garantías:
--   - NO modifica citas, usuarios, horarios, pagos ni public.solicitar_cita_paciente.
--   - NO incluye scripts de pruebas ni datos sintéticos.
--   - Valida dependencias directas y huellas SHA-256 antes de sustituir cualquier función.
--   - Si alguna función existente difiere de las versiones previstas, ABORTA sin cambios parciales.
--   - Reafirma permisos explícitos (revoca PUBLIC y anon; concede EXECUTE solo a authenticated).
--   - Recarga el esquema de PostgREST únicamente tras confirmar la transacción.
--
-- Requisitos previos recomendados:
--   1) Ejecutar en solo lectura supabase/sql/control_solo_lectura_cupos_y_admin.sql antes.
--   2) Ejecutar este archivo en UTF-8 puro.
--   3) Reejecutar control_solo_lectura_cupos_y_admin.sql después para confirmar huellas y permisos.
-- =============================================================================

BEGIN;
SET LOCAL search_path = pg_catalog, pg_temp;
SET LOCAL lock_timeout = '3s';

DO $validar$
DECLARE
    v_oid_dir oid;
    v_oid_hor oid;
    v_oid_sol oid;
    v_huella_dir text;
    v_huella_hor text;
    v_huella_sol text;
    v_faltantes text;
BEGIN
    -- 1. Verificar columnas y tablas directas requeridas por 57 y 59
    WITH columnas(tabla, campos) AS (
        VALUES
        ('psicobloom_interno.perfiles_compat', ARRAY['id','rol','aprobacion','cuenta_activa']),
        ('public."Profesionales"', ARRAY['id_profesional','id_usuario']),
        ('public."Disponibilidad"', ARRAY['id_disponibilidad','id_profesional','fecha','hora_inicio','hora_fin','estado']),
        ('public."Citas"', ARRAY['id_disponibilidad','estado']),
        ('public."DiasNoLaborables"', ARRAY['id_profesional','fecha']),
        ('psicobloom_interno.configuracion_cobro_profesional', ARRAY['id_profesional','requiere_adelanto'])
    )
    SELECT string_agg(c.tabla || '.' || col.campo, ', ' ORDER BY c.tabla, col.campo)
      INTO v_faltantes
    FROM columnas c
    CROSS JOIN LATERAL unnest(c.campos) AS col(campo)
    WHERE NOT EXISTS (
        SELECT 1
        FROM pg_catalog.pg_attribute a
        WHERE a.attrelid = to_regclass(c.tabla)
          AND a.attname = col.campo
          AND a.attnum > 0
          AND NOT a.attisdropped
    );

    IF v_faltantes IS NOT NULL THEN
        RAISE EXCEPTION 'Faltan dependencias directas de datos para 57/59: %. Operación abortada sin cambios.', v_faltantes;
    END IF;

    -- Verificar tipos exactos en configuracion_cobro_profesional (SQL 22)
    IF NOT EXISTS (
        SELECT 1 FROM pg_catalog.pg_attribute
        WHERE attrelid = to_regclass('psicobloom_interno.configuracion_cobro_profesional')
          AND attname = 'requiere_adelanto' AND atttypid = 'boolean'::regtype AND NOT attisdropped
    ) OR NOT EXISTS (
        SELECT 1 FROM pg_catalog.pg_attribute
        WHERE attrelid = to_regclass('psicobloom_interno.configuracion_cobro_profesional')
          AND attname = 'id_profesional' AND atttypid = 'uuid'::regtype AND NOT attisdropped
    ) THEN
        RAISE EXCEPTION 'Tipos inesperados en psicobloom_interno.configuracion_cobro_profesional. Revisar SQL 22 antes de continuar.';
    END IF;

    -- 2. Verificar funciones auxiliares directas
    IF to_regprocedure('public._rol_activo()') IS NULL
       OR to_regprocedure('public._es_dia_no_laborable_profesional(uuid,date)') IS NULL
       OR to_regprocedure('public._profesional_es_publicable(uuid)') IS NULL THEN
        RAISE EXCEPTION 'Faltan funciones auxiliares requeridas (_rol_activo, _es_dia_no_laborable_profesional o _profesional_es_publicable). Operación abortada.';
    END IF;

    -- 3. Verificar public.solicitar_cita_paciente (SQL 26) — NO se modifica, pero debe coincidir con la regla >24h
    v_oid_sol := to_regprocedure('public.solicitar_cita_paciente(uuid,uuid,text,boolean,text)');
    SELECT encode(sha256(convert_to(btrim(replace(p.prosrc, E'\r', ''), E' \t\n'), 'UTF8')), 'hex')
      INTO v_huella_sol
    FROM pg_catalog.pg_proc p
    WHERE p.oid = v_oid_sol;

    IF v_huella_sol IS DISTINCT FROM 'e927d6d342db5115c4cbb96cd0307f1778616b05462f7bc2390daad9c893d249' THEN
        RAISE EXCEPTION 'public.solicitar_cita_paciente(uuid,uuid,text,boolean,text) falta o difiere de la referencia SQL 26 (huella=%). Operación abortada sin cambios.', COALESCE(v_huella_sol, 'AUSENTE');
    END IF;

    -- 4. Verificar public.listar_horarios_disponibles_profesional(uuid) (SQL 14 o ya propuesta 59)
    v_oid_hor := to_regprocedure('public.listar_horarios_disponibles_profesional(uuid)');
    SELECT encode(sha256(convert_to(btrim(replace(p.prosrc, E'\r', ''), E' \t\n'), 'UTF8')), 'hex')
      INTO v_huella_hor
    FROM pg_catalog.pg_proc p
    WHERE p.oid = v_oid_hor;

    IF v_huella_hor IS NULL OR v_huella_hor NOT IN (
        '9a15dbb5f8fa5e7addec2cfda6cc0ac1811f0c9b2c25709e082bf1aab770f711', -- referencia SQL 14
        '60a4c5721b4b07acdf2634cbe372f516dcfaacd80c71d0673e292a01a3392a66'  -- propuesta cupos 59
    ) THEN
        RAISE EXCEPTION 'public.listar_horarios_disponibles_profesional(uuid) falta o tiene una versión imprevista (huella=%). Operación abortada sin cambios.', COALESCE(v_huella_hor, 'AUSENTE');
    END IF;

    -- 5. Verificar public.resumen_disponibilidad_directorio():
    --    Se admite AUSENTE (primera instalación de 57+59), referencia SQL 57 o propuesta 59.
    --    Si existe con otra huella distinta, abortar sin sobrescribir.
    v_oid_dir := to_regprocedure('public.resumen_disponibilidad_directorio()');
    IF v_oid_dir IS NOT NULL THEN
        SELECT encode(sha256(convert_to(btrim(replace(p.prosrc, E'\r', ''), E' \t\n'), 'UTF8')), 'hex')
          INTO v_huella_dir
        FROM pg_catalog.pg_proc p
        WHERE p.oid = v_oid_dir;

        IF v_huella_dir NOT IN (
            '36c8a75abd979e3fc5a49030caa39b5f0f1fe1c27815ce239b7f18edc11ba09a', -- referencia SQL 57
            'b2c743d58db1717b19dda2cb90c673a55cbab657c8eee27c20d0042582346825'  -- propuesta cupos 59
        ) THEN
            RAISE EXCEPTION 'public.resumen_disponibilidad_directorio() ya existe con una versión imprevista (huella=%). Operación abortada sin cambios.', v_huella_dir;
        END IF;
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

-- Permisos explícitos de mínimo privilegio para ambas consultas
REVOKE ALL ON FUNCTION
    public.resumen_disponibilidad_directorio(),
    public.listar_horarios_disponibles_profesional(UUID)
    FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.resumen_disponibilidad_directorio(),
    public.listar_horarios_disponibles_profesional(UUID)
    TO authenticated;

-- Comprobación final de permisos antes de confirmar la transacción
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
            RAISE EXCEPTION 'Permisos inesperados en % antes de confirmar. Operación abortada.', f;
        END IF;
    END LOOP;
END;
$permisos$;

COMMIT;

NOTIFY pgrst, 'reload schema';
