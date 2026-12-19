-- =============================================================================
-- SCRIPT 38 — FAVORITOS PERSISTENTES DEL PACIENTE
-- Proyecto: PsicoBloom (esquemas: public y psicobloom_interno)
-- Ejecutar en: Supabase > SQL Editor como postgres
--
-- Proposito:
--   1. Almacenar los profesionales favoritos por paciente propietario en
--      psicobloom_interno.favoritos_paciente con RLS cerrada y restriccion
--      unica contra duplicados (id_paciente, id_profesional).
--   2. Exponer RPC seguras (SECURITY DEFINER) para que un paciente activo
--      liste, agregue y quite unicamente sus propios favoritos.
--   3. Excluir automaticamente profesionales inactivos o no aprobados al
--      listar e impedir agregar favoritos que no pertenezcan al directorio.
-- =============================================================================
BEGIN;

CREATE SCHEMA IF NOT EXISTS psicobloom_interno;

-- ---------------------------------------------------------------------------
-- 1. TABLA INTERNA CON RLS ESTRICTA Y UNICIDAD POR PACIENTE/PROFESIONAL
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS psicobloom_interno.favoritos_paciente (
    id_favorito UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    id_paciente UUID NOT NULL
        REFERENCES public."Pacientes"(id_paciente) ON DELETE CASCADE,
    id_profesional UUID NOT NULL
        REFERENCES public."Profesionales"(id_profesional) ON DELETE CASCADE,
    creado_en TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_favorito_paciente_profesional
        UNIQUE (id_paciente, id_profesional)
);

CREATE INDEX IF NOT EXISTS idx_favoritos_paciente_orden
    ON psicobloom_interno.favoritos_paciente (id_paciente, creado_en DESC);

ALTER TABLE psicobloom_interno.favoritos_paciente ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE psicobloom_interno.favoritos_paciente
    FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. RPC: listar_favoritos_paciente()
--    Devuelve los identificadores de profesionales favoritos vigentes del
--    paciente autenticado (solo profesionales aprobados y con cuenta activa).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.listar_favoritos_paciente()
RETURNS TABLE(
    id_profesional UUID,
    id_usuario UUID,
    creado_en TIMESTAMPTZ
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
        RAISE EXCEPTION 'Solo las cuentas de paciente activas pueden consultar sus favoritos.'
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
    SELECT
        pr.id_profesional,
        pr.id_usuario,
        f.creado_en
    FROM psicobloom_interno.favoritos_paciente f
    JOIN public."Profesionales" pr ON pr.id_profesional = f.id_profesional
    JOIN psicobloom_interno.perfiles_compat p ON p.id = pr.id_usuario
    WHERE f.id_paciente = v_id_paciente
      AND p.rol = 'profesional'
      AND p.aprobacion = 'aprobado'
      AND p.cuenta_activa = TRUE
    ORDER BY f.creado_en DESC;
END;
$$;

-- ---------------------------------------------------------------------------
-- 3. RPC: agregar_favorito_paciente(p_id_profesional)
--    Registra de forma idempotente un profesional aprobado y activo en los
--    favoritos del paciente autenticado.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.agregar_favorito_paciente(
    p_id_profesional UUID
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_id_paciente UUID;
    v_id_profesional UUID;
    v_id_usuario_prof UUID;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'paciente' THEN
        RAISE EXCEPTION 'Solo las cuentas de paciente activas pueden guardar favoritos.'
            USING ERRCODE = '42501';
    END IF;

    IF p_id_profesional IS NULL THEN
        RAISE EXCEPTION 'Selecciona un profesional válido.'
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

    SELECT pr.id_profesional, pr.id_usuario
    INTO v_id_profesional, v_id_usuario_prof
    FROM public."Profesionales" pr
    JOIN psicobloom_interno.perfiles_compat p ON p.id = pr.id_usuario
    WHERE (pr.id_profesional = p_id_profesional OR pr.id_usuario = p_id_profesional)
      AND p.rol = 'profesional'
      AND p.aprobacion = 'aprobado'
      AND p.cuenta_activa = TRUE
    LIMIT 1;

    IF v_id_profesional IS NULL THEN
        RAISE EXCEPTION 'El profesional no está disponible en el directorio actual.'
            USING ERRCODE = '22023';
    END IF;

    INSERT INTO psicobloom_interno.favoritos_paciente (
        id_paciente,
        id_profesional
    )
    VALUES (
        v_id_paciente,
        v_id_profesional
    )
    ON CONFLICT (id_paciente, id_profesional) DO NOTHING;

    RETURN jsonb_build_object(
        'id_profesional', v_id_profesional,
        'id_usuario', v_id_usuario_prof,
        'es_favorito', TRUE
    );
END;
$$;

-- ---------------------------------------------------------------------------
-- 4. RPC: quitar_favorito_paciente(p_id_profesional)
--    Elimina un profesional de los favoritos del paciente propietario.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.quitar_favorito_paciente(
    p_id_profesional UUID
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_id_paciente UUID;
    v_id_profesional UUID;
    v_id_usuario_prof UUID;
BEGIN
    IF public._rol_activo() IS DISTINCT FROM 'paciente' THEN
        RAISE EXCEPTION 'Solo las cuentas de paciente activas pueden modificar sus favoritos.'
            USING ERRCODE = '42501';
    END IF;

    IF p_id_profesional IS NULL THEN
        RAISE EXCEPTION 'Selecciona un profesional válido.'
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

    SELECT pr.id_profesional, pr.id_usuario
    INTO v_id_profesional, v_id_usuario_prof
    FROM public."Profesionales" pr
    WHERE pr.id_profesional = p_id_profesional OR pr.id_usuario = p_id_profesional
    LIMIT 1;

    IF v_id_profesional IS NOT NULL THEN
        DELETE FROM psicobloom_interno.favoritos_paciente f
        WHERE f.id_paciente = v_id_paciente
          AND f.id_profesional = v_id_profesional;
    END IF;

    RETURN jsonb_build_object(
        'id_profesional', COALESCE(v_id_profesional, p_id_profesional),
        'id_usuario', v_id_usuario_prof,
        'es_favorito', FALSE
    );
END;
$$;

-- ---------------------------------------------------------------------------
-- 5. PRIVILEGIOS
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION
    public.listar_favoritos_paciente(),
    public.agregar_favorito_paciente(UUID),
    public.quitar_favorito_paciente(UUID)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.listar_favoritos_paciente(),
    public.agregar_favorito_paciente(UUID),
    public.quitar_favorito_paciente(UUID)
TO authenticated;

COMMIT;
