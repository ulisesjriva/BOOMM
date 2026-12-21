-- =============================================================================
-- PsicoBloom | Control reutilizable de SOLO LECTURA (antes y después de 57+59)
-- =============================================================================
-- Uso: pegar únicamente esta consulta SELECT en el SQL Editor del proyecto a revisar.
-- - NO modifica datos ni esquema. NO ejecuta funciones de la aplicación.
-- - NO lee filas privadas de personas, citas, adelantos ni archivos.
-- - Distingue:
--     A) Dependencias directas, versiones (huella SHA-256) y permisos de 57 y 59.
--     B) Firmas exactas de catálogo de las migraciones administrativas 45 a 55.
--     C) Catálogo de Storage (no sustituye la prueba HTTP de API y expiración).
-- =============================================================================
WITH versiones(orden, nombre, firma, inicial, propuesta) AS (
    VALUES
    (1, 'Directorio (57)', 'public.resumen_disponibilidad_directorio()',
        '36c8a75abd979e3fc5a49030caa39b5f0f1fe1c27815ce239b7f18edc11ba09a',
        'b2c743d58db1717b19dda2cb90c673a55cbab657c8eee27c20d0042582346825'),
    (2, 'Horarios (14)', 'public.listar_horarios_disponibles_profesional(uuid)',
        '9a15dbb5f8fa5e7addec2cfda6cc0ac1811f0c9b2c25709e082bf1aab770f711',
        '60a4c5721b4b07acdf2634cbe372f516dcfaacd80c71d0673e292a01a3392a66'),
    (3, 'Solicitud (26)', 'public.solicitar_cita_paciente(uuid,uuid,text,boolean,text)',
        'e927d6d342db5115c4cbb96cd0307f1778616b05462f7bc2390daad9c893d249',
        NULL::text)
),
funciones AS (
    SELECT
        v.*,
        p.oid AS obj,
        encode(sha256(convert_to(btrim(replace(p.prosrc, E'\r', ''), E' \t\n'), 'UTF8')), 'hex') AS huella
    FROM versiones v
    LEFT JOIN pg_catalog.pg_proc p ON p.oid = to_regprocedure(v.firma)
),
columnas_directas(tabla, campos) AS (
    VALUES
    ('psicobloom_interno.perfiles_compat', ARRAY['id','rol','aprobacion','cuenta_activa']),
    ('public."Profesionales"', ARRAY['id_profesional','id_usuario']),
    ('public."Disponibilidad"', ARRAY['id_disponibilidad','id_profesional','fecha','hora_inicio','hora_fin','estado']),
    ('public."Citas"', ARRAY['id_disponibilidad','estado']),
    ('public."DiasNoLaborables"', ARRAY['id_profesional','fecha']),
    ('psicobloom_interno.configuracion_cobro_profesional', ARRAY['id_profesional','requiere_adelanto'])
),
ausentes_directas AS (
    SELECT c.tabla || '.' || col.campo AS campo
    FROM columnas_directas c
    CROSS JOIN LATERAL unnest(c.campos) AS col(campo)
    WHERE NOT EXISTS (
        SELECT 1
        FROM pg_catalog.pg_attribute a
        WHERE a.attrelid = to_regclass(c.tabla)
          AND a.attname = col.campo
          AND a.attnum > 0
          AND NOT a.attisdropped
    )
),
helpers_directos(orden, nombre, firma) AS (
    VALUES
    (5, 'Cuenta activa', 'public._rol_activo()'),
    (6, 'Día no laborable', 'public._es_dia_no_laborable_profesional(uuid,date)'),
    (7, 'Profesional publicable', 'public._profesional_es_publicable(uuid)')
),
firmas_admin_45_55(orden, nombre, firma) AS (
    VALUES
    (11, 'SQL 45 · Historial por cuenta', 'public.listar_historial_estado_cuenta_administracion(uuid,integer)'),
    (12, 'SQL 45 · Historial general', 'public.listar_acciones_administrativas_admin(integer)'),
    (13, 'SQL 46/48/49 · Historial paginado', 'public.listar_acciones_administrativas_paginado_admin(text,text,timestamp with time zone,timestamp with time zone,timestamp with time zone,uuid,integer)'),
    (14, 'SQL 49 · Asignar administrador', 'public.asignar_rol_administrador(uuid)'),
    (15, 'SQL 49 · Devolver rol paciente', 'public.cambiar_administrador_a_paciente(uuid)'),
    (16, 'SQL 49 · Evaluar elegibilidad', 'psicobloom_interno._evaluar_elegibilidad_asignacion_admin(text,boolean)'),
    (17, 'SQL 49 · Trigger último admin', 'psicobloom_interno._trg_proteger_ultimo_administrador()'),
    (18, 'SQL 51 · Vista previa profesional', 'public.obtener_vista_previa_profesional_admin(uuid)'),
    (19, 'SQL 53 · Estado validación demo', 'public.obtener_estado_validacion_demo()'),
    (20, 'SQL 53 · Cambiar auto-validación demo', 'public.cambiar_validacion_automatica_demo(boolean)'),
    (21, 'SQL 53 · Corregir resultado demo', 'public.corregir_resultado_validacion_automatica_admin(uuid,text,text)')
),
cols_admin_53(col) AS (
    VALUES ('estado_original'), ('decision_manual_aplicada'), ('estado_manual'), ('motivo_manual'), ('corregida_por'), ('corregida_en')
),
faltan_53 AS (
    SELECT col
    FROM cols_admin_53
    WHERE NOT EXISTS (
        SELECT 1
        FROM pg_catalog.pg_attribute a
        WHERE a.attrelid = to_regclass('psicobloom_interno.demo_solicitudes_validacion')
          AND a.attname = col
          AND a.attnum > 0
          AND NOT a.attisdropped
    )
),
controles AS (
    -- A. Dependencias directas, versiones y permisos de 57 y 59
    SELECT
        orden,
        'A. Cupos 57/59 (directo)' AS grupo,
        nombre AS comprobacion,
        CASE
            WHEN obj IS NULL THEN 'AUSENTE'
            WHEN huella = inicial THEN 'Coincide con la referencia'
            WHEN propuesta IS NOT NULL AND huella = propuesta THEN 'Coincide con la propuesta de cupos'
            ELSE 'Otra versión. Comparar antes de aplicar cambios'
        END AS resultado
    FROM funciones

    UNION ALL
    SELECT
        4,
        'A. Cupos 57/59 (directo)',
        'Dependencias de datos 57/59',
        COALESCE('Faltan ' || string_agg(campo, ', ' ORDER BY campo), 'Columnas presentes')
    FROM ausentes_directas

    UNION ALL
    SELECT
        orden,
        'A. Cupos 57/59 (directo)',
        nombre,
        CASE WHEN to_regprocedure(firma) IS NULL THEN 'AUSENTE' ELSE 'Firma presente' END
    FROM helpers_directos

    UNION ALL
    SELECT
        8,
        'A. Cupos 57/59 (directo)',
        'Permisos Directorio (57)',
        CASE
            WHEN obj IS NULL THEN 'Función ausente'
            WHEN to_regrole('anon') IS NULL OR to_regrole('authenticated') IS NULL THEN 'Faltan roles de Supabase'
            WHEN has_function_privilege(to_regrole('anon')::oid, obj, 'EXECUTE') THEN 'Revisar permiso anónimo (anon tiene EXECUTE)'
            WHEN NOT has_function_privilege(to_regrole('authenticated')::oid, obj, 'EXECUTE') THEN 'Falta permiso EXECUTE para authenticated'
            ELSE 'Permisos esperados (anon=NO, authenticated=SÍ)'
        END
    FROM funciones WHERE orden = 1

    UNION ALL
    SELECT
        9,
        'A. Cupos 57/59 (directo)',
        'Permisos Horarios (14/59)',
        CASE
            WHEN obj IS NULL THEN 'Función ausente'
            WHEN to_regrole('anon') IS NULL OR to_regrole('authenticated') IS NULL THEN 'Faltan roles de Supabase'
            WHEN has_function_privilege(to_regrole('anon')::oid, obj, 'EXECUTE') THEN 'Revisar permiso anónimo (anon tiene EXECUTE)'
            WHEN NOT has_function_privilege(to_regrole('authenticated')::oid, obj, 'EXECUTE') THEN 'Falta permiso EXECUTE para authenticated'
            ELSE 'Permisos esperados (anon=NO, authenticated=SÍ)'
        END
    FROM funciones WHERE orden = 2

    -- B. Inventario de catálogo administrativo 45 a 55 (independiente de 57/59)
    UNION ALL
    SELECT
        orden,
        'B. Admin 45-55 (inventario)',
        nombre,
        CASE WHEN to_regprocedure(firma) IS NULL THEN 'AUSENTE' ELSE 'Firma exacta presente' END
    FROM firmas_admin_45_55

    UNION ALL
    SELECT
        22,
        'B. Admin 45-55 (inventario)',
        'SQL 49 · Estructura periodos y fecha_retiro',
        CASE
            WHEN to_regclass('psicobloom_interno.periodos_administrador') IS NOT NULL
                 AND EXISTS (
                     SELECT 1 FROM pg_catalog.pg_attribute a
                     WHERE a.attrelid = to_regclass('public."Administradores"')
                       AND a.attname = 'fecha_retiro' AND a.attnum > 0 AND NOT a.attisdropped
                 )
            THEN 'Tabla periodos_administrador y columna fecha_retiro presentes'
            ELSE 'Falta periodos_administrador o Administradores.fecha_retiro'
        END

    UNION ALL
    SELECT
        23,
        'B. Admin 45-55 (inventario)',
        'SQL 53/55 · Estructura y columnas demo',
        CASE
            WHEN to_regclass('psicobloom_interno.demo_registros_senescyt') IS NULL
                 OR to_regclass('psicobloom_interno.demo_solicitudes_validacion') IS NULL
            THEN 'Faltan tablas demo'
            ELSE COALESCE(
                'Tablas presentes; faltan columnas SQL 53: ' || (SELECT string_agg(col, ', ' ORDER BY col) FROM faltan_53),
                'Tablas demo y 6 columnas de corrección SQL 53 presentes (sin leer filas)'
            )
        END

    -- C. Storage (catálogo)
    UNION ALL
    SELECT
        24,
        'C. Storage (RF-11)',
        'Catálogo Storage',
        CASE
            WHEN to_regclass('storage.objects') IS NOT NULL AND to_regclass('storage.buckets') IS NOT NULL
            THEN 'Catálogo presente. Falta probar API, permisos y expiración de enlaces'
            ELSE 'No constan ambas tablas de Storage'
        END
)
SELECT grupo, comprobacion, resultado
FROM controles
ORDER BY orden;
