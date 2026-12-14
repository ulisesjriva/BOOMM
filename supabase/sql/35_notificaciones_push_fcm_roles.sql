-- =============================================================================
-- SCRIPT 35 — NOTIFICACIONES PUSH FCM Y PREFERENCIAS POR ROL (I4-01 e I4-04)
-- Proyecto: PsicoBloom (esquemas: public y psicobloom_interno)
-- Ejecutar en: Supabase > SQL Editor como postgres
--
-- Proposito:
--   1. Almacenar tokens FCM por dispositivo, preferencias de usuario y cola
--      persistente de eventos push en psicobloom_interno (con RLS cerrada).
--   2. Exponer RPC seguras para el usuario autenticado (registro/limpieza de
--      token FCM al entrar/cerrar sesion, preferencias e historial de avisos).
--   3. Incorporar triggers aditivos no intrusivos en public."Citas",
--      public."Profesionales", psicobloom_interno.revisiones_profesionales y
--      psicobloom_interno.auditoria_administracion para encolar eventos push
--      para Paciente, Profesional y Administrador.
--   4. Incorporar funciones para recordatorios programados (24 h y 1 h antes) y
--      resumen diario operativo del administrador mediante pg_cron.
--   5. Exponer RPC exclusivas de service_role para la Edge Function
--      despachar-notificaciones-push (FCM HTTP v1).
-- =============================================================================
BEGIN;

CREATE SCHEMA IF NOT EXISTS psicobloom_interno;

-- ---------------------------------------------------------------------------
-- 1. TABLAS INTERNAS EN psicobloom_interno (CON RLS ESTRICTA)
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS psicobloom_interno.dispositivos_fcm (
    id_dispositivo UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    id_usuario UUID NOT NULL
        REFERENCES public."Usuarios"(id_usuario) ON DELETE CASCADE,
    token_fcm TEXT NOT NULL UNIQUE,
    plataforma TEXT NOT NULL DEFAULT 'android'
        CHECK (plataforma IN ('android', 'ios', 'web')),
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    creado_en TIMESTAMPTZ NOT NULL DEFAULT now(),
    actualizado_en TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_dispositivos_fcm_usuario_activo
    ON psicobloom_interno.dispositivos_fcm (id_usuario)
    WHERE activo = TRUE;

CREATE TABLE IF NOT EXISTS psicobloom_interno.preferencias_notificaciones (
    id_usuario UUID PRIMARY KEY
        REFERENCES public."Usuarios"(id_usuario) ON DELETE CASCADE,
    push_habilitado BOOLEAN NOT NULL DEFAULT TRUE,
    recordatorios_habilitados BOOLEAN NOT NULL DEFAULT TRUE,
    resumen_diario_habilitado BOOLEAN NOT NULL DEFAULT TRUE,
    actualizado_en TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS psicobloom_interno.eventos_notificaciones_push (
    id_evento UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    clave_deduplicacion TEXT NOT NULL UNIQUE,
    id_usuario_destino UUID NOT NULL
        REFERENCES public."Usuarios"(id_usuario) ON DELETE CASCADE,
    rol_destino TEXT NOT NULL
        CHECK (rol_destino IN ('paciente', 'profesional', 'administrador')),
    tipo_evento TEXT NOT NULL,
    es_critico BOOLEAN NOT NULL DEFAULT FALSE,
    titulo TEXT NOT NULL,
    cuerpo TEXT NOT NULL,
    datos_json JSONB NOT NULL DEFAULT '{}'::jsonb,
    estado TEXT NOT NULL DEFAULT 'pendiente'
        CHECK (estado IN ('pendiente', 'procesando', 'enviado', 'fallido', 'omitido')),
    intentos INTEGER NOT NULL DEFAULT 0,
    proximo_intento_en TIMESTAMPTZ NOT NULL DEFAULT now(),
    bloqueado_hasta TIMESTAMPTZ NULL,
    ultimo_error TEXT NULL,
    leida_en TIMESTAMPTZ NULL,
    creado_en TIMESTAMPTZ NOT NULL DEFAULT now(),
    actualizado_en TIMESTAMPTZ NOT NULL DEFAULT now(),
    enviado_en TIMESTAMPTZ NULL
);

CREATE INDEX IF NOT EXISTS idx_eventos_push_despacho
    ON psicobloom_interno.eventos_notificaciones_push (estado, proximo_intento_en)
    WHERE estado IN ('pendiente', 'procesando');

CREATE INDEX IF NOT EXISTS idx_eventos_push_usuario_recientes
    ON psicobloom_interno.eventos_notificaciones_push (id_usuario_destino, creado_en DESC);

ALTER TABLE psicobloom_interno.dispositivos_fcm ENABLE ROW LEVEL SECURITY;
ALTER TABLE psicobloom_interno.preferencias_notificaciones ENABLE ROW LEVEL SECURITY;
ALTER TABLE psicobloom_interno.eventos_notificaciones_push ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE
    psicobloom_interno.dispositivos_fcm,
    psicobloom_interno.preferencias_notificaciones,
    psicobloom_interno.eventos_notificaciones_push
    FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. FUNCION AUXILIAR INTERNA DE ENCOLADO IDEMPOTENTE
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION psicobloom_interno._encolar_notificacion_push(
    p_clave_deduplicacion TEXT,
    p_id_usuario_destino UUID,
    p_rol_destino TEXT,
    p_tipo_evento TEXT,
    p_es_critico BOOLEAN,
    p_titulo TEXT,
    p_cuerpo TEXT,
    p_datos_json JSONB DEFAULT '{}'::jsonb
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    IF p_clave_deduplicacion IS NULL
       OR char_length(trim(p_clave_deduplicacion)) = 0
       OR p_id_usuario_destino IS NULL
       OR p_rol_destino NOT IN ('paciente', 'profesional', 'administrador') THEN
        RETURN;
    END IF;

    INSERT INTO psicobloom_interno.eventos_notificaciones_push (
        clave_deduplicacion,
        id_usuario_destino,
        rol_destino,
        tipo_evento,
        es_critico,
        titulo,
        cuerpo,
        datos_json
    )
    VALUES (
        trim(p_clave_deduplicacion),
        p_id_usuario_destino,
        p_rol_destino,
        COALESCE(NULLIF(trim(p_tipo_evento), ''), 'evento_general'),
        COALESCE(p_es_critico, FALSE),
        left(COALESCE(NULLIF(trim(p_titulo), ''), 'PsicoBloom'), 140),
        left(COALESCE(NULLIF(trim(p_cuerpo), ''), 'Tienes una actualización en PsicoBloom.'), 400),
        COALESCE(p_datos_json, '{}'::jsonb)
    )
    ON CONFLICT (clave_deduplicacion) DO NOTHING;
END;
$$;

-- ---------------------------------------------------------------------------
-- 3. RPC SEGURAS PARA EL USUARIO AUTENTICADO
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.registrar_token_fcm_propio(
    p_token_fcm TEXT,
    p_plataforma TEXT DEFAULT 'android'
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_token TEXT := trim(COALESCE(p_token_fcm, ''));
    v_plataforma TEXT := lower(trim(COALESCE(p_plataforma, 'android')));
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Debes iniciar sesión para registrar notificaciones.'
            USING ERRCODE = '42501';
    END IF;

    IF char_length(v_token) < 20 THEN
        RAISE EXCEPTION 'El token de notificaciones no es válido.'
            USING ERRCODE = '22023';
    END IF;

    IF v_plataforma NOT IN ('android', 'ios', 'web') THEN
        v_plataforma := 'android';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM psicobloom_interno.perfiles_compat p
        WHERE p.id = v_uid
          AND p.cuenta_activa = TRUE
    ) THEN
        RAISE EXCEPTION 'Tu cuenta no está activa para recibir notificaciones.'
            USING ERRCODE = '42501';
    END IF;

    -- Si otro usuario uso este mismo dispositivo previamente, el token se reasigna
    -- al usuario actual para evitar cruzar notificaciones entre cuentas.
    INSERT INTO psicobloom_interno.dispositivos_fcm (
        id_usuario,
        token_fcm,
        plataforma,
        activo,
        actualizado_en
    )
    VALUES (
        v_uid,
        v_token,
        v_plataforma,
        TRUE,
        now()
    )
    ON CONFLICT (token_fcm) DO UPDATE
    SET id_usuario = v_uid,
        plataforma = v_plataforma,
        activo = TRUE,
        actualizado_en = now();
END;
$$;

CREATE OR REPLACE FUNCTION public.eliminar_token_fcm_propio(
    p_token_fcm TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_token TEXT := trim(COALESCE(p_token_fcm, ''));
BEGIN
    IF v_uid IS NULL OR v_token = '' THEN
        RETURN;
    END IF;

    UPDATE psicobloom_interno.dispositivos_fcm
    SET activo = FALSE,
        actualizado_en = now()
    WHERE token_fcm = v_token
      AND id_usuario = v_uid;
END;
$$;

CREATE OR REPLACE FUNCTION public.obtener_preferencias_notificaciones_propias()
RETURNS TABLE(
    push_habilitado BOOLEAN,
    recordatorios_habilitados BOOLEAN,
    resumen_diario_habilitado BOOLEAN
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_uid UUID := auth.uid();
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Debes iniciar sesión para consultar tus preferencias.'
            USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        COALESCE(pref.push_habilitado, TRUE),
        COALESCE(pref.recordatorios_habilitados, TRUE),
        COALESCE(pref.resumen_diario_habilitado, TRUE)
    FROM (SELECT v_uid AS id) base
    LEFT JOIN psicobloom_interno.preferencias_notificaciones pref
        ON pref.id_usuario = base.id;
END;
$$;

CREATE OR REPLACE FUNCTION public.guardar_preferencias_notificaciones_propias(
    p_push_habilitado BOOLEAN,
    p_recordatorios_habilitados BOOLEAN,
    p_resumen_diario_habilitado BOOLEAN
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_uid UUID := auth.uid();
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Debes iniciar sesión para guardar tus preferencias.'
            USING ERRCODE = '42501';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM psicobloom_interno.perfiles_compat p
        WHERE p.id = v_uid
          AND p.cuenta_activa = TRUE
    ) THEN
        RAISE EXCEPTION 'Tu cuenta debe estar activa para actualizar preferencias.'
            USING ERRCODE = '42501';
    END IF;

    INSERT INTO psicobloom_interno.preferencias_notificaciones (
        id_usuario,
        push_habilitado,
        recordatorios_habilitados,
        resumen_diario_habilitado,
        actualizado_en
    )
    VALUES (
        v_uid,
        COALESCE(p_push_habilitado, TRUE),
        COALESCE(p_recordatorios_habilitados, TRUE),
        COALESCE(p_resumen_diario_habilitado, TRUE),
        now()
    )
    ON CONFLICT (id_usuario) DO UPDATE
    SET push_habilitado = EXCLUDED.push_habilitado,
        recordatorios_habilitados = EXCLUDED.recordatorios_habilitados,
        resumen_diario_habilitado = EXCLUDED.resumen_diario_habilitado,
        actualizado_en = now();
END;
$$;

CREATE OR REPLACE FUNCTION public.listar_notificaciones_propias(
    p_limite INTEGER DEFAULT 30
)
RETURNS TABLE(
    id_evento UUID,
    tipo_evento TEXT,
    titulo TEXT,
    cuerpo TEXT,
    datos_json JSONB,
    es_critico BOOLEAN,
    leida BOOLEAN,
    creado_en TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_limite INTEGER := GREATEST(1, LEAST(COALESCE(p_limite, 30), 60));
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Debes iniciar sesión para consultar tus notificaciones.'
            USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        e.id_evento,
        e.tipo_evento,
        e.titulo,
        e.cuerpo,
        e.datos_json,
        e.es_critico,
        (e.leida_en IS NOT NULL) AS leida,
        e.creado_en
    FROM psicobloom_interno.eventos_notificaciones_push e
    WHERE e.id_usuario_destino = v_uid
    ORDER BY e.creado_en DESC
    LIMIT v_limite;
END;
$$;

CREATE OR REPLACE FUNCTION public.marcar_notificacion_leida_propia(
    p_id_evento UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_uid UUID := auth.uid();
BEGIN
    IF v_uid IS NULL OR p_id_evento IS NULL THEN
        RETURN;
    END IF;

    UPDATE psicobloom_interno.eventos_notificaciones_push
    SET leida_en = COALESCE(leida_en, now()),
        actualizado_en = now()
    WHERE id_evento = p_id_evento
      AND id_usuario_destino = v_uid;
END;
$$;

CREATE OR REPLACE FUNCTION public.marcar_todas_notificaciones_leidas_propias()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_uid UUID := auth.uid();
BEGIN
    IF v_uid IS NULL THEN
        RETURN;
    END IF;

    UPDATE psicobloom_interno.eventos_notificaciones_push
    SET leida_en = now(),
        actualizado_en = now()
    WHERE id_usuario_destino = v_uid
      AND leida_en IS NULL;
END;
$$;

-- ---------------------------------------------------------------------------
-- 4. TRIGGERS ADITIVOS PARA PACIENTE, PROFESIONAL Y ADMINISTRADOR
--    Ningun fallo al encolar puede revertir una operacion de negocio.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION psicobloom_interno._trg_fcm_citas_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_id_usuario_prof UUID;
    v_nombre_paciente TEXT;
    v_modalidad TEXT;
    v_fecha_texto TEXT;
    v_hora_texto TEXT;
BEGIN
    IF NEW.estado IS DISTINCT FROM 'pendiente' THEN
        RETURN NEW;
    END IF;

    SELECT
        pr.id_usuario,
        COALESCE(NULLIF(trim(pp.nombre || ' ' || pp.apellido), ''), 'Un paciente'),
        COALESCE(NULLIF(trim(pr.modalidad), ''), 'Presencial'),
        to_char(d.fecha, 'DD/MM/YYYY'),
        to_char(d.hora_inicio, 'HH24:MI')
    INTO v_id_usuario_prof, v_nombre_paciente, v_modalidad, v_fecha_texto, v_hora_texto
    FROM public."Profesionales" pr
    JOIN public."Pacientes" pa ON pa.id_paciente = NEW.id_paciente
    JOIN psicobloom_interno.perfiles_compat pp ON pp.id = pa.id_usuario
    JOIN public."Disponibilidad" d ON d.id_disponibilidad = NEW.id_disponibilidad
    WHERE pr.id_profesional = NEW.id_profesional;

    IF v_id_usuario_prof IS NOT NULL THEN
        PERFORM psicobloom_interno._encolar_notificacion_push(
            'nueva_solicitud_cita_' || NEW.id_cita::text,
            v_id_usuario_prof,
            'profesional',
            'nueva_solicitud_cita',
            FALSE,
            'Nueva solicitud de cita',
            v_nombre_paciente || ' solicitó atención (' || v_modalidad || ') para el ' || v_fecha_texto || ' a las ' || v_hora_texto || '.',
            jsonb_build_object(
                'ruta', 'solicitudes_profesional',
                'filtro', 'pendientes',
                'id_cita', NEW.id_cita::text
            )
        );
    END IF;

    RETURN NEW;
EXCEPTION
    WHEN OTHERS THEN
        RAISE WARNING 'No se pudo encolar notificacion FCM de nueva cita (SQLSTATE %).', SQLSTATE;
        RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_fcm_citas_insert ON public."Citas";
CREATE TRIGGER trg_fcm_citas_insert
    AFTER INSERT ON public."Citas"
    FOR EACH ROW
    EXECUTE FUNCTION psicobloom_interno._trg_fcm_citas_insert();

CREATE OR REPLACE FUNCTION psicobloom_interno._trg_fcm_citas_update()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_id_usuario_pac UUID;
    v_id_usuario_prof UUID;
    v_nombre_pac TEXT;
    v_nombre_prof TEXT;
    v_modalidad TEXT;
    v_fecha DATE;
    v_fecha_texto TEXT;
    v_hora_texto TEXT;
    v_cancelaciones_7d BIGINT;
    v_admin RECORD;
BEGIN
    IF NEW.estado IS NOT DISTINCT FROM OLD.estado THEN
        RETURN NEW;
    END IF;

    SELECT
        pa.id_usuario,
        pr.id_usuario,
        COALESCE(NULLIF(trim(pp.nombre || ' ' || pp.apellido), ''), 'Un paciente'),
        COALESCE(NULLIF(trim(ppr.nombre || ' ' || ppr.apellido), ''), 'tu profesional'),
        COALESCE(NULLIF(trim(pr.modalidad), ''), 'Presencial'),
        d.fecha,
        to_char(d.fecha, 'DD/MM/YYYY'),
        to_char(d.hora_inicio, 'HH24:MI')
    INTO
        v_id_usuario_pac,
        v_id_usuario_prof,
        v_nombre_pac,
        v_nombre_prof,
        v_modalidad,
        v_fecha,
        v_fecha_texto,
        v_hora_texto
    FROM public."Pacientes" pa
    JOIN psicobloom_interno.perfiles_compat pp ON pp.id = pa.id_usuario
    JOIN public."Profesionales" pr ON pr.id_profesional = NEW.id_profesional
    JOIN psicobloom_interno.perfiles_compat ppr ON ppr.id = pr.id_usuario
    JOIN public."Disponibilidad" d ON d.id_disponibilidad = NEW.id_disponibilidad
    WHERE pa.id_paciente = NEW.id_paciente;

    -- 1. Cita aceptada por el profesional -> notificar al paciente
    IF OLD.estado = 'pendiente' AND NEW.estado = 'confirmada' AND v_id_usuario_pac IS NOT NULL THEN
        PERFORM psicobloom_interno._encolar_notificacion_push(
            'cita_confirmada_' || NEW.id_cita::text,
            v_id_usuario_pac,
            'paciente',
            'cita_confirmada',
            FALSE,
            'Cita confirmada',
            'Ps. ' || v_nombre_prof || ' aceptó tu cita para el ' || v_fecha_texto || ' a las ' || v_hora_texto || ' (' || v_modalidad || '). Toca para ver los datos de transferencia.',
            jsonb_build_object(
                'ruta', 'detalle_cita_paciente',
                'id_cita', NEW.id_cita::text,
                'mostrar_qr', 'true'
            )
        );
    END IF;

    -- 2. Solicitud rechazada por el profesional -> notificar al paciente
    IF OLD.estado = 'pendiente' AND NEW.estado = 'rechazada' AND v_id_usuario_pac IS NOT NULL THEN
        PERFORM psicobloom_interno._encolar_notificacion_push(
            'cita_rechazada_' || NEW.id_cita::text,
            v_id_usuario_pac,
            'paciente',
            'cita_rechazada',
            FALSE,
            'Solicitud no aprobada',
            'Ps. ' || v_nombre_prof || ' no pudo aceptar tu solicitud del ' || v_fecha_texto || ' a las ' || v_hora_texto || '. Puedes elegir otro horario.',
            jsonb_build_object(
                'ruta', 'mis_citas_paciente',
                'filtro', 'rechazadas',
                'id_cita', NEW.id_cita::text,
                'id_profesional', NEW.id_profesional::text
            )
        );
    END IF;

    -- 3. Cita cancelada -> notificar al profesional y evaluar moderacion si hay >= 3 en 7 dias
    IF NEW.estado = 'cancelada' THEN
        IF v_id_usuario_prof IS NOT NULL THEN
            PERFORM psicobloom_interno._encolar_notificacion_push(
                'cita_cancelada_prof_' || NEW.id_cita::text,
                v_id_usuario_prof,
                'profesional',
                'cita_cancelada_paciente',
                FALSE,
                'Cita cancelada',
                v_nombre_pac || ' canceló su cita del ' || v_fecha_texto || ' a las ' || v_hora_texto || '. El horario volvió a quedar disponible.',
                jsonb_build_object(
                    'ruta', 'agenda_profesional',
                    'id_cita', NEW.id_cita::text,
                    'fecha', to_char(v_fecha, 'YYYY-MM-DD')
                )
            );
        END IF;

        IF v_id_usuario_pac IS NOT NULL THEN
            SELECT count(*)
            INTO v_cancelaciones_7d
            FROM public."Citas" c
            WHERE c.id_paciente = NEW.id_paciente
              AND c.estado = 'cancelada'
              AND c.fecha_solicitud >= (now() - interval '7 days');

            IF v_cancelaciones_7d >= 3 THEN
                FOR v_admin IN
                    SELECT p.id
                    FROM psicobloom_interno.perfiles_compat p
                    WHERE p.rol = 'administrador'
                      AND p.cuenta_activa = TRUE
                LOOP
                    PERFORM psicobloom_interno._encolar_notificacion_push(
                        'alerta_moderacion_pac_' || v_id_usuario_pac::text || '_' || to_char(now() AT TIME ZONE 'America/Guayaquil', 'YYYY-MM-DD') || '_' || v_admin.id::text,
                        v_admin.id,
                        'administrador',
                        'alerta_moderacion',
                        TRUE,
                        'Alerta de moderación',
                        v_nombre_pac || ' (Paciente) registró ' || v_cancelaciones_7d || ' cancelaciones recientes. Revisa su historial.',
                        jsonb_build_object(
                            'ruta', 'admin_citas_usuario',
                            'id_usuario', v_id_usuario_pac::text
                        )
                    );
                END LOOP;
            END IF;
        END IF;
    END IF;

    RETURN NEW;
EXCEPTION
    WHEN OTHERS THEN
        RAISE WARNING 'No se pudo encolar notificacion FCM al actualizar cita (SQLSTATE %).', SQLSTATE;
        RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_fcm_citas_update ON public."Citas";
CREATE TRIGGER trg_fcm_citas_update
    AFTER UPDATE OF estado ON public."Citas"
    FOR EACH ROW
    EXECUTE FUNCTION psicobloom_interno._trg_fcm_citas_update();

CREATE OR REPLACE FUNCTION psicobloom_interno._trg_fcm_nuevo_profesional()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_nombre_prof TEXT;
    v_especialidad TEXT;
    v_admin RECORD;
BEGIN
    SELECT COALESCE(NULLIF(trim(p.nombre || ' ' || p.apellido), ''), 'Nuevo profesional')
    INTO v_nombre_prof
    FROM psicobloom_interno.perfiles_compat p
    WHERE p.id = NEW.id_usuario;

    SELECT COALESCE(NULLIF(trim(d.especialidad), ''), 'Psicología General')
    INTO v_especialidad
    FROM psicobloom_interno.detalle_profesional d
    WHERE d.id = NEW.id_profesional;

    FOR v_admin IN
        SELECT p.id
        FROM psicobloom_interno.perfiles_compat p
        WHERE p.rol = 'administrador'
          AND p.cuenta_activa = TRUE
    LOOP
        PERFORM psicobloom_interno._encolar_notificacion_push(
            'nuevo_prof_pendiente_' || NEW.id_profesional::text || '_' || v_admin.id::text,
            v_admin.id,
            'administrador',
            'nuevo_profesional_pendiente',
            FALSE,
            'Nuevo profesional por revisar',
            v_nombre_prof || ' (' || COALESCE(v_especialidad, 'Psicología General') || ') registró su perfil y espera aprobación.',
            jsonb_build_object(
                'ruta', 'admin_profesionales',
                'id_usuario_profesional', NEW.id_usuario::text,
                'id_profesional', NEW.id_profesional::text
            )
        );
    END LOOP;

    RETURN NEW;
EXCEPTION
    WHEN OTHERS THEN
        RAISE WARNING 'No se pudo encolar notificacion FCM de nuevo profesional (SQLSTATE %).', SQLSTATE;
        RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_fcm_nuevo_profesional ON public."Profesionales";
CREATE TRIGGER trg_fcm_nuevo_profesional
    AFTER INSERT ON public."Profesionales"
    FOR EACH ROW
    EXECUTE FUNCTION psicobloom_interno._trg_fcm_nuevo_profesional();

CREATE OR REPLACE FUNCTION psicobloom_interno._trg_fcm_revision_profesional()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_aprobacion TEXT;
    v_titulo TEXT;
    v_cuerpo TEXT;
BEGIN
    IF NEW.revisado_en IS NULL OR NEW.revisado_en IS NOT DISTINCT FROM OLD.revisado_en THEN
        RETURN NEW;
    END IF;

    SELECT p.aprobacion::TEXT
    INTO v_aprobacion
    FROM psicobloom_interno.perfiles_compat p
    WHERE p.id = NEW.id;

    IF v_aprobacion NOT IN ('aprobado', 'rechazado') THEN
        RETURN NEW;
    END IF;

    IF v_aprobacion = 'aprobado' THEN
        v_titulo := 'Perfil profesional aprobado';
        v_cuerpo := 'Tu perfil profesional fue aprobado. Ya eres visible para los pacientes y puedes publicar tus horarios.';
    ELSE
        v_titulo := 'Tu perfil profesional requiere ajustes';
        v_cuerpo := CASE
            WHEN NEW.motivo_rechazo IS NOT NULL AND char_length(trim(NEW.motivo_rechazo)) > 0
                THEN 'Tu perfil fue observado. Motivo: ' || trim(NEW.motivo_rechazo)
            ELSE 'Tu perfil profesional fue observado. Revisa y actualiza tus datos para volver a enviarlo.'
        END;
    END IF;

    PERFORM psicobloom_interno._encolar_notificacion_push(
        'revision_prof_' || NEW.id::text || '_' || extract(epoch FROM NEW.revisado_en)::bigint::text,
        NEW.id,
        'profesional',
        'resultado_revision_profesional',
        TRUE,
        v_titulo,
        v_cuerpo,
        jsonb_build_object(
            'ruta', 'perfil_profesional',
            'aprobacion', v_aprobacion
        )
    );

    RETURN NEW;
EXCEPTION
    WHEN OTHERS THEN
        RAISE WARNING 'No se pudo encolar notificacion FCM de revision profesional (SQLSTATE %).', SQLSTATE;
        RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_fcm_revision_profesional ON psicobloom_interno.revisiones_profesionales;
CREATE TRIGGER trg_fcm_revision_profesional
    AFTER UPDATE OF revisado_en ON psicobloom_interno.revisiones_profesionales
    FOR EACH ROW
    EXECUTE FUNCTION psicobloom_interno._trg_fcm_revision_profesional();

CREATE OR REPLACE FUNCTION psicobloom_interno._trg_fcm_auditoria_estado_cuenta()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_rol_objetivo TEXT;
    v_nombre_objetivo TEXT;
    v_motivo TEXT;
    v_es_deshabilitada BOOLEAN;
    v_admin RECORD;
BEGIN
    IF NEW.entidad IS DISTINCT FROM 'Usuarios'
       OR NEW.accion NOT IN ('Cuenta deshabilitada', 'Cuenta reactivada')
       OR NEW.id_objetivo IS NULL THEN
        RETURN NEW;
    END IF;

    SELECT
        p.rol::TEXT,
        COALESCE(NULLIF(trim(p.nombre || ' ' || p.apellido), ''), 'Usuario')
    INTO v_rol_objetivo, v_nombre_objetivo
    FROM psicobloom_interno.perfiles_compat p
    WHERE p.id = NEW.id_objetivo;

    IF v_rol_objetivo IS NULL THEN
        RETURN NEW;
    END IF;

    v_es_deshabilitada := (NEW.accion = 'Cuenta deshabilitada');
    v_motivo := COALESCE(NULLIF(trim(NEW.motivo), ''), NEW.detalle);

    -- 1. Notificacion critica directa al usuario afectado (paciente o profesional)
    IF v_rol_objetivo IN ('paciente', 'profesional', 'administrador') THEN
        PERFORM psicobloom_interno._encolar_notificacion_push(
            'estado_cuenta_' || NEW.id_auditoria::text || '_' || NEW.id_objetivo::text,
            NEW.id_objetivo,
            v_rol_objetivo,
            'cambio_estado_cuenta',
            TRUE,
            'Estado de cuenta actualizado',
            CASE WHEN v_es_deshabilitada
                THEN 'Tu cuenta fue desactivada. Motivo: ' || v_motivo
                ELSE 'Tu cuenta fue reactivada. Motivo: ' || v_motivo
            END,
            jsonb_build_object(
                'ruta', 'estado_cuenta',
                'accion', NEW.accion,
                'motivo', v_motivo
            )
        );
    END IF;

    -- 2. Confirmacion de auditoria a administradores activos
    FOR v_admin IN
        SELECT p.id
        FROM psicobloom_interno.perfiles_compat p
        WHERE p.rol = 'administrador'
          AND p.cuenta_activa = TRUE
    LOOP
        PERFORM psicobloom_interno._encolar_notificacion_push(
            'auditoria_cuenta_' || NEW.id_auditoria::text || '_' || v_admin.id::text,
            v_admin.id,
            'administrador',
            'auditoria_estado_cuenta',
            TRUE,
            'Auditoría de cuenta registrada',
            CASE WHEN v_es_deshabilitada
                THEN 'Se registró la desactivación de ' || v_nombre_objetivo || '. Motivo: ' || v_motivo
                ELSE 'Se registró la reactivación de ' || v_nombre_objetivo || '. Motivo: ' || v_motivo
            END,
            jsonb_build_object(
                'ruta', 'admin_usuarios',
                'id_usuario_objetivo', NEW.id_objetivo::text
            )
        );
    END LOOP;

    RETURN NEW;
EXCEPTION
    WHEN OTHERS THEN
        RAISE WARNING 'No se pudo encolar notificacion FCM de auditoria (SQLSTATE %).', SQLSTATE;
        RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_fcm_auditoria_estado_cuenta ON psicobloom_interno.auditoria_administracion;
CREATE TRIGGER trg_fcm_auditoria_estado_cuenta
    AFTER INSERT ON psicobloom_interno.auditoria_administracion
    FOR EACH ROW
    EXECUTE FUNCTION psicobloom_interno._trg_fcm_auditoria_estado_cuenta();

-- ---------------------------------------------------------------------------
-- 5. FUNCIONES PARA TAREAS PROGRAMADAS (pg_cron: RECORDATORIOS Y RESUMEN)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION psicobloom_interno.encolar_recordatorios_citas_fcm()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_encolados INTEGER := 0;
    v_cita RECORD;
BEGIN
    -- Ventana 24 horas antes (entre 23 h 45 m y 24 h 15 m, hora America/Guayaquil)
    FOR v_cita IN
        SELECT
            c.id_cita,
            pa.id_usuario AS id_usuario_pac,
            pr.id_usuario AS id_usuario_prof,
            COALESCE(NULLIF(trim(pp.nombre || ' ' || pp.apellido), ''), 'Tu paciente') AS nombre_pac,
            COALESCE(NULLIF(trim(ppr.nombre || ' ' || ppr.apellido), ''), 'Tu profesional') AS nombre_prof,
            COALESCE(NULLIF(trim(pr.modalidad), ''), 'Presencial') AS modalidad,
            to_char(d.fecha, 'DD/MM/YYYY') AS fecha_texto,
            to_char(d.hora_inicio, 'HH24:MI') AS hora_texto
        FROM public."Citas" c
        JOIN public."Disponibilidad" d ON d.id_disponibilidad = c.id_disponibilidad
        JOIN public."Pacientes" pa ON pa.id_paciente = c.id_paciente
        JOIN psicobloom_interno.perfiles_compat pp ON pp.id = pa.id_usuario
        JOIN public."Profesionales" pr ON pr.id_profesional = c.id_profesional
        JOIN psicobloom_interno.perfiles_compat ppr ON ppr.id = pr.id_usuario
        WHERE c.estado = 'confirmada'
          AND pp.cuenta_activa = TRUE
          AND ppr.cuenta_activa = TRUE
          AND ((d.fecha + d.hora_inicio) AT TIME ZONE 'America/Guayaquil')
              BETWEEN (now() + interval '23 hours 45 minutes')
                  AND (now() + interval '24 hours 15 minutes')
    LOOP
        PERFORM psicobloom_interno._encolar_notificacion_push(
            'rec_24h_pac_' || v_cita.id_cita::text,
            v_cita.id_usuario_pac,
            'paciente',
            'recordatorio_cita_24h',
            FALSE,
            'Recordatorio de cita mañana',
            'Tienes sesión con Ps. ' || v_cita.nombre_prof || ' mañana ' || v_cita.fecha_texto || ' a las ' || v_cita.hora_texto || ' (' || v_cita.modalidad || ').',
            jsonb_build_object(
                'ruta', 'detalle_cita_paciente',
                'id_cita', v_cita.id_cita::text
            )
        );
        PERFORM psicobloom_interno._encolar_notificacion_push(
            'rec_24h_prof_' || v_cita.id_cita::text,
            v_cita.id_usuario_prof,
            'profesional',
            'recordatorio_cita_24h',
            FALSE,
            'Agenda de mañana',
            'Tienes cita confirmada con ' || v_cita.nombre_pac || ' mañana ' || v_cita.fecha_texto || ' a las ' || v_cita.hora_texto || ' (' || v_cita.modalidad || ').',
            jsonb_build_object(
                'ruta', 'calendario_inicio_profesional',
                'id_cita', v_cita.id_cita::text
            )
        );
        v_encolados := v_encolados + 2;
    END LOOP;

    -- Ventana 1 hora antes (entre 45 min y 75 min, hora America/Guayaquil)
    FOR v_cita IN
        SELECT
            c.id_cita,
            pa.id_usuario AS id_usuario_pac,
            pr.id_usuario AS id_usuario_prof,
            COALESCE(NULLIF(trim(pp.nombre || ' ' || pp.apellido), ''), 'Tu paciente') AS nombre_pac,
            COALESCE(NULLIF(trim(ppr.nombre || ' ' || ppr.apellido), ''), 'Tu profesional') AS nombre_prof,
            COALESCE(NULLIF(trim(pr.modalidad), ''), 'Presencial') AS modalidad,
            to_char(d.hora_inicio, 'HH24:MI') AS hora_texto
        FROM public."Citas" c
        JOIN public."Disponibilidad" d ON d.id_disponibilidad = c.id_disponibilidad
        JOIN public."Pacientes" pa ON pa.id_paciente = c.id_paciente
        JOIN psicobloom_interno.perfiles_compat pp ON pp.id = pa.id_usuario
        JOIN public."Profesionales" pr ON pr.id_profesional = c.id_profesional
        JOIN psicobloom_interno.perfiles_compat ppr ON ppr.id = pr.id_usuario
        WHERE c.estado = 'confirmada'
          AND pp.cuenta_activa = TRUE
          AND ppr.cuenta_activa = TRUE
          AND ((d.fecha + d.hora_inicio) AT TIME ZONE 'America/Guayaquil')
              BETWEEN (now() + interval '45 minutes')
                  AND (now() + interval '75 minutes')
    LOOP
        PERFORM psicobloom_interno._encolar_notificacion_push(
            'rec_1h_pac_' || v_cita.id_cita::text,
            v_cita.id_usuario_pac,
            'paciente',
            'recordatorio_cita_1h',
            FALSE,
            'Tu cita comienza en 1 hora',
            'Sesión con Ps. ' || v_cita.nombre_prof || ' hoy a las ' || v_cita.hora_texto || ' (' || v_cita.modalidad || '). Toca para ver cómo llegar.',
            jsonb_build_object(
                'ruta', 'detalle_cita_paciente',
                'id_cita', v_cita.id_cita::text
            )
        );
        PERFORM psicobloom_interno._encolar_notificacion_push(
            'rec_1h_prof_' || v_cita.id_cita::text,
            v_cita.id_usuario_prof,
            'profesional',
            'recordatorio_cita_1h',
            FALSE,
            'Próxima cita en 1 hora',
            'Sesión con ' || v_cita.nombre_pac || ' hoy a las ' || v_cita.hora_texto || ' (' || v_cita.modalidad || ').',
            jsonb_build_object(
                'ruta', 'calendario_inicio_profesional',
                'id_cita', v_cita.id_cita::text
            )
        );
        v_encolados := v_encolados + 2;
    END LOOP;

    RETURN v_encolados;
END;
$$;

CREATE OR REPLACE FUNCTION psicobloom_interno.encolar_resumen_diario_admin_fcm()
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_fecha_hoy DATE := (now() AT TIME ZONE 'America/Guayaquil')::date;
    v_prof_pendientes BIGINT := 0;
    v_citas_conf_hoy BIGINT := 0;
    v_citas_pendientes BIGINT := 0;
    v_admin RECORD;
    v_encolados INTEGER := 0;
BEGIN
    SELECT count(*)
    INTO v_prof_pendientes
    FROM psicobloom_interno.perfiles_compat p
    WHERE p.rol = 'profesional'
      AND p.aprobacion = 'pendiente'
      AND p.cuenta_activa = TRUE;

    SELECT count(*)
    INTO v_citas_conf_hoy
    FROM public."Citas" c
    JOIN public."Disponibilidad" d ON d.id_disponibilidad = c.id_disponibilidad
    WHERE c.estado = 'confirmada'
      AND d.fecha = v_fecha_hoy;

    SELECT count(*)
    INTO v_citas_pendientes
    FROM public."Citas" c
    WHERE c.estado = 'pendiente';

    FOR v_admin IN
        SELECT p.id
        FROM psicobloom_interno.perfiles_compat p
        WHERE p.rol = 'administrador'
          AND p.cuenta_activa = TRUE
    LOOP
        PERFORM psicobloom_interno._encolar_notificacion_push(
            'resumen_diario_admin_' || to_char(v_fecha_hoy, 'YYYY-MM-DD') || '_' || v_admin.id::text,
            v_admin.id,
            'administrador',
            'resumen_diario_admin',
            FALSE,
            'Resumen diario PsicoBloom',
            v_prof_pendientes || ' profesionales por aprobar, ' || v_citas_conf_hoy || ' citas confirmadas hoy y ' || v_citas_pendientes || ' solicitudes pendientes.',
            jsonb_build_object(
                'ruta', 'admin_panel',
                'fecha', to_char(v_fecha_hoy, 'YYYY-MM-DD')
            )
        );
        v_encolados := v_encolados + 1;
    END LOOP;

    RETURN v_encolados;
END;
$$;

-- ---------------------------------------------------------------------------
-- 6. RPC EXCLUSIVAS DE service_role PARA LA EDGE FUNCTION DE DESPACHO FCM
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.reclamar_eventos_notificaciones_push(
    p_limite INTEGER DEFAULT 20,
    p_bloqueo_segundos INTEGER DEFAULT 60
)
RETURNS TABLE(
    id_evento UUID,
    id_usuario_destino UUID,
    rol_destino TEXT,
    tipo_evento TEXT,
    es_critico BOOLEAN,
    titulo TEXT,
    cuerpo TEXT,
    datos_json JSONB,
    intentos INTEGER,
    tokens_fcm TEXT[],
    cuenta_activa BOOLEAN,
    push_habilitado BOOLEAN,
    recordatorios_habilitados BOOLEAN,
    resumen_diario_habilitado BOOLEAN
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_limite INTEGER := GREATEST(1, LEAST(COALESCE(p_limite, 20), 50));
    v_bloqueo INTERVAL := make_interval(secs => GREATEST(15, LEAST(COALESCE(p_bloqueo_segundos, 60), 300)));
BEGIN
    UPDATE psicobloom_interno.eventos_notificaciones_push e
    SET estado = 'fallido',
        bloqueado_hasta = NULL,
        ultimo_error = 'MAXIMO_INTENTOS',
        actualizado_en = now()
    WHERE e.intentos >= 5
      AND (
        e.estado = 'pendiente'
        OR (e.estado = 'procesando' AND e.bloqueado_hasta <= now())
      );

    RETURN QUERY
    WITH candidatos AS (
        SELECT e.id_evento
        FROM psicobloom_interno.eventos_notificaciones_push e
        WHERE e.intentos < 5
          AND (
            (e.estado = 'pendiente' AND e.proximo_intento_en <= now())
            OR (e.estado = 'procesando' AND e.bloqueado_hasta IS NOT NULL AND e.bloqueado_hasta <= now())
          )
        ORDER BY e.creado_en ASC
        LIMIT v_limite
        FOR UPDATE OF e SKIP LOCKED
    ),
    actualizados AS (
        UPDATE psicobloom_interno.eventos_notificaciones_push e
        SET estado = 'procesando',
            bloqueado_hasta = now() + v_bloqueo,
            intentos = e.intentos + 1,
            actualizado_en = now()
        FROM candidatos c
        WHERE e.id_evento = c.id_evento
        RETURNING
            e.id_evento,
            e.id_usuario_destino,
            e.rol_destino,
            e.tipo_evento,
            e.es_critico,
            e.titulo,
            e.cuerpo,
            e.datos_json,
            e.intentos
    )
    SELECT
        a.id_evento,
        a.id_usuario_destino,
        a.rol_destino,
        a.tipo_evento,
        a.es_critico,
        a.titulo,
        a.cuerpo,
        a.datos_json,
        a.intentos,
        COALESCE(
            ARRAY(
                SELECT d.token_fcm
                FROM psicobloom_interno.dispositivos_fcm d
                WHERE d.id_usuario = a.id_usuario_destino
                  AND d.activo = TRUE
                ORDER BY d.actualizado_en DESC
            ),
            ARRAY[]::TEXT[]
        ) AS tokens_fcm,
        COALESCE(pc.cuenta_activa, FALSE) AS cuenta_activa,
        COALESCE(pref.push_habilitado, TRUE) AS push_habilitado,
        COALESCE(pref.recordatorios_habilitados, TRUE) AS recordatorios_habilitados,
        COALESCE(pref.resumen_diario_habilitado, TRUE) AS resumen_diario_habilitado
    FROM actualizados a
    LEFT JOIN psicobloom_interno.perfiles_compat pc
        ON pc.id = a.id_usuario_destino
    LEFT JOIN psicobloom_interno.preferencias_notificaciones pref
        ON pref.id_usuario = a.id_usuario_destino;
END;
$$;

CREATE OR REPLACE FUNCTION public.finalizar_evento_notificacion_push(
    p_id_evento UUID,
    p_intento_esperado INTEGER,
    p_estado TEXT,
    p_ultimo_error TEXT DEFAULT NULL,
    p_proximo_intento_en TIMESTAMPTZ DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_filas INTEGER;
    v_estado_normalizado TEXT := lower(trim(COALESCE(p_estado, '')));
BEGIN
    IF v_estado_normalizado NOT IN ('enviado', 'omitido', 'fallido', 'pendiente', 'reintentar')
       OR p_id_evento IS NULL
       OR p_intento_esperado IS NULL THEN
        RAISE EXCEPTION 'Resultado o reserva inválidos.' USING ERRCODE = '22023';
    END IF;

    UPDATE psicobloom_interno.eventos_notificaciones_push e
    SET estado = CASE
            WHEN v_estado_normalizado IN ('pendiente', 'reintentar') AND e.intentos < 5 THEN 'pendiente'
            WHEN v_estado_normalizado IN ('pendiente', 'reintentar') THEN 'fallido'
            ELSE v_estado_normalizado
        END,
        enviado_en = CASE WHEN v_estado_normalizado = 'enviado' THEN now() ELSE e.enviado_en END,
        proximo_intento_en = CASE
            WHEN v_estado_normalizado IN ('pendiente', 'reintentar')
                THEN COALESCE(p_proximo_intento_en, now() + interval '1 minute')
            ELSE e.proximo_intento_en
        END,
        bloqueado_hasta = NULL,
        ultimo_error = CASE
            WHEN v_estado_normalizado = 'enviado' THEN NULL
            ELSE left(p_ultimo_error, 180)
        END,
        actualizado_en = now()
    WHERE e.id_evento = p_id_evento
      AND e.estado = 'procesando'
      AND e.intentos = p_intento_esperado
      AND e.bloqueado_hasta > now();

    GET DIAGNOSTICS v_filas = ROW_COUNT;
    RETURN v_filas = 1;
END;
$$;

CREATE OR REPLACE FUNCTION public.desactivar_tokens_fcm_invalidos(
    p_tokens TEXT[]
)
RETURNS INTEGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_filas INTEGER := 0;
BEGIN
    IF p_tokens IS NULL OR array_length(p_tokens, 1) IS NULL THEN
        RETURN 0;
    END IF;

    UPDATE psicobloom_interno.dispositivos_fcm
    SET activo = FALSE,
        actualizado_en = now()
    WHERE token_fcm = ANY(p_tokens)
      AND activo = TRUE;

    GET DIAGNOSTICS v_filas = ROW_COUNT;
    RETURN v_filas;
END;
$$;

-- ---------------------------------------------------------------------------
-- 7. PRIVILEGIOS MINIMOS DE EJECUCION
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION
    psicobloom_interno._encolar_notificacion_push(TEXT, UUID, TEXT, TEXT, BOOLEAN, TEXT, TEXT, JSONB),
    psicobloom_interno._trg_fcm_citas_insert(),
    psicobloom_interno._trg_fcm_citas_update(),
    psicobloom_interno._trg_fcm_nuevo_profesional(),
    psicobloom_interno._trg_fcm_revision_profesional(),
    psicobloom_interno._trg_fcm_auditoria_estado_cuenta(),
    psicobloom_interno.encolar_recordatorios_citas_fcm(),
    psicobloom_interno.encolar_resumen_diario_admin_fcm(),
    public.registrar_token_fcm_propio(TEXT, TEXT),
    public.eliminar_token_fcm_propio(TEXT),
    public.obtener_preferencias_notificaciones_propias(),
    public.guardar_preferencias_notificaciones_propias(BOOLEAN, BOOLEAN, BOOLEAN),
    public.listar_notificaciones_propias(INTEGER),
    public.marcar_notificacion_leida_propia(UUID),
    public.marcar_todas_notificaciones_leidas_propias(),
    public.reclamar_eventos_notificaciones_push(INTEGER, INTEGER),
    public.finalizar_evento_notificacion_push(UUID, INTEGER, TEXT, TEXT, TIMESTAMPTZ),
    public.desactivar_tokens_fcm_invalidos(TEXT[])
    FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.registrar_token_fcm_propio(TEXT, TEXT),
    public.eliminar_token_fcm_propio(TEXT),
    public.obtener_preferencias_notificaciones_propias(),
    public.guardar_preferencias_notificaciones_propias(BOOLEAN, BOOLEAN, BOOLEAN),
    public.listar_notificaciones_propias(INTEGER),
    public.marcar_notificacion_leida_propia(UUID),
    public.marcar_todas_notificaciones_leidas_propias()
    TO authenticated;

GRANT EXECUTE ON FUNCTION
    public.reclamar_eventos_notificaciones_push(INTEGER, INTEGER),
    public.finalizar_evento_notificacion_push(UUID, INTEGER, TEXT, TEXT, TIMESTAMPTZ),
    public.desactivar_tokens_fcm_invalidos(TEXT[])
    TO service_role;

COMMIT;
