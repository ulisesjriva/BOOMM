-- =============================================================================
-- SCRIPT 21 — EDICIÓN COMPLETA DE PROFESIONAL DESDE ADMINISTRACIÓN
-- Proyecto: PsicoBloom
-- Ejecutar en: Supabase > SQL Editor como postgres
-- Proposito: Permitir al administrador editar TODOS los campos del perfil
-- profesional (especialidad, descripcion, experiencia, telefono, modalidad,
-- direccion, foto, etc.) con auditoria completa.
-- =============================================================================
BEGIN;

-- ---------------------------------------------------------------------------
-- FUNCIÓN: editar_profesional_completo_administracion
-- Actualiza todos los campos editables de un profesional desde administración
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.editar_profesional_completo_administracion(
    p_usuario_id UUID,
    p_nombre TEXT DEFAULT NULL,
    p_apellido TEXT DEFAULT NULL,
    p_especialidad_id UUID DEFAULT NULL,        -- Una especialidad principal (para compatibilidad)
    p_especialidades_ids UUID[] DEFAULT NULL,   -- Array de especialidades (nuevo: múltiples)
    p_numero_registro TEXT DEFAULT NULL,
    p_descripcion TEXT DEFAULT NULL,
    p_anios_experiencia INTEGER DEFAULT NULL,
    p_telefono_contacto TEXT DEFAULT NULL,
    p_modalidad TEXT DEFAULT NULL,              -- 'Presencial', 'Virtual', 'Híbrida'
    p_direccion_consultorio TEXT DEFAULT NULL,
    p_foto_url TEXT DEFAULT NULL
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

    v_rol public.rol_usuario;
    v_id_profesional UUID;
    v_nombre_completo TEXT;
    v_cambios TEXT[] := '{}';
BEGIN
    -- Validar rol de administrador activo
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.' USING ERRCODE = '42501';
    END IF;

    -- Validar usuario objetivo
    IF p_usuario_id IS NULL THEN
        RAISE EXCEPTION 'Selecciona un usuario válido.' USING ERRCODE = '22023';
    END IF;

    -- Obtener rol y bloquear fila para actualización
    SELECT p.rol, trim(p.nombre || ' ' || p.apellido)
    INTO v_rol, v_nombre_completo
    FROM psicobloom_interno.perfiles_compat p
    WHERE p.id = p_usuario_id
    FOR UPDATE;

    IF NOT FOUND OR v_rol = 'administrador' THEN
        RAISE EXCEPTION 'Selecciona una cuenta de paciente o profesional válida.' USING ERRCODE = '22023';
    END IF;

    -- Obtener id_profesional si es profesional
    IF v_rol = 'profesional' THEN
        SELECT pr.id_profesional
        INTO v_id_profesional
        FROM public."Profesionales" pr
        WHERE pr.id_usuario = p_usuario_id;

        IF v_id_profesional IS NULL THEN
            RAISE EXCEPTION 'No se encontró el perfil profesional asociado.' USING ERRCODE = '22023';
        END IF;
    END IF;

    -- ============================================================
    -- 1. ACTUALIZAR perfiles_compat (nombre, apellido)
    -- ============================================================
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

        v_cambios := array_append(v_cambios, 'nombre y apellido');
    END IF;

    -- ============================================================
    -- 2. ACTUALIZAR Profesionales (descripcion, modalidad, direccion)
    -- ============================================================
    IF v_rol = 'profesional' AND (v_descripcion IS NOT NULL OR v_modalidad IS NOT NULL OR v_direccion_consultorio IS NOT NULL) THEN
        -- Normalizar variante masculina y validar contra el CHECK de Profesionales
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

    -- ============================================================
    -- 3. ACTUALIZAR detalle_profesional (registro, experiencia, telefono, foto)
    -- ============================================================
    IF v_rol = 'profesional' AND (v_numero_registro IS NOT NULL OR v_anios_experiencia IS NOT NULL OR v_telefono_contacto IS NOT NULL OR v_foto_url IS NOT NULL) THEN
        -- Validar años de experiencia si se proporciona
        IF v_anios_experiencia IS NOT NULL AND (v_anios_experiencia < 0 OR v_anios_experiencia > 80) THEN
            RAISE EXCEPTION 'Años de experiencia inválidos (0-80).' USING ERRCODE = '22023';
        END IF;

        UPDATE psicobloom_interno.detalle_profesional
        SET numero_registro = COALESCE(v_numero_registro, numero_registro),
            anios_experiencia = COALESCE(v_anios_experiencia, anios_experiencia),
            telefono_contacto = COALESCE(v_telefono_contacto, telefono_contacto),
            foto_url = COALESCE(v_foto_url, foto_url)
        WHERE id = v_id_profesional;

        v_cambios := array_append(v_cambios, 'detalle profesional');
    END IF;

    -- ============================================================
    -- 4. ACTUALIZAR ESPECIALIDADES (ProfesionalEspecialidad)
    -- ============================================================
    IF v_rol = 'profesional' AND (v_especialidad_id IS NOT NULL OR v_especialidades_ids IS NOT NULL) THEN
        -- Validar que las especialidades existan y estén activas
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

        -- Eliminar especialidades actuales
        DELETE FROM public."ProfesionalEspecialidad"
        WHERE id_profesional = v_id_profesional;

        -- Insertar nuevas especialidades
        -- Prioridad: array de múltiples > especialidad única
        IF v_especialidades_ids IS NOT NULL AND array_length(v_especialidades_ids, 1) > 0 THEN
            INSERT INTO public."ProfesionalEspecialidad" (id_profesional, id_especialidad)
            SELECT v_id_profesional, unnest(v_especialidades_ids);
        ELSIF v_especialidad_id IS NOT NULL THEN
            INSERT INTO public."ProfesionalEspecialidad" (id_profesional, id_especialidad)
            VALUES (v_id_profesional, v_especialidad_id);
        END IF;

        v_cambios := array_append(v_cambios, 'especialidades');
    END IF;

    -- ============================================================
    -- 5. REGISTRAR AUDITORÍA
    -- ============================================================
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
-- PRIVILEGIOS
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.editar_profesional_completo_administracion(UUID, TEXT, TEXT, UUID, UUID[], TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.editar_profesional_completo_administracion(UUID, TEXT, TEXT, UUID, UUID[], TEXT, TEXT, INTEGER, TEXT, TEXT, TEXT, TEXT)
TO authenticated;

COMMIT;