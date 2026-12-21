-- =============================================================================
-- PsicoBloom - Migracion 49: Gestion bidireccional de roles Admin <-> Paciente
-- =============================================================================
-- 1. Agrega fecha_retiro a public."Administradores" para conservar el registro
--    historico y sus FKs (Profesionales.id_administrador_validador y
--    AuditoriaAdministrativa.id_administrador) sin eliminar en cascada.
-- 2. Ajusta _trg_proteger_ultimo_administrador y asignar_rol_administrador para
--    considerar administradores vigentes (fecha_retiro IS NULL) y usar el mismo
--    advisory lock ('psicobloom_ultimo_admin') en todas las operaciones.
-- 3. Crea public.cambiar_administrador_a_paciente(p_id_usuario UUID).
-- 4. Ajusta listar_acciones_administrativas_paginado_admin para clasificar por
--    intervalo historico [fecha_asignacion, fecha_retiro) en Administradores.
-- =============================================================================

BEGIN;

ALTER TABLE public."Administradores"
    ADD COLUMN IF NOT EXISTS fecha_retiro TIMESTAMPTZ;

-- Tabla historica multi-periodo para conservar todos los intervalos de rol
-- administrador aunque una cuenta sea reasignada varias veces.
CREATE TABLE IF NOT EXISTS psicobloom_interno.periodos_administrador (
    id_periodo UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    id_usuario UUID NOT NULL REFERENCES public."Usuarios"(id_usuario),
    asignado_por UUID REFERENCES public."Usuarios"(id_usuario),
    retirado_por UUID REFERENCES public."Usuarios"(id_usuario),
    fecha_asignacion TIMESTAMPTZ NOT NULL,
    fecha_retiro TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_periodos_admin_usuario_fechas
    ON psicobloom_interno.periodos_administrador (id_usuario, fecha_asignacion, fecha_retiro);

REVOKE ALL ON TABLE psicobloom_interno.periodos_administrador FROM PUBLIC, anon, authenticated;

-- Respaldo idempotente de periodos existentes en public."Administradores"
INSERT INTO psicobloom_interno.periodos_administrador (
    id_usuario,
    fecha_asignacion,
    fecha_retiro
)
SELECT
    ad.id_usuario,
    ad.fecha_asignacion,
    ad.fecha_retiro
FROM public."Administradores" ad
WHERE NOT EXISTS (
    SELECT 1
    FROM psicobloom_interno.periodos_administrador p
    WHERE p.id_usuario = ad.id_usuario
);

-- ---------------------------------------------------------------------------
-- 1. PROTECCION CONCURRENTE DEL ULTIMO ADMINISTRADOR ACTIVO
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
                RAISE EXCEPTION 'No se puede retirar, eliminar ni reasignar al último administrador activo del sistema.'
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
                    RAISE EXCEPTION 'No se puede desactivar, retirar o eliminar al último administrador activo del sistema.'
                        USING ERRCODE = '42501';
                END IF;
            END IF;
        END IF;
    END IF;

    RETURN COALESCE(NEW, OLD);
END;
$$;

-- ---------------------------------------------------------------------------
-- 2. ELEGIBILIDAD Y ASIGNACION DE ADMINISTRADOR (RESPETA RETIROS PREVIOS)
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
    v_tiene_admin_vigente BOOLEAN := FALSE;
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
        SELECT 1 FROM public."Administradores" ad
        WHERE ad.id_usuario = v_usuario.id_usuario
          AND ad.fecha_retiro IS NULL
    ) INTO v_tiene_admin_vigente;

    IF v_usuario.id_paciente IS NOT NULL THEN
        SELECT EXISTS(
            SELECT 1 FROM public."Citas" c WHERE c.id_paciente = v_usuario.id_paciente
        ) INTO v_tiene_actividad;

        IF NOT v_tiene_actividad AND to_regclass('psicobloom_interno.adelantos_citas') IS NOT NULL THEN
            EXECUTE 'SELECT EXISTS(SELECT 1 FROM psicobloom_interno.adelantos_citas ac WHERE ac.id_paciente = $1)'
            INTO v_tiene_actividad USING v_usuario.id_paciente;
        END IF;

        IF NOT v_tiene_actividad AND to_regclass('psicobloom_interno.favoritos_paciente') IS NOT NULL THEN
            EXECUTE 'SELECT EXISTS(SELECT 1 FROM psicobloom_interno.favoritos_paciente f WHERE f.id_paciente = $1)'
            INTO v_tiene_actividad USING v_usuario.id_paciente;
        END IF;

        IF NOT v_tiene_actividad AND to_regclass('psicobloom_interno.calificaciones_profesionales') IS NOT NULL THEN
            EXECUTE 'SELECT EXISTS(SELECT 1 FROM psicobloom_interno.calificaciones_profesionales cp WHERE cp.id_paciente = $1)'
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
            -- No bloquear reasignacion por auditoria administrativa historica del propio ex-admin
            -- ni por eventos previos de asignacion/retiro de rol administrador.
            EXECUTE 'SELECT EXISTS(SELECT 1 FROM psicobloom_interno.auditoria_administracion aa WHERE aa.id_objetivo = $1 AND aa.entidad <> ''Administradores'')'
            INTO v_tiene_actividad USING v_usuario.id_usuario;
        END IF;
    END IF;

    IF v_usuario.rol = 'administrador' OR v_tiene_admin_vigente THEN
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
    v_ahora TIMESTAMPTZ;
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
        RAISE EXCEPTION 'No puedes cambiar tu propio rol.'
            USING ERRCODE = '42501';
    END IF;

    PERFORM pg_advisory_xact_lock(hashtext('psicobloom_ultimo_admin'));

    -- Revalida permisos del responsable despues de adquirir el bloqueo compartido
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Tu cuenta perdió los permisos de administrador mientras esperaba.'
            USING ERRCODE = '42501';
    END IF;

    v_ahora := clock_timestamp();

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

    UPDATE public."Usuarios" u
    SET id_rol = v_id_rol_admin
    WHERE u.id_usuario = p_id_usuario;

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

        DELETE FROM public."Pacientes" pa
        WHERE pa.id_paciente = v_id_paciente;
    END IF;

    INSERT INTO public."Administradores" (id_administrador, id_usuario, fecha_asignacion, fecha_retiro)
    VALUES (p_id_usuario, p_id_usuario, v_ahora, NULL)
    ON CONFLICT (id_usuario) DO UPDATE
    SET fecha_asignacion = v_ahora,
        fecha_retiro = NULL;

    -- Registra un nuevo periodo sin sobrescribir intervalos historicos previos
    INSERT INTO psicobloom_interno.periodos_administrador (
        id_usuario,
        asignado_por,
        fecha_asignacion,
        fecha_retiro
    )
    VALUES (
        p_id_usuario,
        auth.uid(),
        v_ahora,
        NULL
    );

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
        'Se asignó el rol administrador a ' || v_eval.nombre_completo || ' (' || v_eval.correo || ', rol anterior: ' || v_eval.rol || ', rol nuevo: administrador).',
        'Asignación de rol administrador desde panel de administración'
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

-- ---------------------------------------------------------------------------
-- 3. CAMBIAR ADMINISTRADOR A PACIENTE (CONSERVA AUDITORIA Y FKS HISTORICAS)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.cambiar_administrador_a_paciente(
    p_id_usuario UUID
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_usuario RECORD;
    v_id_rol_admin UUID;
    v_id_rol_paciente UUID;
    v_admins_activos_restantes INTEGER := 0;
    v_ahora TIMESTAMPTZ;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere una cuenta de administrador activa para cambiar roles.'
            USING ERRCODE = '42501';
    END IF;

    IF p_id_usuario IS NULL THEN
        RAISE EXCEPTION 'Debes indicar la cuenta de administrador.'
            USING ERRCODE = '22023';
    END IF;

    IF p_id_usuario = auth.uid() THEN
        RAISE EXCEPTION 'No puedes cambiar tu propio rol.'
            USING ERRCODE = '42501';
    END IF;

    -- Mismo advisory lock usado por el trigger de ultimo administrador
    PERFORM pg_advisory_xact_lock(hashtext('psicobloom_ultimo_admin'));

    -- Revalida permisos del responsable despues de adquirir el bloqueo compartido
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Tu cuenta perdió los permisos de administrador mientras esperaba.'
            USING ERRCODE = '42501';
    END IF;

    v_ahora := clock_timestamp();

    SELECT r.id_rol INTO STRICT v_id_rol_admin
    FROM public."Roles" r WHERE r.nombre_rol = 'administrador';

    SELECT r.id_rol INTO STRICT v_id_rol_paciente
    FROM public."Roles" r WHERE r.nombre_rol = 'paciente';

    SELECT
        u.id_usuario,
        trim(u.nombres || ' ' || u.apellidos) AS nombre_completo,
        u.correo,
        r.nombre_rol AS rol,
        u.activo AS cuenta_activa,
        ad.foto_url,
        ad.foto_public_id,
        ad.foto_actualizada_en
    INTO v_usuario
    FROM public."Usuarios" u
    JOIN public."Roles" r ON r.id_rol = u.id_rol
    LEFT JOIN public."Administradores" ad ON ad.id_usuario = u.id_usuario
    WHERE u.id_usuario = p_id_usuario
    FOR UPDATE OF u;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No se encontró la cuenta indicada.' USING ERRCODE = '22023';
    END IF;

    IF v_usuario.rol IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'La cuenta indicada no tiene rol de administrador.'
            USING ERRCODE = '23P01';
    END IF;

    IF v_usuario.cuenta_activa = TRUE THEN
        SELECT count(*)
        INTO v_admins_activos_restantes
        FROM public."Usuarios" u
        JOIN public."Administradores" a ON a.id_usuario = u.id_usuario
        WHERE u.id_rol = v_id_rol_admin
          AND u.activo = TRUE
          AND a.fecha_retiro IS NULL
          AND u.id_usuario <> p_id_usuario;

        IF v_admins_activos_restantes < 1 THEN
            RAISE EXCEPTION 'No se puede cambiar a paciente al último administrador activo del sistema.'
                USING ERRCODE = '42501';
        END IF;
    END IF;

    -- 1) Cambia el rol en Usuarios: anula permisos administrativos efectivos de inmediato.
    UPDATE public."Usuarios" u
    SET id_rol = v_id_rol_paciente
    WHERE u.id_usuario = p_id_usuario;

    -- 2) Conserva la fila historica en Administradores (FKs de Profesionales y AuditoriaAdministrativa)
    --    marcando fecha_retiro y cerrando el periodo abierto sin borrar periodos anteriores.
    UPDATE public."Administradores" a
    SET fecha_retiro = v_ahora
    WHERE a.id_usuario = p_id_usuario
      AND a.fecha_retiro IS NULL;

    UPDATE psicobloom_interno.periodos_administrador p
    SET fecha_retiro = v_ahora,
        retirado_por = auth.uid()
    WHERE p.id_usuario = p_id_usuario
      AND p.fecha_retiro IS NULL;

    -- 3) Crea el subtipo en Pacientes si falta, conservando foto si existia.
    INSERT INTO public."Pacientes" (
        id_paciente,
        id_usuario,
        foto_url,
        foto_public_id,
        foto_actualizada_en
    )
    VALUES (
        p_id_usuario,
        p_id_usuario,
        v_usuario.foto_url,
        v_usuario.foto_public_id,
        v_usuario.foto_actualizada_en
    )
    ON CONFLICT (id_usuario) DO NOTHING;

    -- 4) Registra la auditoria completa.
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
        'Cambio de administrador a paciente',
        'Administradores',
        p_id_usuario,
        'Se cambió el rol de ' || v_usuario.nombre_completo || ' (' || v_usuario.correo || ', rol anterior: administrador, rol nuevo: paciente).',
        'Retiro de permisos administrativos conservando la cuenta como paciente'
    );

    RETURN jsonb_build_object(
        'ok', TRUE,
        'id_usuario', p_id_usuario,
        'nombre_completo', v_usuario.nombre_completo,
        'correo', v_usuario.correo,
        'rol_anterior', 'administrador',
        'rol_nuevo', 'paciente',
        'requiere_nuevo_inicio_sesion', TRUE
    );
END;
$$;

REVOKE ALL ON FUNCTION public.cambiar_administrador_a_paciente(UUID)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.cambiar_administrador_a_paciente(UUID)
    TO authenticated;

-- ---------------------------------------------------------------------------
-- 4. CLASIFICACION HISTORICA EN HISTORIAL PAGINADO (EX-ADMINISTRADORES)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.listar_acciones_administrativas_paginado_admin(
    p_busqueda TEXT DEFAULT NULL,
    p_categoria TEXT DEFAULT 'todas',
    p_desde TIMESTAMPTZ DEFAULT NULL,
    p_hasta_exclusiva TIMESTAMPTZ DEFAULT NULL,
    p_cursor_fecha TIMESTAMPTZ DEFAULT NULL,
    p_cursor_id UUID DEFAULT NULL,
    p_limite INTEGER DEFAULT 20
)
RETURNS TABLE(
    id_auditoria UUID,
    id_usuario_afectado UUID,
    nombre_usuario_afectado TEXT,
    correo_usuario_afectado TEXT,
    entidad TEXT,
    accion TEXT,
    motivo TEXT,
    detalle TEXT,
    id_administrador UUID,
    nombre_administrador TEXT,
    fecha_evento TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_limite INTEGER := GREATEST(1, LEAST(COALESCE(p_limite, 20), 100));
    v_categoria TEXT := lower(trim(COALESCE(p_categoria, 'todas')));
    v_busqueda TEXT := trim(COALESCE(p_busqueda, ''));
    v_busqueda_like TEXT := '';
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.' USING ERRCODE = '42501';
    END IF;

    IF v_categoria = '' THEN
        v_categoria := 'todas';
    END IF;

    IF v_categoria NOT IN ('todas', 'profesionales', 'pacientes', 'administradores', 'demostracion') THEN
        RAISE EXCEPTION 'Categoría de historial no válida.' USING ERRCODE = '22023';
    END IF;

    IF (p_cursor_fecha IS NULL) <> (p_cursor_id IS NULL) THEN
        RAISE EXCEPTION 'El cursor de paginación requiere fecha e identificador.' USING ERRCODE = '22023';
    END IF;

    IF v_busqueda <> '' THEN
        v_busqueda_like := '%' ||
            replace(
                replace(
                    replace(v_busqueda, '\', '\\'),
                    '%',
                    '\%'
                ),
                '_',
                '\_'
            ) || '%';
    END IF;

    RETURN QUERY
    SELECT
        a.id_auditoria,
        a.id_objetivo AS id_usuario_afectado,
        COALESCE(NULLIF(trim(pu.nombre || ' ' || pu.apellido), ''), 'Sistema / Cuenta') AS nombre_usuario_afectado,
        COALESCE(pu.correo, '') AS correo_usuario_afectado,
        a.entidad,
        a.accion,
        COALESCE(NULLIF(trim(COALESCE(a.motivo, '')), ''), a.detalle) AS motivo,
        a.detalle,
        a.id_administrador,
        COALESCE(NULLIF(trim(pa.nombre || ' ' || pa.apellido), ''), 'Administrador') AS nombre_administrador,
        a.creado_en AS fecha_evento
    FROM psicobloom_interno.auditoria_administracion a
    LEFT JOIN psicobloom_interno.perfiles_compat pu ON pu.id = a.id_objetivo
    LEFT JOIN psicobloom_interno.perfiles_compat pa ON pa.id = a.id_administrador
    WHERE (p_desde IS NULL OR a.creado_en >= p_desde)
      AND (p_hasta_exclusiva IS NULL OR a.creado_en < p_hasta_exclusiva)
      AND (
          v_categoria = 'todas'
          OR (
              v_categoria = 'profesionales'
              AND (
                  lower(trim(a.entidad)) = 'profesionales'
                  OR (
                      lower(trim(a.entidad)) = 'usuarios'
                      AND EXISTS (
                          SELECT 1
                          FROM public."Profesionales" pr
                          WHERE pr.id_usuario = a.id_objetivo
                      )
                  )
              )
          )
          OR (
              v_categoria = 'administradores'
              AND (
                  lower(trim(a.entidad)) = 'administradores'
                  OR (
                      lower(trim(a.entidad)) = 'usuarios'
                      AND (
                          EXISTS (
                              SELECT 1
                              FROM psicobloom_interno.periodos_administrador pa_hist
                              WHERE pa_hist.id_usuario = a.id_objetivo
                                AND pa_hist.fecha_asignacion <= a.creado_en
                                AND (pa_hist.fecha_retiro IS NULL OR a.creado_en < pa_hist.fecha_retiro)
                          )
                          OR EXISTS (
                              SELECT 1
                              FROM public."Administradores" ad
                              WHERE ad.id_usuario = a.id_objetivo
                                AND ad.fecha_asignacion <= a.creado_en
                                AND (ad.fecha_retiro IS NULL OR a.creado_en < ad.fecha_retiro)
                          )
                      )
                  )
              )
          )
          OR (
              v_categoria = 'pacientes'
              AND lower(trim(a.entidad)) = 'usuarios'
              AND NOT EXISTS (
                  SELECT 1
                  FROM public."Profesionales" pr
                  WHERE pr.id_usuario = a.id_objetivo
              )
              AND NOT EXISTS (
                  SELECT 1
                  FROM psicobloom_interno.periodos_administrador pa_hist
                  WHERE pa_hist.id_usuario = a.id_objetivo
                    AND pa_hist.fecha_asignacion <= a.creado_en
                    AND (pa_hist.fecha_retiro IS NULL OR a.creado_en < pa_hist.fecha_retiro)
              )
              AND NOT EXISTS (
                  SELECT 1
                  FROM public."Administradores" ad
                  WHERE ad.id_usuario = a.id_objetivo
                    AND ad.fecha_asignacion <= a.creado_en
                    AND (ad.fecha_retiro IS NULL OR a.creado_en < ad.fecha_retiro)
              )
              AND (
                  EXISTS (
                      SELECT 1
                      FROM public."Pacientes" pa_sub
                      WHERE pa_sub.id_usuario = a.id_objetivo
                  )
                  OR EXISTS (
                      SELECT 1
                      FROM psicobloom_interno.periodos_administrador pa_post
                      WHERE pa_post.id_usuario = a.id_objetivo
                        AND pa_post.fecha_asignacion > a.creado_en
                  )
                  OR EXISTS (
                      SELECT 1
                      FROM public."Administradores" ad_post
                      WHERE ad_post.id_usuario = a.id_objetivo
                        AND ad_post.fecha_asignacion > a.creado_en
                  )
              )
          )
          OR (
              v_categoria = 'demostracion'
              AND lower(trim(a.entidad)) IN ('demostracionvalidacion', 'demostracion', 'validacion demostracion')
          )
      )
      AND (
          v_busqueda = ''
          OR COALESCE(trim(pu.nombre || ' ' || pu.apellido), '') ILIKE v_busqueda_like ESCAPE '\'
          OR COALESCE(pu.correo, '') ILIKE v_busqueda_like ESCAPE '\'
      )
      AND (
          p_cursor_fecha IS NULL
          OR a.creado_en < p_cursor_fecha
          OR (a.creado_en = p_cursor_fecha AND a.id_auditoria < p_cursor_id)
      )
    ORDER BY a.creado_en DESC, a.id_auditoria DESC
    LIMIT v_limite;
END;
$$;

NOTIFY pgrst, 'reload schema';

COMMIT;
