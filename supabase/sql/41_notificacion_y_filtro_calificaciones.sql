-- =============================================================================
-- SCRIPT 41 — NOTIFICACION DE ATENCION FINALIZADA Y SOPORTE DE FILTRO HISTORIAL
-- Proyecto: PsicoBloom (esquemas: public y psicobloom_interno)
-- Ejecutar en: Supabase > SQL Editor como postgres (despues de 35 y 39)
--
-- Proposito:
--   1. Incorporar `finalizada_en` en public.listar_citas_paciente_propias()
--      conservando todas las columnas, permisos y orden existentes.
--   2. Ampliar psicobloom_interno._trg_fcm_citas_update() (Script 35) para
--      encolar un unico aviso opcional al paciente cuando una cita pasa de
--      'confirmada' a 'finalizada', sin datos sensibles externos y sin
--      duplicados ni avisos retrospectivos.
-- =============================================================================
BEGIN;

-- ---------------------------------------------------------------------------
-- 1. LISTADO DE CITAS DEL PACIENTE CON finalizada_en
-- ---------------------------------------------------------------------------
DROP FUNCTION IF EXISTS public.listar_citas_paciente_propias();

CREATE FUNCTION public.listar_citas_paciente_propias()
RETURNS TABLE(
    id_cita UUID,
    id_paciente UUID,
    id_profesional UUID,
    id_disponibilidad UUID,
    nombre_profesional TEXT,
    especialidad_profesional TEXT,
    modalidad_profesional TEXT,
    direccion_consultorio TEXT,
    fecha DATE,
    hora_inicio TIME WITHOUT TIME ZONE,
    hora_fin TIME WITHOUT TIME ZONE,
    estado TEXT,
    fecha_solicitud TIMESTAMPTZ,
    finalizada_en TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_id_paciente UUID;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'paciente' THEN
        RAISE EXCEPTION 'Se requiere una cuenta de paciente activa para consultar tus citas.'
            USING ERRCODE = '42501';
    END IF;

    SELECT pa.id_paciente
    INTO v_id_paciente
    FROM public."Pacientes" pa
    WHERE pa.id_usuario = auth.uid();

    IF v_id_paciente IS NULL THEN
        RAISE EXCEPTION 'No se encontro el registro de paciente asociado a tu cuenta.'
            USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        c.id_cita,
        c.id_paciente,
        c.id_profesional,
        c.id_disponibilidad,
        trim(p.nombre || ' ' || p.apellido) AS nombre_profesional,
        COALESCE(
            (
                SELECT string_agg(e.nombre, ', ' ORDER BY e.nombre)
                FROM public."ProfesionalEspecialidad" pe
                JOIN public."Especialidades" e ON e.id_especialidad = pe.id_especialidad
                WHERE pe.id_profesional = pr.id_profesional
            ),
            NULLIF(trim(dp.especialidad), ''),
            'Psicología General'
        ) AS especialidad_profesional,
        COALESCE(pr.modalidad, 'Presencial') AS modalidad_profesional,
        COALESCE(pr.direccion_consultorio, '') AS direccion_consultorio,
        d.fecha,
        d.hora_inicio,
        d.hora_fin,
        c.estado,
        c.fecha_solicitud,
        c.finalizada_en
    FROM public."Citas" c
    JOIN public."Disponibilidad" d
      ON d.id_disponibilidad = c.id_disponibilidad
     AND d.id_profesional = c.id_profesional
    JOIN public."Profesionales" pr ON pr.id_profesional = c.id_profesional
    JOIN psicobloom_interno.perfiles_compat p ON p.id = pr.id_usuario
    LEFT JOIN psicobloom_interno.detalle_profesional dp ON dp.id = pr.id_profesional
    WHERE c.id_paciente = v_id_paciente
    ORDER BY d.fecha ASC, d.hora_inicio ASC, c.fecha_solicitud DESC;
END;
$$;

REVOKE ALL ON FUNCTION public.listar_citas_paciente_propias() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.listar_citas_paciente_propias() TO authenticated;

-- ---------------------------------------------------------------------------
-- 2. TRIGGER DE NOTIFICACIONES: CONSERVA RAMAS DE SCRIPT 35 Y AGREGA FINALIZADA
-- ---------------------------------------------------------------------------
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

    -- 4. Cita finalizada -> aviso opcional unico para calificar (sin datos del profesional ni clinicos)
    IF OLD.estado = 'confirmada' AND NEW.estado = 'finalizada' AND v_id_usuario_pac IS NOT NULL THEN
        PERFORM psicobloom_interno._encolar_notificacion_push(
            'cita_finalizada_calificar_' || NEW.id_cita::text,
            v_id_usuario_pac,
            'paciente',
            'cita_finalizada_calificar',
            FALSE,
            '¿Cómo fue tu atención?',
            'Si deseas, puedes compartir tu experiencia con una calificación.',
            jsonb_build_object(
                'ruta', 'calificar_atencion',
                'tipo_evento', 'cita_finalizada_calificar',
                'id_cita', NEW.id_cita::text
            )
        );
    END IF;

    RETURN NEW;
EXCEPTION
    WHEN OTHERS THEN
        RAISE WARNING 'No se pudo encolar notificacion FCM al actualizar cita (SQLSTATE %).', SQLSTATE;
        RETURN NEW;
END;
$$;

COMMIT;
