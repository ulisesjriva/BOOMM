-- =============================================================================
-- SCRIPT 36 — PROGRAMACION AUTOMATICA (pg_cron + pg_net) PARA PUSH FCM
-- Proyecto: PsicoBloom (esquemas: public y psicobloom_interno)
-- Ejecutar en: Supabase > SQL Editor como postgres, despues del Script 35 y
--              de desplegar la Edge Function despachar-notificaciones-push.
-- Los secretos se leen desde Supabase Vault; no pegar credenciales aqui.
-- =============================================================================
BEGIN;

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM vault.secrets
        WHERE name IN (
            'psicobloom_supabase_url',
            'psicobloom_service_role_key',
            'psicobloom_telegram_dispatch_secret'
        )
    ) <> 3 THEN
        RAISE EXCEPTION 'Faltan los tres secretos requeridos en Vault (psicobloom_supabase_url, psicobloom_service_role_key, psicobloom_telegram_dispatch_secret).';
    END IF;

    IF to_regclass('cron.job') IS NULL
       OR to_regprocedure('net.http_post(text,jsonb,jsonb,jsonb,integer)') IS NULL THEN
        RAISE EXCEPTION 'Verifica que pg_cron y pg_net estén habilitados en Database > Extensions.';
    END IF;

    IF to_regprocedure('psicobloom_interno.encolar_recordatorios_citas_fcm()') IS NULL
       OR to_regprocedure('psicobloom_interno.encolar_resumen_diario_admin_fcm()') IS NULL
       OR to_regclass('psicobloom_interno.eventos_notificaciones_push') IS NULL THEN
        RAISE EXCEPTION 'Ejecuta primero el Script 35 (35_notificaciones_push_fcm_roles.sql).';
    END IF;

    -- Elimina programaciones previas con los mismos nombres para mantener idempotencia.
    PERFORM cron.unschedule(j.jobid)
    FROM cron.job j
    WHERE j.jobname IN (
        'despachar-notificaciones-push-cada-minuto',
        'encolar-recordatorios-citas-cada-10-min',
        'encolar-resumen-diario-admin'
    );
END $$;

-- 1. Despachador de cola FCM cada minuto (solo dispara HTTP si hay pendientes)
SELECT cron.schedule(
    'despachar-notificaciones-push-cada-minuto',
    '* * * * *',
    $tarea$
    SELECT net.http_post(
        url := (
            SELECT rtrim(decrypted_secret, '/')
            FROM vault.decrypted_secrets
            WHERE name = 'psicobloom_supabase_url'
        ) || '/functions/v1/despachar-notificaciones-push',
        headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'Authorization', 'Bearer ' || (
                SELECT decrypted_secret
                FROM vault.decrypted_secrets
                WHERE name = 'psicobloom_service_role_key'
            ),
            'X-Dispatch-Secret', (
                SELECT decrypted_secret
                FROM vault.decrypted_secrets
                WHERE name = 'psicobloom_telegram_dispatch_secret'
            )
        ),
        body := '{}'::jsonb,
        timeout_milliseconds := 45000
    )
    WHERE EXISTS (
        SELECT 1
        FROM psicobloom_interno.eventos_notificaciones_push
        WHERE (estado = 'pendiente' AND proximo_intento_en <= now())
           OR (estado = 'procesando' AND bloqueado_hasta <= now())
    );
    $tarea$
);

-- 2. Recordatorios de citas confirmadas (24 h y 1 h antes) cada 10 minutos
SELECT cron.schedule(
    'encolar-recordatorios-citas-cada-10-min',
    '*/10 * * * *',
    $tarea$
    SELECT psicobloom_interno.encolar_recordatorios_citas_fcm();
    $tarea$
);

-- 3. Resumen administrativo diario a las 08:00 a. m. de Ecuador (13:00 UTC)
SELECT cron.schedule(
    'encolar-resumen-diario-admin',
    '0 13 * * *',
    $tarea$
    SELECT psicobloom_interno.encolar_resumen_diario_admin_fcm();
    $tarea$
);

COMMIT;

SELECT jobid, jobname, schedule, active
FROM cron.job
WHERE jobname IN (
    'despachar-notificaciones-push-cada-minuto',
    'encolar-recordatorios-citas-cada-10-min',
    'encolar-resumen-diario-admin'
)
ORDER BY jobname;
