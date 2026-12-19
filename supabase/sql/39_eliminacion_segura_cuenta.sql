-- =============================================================================
-- SCRIPT 39 — ELIMINACION SEGURA DE CUENTA (PACIENTE Y PROFESIONAL)
-- Proyecto: PsicoBloom (esquemas: public y psicobloom_interno)
-- Ejecutar en: Supabase > SQL Editor como postgres (DESPUES de 31, 35 y 38)
--
-- Garantias de integridad y seguridad:
--   1. Nunca permite auto-eliminar cuentas con rol 'administrador'.
--   2. Bloquea estrictamente la baja si el usuario mantiene:
--      - Citas activas ('pendiente' o 'confirmada').
--      - Adelantos en proceso o con incidencias abiertas.
--      - Devoluciones o verificaciones de pago pendientes tras cancelacion.
--   3. Preserva la integridad referencial (ON DELETE RESTRICT en adelantos y
--      cancelaciones):
--      - Si el usuario NO tiene historial protegido (Citas/Adelantos/Cancelaciones),
--        limpia datos auxiliares y devuelve modo_baja = 'eliminacion_total' para
--        que la Edge Function eliminar-cuenta elimine el usuario de auth.users.
--      - Si el usuario SI tiene historial historico/financiero cerrado, desactiva
--        la cuenta, anonimiza datos personales no esenciales, limpia tokens FCM,
--        favoritos y horarios libres futuros, y devuelve
--        modo_baja = 'anonimizacion_bloqueo' para revocar acceso y bloquear el
--        usuario en auth.users sin romper ninguna llave foranea.
--   4. La funcion de ejecucion definitiva esta revocada a PUBLIC/anon/authenticated
--      y otorgada EXCLUSIVAMENTE a service_role (invocada desde la Edge Function).
-- =============================================================================
BEGIN;

CREATE SCHEMA IF NOT EXISTS psicobloom_interno;

-- ---------------------------------------------------------------------------
-- 1. AUDITORIA INTERNA DE BAJAS SOLICITADAS POR USUARIOS
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS psicobloom_interno.bajas_cuentas_usuarios (
    id_baja UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    id_usuario UUID NOT NULL,
    rol TEXT NOT NULL CHECK (rol IN ('paciente', 'profesional')),
    modo_baja TEXT NOT NULL CHECK (modo_baja IN ('eliminacion_total', 'anonimizacion_bloqueo')),
    motivo_usuario TEXT NULL,
    ejecutado_en TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE psicobloom_interno.bajas_cuentas_usuarios ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE psicobloom_interno.bajas_cuentas_usuarios
    FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. FUNCION AUXILIAR INTERNA DE EVALUACION DE BLOQUEOS
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION psicobloom_interno._evaluar_elegibilidad_baja_usuario(
    p_id_usuario UUID
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_rol TEXT;
    v_cuenta_activa BOOLEAN;
    v_id_paciente UUID;
    v_id_profesional UUID;
    v_citas_activas INTEGER := 0;
    v_adelantos_pendientes INTEGER := 0;
    v_incidencias_abiertas INTEGER := 0;
    v_devoluciones_pendientes INTEGER := 0;
    v_total_citas_historicas INTEGER := 0;
    v_total_adelantos_historicos INTEGER := 0;
    v_total_cancelaciones_historicas INTEGER := 0;
    v_tiene_historial_protegido BOOLEAN := FALSE;
    v_puede_eliminar BOOLEAN := FALSE;
    v_motivo_bloqueo TEXT := NULL;
BEGIN
    SELECT p.rol::TEXT, p.cuenta_activa
    INTO v_rol, v_cuenta_activa
    FROM psicobloom_interno.perfiles_compat p
    WHERE p.id = p_id_usuario;

    IF NOT FOUND THEN
        RETURN jsonb_build_object(
            'puede_eliminar', FALSE,
            'codigo', 'PERFIL_NO_ENCONTRADO',
            'motivo_bloqueo', 'No se encontró un perfil válido para esta cuenta.'
        );
    END IF;

    IF v_cuenta_activa IS DISTINCT FROM TRUE THEN
        RETURN jsonb_build_object(
            'puede_eliminar', FALSE,
            'codigo', 'CUENTA_INACTIVA',
            'motivo_bloqueo', 'Tu cuenta no se encuentra activa en este momento.'
        );
    END IF;

    IF v_rol NOT IN ('paciente', 'profesional') THEN
        RETURN jsonb_build_object(
            'puede_eliminar', FALSE,
            'codigo', 'ROL_NO_PERMITIDO',
            'motivo_bloqueo', 'Las cuentas administrativas no pueden eliminarse desde la aplicación.'
        );
    END IF;

    SELECT pa.id_paciente INTO v_id_paciente
    FROM public."Pacientes" pa
    WHERE pa.id_usuario = p_id_usuario;

    SELECT pr.id_profesional INTO v_id_profesional
    FROM public."Profesionales" pr
    WHERE pr.id_usuario = p_id_usuario;

    -- 1) Citas activas (pendiente o confirmada) como paciente o profesional
    SELECT count(*)
    INTO v_citas_activas
    FROM public."Citas" c
    WHERE c.estado IN ('pendiente', 'confirmada')
      AND (
          (v_id_paciente IS NOT NULL AND c.id_paciente = v_id_paciente)
          OR (v_id_profesional IS NOT NULL AND c.id_profesional = v_id_profesional)
      );

    -- 2) Adelantos aun en tramite o con incidencia activa
    IF to_regclass('psicobloom_interno.adelantos_citas') IS NOT NULL THEN
        SELECT count(*)
        INTO v_adelantos_pendientes
        FROM psicobloom_interno.adelantos_citas a
        WHERE a.estado_adelanto IN (
            'pendiente_aceptacion',
            'pendiente_adelanto',
            'comprobante_en_revision',
            'observado',
            'incidencia_pago'
        )
          AND (
              (v_id_paciente IS NOT NULL AND a.id_paciente = v_id_paciente)
              OR (v_id_profesional IS NOT NULL AND a.id_profesional = v_id_profesional)
          );

        SELECT count(*)
        INTO v_total_adelantos_historicos
        FROM psicobloom_interno.adelantos_citas a
        WHERE (v_id_paciente IS NOT NULL AND a.id_paciente = v_id_paciente)
           OR (v_id_profesional IS NOT NULL AND a.id_profesional = v_id_profesional);
    END IF;

    -- 3) Incidencias de adelanto sin resolver
    IF to_regclass('psicobloom_interno.incidencias_adelanto') IS NOT NULL
       AND to_regclass('psicobloom_interno.adelantos_citas') IS NOT NULL THEN
        SELECT count(*)
        INTO v_incidencias_abiertas
        FROM psicobloom_interno.incidencias_adelanto i
        JOIN psicobloom_interno.adelantos_citas a ON a.id_cita = i.id_cita
        WHERE i.estado_incidencia IN ('pendiente_revision', 'en_revision')
          AND (
              (v_id_paciente IS NOT NULL AND a.id_paciente = v_id_paciente)
              OR (v_id_profesional IS NOT NULL AND a.id_profesional = v_id_profesional)
          );
    END IF;

    -- 4) Cancelaciones con verificacion de pago o devolucion pendiente
    IF to_regclass('psicobloom_interno.cancelaciones_citas') IS NOT NULL THEN
        SELECT count(*)
        INTO v_devoluciones_pendientes
        FROM psicobloom_interno.cancelaciones_citas x
        JOIN public."Citas" c ON c.id_cita = x.id_cita
        WHERE (
            (v_id_paciente IS NOT NULL AND c.id_paciente = v_id_paciente)
            OR (v_id_profesional IS NOT NULL AND c.id_profesional = v_id_profesional)
        )
          AND (
              x.estado_pago = 'pendiente_verificacion'
              OR (
                  x.corresponde_devolucion = TRUE
                  AND x.estado_pago = 'recibido'
                  AND x.monto_adelanto > 0
                  AND x.ruta_comprobante_devolucion IS NULL
              )
          );

        SELECT count(*)
        INTO v_total_cancelaciones_historicas
        FROM psicobloom_interno.cancelaciones_citas x
        LEFT JOIN public."Citas" c ON c.id_cita = x.id_cita
        WHERE x.cancelada_por = p_id_usuario
           OR x.pago_revisado_por = p_id_usuario
           OR x.devolucion_registrada_por = p_id_usuario
           OR (v_id_paciente IS NOT NULL AND c.id_paciente = v_id_paciente)
           OR (v_id_profesional IS NOT NULL AND c.id_profesional = v_id_profesional);
    END IF;

    SELECT count(*)
    INTO v_total_citas_historicas
    FROM public."Citas" c
    WHERE (v_id_paciente IS NOT NULL AND c.id_paciente = v_id_paciente)
       OR (v_id_profesional IS NOT NULL AND c.id_profesional = v_id_profesional);

    v_tiene_historial_protegido :=
        (v_total_citas_historicas > 0)
        OR (v_total_adelantos_historicos > 0)
        OR (v_total_cancelaciones_historicas > 0);

    IF v_citas_activas > 0 THEN
        v_motivo_bloqueo :=
            'Tienes ' || v_citas_activas || ' cita(s) pendiente(s) o confirmada(s). Cancela o concluye tus citas activas antes de eliminar tu cuenta.';
    ELSIF v_adelantos_pendientes > 0 OR v_incidencias_abiertas > 0 THEN
        v_motivo_bloqueo :=
            'Tienes adelantos o incidencias de pago en trámite. Espera a que concluyan antes de eliminar tu cuenta.';
    ELSIF v_devoluciones_pendientes > 0 THEN
        v_motivo_bloqueo :=
            'Tienes ' || v_devoluciones_pendientes || ' devolución(es) o verificación(es) de pago pendiente(s) tras una cancelación. Completa esa gestión antes de eliminar tu cuenta.';
    ELSE
        v_puede_eliminar := TRUE;
    END IF;

    RETURN jsonb_build_object(
        'puede_eliminar', v_puede_eliminar,
        'rol', v_rol,
        'citas_activas', v_citas_activas,
        'adelantos_pendientes', v_adelantos_pendientes,
        'incidencias_abiertas', v_incidencias_abiertas,
        'devoluciones_pendientes', v_devoluciones_pendientes,
        'tiene_historial_protegido', v_tiene_historial_protegido,
        'motivo_bloqueo', v_motivo_bloqueo
    );
END;
$$;

REVOKE ALL ON FUNCTION psicobloom_interno._evaluar_elegibilidad_baja_usuario(UUID)
    FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. RPC PUBLICA DE SOLO LECTURA: verificar_elegibilidad_eliminacion_cuenta()
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.verificar_elegibilidad_eliminacion_cuenta()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Debes iniciar sesión para verificar tu cuenta.'
            USING ERRCODE = '42501';
    END IF;

    RETURN psicobloom_interno._evaluar_elegibilidad_baja_usuario(auth.uid());
END;
$$;

REVOKE ALL ON FUNCTION public.verificar_elegibilidad_eliminacion_cuenta()
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.verificar_elegibilidad_eliminacion_cuenta()
    TO authenticated;

-- ---------------------------------------------------------------------------
-- 4. RPC EXCLUSIVA DE SERVIDOR (service_role): ejecutar_baja_segura_cuenta_servidor
--    Valida bajo bloqueo transaccional, limpia dependencias seguras y decide
--    entre 'eliminacion_total' o 'anonimizacion_bloqueo' sin romper ninguna FK.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.ejecutar_baja_segura_cuenta_servidor(
    p_id_usuario UUID,
    p_motivo TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_eval JSONB;
    v_rol TEXT;
    v_tiene_historial BOOLEAN;
    v_id_paciente UUID;
    v_id_profesional UUID;
    v_modo_baja TEXT;
    v_motivo_limpio TEXT := NULLIF(left(trim(COALESCE(p_motivo, '')), 250), '');
BEGIN
    IF p_id_usuario IS NULL THEN
        RAISE EXCEPTION 'Identificador de usuario requerido.' USING ERRCODE = '22023';
    END IF;

    -- Bloqueo serializado por usuario para evitar citas/adelantos simultaneos durante la baja.
    PERFORM pg_advisory_xact_lock(hashtext('psicobloom_baja_cuenta_' || p_id_usuario::TEXT));

    PERFORM 1
    FROM public."Usuarios" u
    WHERE u.id_usuario = p_id_usuario
    FOR UPDATE;

    SELECT pa.id_paciente INTO v_id_paciente
    FROM public."Pacientes" pa
    WHERE pa.id_usuario = p_id_usuario
    FOR UPDATE;

    SELECT pr.id_profesional INTO v_id_profesional
    FROM public."Profesionales" pr
    WHERE pr.id_usuario = p_id_usuario
    FOR UPDATE;

    v_eval := psicobloom_interno._evaluar_elegibilidad_baja_usuario(p_id_usuario);
    IF COALESCE((v_eval->>'puede_eliminar')::BOOLEAN, FALSE) IS DISTINCT FROM TRUE THEN
        RAISE EXCEPTION '%',
            COALESCE(v_eval->>'motivo_bloqueo', 'La cuenta no cumple los requisitos para eliminarse en este momento.')
            USING ERRCODE = '23P01';
    END IF;

    v_rol := v_eval->>'rol';
    v_tiene_historial := COALESCE((v_eval->>'tiene_historial_protegido')::BOOLEAN, FALSE);

    -- Limpieza comun segura de datos operativos no historicos.
    IF to_regclass('psicobloom_interno.dispositivos_fcm') IS NOT NULL THEN
        DELETE FROM psicobloom_interno.dispositivos_fcm WHERE id_usuario = p_id_usuario;
    END IF;

    IF to_regclass('psicobloom_interno.preferencias_notificaciones') IS NOT NULL THEN
        DELETE FROM psicobloom_interno.preferencias_notificaciones WHERE id_usuario = p_id_usuario;
    END IF;

    IF to_regclass('psicobloom_interno.favoritos_paciente') IS NOT NULL THEN
        IF v_id_paciente IS NOT NULL THEN
            DELETE FROM psicobloom_interno.favoritos_paciente WHERE id_paciente = v_id_paciente;
        END IF;
        IF v_id_profesional IS NOT NULL THEN
            DELETE FROM psicobloom_interno.favoritos_paciente WHERE id_profesional = v_id_profesional;
        END IF;
    END IF;

    -- Quitar horarios disponibles futuros del profesional para que nadie pueda agendar.
    IF v_id_profesional IS NOT NULL THEN
        DELETE FROM public."Disponibilidad" d
        WHERE d.id_profesional = v_id_profesional
          AND d.estado IN ('disponible', 'bloqueada')
          AND NOT EXISTS (
              SELECT 1 FROM public."Citas" c WHERE c.id_disponibilidad = d.id_disponibilidad
          );
    END IF;

    IF v_tiene_historial THEN
        -- Preserva integridad referencial de citas/adelantos/cancelaciones cerradas
        -- anonimizando el perfil y desactivando la cuenta de forma permanente.
        v_modo_baja := 'anonimizacion_bloqueo';

        UPDATE psicobloom_interno.perfiles_compat
        SET nombre = 'Cuenta',
            apellido = 'Eliminada',
            cuenta_activa = FALSE
        WHERE id = p_id_usuario;

        UPDATE public."Usuarios"
        SET motivo_estado_cuenta = 'Cuenta eliminada por solicitud del titular',
            motivo_estado_actualizado_en = now()
        WHERE id_usuario = p_id_usuario;

        IF v_id_paciente IS NOT NULL THEN
            UPDATE public."Pacientes"
            SET foto_url = NULL,
                foto_public_id = NULL,
                foto_actualizada_en = now()
            WHERE id_paciente = v_id_paciente;
        END IF;

        IF v_id_profesional IS NOT NULL THEN
            UPDATE public."Profesionales"
            SET foto_url = NULL,
                descripcion = NULL,
                telefono_contacto = NULL,
                direccion_consultorio = NULL,
                latitud = NULL,
                longitud = NULL
            WHERE id_profesional = v_id_profesional;
        END IF;
    ELSE
        -- Sin historial protegido: la Edge Function puede eliminar auth.users por completo.
        v_modo_baja := 'eliminacion_total';

        UPDATE psicobloom_interno.perfiles_compat
        SET cuenta_activa = FALSE
        WHERE id = p_id_usuario;
    END IF;

    INSERT INTO psicobloom_interno.bajas_cuentas_usuarios (
        id_usuario, rol, modo_baja, motivo_usuario
    )
    VALUES (
        p_id_usuario, v_rol, v_modo_baja, v_motivo_limpio
    );

    RETURN jsonb_build_object(
        'ok', TRUE,
        'modo_baja', v_modo_baja,
        'rol', v_rol
    );
END;
$$;

REVOKE ALL ON FUNCTION public.ejecutar_baja_segura_cuenta_servidor(UUID, TEXT)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.ejecutar_baja_segura_cuenta_servidor(UUID, TEXT)
    TO service_role;

COMMIT;
