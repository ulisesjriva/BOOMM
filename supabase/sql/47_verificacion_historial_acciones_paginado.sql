-- =============================================================================
-- PsicoBloom - Verificacion aislada del Script 46 (Historial paginado)
-- Exclusivo para entorno aislado. Revierte todo con ROLLBACK.
-- =============================================================================

BEGIN;

SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';

DO $test$
DECLARE
    v_uid_admin UUID := gen_random_uuid();
    v_uid_pac UUID := gen_random_uuid();
    v_rol_admin UUID;
    v_rol_pac UUID;
    v_t_mismo TIMESTAMPTZ := '2026-12-19T23:55:00-05:00'::timestamptz; -- 2026-12-20 04:55:00 UTC (aun 19 dic en Ecuador)
    v_t_hoy_ecuador TIMESTAMPTZ := '2026-12-20T00:05:00-05:00'::timestamptz; -- 2026-12-20 05:05:00 UTC (ya 20 dic en Ecuador)
    v_id_1 UUID := '11111111-1111-4111-8111-111111111111';
    v_id_2 UUID := '22222222-2222-4222-8222-222222222222';
    v_id_3 UUID := '33333333-3333-4333-8333-333333333333';
    v_id_4 UUID := '44444444-4444-4444-8444-444444444444';
    v_id_5 UUID := '55555555-5555-4555-8555-555555555555';
    v_p1 RECORD;
    v_p2 RECORD;
    v_conteo INTEGER := 0;
    v_sqlstate TEXT;
    v_ids_p1 UUID[];
    v_ids_p2 UUID[];
BEGIN
    SELECT id_rol INTO STRICT v_rol_admin FROM public."Roles" WHERE nombre_rol = 'administrador';
    SELECT id_rol INTO STRICT v_rol_pac FROM public."Roles" WHERE nombre_rol = 'paciente';

    INSERT INTO auth.users (
        id, instance_id, aud, role, email, encrypted_password, email_confirmed_at,
        raw_app_meta_data, raw_user_meta_data, created_at, updated_at
    )
    VALUES
        (v_uid_admin, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'admin-hist-' || v_uid_admin || '@example.invalid', 'x', now(),
         '{"provider":"email","providers":["email"]}'::jsonb,
         '{"nombre":"Admin","apellido":"Historial","rol":"paciente"}'::jsonb, now(), now()),
        (v_uid_pac, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
         'paciente-buscable-' || v_uid_pac || '@example.invalid', 'x', now(),
         '{"provider":"email","providers":["email"]}'::jsonb,
         '{"nombre":"Camila","apellido":"Andrade","rol":"paciente"}'::jsonb, now(), now());

    UPDATE public."Usuarios" SET id_rol = v_rol_admin, activo = TRUE WHERE id_usuario = v_uid_admin;
    DELETE FROM public."Pacientes" WHERE id_usuario = v_uid_admin;
    INSERT INTO public."Administradores" (id_administrador, id_usuario)
    VALUES (v_uid_admin, v_uid_admin)
    ON CONFLICT (id_usuario) DO NOTHING;
    UPDATE public."Usuarios" SET id_rol = v_rol_pac, activo = TRUE WHERE id_usuario = v_uid_pac;

    -- Insertar 5 eventos de prueba: 2 con exactamente el mismo timestamp (v_t_mismo)
    INSERT INTO psicobloom_interno.auditoria_administracion (
        id_auditoria, id_administrador, accion, entidad, id_objetivo, detalle, motivo, creado_en
    )
    VALUES
        (v_id_1, v_uid_admin, 'Cuenta deshabilitada', 'Usuarios', v_uid_pac, 'Detalle 1', 'Motivo 1', v_t_mismo),
        (v_id_2, v_uid_admin, 'Cuenta reactivada', 'Usuarios', v_uid_pac, 'Detalle 2', 'Motivo 2', v_t_mismo),
        (v_id_3, v_uid_admin, 'Edición completa de profesional', 'Profesionales', v_uid_pac, 'Detalle 3', 'Motivo 3', v_t_hoy_ecuador),
        (v_id_4, v_uid_admin, 'Activación validación automática (demo)', 'DemostracionValidacion', v_uid_admin, 'Detalle 4', 'Motivo 4', v_t_hoy_ecuador - interval '2 days'),
        (v_id_5, v_uid_admin, 'Especialidad creada', 'Especialidades', v_uid_admin, 'Detalle 5', 'Motivo 5', v_t_hoy_ecuador - interval '10 days');

    -- 1. Rechazo a no-administrador
    PERFORM set_config('role', 'authenticated', TRUE);
    PERFORM set_config('request.jwt.claim.sub', v_uid_pac::text, TRUE);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', TRUE);
    BEGIN
        PERFORM * FROM public.listar_acciones_administrativas_paginado_admin();
        RAISE EXCEPTION 'Un paciente no debe consultar el historial administrativo.';
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
        IF v_sqlstate IS DISTINCT FROM '42501' THEN RAISE; END IF;
    END;

    -- 2. Como administrador: paginacion por cursor con tamano 2 y mismo timestamp sin duplicados
    PERFORM set_config('request.jwt.claim.sub', v_uid_admin::text, TRUE);

    SELECT array_agg(t.id_auditoria) INTO v_ids_p1
    FROM (
        SELECT id_auditoria, fecha_evento
        FROM public.listar_acciones_administrativas_paginado_admin(
            'Camila', 'todas',
            '2026-12-19T00:00:00-05:00'::timestamptz,
            '2026-12-21T00:00:00-05:00'::timestamptz,
            NULL, NULL, 2
        )
    ) t;

    IF array_length(v_ids_p1, 1) IS DISTINCT FROM 2 THEN
        RAISE EXCEPTION 'Pagina 1 debio traer 2 filas para Camila, trajo %.', array_length(v_ids_p1, 1);
    END IF;

    -- Ultimo elemento de pagina 1
    SELECT id_auditoria, fecha_evento INTO v_p1
    FROM public.listar_acciones_administrativas_paginado_admin(
        'Camila', 'todas',
        '2026-12-19T00:00:00-05:00'::timestamptz,
        '2026-12-21T00:00:00-05:00'::timestamptz,
        NULL, NULL, 2
    )
    OFFSET 1 LIMIT 1;

    SELECT array_agg(t.id_auditoria) INTO v_ids_p2
    FROM (
        SELECT id_auditoria
        FROM public.listar_acciones_administrativas_paginado_admin(
            'Camila', 'todas',
            '2026-12-19T00:00:00-05:00'::timestamptz,
            '2026-12-21T00:00:00-05:00'::timestamptz,
            v_p1.fecha_evento, v_p1.id_auditoria, 2
        )
    ) t;

    IF array_length(v_ids_p2, 1) IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'Pagina 2 debio traer 1 fila restante para Camila, trajo %.', array_length(v_ids_p2, 1);
    END IF;

    -- Sin duplicados entre pagina 1 y pagina 2
    IF v_ids_p1 && v_ids_p2 THEN
        RAISE EXCEPTION 'Se encontraron IDs duplicados entre pagina 1 y pagina 2.';
    END IF;

    -- 3. Limite exacto del dia 2026-12-20 en Ecuador: v_t_mismo (19 dic 23:55 EC) debe quedar fuera, v_t_hoy_ecuador (20 dic 00:05 EC) debe entrar
    SELECT count(*) INTO v_conteo
    FROM public.listar_acciones_administrativas_paginado_admin(
        NULL, 'todas',
        '2026-12-20T00:00:00-05:00'::timestamptz,
        '2026-12-21T00:00:00-05:00'::timestamptz,
        NULL, NULL, 20
    )
    WHERE id_auditoria IN (v_id_1, v_id_2, v_id_3);

    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'El filtro de dia Ecuador 20 dic debio incluir solo v_id_3 (conteo=%).', v_conteo;
    END IF;

    -- 4. Categorias: "demostracion" incluye v_id_4 y "todas" NO oculta 'Especialidades' (v_id_5)
    SELECT count(*) INTO v_conteo
    FROM public.listar_acciones_administrativas_paginado_admin(
        NULL, 'demostracion', NULL, NULL, NULL, NULL, 20
    )
    WHERE id_auditoria = v_id_4;
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'Categoria demostracion debio incluir v_id_4.';
    END IF;

    SELECT count(*) INTO v_conteo
    FROM public.listar_acciones_administrativas_paginado_admin(
        NULL, 'todas', NULL, NULL, NULL, NULL, 20
    )
    WHERE id_auditoria = v_id_5;
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'Categoria todas no debe ocultar entidades como Especialidades (v_id_5).';
    END IF;

    -- 5. Categoria pacientes incluye acciones Usuarios de paciente (v_id_1) y excluye entidades sin rol o especialidades
    SELECT count(*) INTO v_conteo
    FROM public.listar_acciones_administrativas_paginado_admin(
        NULL, 'pacientes', NULL, NULL, NULL, NULL, 20
    )
    WHERE id_auditoria = v_id_1;
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'Categoria pacientes debio incluir accion Usuarios de paciente (v_id_1).';
    END IF;

    -- Cuenta eliminada / sin rol determinable permanece en Todas y NO en pacientes
    RESET role;
    INSERT INTO psicobloom_interno.auditoria_administracion (
        id_auditoria, id_administrador, accion, entidad, id_objetivo, detalle, motivo, creado_en
    )
    VALUES (
        '66666666-6666-4666-8666-666666666666'::uuid, v_uid_admin,
        'Cuenta deshabilitada', 'Usuarios', gen_random_uuid(),
        'Cuenta eliminada sin evidencia de rol', 'Motivo 6', v_t_hoy_ecuador
    );
    SET LOCAL ROLE authenticated;

    SELECT count(*) INTO v_conteo
    FROM public.listar_acciones_administrativas_paginado_admin(
        NULL, 'pacientes', NULL, NULL, NULL, NULL, 20
    )
    WHERE id_auditoria = '66666666-6666-4666-8666-666666666666'::uuid;
    IF v_conteo IS DISTINCT FROM 0 THEN
        RAISE EXCEPTION 'Registro sin rol determinable no debe atribuirse a pacientes.';
    END IF;

    SELECT count(*) INTO v_conteo
    FROM public.listar_acciones_administrativas_paginado_admin(
        NULL, 'todas', NULL, NULL, NULL, NULL, 20
    )
    WHERE id_auditoria = '66666666-6666-4666-8666-666666666666'::uuid;
    IF v_conteo IS DISTINCT FROM 1 THEN
        RAISE EXCEPTION 'Registro sin rol determinable debe conservarse en todas.';
    END IF;

    RAISE NOTICE 'Verificacion aislada de Script 46 aprobada antes de ROLLBACK.';
END;
$test$;

ROLLBACK;
