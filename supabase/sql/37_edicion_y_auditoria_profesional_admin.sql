-- =============================================================================
-- SCRIPT 37 — EDICIÓN COMPLETA, FOTO, UBICACIÓN Y AUDITORÍA DE PROFESIONALES
--             PARA EL MÓDULO ADMINISTRADOR (CONSOLIDADO)
-- Proyecto: PsicoBloom (esquemas: public y psicobloom_interno)
-- Ejecutar en: Supabase > SQL Editor como postgres
--
-- Propósito:
--   Consolidar en un único script aditivo las 4 RPC administrativas sin alterar
--   scripts previos (20..36), conservando citas, adelantos, motivos y push FCM:
--     1. public.actualizar_foto_profesional_administracion
--     2. public.actualizar_ubicacion_profesional_administracion
--     3. public.editar_profesional_completo_administracion
--     4. public.obtener_historial_auditoria_profesional
-- =============================================================================
BEGIN;

-- ---------------------------------------------------------------------------
-- 1. RPC: actualizar_foto_profesional_administracion
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.actualizar_foto_profesional_administracion(
    p_usuario_id UUID,
    p_foto_url TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_id_profesional UUID;
    v_url_limpia TEXT := NULLIF(trim(COALESCE(p_foto_url, '')), '');
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.' USING ERRCODE = '42501';
    END IF;

    IF p_usuario_id IS NULL THEN
        RAISE EXCEPTION 'Selecciona un usuario válido.' USING ERRCODE = '22023';
    END IF;

    IF v_url_limpia IS NULL THEN
        RAISE EXCEPTION 'Indica una URL de fotografía válida.' USING ERRCODE = '22023';
    END IF;

    IF NOT v_url_limpia LIKE 'https://%' THEN
        RAISE EXCEPTION 'La URL debe ser HTTPS válida.' USING ERRCODE = '22023';
    END IF;

    SELECT pr.id_profesional
    INTO v_id_profesional
    FROM public."Profesionales" pr
    WHERE pr.id_usuario = p_usuario_id;

    IF v_id_profesional IS NULL THEN
        RAISE EXCEPTION 'No se encontró el perfil profesional asociado al usuario.' USING ERRCODE = '22023';
    END IF;

    INSERT INTO psicobloom_interno.detalle_profesional (id)
    VALUES (v_id_profesional)
    ON CONFLICT (id) DO NOTHING;

    UPDATE psicobloom_interno.detalle_profesional
    SET foto_url = v_url_limpia,
        actualizado_en = now()
    WHERE id = v_id_profesional;

    INSERT INTO psicobloom_interno.auditoria_administracion (
        id_administrador, accion, entidad, id_objetivo, detalle
    )
    VALUES (
        auth.uid(),
        'Actualización de foto de profesional',
        'Profesionales',
        p_usuario_id,
        'Se actualizó la fotografía de perfil'
    );
END;
$$;

-- ---------------------------------------------------------------------------
-- 2. RPC: actualizar_ubicacion_profesional_administracion
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.actualizar_ubicacion_profesional_administracion(
    p_usuario_id UUID,
    p_direccion_consultorio TEXT DEFAULT NULL,
    p_latitud NUMERIC(10,7) DEFAULT NULL,
    p_longitud NUMERIC(10,7) DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_id_profesional UUID;
    v_direccion_limpia TEXT := NULLIF(trim(COALESCE(p_direccion_consultorio, '')), '');
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.' USING ERRCODE = '42501';
    END IF;

    IF p_usuario_id IS NULL THEN
        RAISE EXCEPTION 'Selecciona un usuario válido.' USING ERRCODE = '22023';
    END IF;

    IF (p_latitud IS NULL) <> (p_longitud IS NULL) THEN
        RAISE EXCEPTION 'Debes proporcionar latitud y longitud juntas.' USING ERRCODE = '23514';
    END IF;

    IF p_latitud IS NOT NULL AND (p_latitud < -90 OR p_latitud > 90 OR p_longitud < -180 OR p_longitud > 180) THEN
        RAISE EXCEPTION 'Las coordenadas están fuera del rango permitido.' USING ERRCODE = '23514';
    END IF;

    SELECT pr.id_profesional
    INTO v_id_profesional
    FROM public."Profesionales" pr
    WHERE pr.id_usuario = p_usuario_id;

    IF v_id_profesional IS NULL THEN
        RAISE EXCEPTION 'No se encontró el perfil profesional asociado al usuario.' USING ERRCODE = '22023';
    END IF;

    UPDATE public."Profesionales"
    SET direccion_consultorio = v_direccion_limpia,
        latitud = p_latitud,
        longitud = p_longitud
    WHERE id_profesional = v_id_profesional;

    INSERT INTO psicobloom_interno.auditoria_administracion (
        id_administrador, accion, entidad, id_objetivo, detalle
    )
    VALUES (
        auth.uid(),
        'Actualización de ubicación de profesional',
        'Profesionales',
        p_usuario_id,
        'Se actualizó dirección/coordenadas del consultorio'
    );
END;
$$;

-- ---------------------------------------------------------------------------
-- 3. RPC: editar_profesional_completo_administracion (14 parámetros)
--    Elimina cualquier sobrecarga previa de 12 parámetros para evitar ambigüedad.
-- ---------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.editar_profesional_completo_administracion(
    UUID, TEXT, TEXT, UUID, UUID[], TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT
);

CREATE OR REPLACE FUNCTION public.editar_profesional_completo_administracion(
    p_usuario_id UUID,
    p_nombre TEXT DEFAULT NULL,
    p_apellido TEXT DEFAULT NULL,
    p_especialidad_id UUID DEFAULT NULL,
    p_especialidades_ids UUID[] DEFAULT NULL,
    p_numero_registro TEXT DEFAULT NULL,
    p_descripcion TEXT DEFAULT NULL,
    p_anios_experiencia INTEGER DEFAULT NULL,
    p_telefono_contacto TEXT DEFAULT NULL,
    p_modalidad TEXT DEFAULT NULL,
    p_direccion_consultorio TEXT DEFAULT NULL,
    p_foto_url TEXT DEFAULT NULL,
    p_latitud NUMERIC(10,7) DEFAULT NULL,
    p_longitud NUMERIC(10,7) DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_nombre TEXT := NULLIF(trim(COALESCE(p_nombre, '')), '');
    v_apellido TEXT := NULLIF(trim(COALESCE(p_apellido, '')), '');
    v_especialidad_id UUID := p_especialidad_id;
    v_especialidades_ids UUID[] := p_especialidades_ids;
    v_numero_registro TEXT := NULLIF(trim(COALESCE(p_numero_registro, '')), '');
    v_descripcion TEXT := NULLIF(trim(COALESCE(p_descripcion, '')), '');
    v_anios_experiencia INTEGER := p_anios_experiencia;
    v_telefono_contacto TEXT := NULLIF(trim(COALESCE(p_telefono_contacto, '')), '');
    v_modalidad TEXT := NULLIF(trim(COALESCE(p_modalidad, '')), '');
    v_direccion_consultorio TEXT := NULLIF(trim(COALESCE(p_direccion_consultorio, '')), '');
    v_foto_url TEXT := NULLIF(trim(COALESCE(p_foto_url, '')), '');
    v_latitud NUMERIC(10,7) := p_latitud;
    v_longitud NUMERIC(10,7) := p_longitud;

    v_rol public.rol_usuario;
    v_id_profesional UUID;
    v_nombre_completo TEXT;
    v_cambios TEXT[] := '{}';
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.' USING ERRCODE = '42501';
    END IF;

    IF p_usuario_id IS NULL THEN
        RAISE EXCEPTION 'Selecciona un usuario válido.' USING ERRCODE = '22023';
    END IF;

    SELECT p.rol, trim(p.nombre || ' ' || p.apellido)
    INTO v_rol, v_nombre_completo
    FROM psicobloom_interno.perfiles_compat p
    WHERE p.id = p_usuario_id
    FOR UPDATE;

    IF NOT FOUND OR v_rol = 'administrador' THEN
        RAISE EXCEPTION 'Selecciona una cuenta de paciente o profesional válida.' USING ERRCODE = '22023';
    END IF;

    IF v_rol = 'profesional' THEN
        SELECT pr.id_profesional
        INTO v_id_profesional
        FROM public."Profesionales" pr
        WHERE pr.id_usuario = p_usuario_id;

        IF v_id_profesional IS NULL THEN
            RAISE EXCEPTION 'No se encontró el perfil profesional asociado.' USING ERRCODE = '22023';
        END IF;
    END IF;

    -- 1. Actualizar perfiles_compat
    IF v_nombre IS NOT NULL OR v_apellido IS NOT NULL THEN
        IF v_nombre IS NOT NULL AND char_length(v_nombre) < 2 THEN
            RAISE EXCEPTION 'El nombre debe tener al menos 2 caracteres.' USING ERRCODE = '22023';
        END IF;
        IF v_apellido IS NOT NULL AND char_length(v_apellido) < 2 THEN
            RAISE EXCEPTION 'El apellido debe tener al menos 2 caracteres.' USING ERRCODE = '22023';
        END IF;

        UPDATE psicobloom_interno.perfiles_compat
        SET nombre = COALESCE(v_nombre, nombre),
            apellido = COALESCE(v_apellido, apellido)
        WHERE id = p_usuario_id;

        v_cambios := array_append(v_cambios, 'nombre/apellido');
    END IF;

    -- 2. Actualizar Profesionales
    IF v_rol = 'profesional' AND (v_descripcion IS NOT NULL OR v_modalidad IS NOT NULL OR v_direccion_consultorio IS NOT NULL) THEN
        IF v_modalidad = 'Híbrido' THEN
            v_modalidad := 'Híbrida';
        END IF;
        IF v_modalidad IS NOT NULL AND v_modalidad NOT IN ('Presencial', 'Virtual', 'Híbrida') THEN
            RAISE EXCEPTION 'Modalidad inválida. Valores permitidos: Presencial, Virtual, Híbrida.' USING ERRCODE = '22023';
        END IF;

        UPDATE public."Profesionales"
        SET descripcion = COALESCE(v_descripcion, descripcion),
            modalidad = COALESCE(v_modalidad, modalidad),
            direccion_consultorio = COALESCE(v_direccion_consultorio, direccion_consultorio)
        WHERE id_profesional = v_id_profesional;

        v_cambios := array_append(v_cambios, 'perfil profesional');
    END IF;

    -- 3. Actualizar coordenadas
    IF v_rol = 'profesional' AND (v_latitud IS NOT NULL OR v_longitud IS NOT NULL) THEN
        IF (v_latitud IS NULL) <> (v_longitud IS NULL) THEN
            RAISE EXCEPTION 'Debes proporcionar latitud y longitud juntas.' USING ERRCODE = '23514';
        END IF;
        IF v_latitud IS NOT NULL AND (v_latitud < -90 OR v_latitud > 90 OR v_longitud < -180 OR v_longitud > 180) THEN
            RAISE EXCEPTION 'Las coordenadas están fuera del rango permitido.' USING ERRCODE = '23514';
        END IF;

        UPDATE public."Profesionales"
        SET latitud = v_latitud,
            longitud = v_longitud
        WHERE id_profesional = v_id_profesional;

        v_cambios := array_append(v_cambios, 'coordenadas');
    END IF;

    -- 4. Actualizar detalle_profesional
    IF v_rol = 'profesional' AND (v_numero_registro IS NOT NULL OR v_anios_experiencia IS NOT NULL OR v_telefono_contacto IS NOT NULL OR v_foto_url IS NOT NULL) THEN
        IF v_anios_experiencia IS NOT NULL AND (v_anios_experiencia < 0 OR v_anios_experiencia > 80) THEN
            RAISE EXCEPTION 'Años de experiencia inválidos (0-80).' USING ERRCODE = '22023';
        END IF;

        IF v_foto_url IS NOT NULL AND NOT v_foto_url LIKE 'https://%' THEN
            RAISE EXCEPTION 'La URL de foto debe ser HTTPS válida.' USING ERRCODE = '22023';
        END IF;

        INSERT INTO psicobloom_interno.detalle_profesional (id)
        VALUES (v_id_profesional)
        ON CONFLICT (id) DO NOTHING;

        UPDATE psicobloom_interno.detalle_profesional
        SET numero_registro = COALESCE(v_numero_registro, numero_registro),
            anios_experiencia = COALESCE(v_anios_experiencia, anios_experiencia),
            telefono_contacto = COALESCE(v_telefono_contacto, telefono_contacto),
            foto_url = COALESCE(v_foto_url, foto_url),
            actualizado_en = now()
        WHERE id = v_id_profesional;

        v_cambios := array_append(v_cambios, 'detalle profesional');
    END IF;

    -- 5. Actualizar especialidades
    IF v_rol = 'profesional' AND (v_especialidad_id IS NOT NULL OR v_especialidades_ids IS NOT NULL) THEN
        IF v_especialidad_id IS NOT NULL THEN
            IF NOT EXISTS (
                SELECT 1 FROM public."Especialidades" e
                WHERE e.id_especialidad = v_especialidad_id AND e.activa = TRUE
            ) THEN
                RAISE EXCEPTION 'La especialidad seleccionada no existe o está desactivada.' USING ERRCODE = '22023';
            END IF;
        END IF;

        IF v_especialidades_ids IS NOT NULL AND array_length(v_especialidades_ids, 1) > 0 THEN
            IF EXISTS (
                SELECT 1 FROM unnest(v_especialidades_ids) AS eid
                WHERE NOT EXISTS (
                    SELECT 1 FROM public."Especialidades" e
                    WHERE e.id_especialidad = eid AND e.activa = TRUE
                )
            ) THEN
                RAISE EXCEPTION 'Una o más especialidades no existen o están desactivadas.' USING ERRCODE = '22023';
            END IF;
        END IF;

        DELETE FROM public."ProfesionalEspecialidad"
        WHERE id_profesional = v_id_profesional;

        IF v_especialidades_ids IS NOT NULL AND array_length(v_especialidades_ids, 1) > 0 THEN
            INSERT INTO public."ProfesionalEspecialidad" (id_profesional, id_especialidad)
            SELECT DISTINCT v_id_profesional, eid
            FROM unnest(v_especialidades_ids) AS eid;
        ELSIF v_especialidad_id IS NOT NULL THEN
            INSERT INTO public."ProfesionalEspecialidad" (id_profesional, id_especialidad)
            VALUES (v_id_profesional, v_especialidad_id);
        END IF;

        v_cambios := array_append(v_cambios, 'especialidades');
    END IF;

    -- 6. Registrar auditoría
    IF array_length(v_cambios, 1) > 0 THEN
        INSERT INTO psicobloom_interno.auditoria_administracion (
            id_administrador, accion, entidad, id_objetivo, detalle
        )
        VALUES (
            auth.uid(),
            'Edición completa de profesional',
            'Profesionales',
            p_usuario_id,
            'Se actualizó ' || array_to_string(v_cambios, ', ') || ' de ' || v_nombre_completo
        );
    END IF;
END;
$$;

-- ---------------------------------------------------------------------------
-- 4. RPC: obtener_historial_auditoria_profesional
--    Filtra estrictamente por id_objetivo = p_usuario_id y solo incluye
--    cambios del perfil profesional o correcciones de datos, excluyendo
--    deshabilitaciones y reactivaciones (consultables en historial de cuenta).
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
            NULLIF(trim(p_adm.nombre || ' ' || p_adm.apellido), ''),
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
      AND (
          a.entidad = 'Profesionales'
          OR (a.entidad = 'Usuarios' AND a.accion = 'Corrección de datos')
      )
    ORDER BY a.creado_en DESC, a.id_auditoria DESC
    LIMIT GREATEST(1, LEAST(COALESCE(p_limite, 50), 100))
    OFFSET GREATEST(0, COALESCE(p_offset, 0));
END;
$$;

-- ---------------------------------------------------------------------------
-- PRIVILEGIOS
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION
    public.actualizar_foto_profesional_administracion(UUID, TEXT),
    public.actualizar_ubicacion_profesional_administracion(UUID, TEXT, NUMERIC, NUMERIC),
    public.editar_profesional_completo_administracion(UUID, TEXT, TEXT, UUID, UUID[], TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT, NUMERIC, NUMERIC),
    public.obtener_historial_auditoria_profesional(UUID, INTEGER, INTEGER)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.actualizar_foto_profesional_administracion(UUID, TEXT),
    public.actualizar_ubicacion_profesional_administracion(UUID, TEXT, NUMERIC, NUMERIC),
    public.editar_profesional_completo_administracion(UUID, TEXT, TEXT, UUID, UUID[], TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT, NUMERIC, NUMERIC),
    public.obtener_historial_auditoria_profesional(UUID, INTEGER, INTEGER)
TO authenticated;

COMMIT;
