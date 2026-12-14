-- =============================================================================
-- SCRIPT 34 — AUDITORIA DE MOTIVOS DE ACTIVACION Y DESACTIVACION DE CUENTAS
-- Proyecto: PsicoBloom (esquemas: public y psicobloom_interno)
-- Ejecutar en: Supabase > SQL Editor como postgres (revisar antes de ejecutar)
-- Prerrequisito:
--   - 20_modulo_administrador.sql (tabla psicobloom_interno.auditoria_administracion)
--
-- Proposito:
--   1. Reutilizar psicobloom_interno.auditoria_administracion agregando de forma
--      aditiva la columna `motivo` e indice para consultas por cuenta afectada.
--   2. Actualizar `public.cambiar_estado_cuenta(UUID, BOOLEAN, TEXT)` para
--      guardar de forma atomica el cambio de `cuenta_activa` y el motivo exacto
--      escrito por el administrador (junto a cuenta afectada, accion, admin y
--      fecha del servidor), conservando todos los motivos anteriores.
--   3. Exponer la RPC `public.listar_historial_estado_cuenta_administracion`
--      restringida estrictamente a administradores activos (`_rol_activo()`).
--
-- Seguridad:
--   - Conserva RLS y REVOKE ALL sobre psicobloom_interno.auditoria_administracion.
--   - No confia en metadatos editables del usuario; valida `_rol_activo()` en servidor.
--   - Conserva proteccion contra auto-desactivacion y proteccion al ultimo admin.
--   - Conserva restricciones de acceso de cuentas inactivas sin alterar aprobacion.
-- =============================================================================
BEGIN;

-- ---------------------------------------------------------------------------
-- 1. COLUMNA ADITIVA E INDICE EN LA BITACORA EXISTENTE
-- ---------------------------------------------------------------------------
ALTER TABLE psicobloom_interno.auditoria_administracion
    ADD COLUMN IF NOT EXISTS motivo TEXT;

CREATE INDEX IF NOT EXISTS idx_auditoria_admin_entidad_objetivo_fecha
    ON psicobloom_interno.auditoria_administracion (entidad, id_objetivo, creado_en DESC);

-- ---------------------------------------------------------------------------
-- 2. ACTUALIZACION ATOMICA DE public.cambiar_estado_cuenta
--    Conserva firma, bloqueos FOR UPDATE y reglas de negocio existentes;
--    persiste el motivo validado tanto en `motivo` como en `detalle`.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.cambiar_estado_cuenta(
    p_usuario_id UUID,
    p_activo BOOLEAN,
    p_motivo TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_estado_anterior BOOLEAN;
    v_rol_destino public.rol_usuario;
    v_nombre_completo TEXT;
    v_admins_activos INTEGER;
    v_motivo TEXT := trim(COALESCE(p_motivo, ''));
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.' USING ERRCODE = '42501';
    END IF;

    IF p_usuario_id IS NULL OR p_activo IS NULL OR char_length(v_motivo) < 5 THEN
        RAISE EXCEPTION 'Indica usuario, estado y motivo de al menos 5 caracteres.'
            USING ERRCODE = '22023';
    END IF;

    IF char_length(v_motivo) > 500 THEN
        RAISE EXCEPTION 'El motivo administrativo no puede superar los 500 caracteres.'
            USING ERRCODE = '22023';
    END IF;

    IF p_usuario_id = auth.uid() THEN
        RAISE EXCEPTION 'No puedes desactivar o cambiar tu propia cuenta.'
            USING ERRCODE = '42501';
    END IF;

    SELECT p.cuenta_activa, p.rol, trim(p.nombre || ' ' || p.apellido)
    INTO v_estado_anterior, v_rol_destino, v_nombre_completo
    FROM psicobloom_interno.perfiles_compat p
    WHERE p.id = p_usuario_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No se encontró la cuenta seleccionada.' USING ERRCODE = '22023';
    END IF;

    IF v_rol_destino = 'administrador' AND p_activo = FALSE THEN
        PERFORM pg_advisory_xact_lock(hashtext('psicobloom_ultimo_admin'));

        SELECT count(*)
        INTO v_admins_activos
        FROM psicobloom_interno.perfiles_compat p
        WHERE p.rol = 'administrador'
          AND p.cuenta_activa = TRUE;

        IF v_admins_activos <= 1 THEN
            RAISE EXCEPTION 'No se puede desactivar al último administrador activo del sistema.'
                USING ERRCODE = '42501';
        END IF;
    END IF;

    IF v_estado_anterior = p_activo THEN
        RAISE EXCEPTION 'La cuenta ya tiene ese estado.' USING ERRCODE = '22023';
    END IF;

    -- Cambio de estado y registro de bitacora en la misma transaccion atomica.
    -- Actualiza unicamente cuenta_activa; nunca modifica aprobacion automaticamente.
    UPDATE psicobloom_interno.perfiles_compat
    SET cuenta_activa = p_activo
    WHERE id = p_usuario_id;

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
        CASE WHEN p_activo THEN 'Cuenta reactivada' ELSE 'Cuenta deshabilitada' END,
        'Usuarios',
        p_usuario_id,
        CASE WHEN p_activo
            THEN 'Se reactivó la cuenta de ' || v_nombre_completo || ' · Motivo: ' || v_motivo
            ELSE 'Se deshabilitó la cuenta de ' || v_nombre_completo || ' · Motivo: ' || v_motivo
        END,
        v_motivo
    );
END;
$$;

-- ---------------------------------------------------------------------------
-- 3. CONSULTA AUTORIZADA DEL HISTORIAL DE ACTIVACION Y DESACTIVACION
--    Solo accesible para cuentas con rol administrador activo en el servidor.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.listar_historial_estado_cuenta_administracion(
    p_usuario_id UUID DEFAULT NULL,
    p_limite INTEGER DEFAULT 50
)
RETURNS TABLE(
    id_auditoria UUID,
    id_usuario_afectado UUID,
    nombre_usuario_afectado TEXT,
    correo_usuario_afectado TEXT,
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
    v_limite INTEGER := GREATEST(1, LEAST(COALESCE(p_limite, 50), 200));
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'administrador' THEN
        RAISE EXCEPTION 'Se requiere administrador activo.' USING ERRCODE = '42501';
    END IF;

    RETURN QUERY
    SELECT
        a.id_auditoria,
        a.id_objetivo AS id_usuario_afectado,
        COALESCE(trim(pu.nombre || ' ' || pu.apellido), 'Cuenta eliminada') AS nombre_usuario_afectado,
        COALESCE(pu.correo, '') AS correo_usuario_afectado,
        a.accion,
        COALESCE(NULLIF(trim(COALESCE(a.motivo, '')), ''), a.detalle) AS motivo,
        a.detalle,
        a.id_administrador,
        COALESCE(trim(pa.nombre || ' ' || pa.apellido), 'Administrador') AS nombre_administrador,
        a.creado_en AS fecha_evento
    FROM psicobloom_interno.auditoria_administracion a
    LEFT JOIN psicobloom_interno.perfiles_compat pu ON pu.id = a.id_objetivo
    LEFT JOIN psicobloom_interno.perfiles_compat pa ON pa.id = a.id_administrador
    WHERE a.entidad = 'Usuarios'
      AND a.accion IN ('Cuenta deshabilitada', 'Cuenta reactivada')
      AND (p_usuario_id IS NULL OR a.id_objetivo = p_usuario_id)
    ORDER BY a.creado_en DESC, a.id_auditoria DESC
    LIMIT v_limite;
END;
$$;

REVOKE ALL ON FUNCTION
    public.cambiar_estado_cuenta(UUID, BOOLEAN, TEXT),
    public.listar_historial_estado_cuenta_administracion(UUID, INTEGER)
    FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.cambiar_estado_cuenta(UUID, BOOLEAN, TEXT),
    public.listar_historial_estado_cuenta_administracion(UUID, INTEGER)
    TO authenticated;

COMMIT;
