-- =============================================================================
-- SCRIPT 40 — CONTROL DE FRECUENCIA Y AUDITORIA DE CAMBIO DE CONTRASENA
-- Proyecto: PsicoBloom (esquemas: public y psicobloom_interno)
-- Ejecutar en: Supabase > SQL Editor como postgres
--
-- Cumplimiento de estandares:
--   - NIST SP 800-63B Rev. 4 / OWASP ASVS v5.0:
--       * No exige rotacion periodica obligatoria.
--       * Aplica cuota anti-abuso en servidor: maximo 2 cambios voluntarios
--         en una ventana deslizante de 7 dias.
--       * Nunca bloquea el flujo de recuperacion de emergencia ("Olvide mi
--         contrasena" por correo verificado).
--   - ISO/IEC 27001 (A.8.5 / A.5.17):
--       * Registra auditoria interna sin almacenar nunca contraseñas ni hashes.
--   - Deteccion real de cuentas Google OAuth vs correo/contrasena:
--       * Evalua en servidor si auth.users tiene encrypted_password configurada
--         y que proveedores existen en auth.identities, evitando falsos negativos
--         en la cache local del cliente.
-- =============================================================================
BEGIN;

CREATE SCHEMA IF NOT EXISTS psicobloom_interno;

-- ---------------------------------------------------------------------------
-- 1. TABLA DE AUDITORIA INTERNA DE CAMBIOS DE CONTRASENA
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS psicobloom_interno.historial_cambios_clave (
    id_cambio UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    id_usuario UUID NOT NULL,
    tipo_operacion TEXT NOT NULL
        CHECK (tipo_operacion IN ('cambio_clave', 'creacion_clave_oauth')),
    cerro_otras_sesiones BOOLEAN NOT NULL DEFAULT FALSE,
    creado_en TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_historial_cambios_clave_usuario_fecha
    ON psicobloom_interno.historial_cambios_clave (id_usuario, creado_en DESC);

ALTER TABLE psicobloom_interno.historial_cambios_clave ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE psicobloom_interno.historial_cambios_clave
    FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. FUNCION AUXILIAR INTERNA PARA CONSTRUIR EL ESTADO DE CAMBIO DE CLAVE
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION psicobloom_interno._construir_estado_cambio_clave(
    p_id_usuario UUID
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_limite_semanal CONSTANT INTEGER := 2;
    v_ventana CONSTANT INTERVAL := interval '7 days';
    v_cambios_semana INTEGER := 0;
    v_ultimo_cambio TIMESTAMPTZ := NULL;
    v_mas_antiguo_ventana TIMESTAMPTZ := NULL;
    v_proximo_disponible TIMESTAMPTZ := NULL;
    v_tiene_clave_local BOOLEAN := FALSE;
    v_proveedores TEXT[] := ARRAY[]::TEXT[];
    v_usa_google BOOLEAN := FALSE;
BEGIN
    IF p_id_usuario IS NULL THEN
        RAISE EXCEPTION 'Debes mantener una sesión activa.'
            USING ERRCODE = '42501';
    END IF;

    -- Verifica en auth.users si la cuenta ya posee una clave local configurada
    -- (nunca expone el hash, unicamente el indicador booleano).
    SELECT
        (u.encrypted_password IS NOT NULL AND length(trim(u.encrypted_password)) > 0)
    INTO v_tiene_clave_local
    FROM auth.users u
    WHERE u.id = p_id_usuario;

    v_tiene_clave_local := COALESCE(v_tiene_clave_local, FALSE);

    -- Obtiene la lista real de proveedores vinculados (google, email, etc.).
    SELECT COALESCE(
        array_agg(DISTINCT lower(trim(i.provider)) ORDER BY lower(trim(i.provider))),
        ARRAY[]::TEXT[]
    )
    INTO v_proveedores
    FROM auth.identities i
    WHERE i.user_id = p_id_usuario;

    v_usa_google := 'google' = ANY(v_proveedores);

    -- Cuenta los cambios voluntarios en la ventana deslizante de 7 dias.
    SELECT
        count(*)::INTEGER,
        min(h.creado_en)
    INTO v_cambios_semana, v_mas_antiguo_ventana
    FROM psicobloom_interno.historial_cambios_clave h
    WHERE h.id_usuario = p_id_usuario
      AND h.creado_en >= (now() - v_ventana);

    SELECT max(h.creado_en)
    INTO v_ultimo_cambio
    FROM psicobloom_interno.historial_cambios_clave h
    WHERE h.id_usuario = p_id_usuario;

    IF v_cambios_semana >= v_limite_semanal AND v_mas_antiguo_ventana IS NOT NULL THEN
        v_proximo_disponible := v_mas_antiguo_ventana + v_ventana;
    END IF;

    RETURN jsonb_build_object(
        'puede_cambiar', (v_cambios_semana < v_limite_semanal),
        'cambios_ultima_semana', v_cambios_semana,
        'limite_semanal', v_limite_semanal,
        'cambios_restantes', GREATEST(0, v_limite_semanal - v_cambios_semana),
        'ultimo_cambio_en', v_ultimo_cambio,
        'proximo_disponible_en', v_proximo_disponible,
        'tiene_clave_local', v_tiene_clave_local,
        'usa_google', v_usa_google,
        'proveedores', to_jsonb(v_proveedores)
    );
END;
$$;

REVOKE ALL ON FUNCTION psicobloom_interno._construir_estado_cambio_clave(UUID)
    FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. RPC PUBLICA: CONSULTAR ESTADO Y CUOTA SEMANAL DE CAMBIO DE CLAVE
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.consultar_estado_cambio_clave()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_uid UUID := auth.uid();
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Debes iniciar sesión para consultar la seguridad de tu cuenta.'
            USING ERRCODE = '42501';
    END IF;

    RETURN psicobloom_interno._construir_estado_cambio_clave(v_uid);
END;
$$;

REVOKE ALL ON FUNCTION public.consultar_estado_cambio_clave()
    FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.consultar_estado_cambio_clave()
    TO authenticated;

-- ---------------------------------------------------------------------------
-- 4. RPC PUBLICA: REGISTRAR CAMBIO DE CLAVE EXITOSO CON BLOQUEO CONCURRENTE
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.registrar_cambio_clave_exitoso(
    p_tipo_operacion TEXT DEFAULT 'cambio_clave',
    p_cerro_otras_sesiones BOOLEAN DEFAULT FALSE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_uid UUID := auth.uid();
    v_tipo_limpio TEXT := lower(trim(COALESCE(p_tipo_operacion, 'cambio_clave')));
    v_estado_previo JSONB;
    v_estado_nuevo JSONB;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Debes iniciar sesión para registrar esta operación.'
            USING ERRCODE = '42501';
    END IF;

    IF v_tipo_limpio NOT IN ('cambio_clave', 'creacion_clave_oauth') THEN
        v_tipo_limpio := 'cambio_clave';
    END IF;

    -- Evita condiciones de carrera ante solicitudes simultaneas del mismo usuario.
    PERFORM pg_advisory_xact_lock(hashtext('cambio_clave:' || v_uid::text));

    v_estado_previo := psicobloom_interno._construir_estado_cambio_clave(v_uid);

    IF COALESCE((v_estado_previo ->> 'puede_cambiar')::BOOLEAN, FALSE) = FALSE THEN
        RETURN v_estado_previo || jsonb_build_object('registrado', FALSE);
    END IF;

    INSERT INTO psicobloom_interno.historial_cambios_clave (
        id_usuario,
        tipo_operacion,
        cerro_otras_sesiones
    )
    VALUES (
        v_uid,
        v_tipo_limpio,
        COALESCE(p_cerro_otras_sesiones, FALSE)
    );

    v_estado_nuevo := psicobloom_interno._construir_estado_cambio_clave(v_uid);
    RETURN v_estado_nuevo || jsonb_build_object('registrado', TRUE);
END;
$$;

REVOKE ALL ON FUNCTION public.registrar_cambio_clave_exitoso(TEXT, BOOLEAN)
    FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.registrar_cambio_clave_exitoso(TEXT, BOOLEAN)
    TO authenticated;

COMMIT;

-- =============================================================================
-- VERIFICACION RAPIDA (opcional ejecutar despues en SQL Editor):
-- SELECT routine_name FROM information_schema.routines
-- WHERE routine_schema = 'public'
--   AND routine_name IN ('consultar_estado_cambio_clave', 'registrar_cambio_clave_exitoso');
-- =============================================================================
