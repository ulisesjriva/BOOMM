-- =============================================================================
-- SCRIPT 39 — CONFIRMACION DE ATENCION Y CALIFICACIONES DE PROFESIONALES
-- Proyecto: PsicoBloom (esquemas: public y psicobloom_interno)
-- Ejecutar en: Supabase > SQL Editor como postgres (despues de Script 38)
--
-- Proposito:
--   1. Registrar en public."Citas" la marca de finalizacion (finalizada_en,
--      finalizada_por) y habilitar la transicion segura 'confirmada' ->
--      'finalizada' unicamente por el profesional titular tras concluir el
--      horario en America/Guayaquil.
--   2. Almacenar en psicobloom_interno una unica valoracion vigente (1..5
--      estrellas enteras, sin comentarios) por pareja (id_paciente,
--      id_profesional) y registrar cada cita consumida para impedir reenvios y
--      sobrescrituras desde citas anteriores a la ultima atencion valorada.
--   3. Exponer RPCs seguras (SECURITY DEFINER) para finalizar citas, calificar,
--      consultar valoraciones y citas calificables del paciente, y leer el
--      resumen agregado publico (promedio NULL y cantidad 0 sin valoraciones)
--      conservando intacto el contrato de directorio_profesionales_completo().
-- =============================================================================
BEGIN;

CREATE SCHEMA IF NOT EXISTS psicobloom_interno;

-- ---------------------------------------------------------------------------
-- 1. COLUMNAS ADITIVAS Y RESTRICCION DE ESTADOS EN public."Citas"
-- ---------------------------------------------------------------------------
ALTER TABLE public."Citas"
    ADD COLUMN IF NOT EXISTS finalizada_en TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS finalizada_por UUID REFERENCES auth.users(id) ON DELETE SET NULL;

ALTER TABLE public."Citas"
    DROP CONSTRAINT IF EXISTS "Citas_c_0f24f818",
    ADD CONSTRAINT "Citas_c_0f24f818"
        CHECK (estado = ANY (ARRAY[
            'pendiente'::text,
            'confirmada'::text,
            'rechazada'::text,
            'cancelada'::text,
            'finalizada'::text
        ]));

-- ---------------------------------------------------------------------------
-- 2. ACTUALIZACION ADITIVA DEL TRIGGER DE INTEGRIDAD DE public."Citas"
--    Conserva las reglas del Script 31 (adelantos, cancelaciones, etc.) y
--    protege la transicion a 'finalizada' unicamente via flujo autorizado.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.validar_profesional_aprobado_en_citas()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_ahora_ecuador TIMESTAMP WITHOUT TIME ZONE := (now() AT TIME ZONE 'America/Guayaquil');
    v_horario public."Disponibilidad"%ROWTYPE;
    v_contexto TEXT := COALESCE(current_setting('psicobloom.contexto_respuesta_cita', TRUE), '');
    v_estado_adelanto TEXT;
BEGIN
    IF NOT (
        TG_OP = 'UPDATE'
        AND NEW.estado = 'cancelada'
        AND v_contexto IN ('vencimiento_adelanto','cancelacion_con_tratamiento')
    ) THEN
        IF NOT public._profesional_es_publicable(NEW.id_profesional) THEN
            RAISE EXCEPTION 'No se permiten operaciones de citas con profesionales pendientes de aprobacion o inactivos.'
                USING ERRCODE = '42501';
        END IF;
    END IF;

    IF TG_OP = 'INSERT' THEN
        IF NOT public._paciente_esta_activo(NEW.id_paciente) THEN
            RAISE EXCEPTION 'La cuenta del paciente debe estar activa para registrar una cita.'
                USING ERRCODE = '42501';
        END IF;

        IF public._rol_activo() = 'paciente' THEN
            IF NOT public._es_paciente_propio(NEW.id_paciente) THEN
                RAISE EXCEPTION 'No puedes registrar solicitudes de cita en nombre de otro paciente.'
                    USING ERRCODE = '42501';
            END IF;
            IF NEW.estado IS DISTINCT FROM 'pendiente' THEN
                RAISE EXCEPTION 'Las solicitudes creadas por el paciente deben iniciar en estado pendiente.'
                    USING ERRCODE = '22023';
            END IF;
        END IF;

        SELECT *
        INTO v_horario
        FROM public."Disponibilidad" d
        WHERE d.id_disponibilidad = NEW.id_disponibilidad
          AND d.id_profesional = NEW.id_profesional;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'El horario seleccionado no pertenece al profesional indicado.'
                USING ERRCODE = '22023';
        END IF;

        IF public._es_dia_no_laborable_profesional(NEW.id_profesional, v_horario.fecha) THEN
            RAISE EXCEPTION 'El profesional marco esta fecha como dia no laborable y no admite nuevas solicitudes.'
                USING ERRCODE = '23P01';
        END IF;

        IF v_horario.estado <> 'disponible' THEN
            RAISE EXCEPTION 'El horario seleccionado ya no se encuentra disponible.'
                USING ERRCODE = '23P01';
        END IF;

        IF (v_horario.fecha + v_horario.hora_inicio) <= v_ahora_ecuador THEN
            RAISE EXCEPTION 'No se pueden solicitar citas en horarios que ya iniciaron o pertenecen al pasado.'
                USING ERRCODE = '22023';
        END IF;

    ELSIF TG_OP = 'UPDATE' THEN
        IF NEW.id_cita IS DISTINCT FROM OLD.id_cita
           OR NEW.id_paciente IS DISTINCT FROM OLD.id_paciente
           OR NEW.id_profesional IS DISTINCT FROM OLD.id_profesional
           OR NEW.id_disponibilidad IS DISTINCT FROM OLD.id_disponibilidad
           OR NEW.veces_reprogramada IS DISTINCT FROM OLD.veces_reprogramada
           OR NEW.fecha_solicitud IS DISTINCT FROM OLD.fecha_solicitud THEN
            RAISE EXCEPTION 'No se permite modificar los identificadores ni la fecha de solicitud de una cita existente.'
                USING ERRCODE = '42501';
        END IF;

        IF OLD.estado = 'finalizada' AND NEW.estado IS DISTINCT FROM 'finalizada' THEN
            RAISE EXCEPTION 'Una cita finalizada no puede cambiar a otro estado.'
                USING ERRCODE = '23P01';
        END IF;

        IF (NEW.finalizada_en IS DISTINCT FROM OLD.finalizada_en
            OR NEW.finalizada_por IS DISTINCT FROM OLD.finalizada_por)
           AND (NEW.estado IS DISTINCT FROM 'finalizada'
                OR OLD.estado = 'finalizada'
                OR v_contexto IS DISTINCT FROM 'finalizacion_atencion') THEN
            RAISE EXCEPTION 'No se permite alterar directamente la auditoria de finalizacion de una cita.'
                USING ERRCODE = '42501';
        END IF;

        IF NEW.estado IS DISTINCT FROM OLD.estado THEN
            IF NEW.estado = 'pendiente' THEN
                RAISE EXCEPTION 'No se puede revertir una cita respondida al estado pendiente.'
                    USING ERRCODE = '22023';
            END IF;

            IF NEW.estado = 'cancelada' AND v_contexto = 'cancelacion_con_tratamiento' AND NOT EXISTS (
                SELECT 1 FROM psicobloom_interno.cancelaciones_citas x
                WHERE x.id_cita = OLD.id_cita AND x.cancelada_por = auth.uid()
            ) THEN
                RAISE EXCEPTION 'La cancelación requiere tratamiento económico autorizado.'
                    USING ERRCODE = '42501';
            END IF;

            IF NEW.estado = 'cancelada' AND v_contexto NOT IN ('vencimiento_adelanto','cancelacion_con_tratamiento') THEN
                SELECT a.estado_adelanto
                INTO v_estado_adelanto
                FROM psicobloom_interno.adelantos_citas a
                WHERE a.id_cita = OLD.id_cita;

                IF v_estado_adelanto IN ('comprobante_en_revision', 'observado', 'incidencia_pago', 'verificado') THEN
                    RAISE EXCEPTION 'Esta cita tiene un adelanto reportado o verificado y requiere revisión; la cancelación con tratamiento de adelanto aún no está habilitada.'
                        USING ERRCODE = '23P01';
                END IF;
            END IF;

            IF NEW.estado IN ('confirmada', 'rechazada') THEN
                IF public._rol_activo() IS DISTINCT FROM 'profesional'
                   OR NOT public._es_profesional_propio(OLD.id_profesional) THEN
                    RAISE EXCEPTION 'Solo el profesional titular con cuenta activa y aprobada puede confirmar o rechazar la solicitud.'
                        USING ERRCODE = '42501';
                END IF;

                IF OLD.estado IS DISTINCT FROM 'pendiente' THEN
                    RAISE EXCEPTION 'Solo se pueden responder solicitudes que se encuentren en estado pendiente.'
                        USING ERRCODE = '23P01';
                END IF;

                SELECT *
                INTO v_horario
                FROM public."Disponibilidad" d
                WHERE d.id_disponibilidad = OLD.id_disponibilidad
                  AND d.id_profesional = OLD.id_profesional;

                IF NOT FOUND THEN
                    RAISE EXCEPTION 'No se encontro el horario asociado a la solicitud.'
                        USING ERRCODE = '22023';
                END IF;

                IF (v_horario.fecha + v_horario.hora_inicio) <= v_ahora_ecuador THEN
                    RAISE EXCEPTION 'No se puede responder una solicitud cuyo intervalo ya ha comenzado (hora de Ecuador).'
                        USING ERRCODE = '22023';
                END IF;
            END IF;

            IF NEW.estado = 'finalizada' THEN
                IF v_contexto IS DISTINCT FROM 'finalizacion_atencion'
                   OR public._rol_activo() IS DISTINCT FROM 'profesional'
                   OR NOT public._es_profesional_propio(OLD.id_profesional) THEN
                    RAISE EXCEPTION 'Solo el profesional titular con cuenta activa y aprobada puede marcar la cita como finalizada.'
                        USING ERRCODE = '42501';
                END IF;

                IF OLD.estado IS DISTINCT FROM 'confirmada' THEN
                    RAISE EXCEPTION 'Solo se pueden finalizar citas que se encuentren confirmadas.'
                        USING ERRCODE = '23P01';
                END IF;

                IF NEW.finalizada_en IS NULL OR NEW.finalizada_por IS DISTINCT FROM auth.uid() THEN
                    RAISE EXCEPTION 'La finalizacion requiere marca de tiempo y profesional autenticador.'
                        USING ERRCODE = '22023';
                END IF;

                SELECT *
                INTO v_horario
                FROM public."Disponibilidad" d
                WHERE d.id_disponibilidad = OLD.id_disponibilidad
                  AND d.id_profesional = OLD.id_profesional;

                IF NOT FOUND THEN
                    RAISE EXCEPTION 'No se encontro el horario asociado a la cita.'
                        USING ERRCODE = '22023';
                END IF;

                IF (v_horario.fecha + v_horario.hora_fin) > v_ahora_ecuador THEN
                    RAISE EXCEPTION 'Solo puedes finalizar la cita una vez concluido su horario en hora de Ecuador.'
                        USING ERRCODE = '22023';
                END IF;
            END IF;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

-- ---------------------------------------------------------------------------
-- 3. TABLAS INTERNAS DE CALIFICACIONES CON RLS CERRADA
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS psicobloom_interno.calificaciones_profesionales (
    id_calificacion UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    id_paciente UUID NOT NULL
        REFERENCES public."Pacientes"(id_paciente) ON DELETE CASCADE,
    id_profesional UUID NOT NULL
        REFERENCES public."Profesionales"(id_profesional) ON DELETE CASCADE,
    id_ultima_cita UUID NOT NULL
        REFERENCES public."Citas"(id_cita) ON DELETE RESTRICT,
    ultima_cita_atendida_en TIMESTAMP WITHOUT TIME ZONE NOT NULL,
    estrellas SMALLINT NOT NULL CHECK (estrellas BETWEEN 1 AND 5),
    creado_en TIMESTAMPTZ NOT NULL DEFAULT now(),
    actualizado_en TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_calificacion_paciente_profesional
        UNIQUE (id_paciente, id_profesional)
);

CREATE INDEX IF NOT EXISTS idx_calificaciones_profesional
    ON psicobloom_interno.calificaciones_profesionales (id_profesional);

CREATE TABLE IF NOT EXISTS psicobloom_interno.calificaciones_citas_usadas (
    id_cita UUID PRIMARY KEY
        REFERENCES public."Citas"(id_cita) ON DELETE RESTRICT,
    id_calificacion UUID NOT NULL
        REFERENCES psicobloom_interno.calificaciones_profesionales(id_calificacion) ON DELETE CASCADE,
    id_paciente UUID NOT NULL
        REFERENCES public."Pacientes"(id_paciente) ON DELETE CASCADE,
    id_profesional UUID NOT NULL
        REFERENCES public."Profesionales"(id_profesional) ON DELETE CASCADE,
    estrellas_enviadas SMALLINT NOT NULL CHECK (estrellas_enviadas BETWEEN 1 AND 5),
    creado_en TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE psicobloom_interno.calificaciones_profesionales ENABLE ROW LEVEL SECURITY;
ALTER TABLE psicobloom_interno.calificaciones_citas_usadas ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE
    psicobloom_interno.calificaciones_profesionales,
    psicobloom_interno.calificaciones_citas_usadas
FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 4. RPC: finalizar_cita_profesional(p_id_cita)
--    Marca una cita confirmada del profesional titular como 'finalizada' una
--    vez concluido su horario (America/Guayaquil). Idempotente si ya lo esta.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.finalizar_cita_profesional(
    p_id_cita UUID
)
RETURNS TABLE(
    id_cita UUID,
    estado TEXT,
    finalizada_en TIMESTAMPTZ,
    finalizada_por UUID,
    ya_finalizada BOOLEAN
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_cita public."Citas"%ROWTYPE;
    v_horario public."Disponibilidad"%ROWTYPE;
    v_ahora_ecuador TIMESTAMP WITHOUT TIME ZONE := (now() AT TIME ZONE 'America/Guayaquil');
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'profesional' THEN
        RAISE EXCEPTION 'Solo las cuentas profesionales activas pueden finalizar citas.'
            USING ERRCODE = '42501';
    END IF;

    IF p_id_cita IS NULL THEN
        RAISE EXCEPTION 'Debes indicar una cita válida.'
            USING ERRCODE = '22023';
    END IF;

    SELECT *
    INTO v_cita
    FROM public."Citas" c
    WHERE c.id_cita = p_id_cita
    FOR UPDATE;

    IF NOT FOUND OR NOT public._es_profesional_propio(v_cita.id_profesional) THEN
        RAISE EXCEPTION 'No tienes permiso para finalizar esta cita.'
            USING ERRCODE = '42501';
    END IF;

    IF NOT public._profesional_es_publicable(v_cita.id_profesional) THEN
        RAISE EXCEPTION 'Tu cuenta profesional debe estar activa y aprobada para finalizar citas.'
            USING ERRCODE = '42501';
    END IF;

    IF v_cita.estado = 'finalizada' THEN
        RETURN QUERY
        SELECT v_cita.id_cita, v_cita.estado, v_cita.finalizada_en, v_cita.finalizada_por, TRUE;
        RETURN;
    END IF;

    IF v_cita.estado IS DISTINCT FROM 'confirmada' THEN
        RAISE EXCEPTION 'Solo puedes confirmar atención realizada sobre citas confirmadas (estado actual: %).', v_cita.estado
            USING ERRCODE = '23P01';
    END IF;

    SELECT *
    INTO v_horario
    FROM public."Disponibilidad" d
    WHERE d.id_disponibilidad = v_cita.id_disponibilidad
      AND d.id_profesional = v_cita.id_profesional;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No se encontró el horario asociado a la cita.'
            USING ERRCODE = '22023';
    END IF;

    IF (v_horario.fecha + v_horario.hora_fin) > v_ahora_ecuador THEN
        RAISE EXCEPTION 'Aún no concluye el horario de esta cita en hora de Ecuador.'
            USING ERRCODE = '22023';
    END IF;

    PERFORM set_config('psicobloom.contexto_respuesta_cita', 'finalizacion_atencion', TRUE);

    UPDATE public."Citas" c
    SET estado = 'finalizada',
        finalizada_en = now(),
        finalizada_por = auth.uid()
    WHERE c.id_cita = v_cita.id_cita
    RETURNING c.id_cita, c.estado, c.finalizada_en, c.finalizada_por
    INTO id_cita, estado, finalizada_en, finalizada_por;

    ya_finalizada := FALSE;
    RETURN NEXT;
END;
$$;

-- ---------------------------------------------------------------------------
-- 5. RPC: calificar_cita_profesional(p_id_cita, p_estrellas)
--    Operacion atomica con bloqueo de fila y bloqueo transaccional por pareja:
--    - Solo paciente activo titular de una cita 'finalizada'.
--    - Estrellas enteras de 1 a 5 (sin comentarios).
--    - Cada cita habilita como maximo un envio.
--    - Una nueva cita finalizada actualiza la valoracion vigente solo si es
--      cronologicamente igual o posterior a la ultima atencion valorada.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.calificar_cita_profesional(
    p_id_cita UUID,
    p_estrellas SMALLINT
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_id_paciente UUID;
    v_cita public."Citas"%ROWTYPE;
    v_horario public."Disponibilidad"%ROWTYPE;
    v_fecha_atencion TIMESTAMP WITHOUT TIME ZONE;
    v_existente psicobloom_interno.calificaciones_profesionales%ROWTYPE;
    v_id_calificacion UUID;
    v_actualizada BOOLEAN := FALSE;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'paciente' THEN
        RAISE EXCEPTION 'Solo las cuentas de paciente activas pueden calificar atenciones.'
            USING ERRCODE = '42501';
    END IF;

    IF p_id_cita IS NULL THEN
        RAISE EXCEPTION 'Debes seleccionar una cita atendida válida.'
            USING ERRCODE = '22023';
    END IF;

    IF p_estrellas IS NULL OR p_estrellas < 1 OR p_estrellas > 5 THEN
        RAISE EXCEPTION 'La calificación debe ser un número entero entre 1 y 5 estrellas.'
            USING ERRCODE = '22023';
    END IF;

    SELECT pa.id_paciente
    INTO v_id_paciente
    FROM public."Pacientes" pa
    WHERE pa.id_usuario = auth.uid();

    IF v_id_paciente IS NULL THEN
        RAISE EXCEPTION 'No se encontró un perfil de paciente válido para esta sesión.'
            USING ERRCODE = '42501';
    END IF;

    -- Bloqueo exclusivo sobre la cita para serializar envios simultaneos sobre la misma cita.
    SELECT *
    INTO v_cita
    FROM public."Citas" c
    WHERE c.id_cita = p_id_cita
    FOR UPDATE;

    IF NOT FOUND OR v_cita.id_paciente IS DISTINCT FROM v_id_paciente THEN
        RAISE EXCEPTION 'No tienes permiso para calificar esta cita.'
            USING ERRCODE = '42501';
    END IF;

    IF v_cita.estado IS DISTINCT FROM 'finalizada' THEN
        RAISE EXCEPTION 'Solo puedes calificar citas confirmadas como atendidas.'
            USING ERRCODE = '23P01';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM psicobloom_interno.calificaciones_citas_usadas u
        WHERE u.id_cita = v_cita.id_cita
    ) THEN
        RAISE EXCEPTION 'Esta cita ya fue utilizada para registrar una calificación.'
            USING ERRCODE = '23505';
    END IF;

    SELECT *
    INTO v_horario
    FROM public."Disponibilidad" d
    WHERE d.id_disponibilidad = v_cita.id_disponibilidad
      AND d.id_profesional = v_cita.id_profesional;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No se encontró el horario asociado a esta cita.'
            USING ERRCODE = '22023';
    END IF;

    v_fecha_atencion := v_horario.fecha + v_horario.hora_fin;

    -- Serializa envios simultaneos de distintas citas de la misma pareja paciente-profesional.
    PERFORM pg_advisory_xact_lock(
        hashtext(v_id_paciente::text || ':' || v_cita.id_profesional::text)
    );

    SELECT *
    INTO v_existente
    FROM psicobloom_interno.calificaciones_profesionales cp
    WHERE cp.id_paciente = v_id_paciente
      AND cp.id_profesional = v_cita.id_profesional
    FOR UPDATE;

    IF FOUND THEN
        IF v_fecha_atencion < v_existente.ultima_cita_atendida_en THEN
            RAISE EXCEPTION 'No puedes usar una cita anterior para sobrescribir la calificación de una atención más reciente.'
                USING ERRCODE = '23P01';
        END IF;

        UPDATE psicobloom_interno.calificaciones_profesionales cp
        SET estrellas = p_estrellas,
            id_ultima_cita = v_cita.id_cita,
            ultima_cita_atendida_en = v_fecha_atencion,
            actualizado_en = now()
        WHERE cp.id_calificacion = v_existente.id_calificacion
        RETURNING cp.id_calificacion INTO v_id_calificacion;

        v_actualizada := TRUE;
    ELSE
        INSERT INTO psicobloom_interno.calificaciones_profesionales (
            id_paciente,
            id_profesional,
            id_ultima_cita,
            ultima_cita_atendida_en,
            estrellas
        )
        VALUES (
            v_id_paciente,
            v_cita.id_profesional,
            v_cita.id_cita,
            v_fecha_atencion,
            p_estrellas
        )
        RETURNING id_calificacion INTO v_id_calificacion;
    END IF;

    INSERT INTO psicobloom_interno.calificaciones_citas_usadas (
        id_cita,
        id_calificacion,
        id_paciente,
        id_profesional,
        estrellas_enviadas
    )
    VALUES (
        v_cita.id_cita,
        v_id_calificacion,
        v_id_paciente,
        v_cita.id_profesional,
        p_estrellas
    );

    RETURN jsonb_build_object(
        'id_calificacion', v_id_calificacion,
        'id_profesional', v_cita.id_profesional,
        'id_cita', v_cita.id_cita,
        'estrellas', p_estrellas,
        'actualizada', v_actualizada
    );
END;
$$;

-- ---------------------------------------------------------------------------
-- 6. RPC: listar_calificaciones_paciente_propias()
--    Devuelve la valoracion vigente del paciente por profesional y los IDs de
--    sus citas finalizadas que aun habilitan un envio valido.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.listar_calificaciones_paciente_propias()
RETURNS TABLE(
    id_profesional UUID,
    id_ultima_cita UUID,
    estrellas SMALLINT,
    actualizado_en TIMESTAMPTZ,
    citas_calificables UUID[]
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
        RAISE EXCEPTION 'Solo las cuentas de paciente activas pueden consultar sus calificaciones.'
            USING ERRCODE = '42501';
    END IF;

    SELECT pa.id_paciente
    INTO v_id_paciente
    FROM public."Pacientes" pa
    WHERE pa.id_usuario = auth.uid();

    IF v_id_paciente IS NULL THEN
        RAISE EXCEPTION 'No se encontró un perfil de paciente válido para esta sesión.'
            USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    WITH citas_elegibles AS (
        SELECT
            c.id_profesional,
            c.id_cita,
            (d.fecha + d.hora_fin) AS fecha_atencion
        FROM public."Citas" c
        JOIN public."Disponibilidad" d
          ON d.id_disponibilidad = c.id_disponibilidad
         AND d.id_profesional = c.id_profesional
        WHERE c.id_paciente = v_id_paciente
          AND c.estado = 'finalizada'
          AND NOT EXISTS (
              SELECT 1
              FROM psicobloom_interno.calificaciones_citas_usadas u
              WHERE u.id_cita = c.id_cita
          )
    ),
    profesionales_involucrados AS (
        SELECT cp.id_profesional
        FROM psicobloom_interno.calificaciones_profesionales cp
        WHERE cp.id_paciente = v_id_paciente
        UNION
        SELECT ce.id_profesional
        FROM citas_elegibles ce
    )
    SELECT
        pi.id_profesional,
        cp.id_ultima_cita,
        cp.estrellas,
        cp.actualizado_en,
        COALESCE(
            ARRAY(
                SELECT ce.id_cita
                FROM citas_elegibles ce
                WHERE ce.id_profesional = pi.id_profesional
                  AND (cp.ultima_cita_atendida_en IS NULL
                       OR ce.fecha_atencion >= cp.ultima_cita_atendida_en)
                ORDER BY ce.fecha_atencion DESC, ce.id_cita
            ),
            ARRAY[]::UUID[]
        ) AS citas_calificables
    FROM profesionales_involucrados pi
    LEFT JOIN psicobloom_interno.calificaciones_profesionales cp
      ON cp.id_paciente = v_id_paciente
     AND cp.id_profesional = pi.id_profesional;
END;
$$;

-- ---------------------------------------------------------------------------
-- 7. RPC COMPLEMENTARIA: resumen_calificaciones_profesionales()
--    Expone unicamente promedio y cantidad agregada para profesionales
--    publicables. Conserva intacta la firma de directorio_profesionales_completo()
--    sin DROP CASCADE. Sin valoraciones: promedio NULL y cantidad 0.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.resumen_calificaciones_profesionales()
RETURNS TABLE(
    id_profesional UUID,
    promedio_calificacion NUMERIC(3,2),
    cantidad_calificaciones BIGINT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    IF public._rol_activo() IS NULL THEN
        RAISE EXCEPTION 'Se requiere una cuenta activa.'
            USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        pr.id_profesional,
        ROUND(AVG(cp.estrellas)::NUMERIC, 2)::NUMERIC(3,2) AS promedio_calificacion,
        COUNT(cp.id_calificacion)::BIGINT AS cantidad_calificaciones
    FROM public."Profesionales" pr
    LEFT JOIN psicobloom_interno.calificaciones_profesionales cp
      ON cp.id_profesional = pr.id_profesional
    WHERE public._profesional_es_publicable(pr.id_profesional)
    GROUP BY pr.id_profesional;
END;
$$;

-- ---------------------------------------------------------------------------
-- 8. PRIVILEGIOS MINIMOS
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION
    public.finalizar_cita_profesional(UUID),
    public.calificar_cita_profesional(UUID, SMALLINT),
    public.listar_calificaciones_paciente_propias(),
    public.resumen_calificaciones_profesionales()
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.finalizar_cita_profesional(UUID),
    public.calificar_cita_profesional(UUID, SMALLINT),
    public.listar_calificaciones_paciente_propias(),
    public.resumen_calificaciones_profesionales()
TO authenticated;

COMMIT;
