-- =============================================================================
-- SCRIPT 43 — MENU/PERFIL ADMIN, ASIGNACION DE ADMINISTRADORES Y DEMOSTRACION
-- Proyecto: PsicoBloom (esquemas: public y psicobloom_interno)
-- Ejecutar en: Supabase > SQL Editor como postgres (despues de 39 y 41)
--
-- Proposito:
--   1. Agregar columnas de fotografia a public."Administradores" y RPCs propias
--      de consulta y actualizacion para el perfil del administrador.
--   2. Proteger al ultimo administrador activo ante cualquier UPDATE/DELETE
--      en public."Usuarios" o DELETE en public."Administradores", incluso ante
--      operaciones simultaneas.
--   3. Permitir buscar cuentas nuevas de paciente (activas, correo verificado,
--      sin historial ni actividad relacionada) por correo exacto y asignarles el
--      rol administrador con auditoria obligatoria.
--   4. Incorporar tablas internas separadas y RPCs exclusivas de administrador
--      para la demostracion de validacion automatica (4 casos ficticios), sin
--      tocar cuentas ni profesionales reales.
-- =============================================================================
BEGIN;

CREATE SCHEMA IF NOT EXISTS psicobloom_interno;

-- ---------------------------------------------------------------------------
-- 1. FOTOGRAFIA Y PERFIL DEL ADMINISTRADOR
-- ---------------------------------------------------------------------------
ALTER TABLE public."Administradores"
    ADD COLUMN IF NOT EXISTS foto_url TEXT NULL,
    ADD COLUMN IF NOT EXISTS foto_public_id TEXT NULL,
    ADD COLUMN IF NOT EXISTS foto_actualizada_en TIMESTAMPTZ NULL;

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

REVOKE ALL ON FUNCTION public.obtener_perfil_administrador_propio() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.obtener_perfil_administrador_propio() TO authenticated;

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
    v_filas INTEGER := 0;
BEGIN
    IF p_id_usuario IS NULL THEN
        RAISE EXCEPTION 'Identificador de usuario requerido.' USING ERRCODE = '22023';
    END IF;

    UPDATE public."Administradores"
    SET foto_url = NULLIF(trim(COALESCE(p_foto_url, '')), ''),
        foto_public_id = NULLIF(trim(COALESCE(p_foto_public_id, '')), ''),
        foto_actualizada_en = CASE
            WHEN NULLIF(trim(COALESCE(p_foto_url, '')), '') IS NULL THEN NULL
            ELSE now()
        END
    WHERE id_usuario = p_id_usuario;

    GET DIAGNOSTICS v_filas = ROW_COUNT;
    IF v_filas <> 1 THEN
        RAISE EXCEPTION 'No se encontro el registro de administrador indicado.'
            USING ERRCODE = '22023';
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.actualizar_foto_administrador_servidor(UUID, TEXT, TEXT)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.actualizar_foto_administrador_servidor(UUID, TEXT, TEXT)
    TO service_role;

-- ---------------------------------------------------------------------------
-- 2. PROTECCION CONCURRENTE DEL ULTIMO ADMINISTRADOR ACTIVO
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
        IF TG_OP = 'DELETE' OR (TG_OP = 'UPDATE' AND NEW.id_usuario IS DISTINCT FROM OLD.id_usuario) THEN
            PERFORM pg_advisory_xact_lock(hashtext('psicobloom_ultimo_admin'));
            SELECT count(*)
            INTO v_admins_activos_restantes
            FROM public."Usuarios" u
            JOIN public."Administradores" a ON a.id_usuario = u.id_usuario
            WHERE u.id_rol = v_id_rol_admin
              AND u.activo = TRUE
              AND a.id_usuario <> OLD.id_usuario;

            IF v_admins_activos_restantes < 1 THEN
                RAISE EXCEPTION 'No se puede eliminar ni reasignar al último administrador activo del sistema.'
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
                  AND u.id_usuario <> OLD.id_usuario;

                IF v_admins_activos_restantes < 1 THEN
                    RAISE EXCEPTION 'No se puede desactivar, retirar o eliminar al último administrador activo del sistema.'
                        USING ERRCODE = '42501';
                END IF;
            END IF;
        END IF;
    END IF;

    RETURN COALESCE(NEW, OLD);
END;
$$;

DROP TRIGGER IF EXISTS trg_proteger_ultimo_admin_usuarios ON public."Usuarios";
CREATE TRIGGER trg_proteger_ultimo_admin_usuarios
    BEFORE UPDATE OR DELETE ON public."Usuarios"
    FOR EACH ROW
    EXECUTE FUNCTION psicobloom_interno._trg_proteger_ultimo_administrador();

DROP TRIGGER IF EXISTS trg_proteger_ultimo_admin_tabla ON public."Administradores";
CREATE TRIGGER trg_proteger_ultimo_admin_tabla
    BEFORE UPDATE OR DELETE ON public."Administradores"
    FOR EACH ROW
    EXECUTE FUNCTION psicobloom_interno._trg_proteger_ultimo_administrador();

-- ---------------------------------------------------------------------------
-- 3. GESTION DE ADMINISTRADORES: BUSQUEDA, LISTADO Y ASIGNACION SEGURA
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION psicobloom_interno._evaluar_elegibilidad_asignacion_admin(
    p_correo_o_id TEXT,
    p_por_id BOOLEAN DEFAULT FALSE
)
RETURNS TABLE(
    encontrado BOOLEAN,
    id_usuario UUID,
    nombre_completo TEXT,
    correo TEXT,
    rol TEXT,
    cuenta_activa BOOLEAN,
    correo_verificado BOOLEAN,
    es_elegible BOOLEAN,
    motivo_no_elegible TEXT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_usuario RECORD;
    v_tiene_profesional BOOLEAN := FALSE;
    v_tiene_admin BOOLEAN := FALSE;
    v_tiene_actividad BOOLEAN := FALSE;
    v_motivo TEXT := NULL;
BEGIN
    SELECT
        u.id_usuario,
        trim(u.nombres || ' ' || u.apellidos) AS nombre_completo,
        u.correo,
        r.nombre_rol AS rol,
        u.activo AS cuenta_activa,
        (au.email_confirmed_at IS NOT NULL) AS correo_verificado,
        pa.id_paciente
    INTO v_usuario
    FROM public."Usuarios" u
    JOIN public."Roles" r ON r.id_rol = u.id_rol
    JOIN auth.users au ON au.id = u.id_usuario
    LEFT JOIN public."Pacientes" pa ON pa.id_usuario = u.id_usuario
    WHERE (
        (p_por_id AND u.id_usuario::text = trim(COALESCE(p_correo_o_id, '')))
        OR
        (NOT p_por_id AND lower(trim(u.correo)) = lower(trim(COALESCE(p_correo_o_id, ''))))
    )
    LIMIT 1;

    IF NOT FOUND THEN
        RETURN QUERY SELECT
            FALSE, NULL::UUID, NULL::TEXT, NULL::TEXT, NULL::TEXT,
            FALSE, FALSE, FALSE,
            'No existe una cuenta registrada con ese correo electrónico.';
        RETURN;
    END IF;

    SELECT EXISTS(
        SELECT 1 FROM public."Profesionales" pr WHERE pr.id_usuario = v_usuario.id_usuario
    ) INTO v_tiene_profesional;

    SELECT EXISTS(
        SELECT 1 FROM public."Administradores" ad WHERE ad.id_usuario = v_usuario.id_usuario
    ) INTO v_tiene_admin;

    IF v_usuario.id_paciente IS NOT NULL THEN
        SELECT EXISTS(
            SELECT 1 FROM public."Citas" c WHERE c.id_paciente = v_usuario.id_paciente
        ) INTO v_tiene_actividad;

        IF NOT v_tiene_actividad AND to_regclass('psicobloom_interno.favoritos_paciente') IS NOT NULL THEN
            EXECUTE 'SELECT EXISTS(SELECT 1 FROM psicobloom_interno.favoritos_paciente f WHERE f.id_paciente = $1)'
            INTO v_tiene_actividad USING v_usuario.id_paciente;
        END IF;

        IF NOT v_tiene_actividad AND to_regclass('psicobloom_interno.calificaciones_profesionales') IS NOT NULL THEN
            EXECUTE 'SELECT EXISTS(SELECT 1 FROM psicobloom_interno.calificaciones_profesionales cp WHERE cp.id_paciente = $1)'
            INTO v_tiene_actividad USING v_usuario.id_paciente;
        END IF;

        IF NOT v_tiene_actividad AND to_regclass('psicobloom_interno.adelantos_citas') IS NOT NULL THEN
            EXECUTE 'SELECT EXISTS(SELECT 1 FROM psicobloom_interno.adelantos_citas ac WHERE ac.id_paciente = $1)'
            INTO v_tiene_actividad USING v_usuario.id_paciente;
        END IF;

        IF NOT v_tiene_actividad AND to_regclass('psicobloom_interno.calificaciones_citas_usadas') IS NOT NULL THEN
            EXECUTE 'SELECT EXISTS(SELECT 1 FROM psicobloom_interno.calificaciones_citas_usadas ccu WHERE ccu.id_paciente = $1)'
            INTO v_tiene_actividad USING v_usuario.id_paciente;
        END IF;
    END IF;

    IF NOT v_tiene_actividad THEN
        SELECT EXISTS(
            SELECT 1 FROM public."Notificaciones" n WHERE n.id_usuario = v_usuario.id_usuario
        ) INTO v_tiene_actividad;

        IF NOT v_tiene_actividad AND to_regclass('psicobloom_interno.cambios_estado_cuenta') IS NOT NULL THEN
            EXECUTE 'SELECT EXISTS(SELECT 1 FROM psicobloom_interno.cambios_estado_cuenta cec WHERE cec.usuario_id = $1 OR cec.responsable_id = $1)'
            INTO v_tiene_actividad USING v_usuario.id_usuario;
        END IF;

        IF NOT v_tiene_actividad AND to_regclass('psicobloom_interno.auditoria_administracion') IS NOT NULL THEN
            EXECUTE 'SELECT EXISTS(SELECT 1 FROM psicobloom_interno.auditoria_administracion aa WHERE aa.id_objetivo = $1 OR aa.id_administrador = $1)'
            INTO v_tiene_actividad USING v_usuario.id_usuario;
        END IF;
    END IF;

    IF v_usuario.rol = 'administrador' OR v_tiene_admin THEN
        v_motivo := 'Esta cuenta ya tiene rol de administrador.';
    ELSIF v_usuario.rol = 'profesional' OR v_tiene_profesional THEN
        v_motivo := 'No se pueden convertir cuentas profesionales en administradores.';
    ELSIF v_usuario.rol IS DISTINCT FROM 'paciente' THEN
        v_motivo := 'Solo se pueden convertir cuentas nuevas de paciente.';
    ELSIF v_usuario.cuenta_activa IS DISTINCT FROM TRUE THEN
        v_motivo := 'La cuenta debe estar activa para asignarle rol de administrador.';
    ELSIF v_usuario.correo_verificado IS DISTINCT FROM TRUE THEN
        v_motivo := 'La cuenta debe tener su correo electrónico verificado.';
    ELSIF v_tiene_actividad THEN
        v_motivo := 'La cuenta registra actividad o historial previo y no puede convertirse en administrador.';
    END IF;

    RETURN QUERY SELECT
        TRUE,
        v_usuario.id_usuario,
        v_usuario.nombre_completo,
        v_usuario.correo,
        v_usuario.rol,
        v_usuario.cuenta_activa,
        v_usuario.correo_verificado,
        (v_motivo IS NULL),
        v_motivo;
END;
$$;

REVOKE ALL ON FUNCTION psicobloom_interno._evaluar_elegibilidad_asignacion_admin(TEXT, BOOLEAN)
    FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.buscar_cuenta_para_admin_por_correo(
    p_correo TEXT
)
RETURNS TABLE(
    encontrado BOOLEAN,
    id_usuario UUID,
    nombre_completo TEXT,
    correo TEXT,
    rol TEXT,
    cuenta_activa BOOLEAN,
    correo_verificado BOOLEAN,
    es_elegible BOOLEAN,
    motivo_no_elegible TEXT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_correo TEXT := lower(trim(COALESCE(p_correo, '')));
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere una cuenta de administrador activa.'
            USING ERRCODE = '42501';
    END IF;

    IF v_correo = '' OR position('@' IN v_correo) = 0 THEN
        RAISE EXCEPTION 'Ingresa un correo electrónico válido para buscar.'
            USING ERRCODE = '22023';
    END IF;

    RETURN QUERY
    SELECT * FROM psicobloom_interno._evaluar_elegibilidad_asignacion_admin(v_correo, FALSE);
END;
$$;

REVOKE ALL ON FUNCTION public.buscar_cuenta_para_admin_por_correo(TEXT)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.buscar_cuenta_para_admin_por_correo(TEXT)
    TO authenticated;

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
        u.id_usuario,
        trim(u.nombres || ' ' || u.apellidos) AS nombre_completo,
        u.correo,
        u.activo AS cuenta_activa,
        ad.fecha_asignacion,
        ad.foto_url
    FROM public."Administradores" ad
    JOIN public."Usuarios" u ON u.id_usuario = ad.id_usuario
    JOIN public."Roles" r ON r.id_rol = u.id_rol
    WHERE r.nombre_rol = 'administrador'
    ORDER BY ad.fecha_asignacion ASC, u.nombres ASC;
END;
$$;

REVOKE ALL ON FUNCTION public.listar_administradores_admin()
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.listar_administradores_admin()
    TO authenticated;

CREATE OR REPLACE FUNCTION public.asignar_rol_administrador(
    p_id_usuario UUID
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_eval RECORD;
    v_id_rol_admin UUID;
    v_id_paciente UUID;
    v_tiene_hijas_paciente BOOLEAN := FALSE;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere una cuenta de administrador activa para asignar roles.'
            USING ERRCODE = '42501';
    END IF;

    IF p_id_usuario IS NULL THEN
        RAISE EXCEPTION 'Debes indicar la cuenta destinataria.'
            USING ERRCODE = '22023';
    END IF;

    IF p_id_usuario = auth.uid() THEN
        RAISE EXCEPTION 'No puedes autoasignarte el rol de administrador.'
            USING ERRCODE = '42501';
    END IF;

    PERFORM pg_advisory_xact_lock(hashtext('psicobloom_asignar_admin_' || p_id_usuario::text));

    -- Bloquea Usuario y su subtipo Pacientes para impedir actividad concurrente.
    PERFORM 1 FROM public."Usuarios" u WHERE u.id_usuario = p_id_usuario FOR UPDATE;
    SELECT pa.id_paciente INTO v_id_paciente
    FROM public."Pacientes" pa
    WHERE pa.id_usuario = p_id_usuario
    FOR UPDATE;

    SELECT * INTO v_eval
    FROM psicobloom_interno._evaluar_elegibilidad_asignacion_admin(p_id_usuario::text, TRUE);

    IF NOT v_eval.encontrado THEN
        RAISE EXCEPTION 'No se encontró la cuenta indicada.' USING ERRCODE = '22023';
    END IF;

    IF v_eval.es_elegible IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION '%', COALESCE(v_eval.motivo_no_elegible, 'La cuenta no es elegible para administrador.')
            USING ERRCODE = '23P01';
    END IF;

    SELECT r.id_rol INTO STRICT v_id_rol_admin
    FROM public."Roles" r
    WHERE r.nombre_rol = 'administrador';

    -- 1) Cambia primero el rol en Usuarios para cerrar cualquier flujo de paciente.
    --    Se conserva auth.users y public."Usuarios".
    UPDATE public."Usuarios" u
    SET id_rol = v_id_rol_admin
    WHERE u.id_usuario = p_id_usuario;

    -- 2) Verifica explicitamente todas las tablas con FK hacia public."Pacientes"
    --    antes de retirar la fila vacia de subtipo, sin depender de ON DELETE CASCADE.
    IF v_id_paciente IS NOT NULL THEN
        SELECT EXISTS(SELECT 1 FROM public."Citas" c WHERE c.id_paciente = v_id_paciente)
        INTO v_tiene_hijas_paciente;

        IF NOT v_tiene_hijas_paciente AND to_regclass('psicobloom_interno.adelantos_citas') IS NOT NULL THEN
            EXECUTE 'SELECT EXISTS(SELECT 1 FROM psicobloom_interno.adelantos_citas WHERE id_paciente = $1)'
            INTO v_tiene_hijas_paciente USING v_id_paciente;
        END IF;

        IF NOT v_tiene_hijas_paciente AND to_regclass('psicobloom_interno.favoritos_paciente') IS NOT NULL THEN
            EXECUTE 'SELECT EXISTS(SELECT 1 FROM psicobloom_interno.favoritos_paciente WHERE id_paciente = $1)'
            INTO v_tiene_hijas_paciente USING v_id_paciente;
        END IF;

        IF NOT v_tiene_hijas_paciente AND to_regclass('psicobloom_interno.calificaciones_profesionales') IS NOT NULL THEN
            EXECUTE 'SELECT EXISTS(SELECT 1 FROM psicobloom_interno.calificaciones_profesionales WHERE id_paciente = $1)'
            INTO v_tiene_hijas_paciente USING v_id_paciente;
        END IF;

        IF NOT v_tiene_hijas_paciente AND to_regclass('psicobloom_interno.calificaciones_citas_usadas') IS NOT NULL THEN
            EXECUTE 'SELECT EXISTS(SELECT 1 FROM psicobloom_interno.calificaciones_citas_usadas WHERE id_paciente = $1)'
            INTO v_tiene_hijas_paciente USING v_id_paciente;
        END IF;

        IF v_tiene_hijas_paciente THEN
            RAISE EXCEPTION 'La cuenta registra actividad de paciente y no puede convertirse.'
                USING ERRCODE = '23P01';
        END IF;

        -- Se retira unicamente la fila de subtipo vacia en public."Pacientes".
        DELETE FROM public."Pacientes" pa
        WHERE pa.id_paciente = v_id_paciente;
    END IF;

    -- 3) Crea el subtipo en public."Administradores" y conserva la auditoria.
    INSERT INTO public."Administradores" (id_administrador, id_usuario, fecha_asignacion)
    VALUES (p_id_usuario, p_id_usuario, now())
    ON CONFLICT (id_usuario) DO NOTHING;

    INSERT INTO psicobloom_interno.auditoria_administracion (
        id_administrador,
        accion,
        entidad,
        id_objetivo,
        detalle,
        motivo
    )
    VALUES (
        auth.uid(),
        'Asignación de rol administrador',
        'Administradores',
        p_id_usuario,
        'Se asignó el rol administrador a ' || v_eval.nombre_completo || ' (' || v_eval.correo || ', rol anterior: ' || v_eval.rol || ').',
        'Asignación de nuevo administrador desde panel de administración'
    );

    RETURN jsonb_build_object(
        'ok', TRUE,
        'id_usuario', p_id_usuario,
        'nombre_completo', v_eval.nombre_completo,
        'correo', v_eval.correo,
        'rol_anterior', v_eval.rol,
        'rol_nuevo', 'administrador',
        'requiere_nuevo_inicio_sesion', TRUE
    );
END;
$$;

REVOKE ALL ON FUNCTION public.asignar_rol_administrador(UUID)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.asignar_rol_administrador(UUID)
    TO authenticated;

-- ---------------------------------------------------------------------------
-- 4. VALIDACION AUTOMATICA — DEMOSTRACION (TABLAS INTERNAS SEPARADAS)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS psicobloom_interno.demo_configuracion_validacion (
    id SMALLINT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    auto_aprobacion_activa BOOLEAN NOT NULL DEFAULT FALSE,
    actualizado_en TIMESTAMPTZ NOT NULL DEFAULT now(),
    actualizado_por UUID NULL REFERENCES public."Usuarios"(id_usuario) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS psicobloom_interno.demo_registros_senescyt (
    id_registro UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    identificacion TEXT NOT NULL UNIQUE,
    nombre_completo TEXT NOT NULL,
    numero_registro TEXT NOT NULL,
    titulo TEXT NOT NULL,
    creado_en TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS psicobloom_interno.demo_solicitudes_validacion (
    id_solicitud UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    codigo_caso TEXT NULL UNIQUE,
    identificacion TEXT NULL,
    nombre_completo TEXT NULL,
    numero_registro TEXT NULL,
    titulo TEXT NULL,
    estado TEXT NOT NULL DEFAULT 'pendiente'
        CHECK (estado IN ('pendiente', 'Aprobada en demostración', 'Requiere revisión')),
    campos_con_diferencia TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    motivos_revision TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    id_registro_coincidente UUID NULL
        REFERENCES psicobloom_interno.demo_registros_senescyt(id_registro) ON DELETE SET NULL,
    evaluada_en TIMESTAMPTZ NULL,
    creado_en TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE psicobloom_interno.demo_configuracion_validacion ENABLE ROW LEVEL SECURITY;
ALTER TABLE psicobloom_interno.demo_registros_senescyt ENABLE ROW LEVEL SECURITY;
ALTER TABLE psicobloom_interno.demo_solicitudes_validacion ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE
    psicobloom_interno.demo_configuracion_validacion,
    psicobloom_interno.demo_registros_senescyt,
    psicobloom_interno.demo_solicitudes_validacion
    FROM PUBLIC, anon, authenticated;

INSERT INTO psicobloom_interno.demo_configuracion_validacion (id, auto_aprobacion_activa)
VALUES (1, FALSE)
ON CONFLICT (id) DO NOTHING;

INSERT INTO psicobloom_interno.demo_registros_senescyt (
    identificacion, nombre_completo, numero_registro, titulo
)
VALUES
    ('1710000001', 'María Elena Torres Paredes', 'SEN-PSI-1001', 'Psicóloga Clínica'),
    ('1710000002', 'Carlos Andrés Méndez Ruiz', 'SEN-PSI-1002', 'Psicólogo General'),
    ('1710000004', 'Lucía Fernanda Vega Castro', 'SEN-PSI-1004', 'Psicoterapeuta Familiar')
ON CONFLICT (identificacion) DO NOTHING;

INSERT INTO psicobloom_interno.demo_solicitudes_validacion (
    codigo_caso, identificacion, nombre_completo, numero_registro, titulo, estado
)
VALUES
    ('caso_coincidencia', '1710000001', '  MARÍA  ELENA   TORRES PAREDES ', 'sen-psi-1001', 'Psicóloga   Clínica', 'pendiente'),
    ('caso_otra_persona', '1710000002', 'Carlos Andrés Méndez Ruiz', 'SEN-PSI-1001', 'Psicólogo General', 'pendiente'),
    ('caso_inexistente', '1710000099', 'Persona Ficticia Sin Registro', 'SEN-PSI-9999', 'Psicólogo Clínico', 'pendiente'),
    ('caso_incompleto', '1710000004', 'Lucía Fernanda Vega Castro', '', NULL, 'pendiente')
ON CONFLICT (codigo_caso) DO NOTHING;

CREATE OR REPLACE FUNCTION psicobloom_interno._normalizar_texto_demo(p_texto TEXT)
RETURNS TEXT
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT lower(regexp_replace(trim(COALESCE(p_texto, '')), '\s+', ' ', 'g'));
$$;

CREATE OR REPLACE FUNCTION psicobloom_interno._evaluar_solicitud_demo_individual(
    p_id_solicitud UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_sol psicobloom_interno.demo_solicitudes_validacion%ROWTYPE;
    v_reg psicobloom_interno.demo_registros_senescyt%ROWTYPE;
    v_campos TEXT[] := ARRAY[]::TEXT[];
    v_motivos TEXT[] := ARRAY[]::TEXT[];
    v_ident_norm TEXT;
BEGIN
    SELECT * INTO v_sol
    FROM psicobloom_interno.demo_solicitudes_validacion s
    WHERE s.id_solicitud = p_id_solicitud
    FOR UPDATE;

    IF NOT FOUND OR v_sol.estado IS DISTINCT FROM 'pendiente' THEN
        RETURN;
    END IF;

    v_ident_norm := psicobloom_interno._normalizar_texto_demo(v_sol.identificacion);

    IF v_ident_norm = '' THEN
        v_campos := array_append(v_campos, 'identificacion');
        v_motivos := array_append(v_motivos, 'Falta la identificación.');
    END IF;
    IF psicobloom_interno._normalizar_texto_demo(v_sol.nombre_completo) = '' THEN
        v_campos := array_append(v_campos, 'nombre');
        v_motivos := array_append(v_motivos, 'Falta el nombre completo.');
    END IF;
    IF psicobloom_interno._normalizar_texto_demo(v_sol.numero_registro) = '' THEN
        v_campos := array_append(v_campos, 'numero_registro');
        v_motivos := array_append(v_motivos, 'Falta el número de registro.');
    END IF;
    IF psicobloom_interno._normalizar_texto_demo(v_sol.titulo) = '' THEN
        v_campos := array_append(v_campos, 'titulo');
        v_motivos := array_append(v_motivos, 'Falta el título profesional.');
    END IF;

    IF v_ident_norm <> '' THEN
        SELECT * INTO v_reg
        FROM psicobloom_interno.demo_registros_senescyt r
        WHERE psicobloom_interno._normalizar_texto_demo(r.identificacion) = v_ident_norm
        LIMIT 1;

        IF NOT FOUND THEN
            v_campos := array_append(v_campos, 'identificacion');
            v_motivos := array_append(
                v_motivos,
                'No existe un registro ficticio de referencia con esa identificación.'
            );
        ELSE
            IF psicobloom_interno._normalizar_texto_demo(v_sol.nombre_completo)
               IS DISTINCT FROM psicobloom_interno._normalizar_texto_demo(v_reg.nombre_completo) THEN
                v_campos := array_append(v_campos, 'nombre');
                v_motivos := array_append(
                    v_motivos,
                    'El nombre no coincide con el registro de referencia (' || v_reg.nombre_completo || ').'
                );
            END IF;
            IF psicobloom_interno._normalizar_texto_demo(v_sol.numero_registro)
               IS DISTINCT FROM psicobloom_interno._normalizar_texto_demo(v_reg.numero_registro) THEN
                v_campos := array_append(v_campos, 'numero_registro');
                v_motivos := array_append(
                    v_motivos,
                    'El número de registro no corresponde a esta persona (referencia: ' || v_reg.numero_registro || ').'
                );
            END IF;
            IF psicobloom_interno._normalizar_texto_demo(v_sol.titulo)
               IS DISTINCT FROM psicobloom_interno._normalizar_texto_demo(v_reg.titulo) THEN
                v_campos := array_append(v_campos, 'titulo');
                v_motivos := array_append(
                    v_motivos,
                    'El título no coincide con el registro de referencia (' || v_reg.titulo || ').'
                );
            END IF;
        END IF;
    END IF;

    IF array_length(v_motivos, 1) IS NULL THEN
        UPDATE psicobloom_interno.demo_solicitudes_validacion s
        SET estado = 'Aprobada en demostración',
            campos_con_diferencia = ARRAY[]::TEXT[],
            motivos_revision = ARRAY[]::TEXT[],
            id_registro_coincidente = v_reg.id_registro,
            evaluada_en = now()
        WHERE s.id_solicitud = p_id_solicitud;
    ELSE
        UPDATE psicobloom_interno.demo_solicitudes_validacion s
        SET estado = 'Requiere revisión',
            campos_con_diferencia = v_campos,
            motivos_revision = v_motivos,
            id_registro_coincidente = v_reg.id_registro,
            evaluada_en = now()
        WHERE s.id_solicitud = p_id_solicitud;
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION psicobloom_interno._evaluar_solicitud_demo_individual(UUID)
    FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION psicobloom_interno._trg_demo_auto_evaluar_solicitud()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_activa BOOLEAN := FALSE;
BEGIN
    SELECT c.auto_aprobacion_activa
    INTO v_activa
    FROM psicobloom_interno.demo_configuracion_validacion c
    WHERE c.id = 1;

    IF v_activa = TRUE AND NEW.estado = 'pendiente' THEN
        PERFORM psicobloom_interno._evaluar_solicitud_demo_individual(NEW.id_solicitud);
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_demo_auto_evaluar_solicitud
    ON psicobloom_interno.demo_solicitudes_validacion;
CREATE TRIGGER trg_demo_auto_evaluar_solicitud
    AFTER INSERT ON psicobloom_interno.demo_solicitudes_validacion
    FOR EACH ROW
    EXECUTE FUNCTION psicobloom_interno._trg_demo_auto_evaluar_solicitud();

CREATE OR REPLACE FUNCTION public.obtener_estado_validacion_demo()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_activa BOOLEAN := FALSE;
    v_solicitudes JSONB;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere una cuenta de administrador activa.'
            USING ERRCODE = '42501';
    END IF;

    SELECT c.auto_aprobacion_activa
    INTO v_activa
    FROM psicobloom_interno.demo_configuracion_validacion c
    WHERE c.id = 1;

    SELECT COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'id_solicitud', s.id_solicitud,
                'codigo_caso', s.codigo_caso,
                'identificacion', COALESCE(s.identificacion, ''),
                'nombre_completo', COALESCE(s.nombre_completo, ''),
                'numero_registro', COALESCE(s.numero_registro, ''),
                'titulo', COALESCE(s.titulo, ''),
                'estado', s.estado,
                'campos_con_diferencia', to_jsonb(s.campos_con_diferencia),
                'motivos_revision', to_jsonb(s.motivos_revision),
                'evaluada_en', s.evaluada_en,
                'creado_en', s.creado_en
            )
            ORDER BY s.creado_en ASC, s.id_solicitud ASC
        ),
        '[]'::jsonb
    )
    INTO v_solicitudes
    FROM psicobloom_interno.demo_solicitudes_validacion s;

    RETURN jsonb_build_object(
        'auto_aprobacion_activa', COALESCE(v_activa, FALSE),
        'solicitudes', v_solicitudes
    );
END;
$$;

REVOKE ALL ON FUNCTION public.obtener_estado_validacion_demo()
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.obtener_estado_validacion_demo()
    TO authenticated;

CREATE OR REPLACE FUNCTION public.cambiar_validacion_automatica_demo(
    p_activa BOOLEAN
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_sol RECORD;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Solo un administrador activo puede controlar la demostración.'
            USING ERRCODE = '42501';
    END IF;

    IF p_activa IS NULL THEN
        RAISE EXCEPTION 'Debes indicar el estado del interruptor.'
            USING ERRCODE = '22023';
    END IF;

    UPDATE psicobloom_interno.demo_configuracion_validacion
    SET auto_aprobacion_activa = p_activa,
        actualizado_en = now(),
        actualizado_por = auth.uid()
    WHERE id = 1;

    IF p_activa THEN
        FOR v_sol IN
            SELECT s.id_solicitud
            FROM psicobloom_interno.demo_solicitudes_validacion s
            WHERE s.estado = 'pendiente'
            ORDER BY s.creado_en ASC
        LOOP
            PERFORM psicobloom_interno._evaluar_solicitud_demo_individual(v_sol.id_solicitud);
        END LOOP;
    END IF;

    INSERT INTO psicobloom_interno.auditoria_administracion (
        id_administrador,
        accion,
        entidad,
        id_objetivo,
        detalle,
        motivo
    )
    VALUES (
        auth.uid(),
        CASE
            WHEN p_activa THEN 'Activación validación automática (demo)'
            ELSE 'Desactivación validación automática (demo)'
        END,
        'DemostracionValidacion',
        auth.uid(),
        CASE
            WHEN p_activa THEN 'Se activó la comparación automática en el entorno de demostración.'
            ELSE 'Se desactivó la comparación automática en el entorno de demostración.'
        END,
        'Control de módulo de demostración'
    );

    RETURN public.obtener_estado_validacion_demo();
END;
$$;

REVOKE ALL ON FUNCTION public.cambiar_validacion_automatica_demo(BOOLEAN)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cambiar_validacion_automatica_demo(BOOLEAN)
    TO authenticated;

CREATE OR REPLACE FUNCTION public.crear_solicitud_demo_validacion(
    p_identificacion TEXT,
    p_nombre_completo TEXT,
    p_numero_registro TEXT,
    p_titulo TEXT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Solo un administrador activo puede registrar solicitudes de demostración.'
            USING ERRCODE = '42501';
    END IF;

    INSERT INTO psicobloom_interno.demo_solicitudes_validacion (
        identificacion, nombre_completo, numero_registro, titulo, estado
    )
    VALUES (
        p_identificacion, p_nombre_completo, p_numero_registro, p_titulo, 'pendiente'
    );

    RETURN public.obtener_estado_validacion_demo();
END;
$$;

REVOKE ALL ON FUNCTION public.crear_solicitud_demo_validacion(TEXT, TEXT, TEXT, TEXT)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.crear_solicitud_demo_validacion(TEXT, TEXT, TEXT, TEXT)
    TO authenticated;

CREATE OR REPLACE FUNCTION public.reiniciar_casos_demo_validacion()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_activa BOOLEAN := FALSE;
    v_sol RECORD;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Solo un administrador activo puede reiniciar los casos de demostración.'
            USING ERRCODE = '42501';
    END IF;

    DELETE FROM psicobloom_interno.demo_solicitudes_validacion;

    INSERT INTO psicobloom_interno.demo_solicitudes_validacion (
        codigo_caso, identificacion, nombre_completo, numero_registro, titulo, estado
    )
    VALUES
        ('caso_coincidencia', '1710000001', '  MARÍA  ELENA   TORRES PAREDES ', 'sen-psi-1001', 'Psicóloga   Clínica', 'pendiente'),
        ('caso_otra_persona', '1710000002', 'Carlos Andrés Méndez Ruiz', 'SEN-PSI-1001', 'Psicólogo General', 'pendiente'),
        ('caso_inexistente', '1710000099', 'Persona Ficticia Sin Registro', 'SEN-PSI-9999', 'Psicólogo Clínico', 'pendiente'),
        ('caso_incompleto', '1710000004', 'Lucía Fernanda Vega Castro', '', NULL, 'pendiente');

    SELECT c.auto_aprobacion_activa
    INTO v_activa
    FROM psicobloom_interno.demo_configuracion_validacion c
    WHERE c.id = 1;

    IF v_activa THEN
        FOR v_sol IN
            SELECT s.id_solicitud
            FROM psicobloom_interno.demo_solicitudes_validacion s
            WHERE s.estado = 'pendiente'
            ORDER BY s.creado_en ASC
        LOOP
            PERFORM psicobloom_interno._evaluar_solicitud_demo_individual(v_sol.id_solicitud);
        END LOOP;
    END IF;

    RETURN public.obtener_estado_validacion_demo();
END;
$$;

REVOKE ALL ON FUNCTION public.reiniciar_casos_demo_validacion()
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.reiniciar_casos_demo_validacion()
    TO authenticated;

COMMIT;
