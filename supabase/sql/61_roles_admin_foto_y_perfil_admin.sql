-- =============================================================================
-- PSICOBLOOM - 61_roles_admin_foto_y_perfil_admin.sql
-- =============================================================================
-- Propósito:
--   Asegurar de forma idempotente y 100% compatible con las firmas existentes
--   de producción (Scripts 43 y 49) que estén habilitadas:
--   1. Columnas de fotografía y retiro en public."Administradores".
--   2. public.obtener_perfil_administrador_propio() y
--      public.actualizar_foto_administrador_servidor(...) (service_role).
--   3. Protección concurrente del último administrador activo.
--   4. Gestión bidireccional de roles:
--      - public.listar_administradores_admin()
--      - public.asignar_rol_administrador(UUID)
--      - public.cambiar_administrador_a_paciente(UUID)
--
-- Conserva exactamente los mismos tipos de retorno que producción para evitar
-- errores 42P13 (cannot change return type of existing function).
-- =============================================================================

BEGIN;

CREATE SCHEMA IF NOT EXISTS psicobloom_interno;

-- ---------------------------------------------------------------------------
-- 1. COLUMNAS ADITIVAS EN public."Administradores"
-- ---------------------------------------------------------------------------
ALTER TABLE public."Administradores"
    ADD COLUMN IF NOT EXISTS foto_url TEXT NULL,
    ADD COLUMN IF NOT EXISTS foto_public_id TEXT NULL,
    ADD COLUMN IF NOT EXISTS foto_actualizada_en TIMESTAMPTZ NULL,
    ADD COLUMN IF NOT EXISTS fecha_retiro TIMESTAMPTZ NULL;

-- ---------------------------------------------------------------------------
-- 2. CONSULTA Y ACTUALIZACION DE FOTO DEL ADMINISTRADOR (FIRMA COMPATIBLE)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.obtener_perfil_administrador_propio()
RETURNS TABLE(
    id UUID,
    nombre TEXT,
    apellido TEXT,
    correo TEXT,
    rol public.rol_usuario,
    cuenta_activa BOOLEAN,
    foto_url TEXT,
    foto_public_id TEXT,
    foto_actualizada_en TIMESTAMPTZ,
    fecha_asignacion TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere una cuenta de administrador activa.'
            USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        p.id,
        p.nombre,
        p.apellido,
        p.correo,
        p.rol,
        p.cuenta_activa,
        a.foto_url,
        a.foto_public_id,
        a.foto_actualizada_en,
        a.fecha_asignacion
    FROM psicobloom_interno.perfiles_compat p
    LEFT JOIN public."Administradores" a ON a.id_usuario = p.id
    WHERE p.id = auth.uid();
END;
$$;

CREATE OR REPLACE FUNCTION public.actualizar_foto_administrador_servidor(
    p_id_usuario UUID,
    p_foto_url TEXT,
    p_foto_public_id TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_url_limpia TEXT := NULLIF(trim(COALESCE(p_foto_url, '')), '');
    v_public_id_limpio TEXT := NULLIF(trim(COALESCE(p_foto_public_id, '')), '');
    v_filas INTEGER := 0;
BEGIN
    IF p_id_usuario IS NULL THEN
        RAISE EXCEPTION 'Identificador de usuario requerido.' USING ERRCODE = '22023';
    END IF;

    UPDATE public."Administradores"
    SET foto_url = v_url_limpia,
        foto_public_id = v_public_id_limpio,
        foto_actualizada_en = CASE
            WHEN v_url_limpia IS NULL THEN NULL
            ELSE now()
        END
    WHERE id_usuario = p_id_usuario;

    GET DIAGNOSTICS v_filas = ROW_COUNT;
    IF v_filas = 0 THEN
        INSERT INTO public."Administradores" (
            id_usuario,
            fecha_asignacion,
            foto_url,
            foto_public_id,
            foto_actualizada_en
        )
        VALUES (
            p_id_usuario,
            now(),
            v_url_limpia,
            v_public_id_limpio,
            CASE WHEN v_url_limpia IS NULL THEN NULL ELSE now() END
        );
    END IF;
END;
$$;

-- ---------------------------------------------------------------------------
-- 3. PROTECCION CONCURRENTE DEL ULTIMO ADMINISTRADOR ACTIVO
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION psicobloom_interno._trg_proteger_ultimo_administrador()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_id_rol_admin UUID;
    v_admins_activos_restantes INTEGER := 0;
BEGIN
    SELECT r.id_rol
    INTO v_id_rol_admin
    FROM public."Roles" r
    WHERE r.nombre_rol = 'administrador'
    LIMIT 1;

    IF v_id_rol_admin IS NULL THEN
        RETURN COALESCE(NEW, OLD);
    END IF;

    IF TG_TABLE_NAME = 'Administradores' THEN
        IF TG_OP = 'DELETE'
           OR (TG_OP = 'UPDATE' AND (NEW.id_usuario IS DISTINCT FROM OLD.id_usuario OR NEW.fecha_retiro IS NOT NULL)) THEN
            PERFORM pg_advisory_xact_lock(hashtext('psicobloom_ultimo_admin'));
            SELECT count(*)
            INTO v_admins_activos_restantes
            FROM public."Usuarios" u
            JOIN public."Administradores" a ON a.id_usuario = u.id_usuario
            WHERE u.id_rol = v_id_rol_admin
              AND u.activo = TRUE
              AND a.fecha_retiro IS NULL
              AND a.id_usuario <> OLD.id_usuario;

            IF v_admins_activos_restantes < 1 THEN
                RAISE EXCEPTION 'No se puede retirar ni eliminar al último administrador activo del sistema.'
                    USING ERRCODE = '42501';
            END IF;
        END IF;
        RETURN COALESCE(NEW, OLD);
    END IF;

    IF TG_TABLE_NAME = 'Usuarios' THEN
        IF OLD.id_rol = v_id_rol_admin AND OLD.activo = TRUE THEN
            IF TG_OP = 'DELETE'
               OR NEW.activo IS DISTINCT FROM TRUE
               OR NEW.id_rol IS DISTINCT FROM v_id_rol_admin THEN
                PERFORM pg_advisory_xact_lock(hashtext('psicobloom_ultimo_admin'));
                SELECT count(*)
                INTO v_admins_activos_restantes
                FROM public."Usuarios" u
                JOIN public."Administradores" a ON a.id_usuario = u.id_usuario
                WHERE u.id_rol = v_id_rol_admin
                  AND u.activo = TRUE
                  AND a.fecha_retiro IS NULL
                  AND u.id_usuario <> OLD.id_usuario;

                IF v_admins_activos_restantes < 1 THEN
                    RAISE EXCEPTION 'No se puede desactivar ni cambiar el rol del último administrador activo del sistema.'
                        USING ERRCODE = '42501';
                END IF;
            END IF;
        END IF;
        RETURN COALESCE(NEW, OLD);
    END IF;

    RETURN COALESCE(NEW, OLD);
END;
$$;

DROP TRIGGER IF EXISTS trg_proteger_ultimo_administrador_tabla ON public."Administradores";
CREATE TRIGGER trg_proteger_ultimo_administrador_tabla
    BEFORE UPDATE OR DELETE ON public."Administradores"
    FOR EACH ROW
    EXECUTE FUNCTION psicobloom_interno._trg_proteger_ultimo_administrador();

DROP TRIGGER IF EXISTS trg_proteger_ultimo_administrador_usuarios ON public."Usuarios";
CREATE TRIGGER trg_proteger_ultimo_administrador_usuarios
    BEFORE UPDATE OR DELETE ON public."Usuarios"
    FOR EACH ROW
    EXECUTE FUNCTION psicobloom_interno._trg_proteger_ultimo_administrador();

-- ---------------------------------------------------------------------------
-- 4. GESTION BIDIRECCIONAL DE ROLES ADMIN <-> PACIENTE (FIRMA COMPATIBLE)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.listar_administradores_admin()
RETURNS TABLE(
    id_usuario UUID,
    nombre_completo TEXT,
    correo TEXT,
    cuenta_activa BOOLEAN,
    fecha_asignacion TIMESTAMPTZ,
    foto_url TEXT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere una cuenta de administrador activa.'
            USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        p.id AS id_usuario,
        trim(COALESCE(p.nombre, '') || ' ' || COALESCE(p.apellido, '')) AS nombre_completo,
        p.correo,
        p.cuenta_activa,
        a.fecha_asignacion,
        a.foto_url
    FROM psicobloom_interno.perfiles_compat p
    LEFT JOIN public."Administradores" a ON a.id_usuario = p.id
    WHERE p.rol = 'administrador'
      AND (a.fecha_retiro IS NULL OR a.id_usuario IS NULL)
    ORDER BY p.cuenta_activa DESC, a.fecha_asignacion ASC NULLS LAST, p.nombre ASC;
END;
$$;

CREATE OR REPLACE FUNCTION public.asignar_rol_administrador(
    p_id_usuario UUID
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_id_rol_admin UUID;
    v_id_rol_paciente UUID;
    v_id_rol_profesional UUID;
    v_rol_previo TEXT;
    v_usuario RECORD;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere una cuenta de administrador activa.'
            USING ERRCODE = '42501';
    END IF;

    IF p_id_usuario IS NULL THEN
        RAISE EXCEPTION 'Debes seleccionar una cuenta válida.' USING ERRCODE = '22023';
    END IF;

    PERFORM pg_advisory_xact_lock(hashtext('psicobloom_ultimo_admin'));

    SELECT r.id_rol INTO v_id_rol_admin
    FROM public."Roles" r WHERE r.nombre_rol = 'administrador' LIMIT 1;

    SELECT r.id_rol INTO v_id_rol_paciente
    FROM public."Roles" r WHERE r.nombre_rol = 'paciente' LIMIT 1;

    SELECT r.id_rol INTO v_id_rol_profesional
    FROM public."Roles" r WHERE r.nombre_rol = 'profesional' LIMIT 1;

    SELECT u.id_usuario, u.id_rol, u.activo, u.nombre, u.apellido, u.correo
    INTO v_usuario
    FROM public."Usuarios" u
    WHERE u.id_usuario = p_id_usuario
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No se encontró la cuenta indicada.' USING ERRCODE = '22023';
    END IF;

    IF v_usuario.activo IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION 'Solo se puede promover a cuentas activas.' USING ERRCODE = '22023';
    END IF;

    IF v_usuario.id_rol = v_id_rol_admin THEN
        RAISE EXCEPTION 'Esta cuenta ya tiene el rol de administrador.' USING ERRCODE = '22023';
    END IF;

    IF v_usuario.id_rol IS DISTINCT FROM v_id_rol_paciente
       AND v_usuario.id_rol IS DISTINCT FROM v_id_rol_profesional THEN
        RAISE EXCEPTION 'Solo las cuentas activas de paciente o profesional pueden ascender a administrador.'
            USING ERRCODE = '22023';
    END IF;

    v_rol_previo := CASE
        WHEN v_usuario.id_rol = v_id_rol_profesional THEN 'profesional'
        ELSE 'paciente'
    END;

    UPDATE public."Usuarios"
    SET id_rol = v_id_rol_admin
    WHERE id_usuario = p_id_usuario;

    INSERT INTO public."Administradores" (id_usuario, fecha_asignacion, fecha_retiro)
    VALUES (p_id_usuario, now(), NULL)
    ON CONFLICT (id_usuario) DO UPDATE
    SET fecha_asignacion = now(),
        fecha_retiro = NULL;

    INSERT INTO psicobloom_interno.auditoria_administracion (
        id_administrador, accion, entidad, id_objetivo, detalle
    )
    VALUES (
        auth.uid(),
        'Rol administrador asignado',
        'Usuarios',
        p_id_usuario,
        'Ascendió a administrador a ' || trim(COALESCE(v_usuario.nombre, '') || ' ' || COALESCE(v_usuario.apellido, '')) || ' (rol previo: ' || v_rol_previo || ')'
    );

    RETURN jsonb_build_object(
        'ok', TRUE,
        'id_usuario', p_id_usuario,
        'rol', 'administrador',
        'rol_previo', v_rol_previo
    );
END;
$$;

CREATE OR REPLACE FUNCTION public.cambiar_administrador_a_paciente(
    p_id_usuario UUID
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_id_rol_admin UUID;
    v_id_rol_paciente UUID;
    v_usuario RECORD;
    v_admins_restantes INTEGER := 0;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere una cuenta de administrador activa.'
            USING ERRCODE = '42501';
    END IF;

    IF p_id_usuario IS NULL THEN
        RAISE EXCEPTION 'Debes seleccionar un administrador válido.' USING ERRCODE = '22023';
    END IF;

    IF p_id_usuario = auth.uid() THEN
        RAISE EXCEPTION 'Por seguridad no puedes cambiar tu propio rol de administrador.'
            USING ERRCODE = '42501';
    END IF;

    PERFORM pg_advisory_xact_lock(hashtext('psicobloom_ultimo_admin'));

    SELECT r.id_rol INTO v_id_rol_admin
    FROM public."Roles" r WHERE r.nombre_rol = 'administrador' LIMIT 1;

    SELECT r.id_rol INTO v_id_rol_paciente
    FROM public."Roles" r WHERE r.nombre_rol = 'paciente' LIMIT 1;

    SELECT u.id_usuario, u.id_rol, u.activo, u.nombre, u.apellido
    INTO v_usuario
    FROM public."Usuarios" u
    WHERE u.id_usuario = p_id_usuario
    FOR UPDATE;

    IF NOT FOUND OR v_usuario.id_rol IS DISTINCT FROM v_id_rol_admin THEN
        RAISE EXCEPTION 'La cuenta indicada no es un administrador activo.'
            USING ERRCODE = '22023';
    END IF;

    SELECT count(*)
    INTO v_admins_restantes
    FROM public."Usuarios" u
    JOIN public."Administradores" a ON a.id_usuario = u.id_usuario
    WHERE u.id_rol = v_id_rol_admin
      AND u.activo = TRUE
      AND a.fecha_retiro IS NULL
      AND u.id_usuario <> p_id_usuario;

    IF v_admins_restantes < 1 THEN
        RAISE EXCEPTION 'Debe permanecer al menos un administrador activo en el sistema.'
            USING ERRCODE = '42501';
    END IF;

    UPDATE public."Administradores"
    SET fecha_retiro = now()
    WHERE id_usuario = p_id_usuario;

    UPDATE public."Usuarios"
    SET id_rol = v_id_rol_paciente
    WHERE id_usuario = p_id_usuario;

    INSERT INTO public."Pacientes" (id_usuario)
    VALUES (p_id_usuario)
    ON CONFLICT (id_usuario) DO NOTHING;

    INSERT INTO psicobloom_interno.auditoria_administracion (
        id_administrador, accion, entidad, id_objetivo, detalle
    )
    VALUES (
        auth.uid(),
        'Administrador cambiado a paciente',
        'Usuarios',
        p_id_usuario,
        'Cambió a rol paciente a ' || trim(COALESCE(v_usuario.nombre, '') || ' ' || COALESCE(v_usuario.apellido, ''))
    );

    RETURN jsonb_build_object(
        'ok', TRUE,
        'id_usuario', p_id_usuario,
        'rol', 'paciente'
    );
END;
$$;

-- ---------------------------------------------------------------------------
-- 5. PRIVILEGIOS MINIMOS
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION
    public.obtener_perfil_administrador_propio(),
    public.listar_administradores_admin(),
    public.asignar_rol_administrador(UUID),
    public.cambiar_administrador_a_paciente(UUID),
    public.actualizar_foto_administrador_servidor(UUID, TEXT, TEXT)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.obtener_perfil_administrador_propio(),
    public.listar_administradores_admin(),
    public.asignar_rol_administrador(UUID),
    public.cambiar_administrador_a_paciente(UUID)
TO authenticated;

GRANT EXECUTE ON FUNCTION
    public.actualizar_foto_administrador_servidor(UUID, TEXT, TEXT)
TO service_role;

COMMIT;
