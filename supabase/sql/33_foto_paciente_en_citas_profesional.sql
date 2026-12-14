-- =============================================================================
-- SCRIPT 33 — EXPOSICION AUTORIZADA DE FOTO DEL PACIENTE EN CITAS DEL PROFESIONAL
-- Proyecto: PsicoBloom (esquema: public)
-- Ejecutar en: Supabase > SQL Editor como postgres (revisar antes de ejecutar)
-- Prerrequisitos:
--   - 10_respuesta_citas_profesional.sql
--   - 24_foto_perfil_paciente.sql (columna public."Pacientes".foto_url)
--
-- Proposito:
--   Incluir la columna `foto_paciente_url` (proveniente de public."Pacientes".foto_url)
--   en la RPC `public.listar_citas_profesional_propias()`, para que el profesional
--   autenticado, activo y aprobado visualice la fotografia actualizada de los
--   pacientes vinculados exclusivamente a sus propias citas.
--
-- Seguridad:
--   - Mantiene SECURITY DEFINER y search_path fijo (pg_catalog, pg_temp).
--   - Conserva validacion estricta de rol 'profesional', propiedad por auth.uid()
--     y estado publicable (`public._profesional_es_publicable(v_id_profesional)`).
--   - Filtra estrictamente `WHERE c.id_profesional = v_id_profesional`.
--   - No modifica politicas RLS ni amplia permisos de lectura sobre public."Pacientes".
--   - No modifica `responder_solicitud_cita_profesional`, adelantos ni cancelaciones.
-- =============================================================================
BEGIN;

-- PostgreSQL exige eliminar la funcion previa cuando se agrega una columna a RETURNS TABLE.
DROP FUNCTION IF EXISTS public.listar_citas_profesional_propias();

CREATE FUNCTION public.listar_citas_profesional_propias()
RETURNS TABLE(
    id_cita UUID,
    id_paciente UUID,
    id_profesional UUID,
    id_disponibilidad UUID,
    nombre_paciente TEXT,
    foto_paciente_url TEXT,
    modalidad_profesional TEXT,
    fecha DATE,
    hora_inicio TIME WITHOUT TIME ZONE,
    hora_fin TIME WITHOUT TIME ZONE,
    estado TEXT,
    estado_disponibilidad TEXT,
    fecha_solicitud TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_id_profesional UUID;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'profesional' THEN
        RAISE EXCEPTION 'Se requiere una cuenta de profesional activa para consultar solicitudes de citas.'
            USING ERRCODE = '42501';
    END IF;

    SELECT pr.id_profesional
    INTO v_id_profesional
    FROM public."Profesionales" pr
    WHERE pr.id_usuario = auth.uid();

    IF v_id_profesional IS NULL THEN
        RAISE EXCEPTION 'No se encontro el registro profesional asociado a tu cuenta.'
            USING ERRCODE = '42501';
    END IF;

    IF NOT public._profesional_es_publicable(v_id_profesional) THEN
        RAISE EXCEPTION 'Tu perfil profesional debe estar aprobado y activo para gestionar solicitudes de citas.'
            USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        c.id_cita,
        c.id_paciente,
        c.id_profesional,
        c.id_disponibilidad,
        trim(p.nombre || ' ' || p.apellido) AS nombre_paciente,
        pa.foto_url AS foto_paciente_url,
        COALESCE(pr.modalidad, 'Presencial') AS modalidad_profesional,
        d.fecha,
        d.hora_inicio,
        d.hora_fin,
        c.estado,
        d.estado AS estado_disponibilidad,
        c.fecha_solicitud
    FROM public."Citas" c
    JOIN public."Disponibilidad" d
      ON d.id_disponibilidad = c.id_disponibilidad
     AND d.id_profesional = c.id_profesional
    JOIN public."Profesionales" pr ON pr.id_profesional = c.id_profesional
    JOIN public."Pacientes" pa ON pa.id_paciente = c.id_paciente
    JOIN psicobloom_interno.perfiles_compat p ON p.id = pa.id_usuario
    WHERE c.id_profesional = v_id_profesional
    ORDER BY d.fecha ASC, d.hora_inicio ASC, c.fecha_solicitud DESC;
END;
$$;

REVOKE ALL ON FUNCTION public.listar_citas_profesional_propias()
    FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.listar_citas_profesional_propias()
    TO authenticated;

COMMIT;
