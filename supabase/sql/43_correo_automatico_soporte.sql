-- =============================================================================
-- SCRIPT 43 — ETAPA 6.3: CORREO AUTOMATICO DE SOPORTE (RESEND VIA EDGE FUNCTION)
-- Proyecto: PsicoBloom (`hteasqflwhfvlckubvio`)
-- Estado: PROPUESTA LISTA PARA APLICAR (NO ejecutada todavia en Supabase).
--
-- Requisitos previos antes de ejecutar en Supabase > SQL Editor:
--   1. Desplegar la Edge Function `notificar-correo-soporte`.
--   2. Configurar en Edge Functions > Secrets:
--        - RESEND_API_KEY
--        - RESEND_FROM_EMAIL (ej. "PsicoBloom Soporte <soporte@tudominio.ec>")
--      (reutiliza `TELEGRAM_DISPATCH_SECRET` o `FCM_DISPATCH_SECRET`, o
--       opcionalmente `SOPORTE_EMAIL_DISPATCH_SECRET` si coincide con Vault).
--   3. Verificar que Vault ya tenga los 3 secretos existentes:
--        - psicobloom_supabase_url
--        - psicobloom_service_role_key
--        - psicobloom_telegram_dispatch_secret
--
-- Garantias:
--   - NO modifica `crear_reporte_soporte_propio`.
--   - NO modifica `psicobloom_interno.psb_notificar_reporte_soporte` (FCM intacto).
--   - NO expone `descripcion` ni `evidencia_ruta` al correo.
--   - Cualquier fallo de Vault/pg_net/Resend solo emite WARNING y NO aborta el INSERT.
-- =============================================================================
BEGIN;

-- 1. RPC interna exclusiva para service_role: devuelve solo metadatos seguros
--    y el correo configurado en public.configuracion_sistema (`contacto_soporte`).
CREATE OR REPLACE FUNCTION public.obtener_metadatos_correo_reporte_soporte(
    p_id_reporte uuid
)
RETURNS TABLE(
    id_reporte uuid,
    rol text,
    asunto text,
    tipo_inconveniente text,
    creado_en timestamp with time zone,
    correo_destino text
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
DECLARE
    v_correo_soporte text;
BEGIN
    SELECT NULLIF(trim(c.valor #>> '{}'), '')
      INTO v_correo_soporte
    FROM public.configuracion_sistema c
    WHERE c.clave = 'contacto_soporte'
    LIMIT 1;

    RETURN QUERY
    SELECT
        r.id_reporte,
        r.rol,
        r.asunto,
        r.tipo_inconveniente,
        r.creado_en,
        v_correo_soporte AS correo_destino
    FROM psicobloom_interno.reportes_soporte r
    WHERE r.id_reporte = p_id_reporte;
END;
$function$;

REVOKE ALL ON FUNCTION public.obtener_metadatos_correo_reporte_soporte(uuid)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.obtener_metadatos_correo_reporte_soporte(uuid)
    TO service_role;

-- 2. Trigger separado e independiente del flujo FCM (solo AFTER INSERT).
--    Ejecuta un POST asincrono via pg_net hacia `notificar-correo-soporte`.
CREATE OR REPLACE FUNCTION psicobloom_interno.psb_enviar_correo_reporte_soporte()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
DECLARE
    v_url text;
    v_service_key text;
    v_dispatch_secret text;
BEGIN
    SELECT rtrim(decrypted_secret, '/')
      INTO v_url
    FROM vault.decrypted_secrets
    WHERE name = 'psicobloom_supabase_url'
    LIMIT 1;

    SELECT decrypted_secret
      INTO v_service_key
    FROM vault.decrypted_secrets
    WHERE name = 'psicobloom_service_role_key'
    LIMIT 1;

    SELECT decrypted_secret
      INTO v_dispatch_secret
    FROM vault.decrypted_secrets
    WHERE name = 'psicobloom_telegram_dispatch_secret'
    LIMIT 1;

    IF v_url IS NULL OR v_service_key IS NULL OR v_dispatch_secret IS NULL THEN
        RAISE WARNING 'Etapa 6.3: faltan secretos en Vault para encolar correo de soporte.';
        RETURN NEW;
    END IF;

    PERFORM net.http_post(
        url := v_url || '/functions/v1/notificar-correo-soporte',
        headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'Authorization', 'Bearer ' || v_service_key,
            'X-Dispatch-Secret', v_dispatch_secret
        ),
        body := jsonb_build_object('id_reporte', NEW.id_reporte::text),
        timeout_milliseconds := 15000
    );

    RETURN NEW;
EXCEPTION
    WHEN OTHERS THEN
        -- Tolerante a fallos: el reporte y la notificacion FCM siempre se conservan.
        RAISE WARNING 'Etapa 6.3: no se pudo encolar correo de soporte (SQLSTATE %).', SQLSTATE;
        RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS psb_correo_reporte_soporte
    ON psicobloom_interno.reportes_soporte;

CREATE TRIGGER psb_correo_reporte_soporte
    AFTER INSERT ON psicobloom_interno.reportes_soporte
    FOR EACH ROW
    EXECUTE FUNCTION psicobloom_interno.psb_enviar_correo_reporte_soporte();

COMMIT;

-- Verificacion rapida despues de ejecutar:
SELECT tgname, pg_get_triggerdef(oid) AS definicion
FROM pg_trigger
WHERE tgrelid = 'psicobloom_interno.reportes_soporte'::regclass
  AND NOT tgisinternal
ORDER BY tgname;
