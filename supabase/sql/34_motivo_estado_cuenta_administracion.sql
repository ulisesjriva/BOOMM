-- =============================================================================
-- SCRIPT 34 — PERSISTENCIA DEL MOTIVO AL DESACTIVAR O REACTIVAR CUENTAS
-- Proyecto: PsicoBloom (esquemas: public y psicobloom_interno)
-- Ejecutar en: Supabase > SQL Editor como postgres
--
-- Proposito:
--   1. Guardar el motivo escrito por el administrador en public."Usuarios"
--      (columnas motivo_estado_cuenta y motivo_estado_actualizado_en) y en
--      psicobloom_interno.auditoria_administracion (columna motivo y detalle).
--   2. Exponer motivo_estado_cuenta en listar_usuarios_administracion y
--      listar_profesionales_administracion para mostrarlo en el panel admin.
--   3. Conservar todas las reglas de seguridad existentes (rol administrador
--      activo, proteccion al ultimo administrador, sin mezclar aprobacion).
-- =============================================================================
BEGIN;

-- ---------------------------------------------------------------------------
-- 1. COLUMNAS ADITIVAS EN public."Usuarios" Y auditoria_administracion
-- ---------------------------------------------------------------------------
ALTER TABLE public."Usuarios"
    ADD COLUMN IF NOT EXISTS motivo_estado_cuenta TEXT NULL,
    ADD COLUMN IF NOT EXISTS motivo_estado_actualizado_en TIMESTAMPTZ NULL;

ALTER TABLE psicobloom_interno.auditoria_administracion
    ADD COLUMN IF NOT EXISTS motivo TEXT NULL;

-- ---------------------------------------------------------------------------
-- 2. ACTUALIZAR cambiar_estado_cuenta PARA PERSISTIR EL MOTIVO REAL
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.cambiar_estado_cuenta(
    p_usuario_id UUID,
    p_activo BOOLEAN,
    p_motivo TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_estado_anterior BOOLEAN;
    v_rol_destino public.rol_usuario;
    v_nombre_completo TEXT;
    v_admins_activos INTEGER;
    v_motivo TEXT := trim(COALESCE(p_motivo, ''));
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.' USING ERRCODE = '42501';
    END IF;

    IF p_usuario_id IS NULL OR p_activo IS NULL OR
       char_length(v_motivo) < 5 THEN
        RAISE EXCEPTION 'Indica usuario, estado y motivo de al menos 5 caracteres.'
            USING ERRCODE = '22023';
    END IF;

    IF p_usuario_id = auth.uid() THEN
        RAISE EXCEPTION 'No puedes desactivar o cambiar tu propia cuenta.'
            USING ERRCODE = '42501';
    END IF;

    SELECT p.cuenta_activa, p.rol, trim(p.nombre || ' ' || p.apellido)
    INTO v_estado_anterior, v_rol_destino, v_nombre_completo
    FROM psicobloom_interno.perfiles_compat p
    WHERE p.id = p_usuario_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No se encontró la cuenta seleccionada.' USING ERRCODE = '22023';
    END IF;

    IF v_rol_destino = 'administrador' AND p_activo = FALSE THEN
        PERFORM pg_advisory_xact_lock(hashtext('psicobloom_ultimo_admin'));

        SELECT count(*)
        INTO v_admins_activos
        FROM psicobloom_interno.perfiles_compat p
        WHERE p.rol = 'administrador'
          AND p.cuenta_activa = TRUE;

        IF v_admins_activos <= 1 THEN
            RAISE EXCEPTION 'No se puede desactivar al último administrador activo del sistema.'
                USING ERRCODE = '42501';
        END IF;
    END IF;

    IF v_estado_anterior = p_activo THEN
        RAISE EXCEPTION 'La cuenta ya tiene ese estado.' USING ERRCODE = '22023';
    END IF;

    -- Actualiza cuenta_activa sin alterar aprobacion profesional.
    UPDATE psicobloom_interno.perfiles_compat
    SET cuenta_activa = p_activo
    WHERE id = p_usuario_id;

    -- Guarda el ultimo motivo administrativo directamente en public."Usuarios".
    UPDATE public."Usuarios"
    SET motivo_estado_cuenta = v_motivo,
        motivo_estado_actualizado_en = now()
    WHERE id_usuario = p_usuario_id;

    -- Guarda el historial completo con el motivo exacto en auditoria interna.
    INSERT INTO psicobloom_interno.auditoria_administracion (
        id_administrador, accion, entidad, id_objetivo, detalle, motivo
    )
    VALUES (
        auth.uid(),
        CASE WHEN p_activo THEN 'Cuenta reactivada' ELSE 'Cuenta deshabilitada' END,
        'Usuarios',
        p_usuario_id,
        CASE WHEN p_activo
            THEN 'Se reactivó la cuenta de ' || v_nombre_completo || '. Motivo: ' || v_motivo
            ELSE 'Se deshabilitó la cuenta de ' || v_nombre_completo || '. Motivo: ' || v_motivo
        END,
        v_motivo
    );
END;
$$;

-- ---------------------------------------------------------------------------
-- 3. EXPONER motivo_estado_cuenta EN LISTADOS ADMINISTRATIVOS
-- ---------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.listar_usuarios_administracion(TEXT, TEXT, INTEGER, INTEGER);

CREATE FUNCTION public.listar_usuarios_administracion(
    p_busqueda TEXT DEFAULT NULL,
    p_rol TEXT DEFAULT 'todos',
    p_pagina INTEGER DEFAULT 0,
    p_tamano INTEGER DEFAULT 20
)
RETURNS TABLE(
    id UUID,
    nombre TEXT,
    apellido TEXT,
    correo TEXT,
    rol TEXT,
    cuenta_activa BOOLEAN,
    aprobacion TEXT,
    foto_url TEXT,
    motivo_estado_cuenta TEXT,
    creado_en TIMESTAMPTZ,
    total_registros BIGINT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_busqueda TEXT := NULLIF(lower(trim(COALESCE(p_busqueda, ''))), '');
    v_rol TEXT := lower(trim(COALESCE(p_rol, 'todos')));
    v_pagina INTEGER := GREATEST(0, COALESCE(p_pagina, 0));
    v_tamano INTEGER := GREATEST(1, LEAST(COALESCE(p_tamano, 20), 50));
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.' USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        p.id,
        p.nombre,
        p.apellido,
        p.correo,
        p.rol::TEXT,
        p.cuenta_activa,
        p.aprobacion::TEXT,
        d.foto_url,
        u.motivo_estado_cuenta,
        p.creado_en,
        count(*) OVER() AS total_registros
    FROM psicobloom_interno.perfiles_compat p
    LEFT JOIN public."Usuarios" u ON u.id_usuario = p.id
    LEFT JOIN public."Profesionales" pr ON pr.id_usuario = p.id
    LEFT JOIN psicobloom_interno.detalle_profesional d ON d.id = pr.id_profesional
    WHERE (
        (v_rol = 'todos' AND p.rol IN ('paciente', 'profesional'))
        OR (v_rol IN ('paciente', 'profesional') AND p.rol::TEXT = v_rol)
    )
      AND (
        v_busqueda IS NULL
        OR lower(p.nombre || ' ' || p.apellido) LIKE '%' || v_busqueda || '%'
        OR lower(p.correo) LIKE '%' || v_busqueda || '%'
      )
    ORDER BY p.creado_en DESC NULLS LAST, p.nombre, p.apellido
    OFFSET v_pagina * v_tamano
    LIMIT v_tamano;
END;
$$;

DROP FUNCTION IF EXISTS public.listar_profesionales_administracion(TEXT);

CREATE FUNCTION public.listar_profesionales_administracion(
    p_estado TEXT DEFAULT 'todos'
)
RETURNS TABLE(
    id_usuario UUID,
    id_profesional UUID,
    nombre TEXT,
    apellido TEXT,
    correo TEXT,
    aprobacion TEXT,
    cuenta_activa BOOLEAN,
    especialidad TEXT,
    numero_registro TEXT,
    descripcion TEXT,
    anios_experiencia INTEGER,
    telefono_contacto TEXT,
    modalidad TEXT,
    direccion_consultorio TEXT,
    foto_url TEXT,
    motivo_rechazo TEXT,
    motivo_estado_cuenta TEXT,
    creado_en TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_estado TEXT := lower(trim(COALESCE(p_estado, 'todos')));
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.' USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        p.id AS id_usuario,
        pr.id_profesional,
        p.nombre,
        p.apellido,
        p.correo,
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
        d.numero_registro,
        pr.descripcion,
        d.anios_experiencia,
        d.telefono_contacto,
        COALESCE(pr.modalidad, 'Presencial') AS modalidad,
        pr.direccion_consultorio,
        d.foto_url,
        CASE WHEN p.aprobacion = 'rechazado' THEN rev.motivo_rechazo END AS motivo_rechazo,
        u.motivo_estado_cuenta,
        p.creado_en
    FROM psicobloom_interno.perfiles_compat p
    JOIN public."Profesionales" pr ON pr.id_usuario = p.id
    LEFT JOIN public."Usuarios" u ON u.id_usuario = p.id
    LEFT JOIN psicobloom_interno.detalle_profesional d ON d.id = pr.id_profesional
    LEFT JOIN psicobloom_interno.revisiones_profesionales rev ON rev.id = p.id
    WHERE p.rol = 'profesional'
      AND (
        v_estado = 'todos'
        OR (v_estado = 'deshabilitado' AND p.cuenta_activa = FALSE)
        OR (v_estado IN ('pendiente', 'aprobado', 'rechazado')
            AND p.aprobacion::TEXT = v_estado
            AND p.cuenta_activa = TRUE)
      )
    ORDER BY
        CASE WHEN p.aprobacion = 'pendiente' AND p.cuenta_activa THEN 0 ELSE 1 END,
        p.creado_en DESC NULLS LAST;
END;
$$;

-- ---------------------------------------------------------------------------
-- 4. PRIVILEGIOS MINIMOS DE EJECUCION
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION
    public.cambiar_estado_cuenta(UUID, BOOLEAN, TEXT),
    public.listar_usuarios_administracion(TEXT, TEXT, INTEGER, INTEGER),
    public.listar_profesionales_administracion(TEXT)
    FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.cambiar_estado_cuenta(UUID, BOOLEAN, TEXT),
    public.listar_usuarios_administracion(TEXT, TEXT, INTEGER, INTEGER),
    public.listar_profesionales_administracion(TEXT)
    TO authenticated;

COMMIT;
