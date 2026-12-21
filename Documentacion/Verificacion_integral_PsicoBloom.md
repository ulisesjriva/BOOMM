# Verificación y corrección integral de PsicoBloom

**Fecha de ejecución:** 2026-12-20  
**Raíz verificada:** `C:\Users\SARA ALTAMIRANO\Desktop\APPS MOVIL\BOOMM`  
**Rama Git:** `integracion/admin-actualizacion-20-diciembre`  
**Commit base (`HEAD`):** `de15f839c94c361c1ec7bf646566336e07c245e1`  
**Entorno de herramientas:** Flutter `3.47.6` (canal `stable`) · Dart `3.13.5` (`windows_x64`)  
**Entorno local aislado de base de datos:** Docker Desktop activo con el conjunto aislado de pruebas de PsicoBloom (`supabase_db_psicobloom-pruebas-calificaciones`, `supabase_kong_psicobloom-pruebas-calificaciones`, `supabase_auth_psicobloom-pruebas-calificaciones`, `supabase_rest_psicobloom-pruebas-calificaciones`, `supabase_pg_meta_psicobloom-pruebas-calificaciones`, `supabase_edge_runtime_psicobloom-pruebas-calificaciones`).  
**Limitación estructural del entorno local:** El contenedor `supabase_storage` no forma parte de este stack Docker local (`storage.buckets` no existe en la base local). Ningún comando se conectó a producción, al proyecto remoto de Supabase ni a servicios externos de pago/envío real.

> **Nota sobre fuentes documentales:** Las referencias a la formulación del tema, la formalización corregida, las tablas 7, 8, 9, 12, 13 y 14 y los anexos C y D provienen del resumen proporcionado en la solicitud de verificación y de los artefactos ya presentes en el repositorio (`AGENTS.md`, `supabase/sql/`, `lib/`, `test/`). No se sobrescribió ningún archivo académico `.docx` ni archivo de configuración de producción.

---

## 1. Control de cambios locales y separación de autoría

### 1.1 Cambios locales previos existentes antes de esta verificación (conservados intactos)

- **Modificados previamente (20 archivos):**
  - `android/app/src/main/AndroidManifest.xml`
  - `lib/main.dart`, `lib/main_desarrollo.dart`
  - `lib/modulos/administrador/controladores/controlador_administracion.dart`
  - `lib/modulos/administrador/modelos/modelos_administracion.dart`
  - `lib/modulos/administrador/servicios/servicio_administracion.dart`
  - `lib/modulos/administrador/vistas/dialogo_vista_previa_paciente.dart`
  - `lib/modulos/administrador/vistas/panel_menu_desplegable_administrador.dart`
  - `lib/modulos/administrador/vistas/pantalla_administradores_admin.dart`
  - `lib/modulos/administrador/vistas/pantalla_inicio_administrador.dart`
  - `lib/modulos/autenticacion/servicios/servicio_sesion.dart`
  - `lib/nucleo/vistas/pantalla_apariencia_psicobloom.dart`
  - `lib/nucleo/vistas/pantalla_cambiar_clave.dart`
  - `lib/nucleo/vistas/pantalla_idioma_psicobloom.dart`
  - `supabase/sql/44_verificacion_admin_roles_y_demo.sql`
  - `test/componentes/menu_izquierdo_ajustes_y_seguridad_test.dart`
  - `test/controladores/controlador_administracion_test.dart`
  - `test/controladores/controlador_sesion_test.dart`
  - `test/controladores/modulo_administrador_test.dart`
  - `test/modulos/administrador/menu_roles_demo_admin_test.dart` (también ampliado con 1 prueba RNF-04 en esta ejecución)
- **Sin seguimiento previos (16 archivos):**
  - `android/app/src/main/res/values/strings.xml`
  - `lib/modulos/administrador/vistas/dialogo_validacion_automatica_admin.dart`
  - `lib/modulos/administrador/vistas/pantalla_historial_acciones_admin.dart`
  - `resultado_cancelaciones.txt`
  - `supabase/sql/45_historial_acciones_administrativas.sql` hasta `supabase/sql/56_verificacion_ampliacion_casos_demo.sql`

### 1.2 Cambios realizados exclusivamente en esta verificación integral

- **SQL incremental nuevo (aplicado únicamente en la base Docker local, NO en remoto):**
  - `supabase/sql/57_resumen_disponibilidad_directorio.sql` — Crea `public.resumen_disponibilidad_directorio()` (`SECURITY DEFINER`, permiso exclusivo a `authenticated` activo mediante `_rol_activo() IS NOT NULL`), agregando cupos futuros reservables sin exponer datos de citas ni pacientes.
  - `supabase/sql/58_verificacion_resumen_disponibilidad_directorio.sql` — Prueba SQL aislada con `ROLLBACK` y `SET LOCAL ROLE authenticated` (exclusiva para entornos aislados).
- **Código Flutter y pruebas modificados (9 archivos):**
  - `lib/modelos/profesional.dart` — Añade resumen real de cupos (`tieneHorariosDisponibles`, `tieneHorariosHoy`, `tieneHorariosManana`, `tieneHorariosEstaSemana`, `cantidadHorariosDisponibles`) y `textoDisponibilidadDesdeResumen(...)`, distinguiendo ficha consultable (`estaDisponible`) de cupos agendables.
  - `lib/repositorios/repositorio_profesionales_supabase.dart` — Consulta en una sola llamada `resumen_disponibilidad_directorio`, sustituye el catálogo ficticio de `obtenerDisponibilidades()` por `['Todas', 'Con horarios disponibles', 'Hoy', 'Mañana', 'Esta semana']`, implementa filtrado real en `_coincideDisponibilidad(...)` y expone `versionDisponibilidadDirectorio` + `notificarActualizacionDisponibilidad()`.
  - `lib/modulos/paciente/controladores/controlador_buscar_profesionales.dart` — Suscribe el directorio a `versionDisponibilidadDirectorio` y limpia la suscripción en `dispose()`.
  - `lib/modulos/paciente/vistas/pantalla_buscar_profesionales.dart` — Traducciones EN para las nuevas etiquetas de disponibilidad real (`Con horarios disponibles`, `Hoy`, `Mañana`, `Sin horarios disponibles`).
  - `lib/modulos/paciente/servicios/servicio_citas_paciente.dart` — Notifica actualización de disponibilidad tras `solicitarCita`.
  - `lib/nucleo/servicios/servicio_cancelaciones_citas.dart` — Notifica actualización de disponibilidad tras `cancelar` y corrige 3 bloques `if` con llaves para cumplimiento estricto de `flutter analyze`.
  - `lib/modulos/profesional/servicios/servicio_disponibilidad_profesional.dart` — Notifica actualización de disponibilidad tras crear, actualizar, cambiar estado, eliminar horarios o gestionar días no laborables.
  - `test/repositorios/repositorio_profesionales_supabase_test.dart` — Actualiza la prueba obsoleta de `obtenerDisponibilidades()` y añade la prueba de regresión de RF-04 (`distingue profesional con turno futuro libre de otro sin cupos y actualiza al reservar, cancelar o bloquear`).
  - `test/modulos/administrador/menu_roles_demo_admin_test.dart` — Añade prueba de regresión RNF-04 sobre anchos `320`, `360`, `390` y `430` px con escalas `1.0` y `1.3` en el diálogo «Corregir resultado».
- **Documentación generada:**
  - `documentacion/Verificacion_integral_PsicoBloom.md` (este informe).

---

## 2. Defectos reproducidos y corregidos en esta ejecución

### Defecto 1 (Prioridad alta — RF-04 / PF-03): Filtro de disponibilidad del directorio no reflejaba turnos libres reales

- **Reproducción:** Al inspeccionar `lib/repositorios/repositorio_profesionales_supabase.dart` y `lib/modelos/profesional.dart`, `obtenerDisponibilidades()` retornaba únicamente `['Todas', 'Consulta de perfil disponible']` y `Profesional.desdeMapa()` asignaba por defecto `'Consulta de perfil disponible'` a todos los profesionales del directorio, imposibilitando distinguir a un profesional activo y aprobado con turnos futuros libres de otro sin cupos.
- **Causa raíz:** La RPC `directorio_profesionales_completo()` devuelve los datos del perfil consultable pero no incluía agregados de cupos futuros reservables en `public."Disponibilidad"`, y el cliente utilizaba una etiqueta constante.
- **Archivos modificados/creados:**
  - `supabase/sql/57_resumen_disponibilidad_directorio.sql`
  - `supabase/sql/58_verificacion_resumen_disponibilidad_directorio.sql`
  - `lib/modelos/profesional.dart`
  - `lib/repositorios/repositorio_profesionales_supabase.dart`
  - `lib/modulos/paciente/controladores/controlador_buscar_profesionales.dart`
  - `lib/modulos/paciente/vistas/pantalla_buscar_profesionales.dart`
  - `lib/modulos/paciente/servicios/servicio_citas_paciente.dart`
  - `lib/nucleo/servicios/servicio_cancelaciones_citas.dart`
  - `lib/modulos/profesional/servicios/servicio_disponibilidad_profesional.dart`
  - `test/repositorios/repositorio_profesionales_supabase_test.dart`
- **Corrección aplicada:** Se creó la RPC agregada `public.resumen_disponibilidad_directorio()` aplicando las mismas reglas de `14_agenda_semanal_profesional.sql` (`estado = 'disponible'`, exclusión de días no laborables, horario futuro en `America/Guayaquil`, y ausencia de cita activa en `pendiente`/`confirmada`) sin exponer registros de citas ni datos de pacientes. En Flutter se integró la consulta conjunta con respaldo compatible si el servidor remoto aún no aplica el Script 57 (`PGRST202`/`42883`), actualizando las opciones del filtro y reaccionando a reservas, cancelaciones y bloqueos.
- **Pruebas de regresión y resultado posterior:**
  - SQL aislado `supabase/sql/58_verificacion_resumen_disponibilidad_directorio.sql` con `SET LOCAL ROLE authenticated` y `ROLLBACK`: **Aprobado (`EXIT=0`)**. Comprueba dos profesionales aprobados (uno con cupo futuro libre, otro sin cupos), exclusión de pendientes/inactivos y actualización inmediata tras reservar, cancelar, bloquear y registrar día no laborable.
  - Flutter `test/repositorios/repositorio_profesionales_supabase_test.dart`: **5/5 aprobadas**.
  - Suite completa `flutter test`: **491/491 aprobadas**, `flutter analyze`: **0 incidencias**.

### Hallazgo menor corregido durante verificación: Advertencias de estilo en `servicio_cancelaciones_citas.dart`

- **Reproducción:** Al formatear `lib/nucleo/servicios/servicio_cancelaciones_citas.dart`, `flutter analyze` reportó 3 avisos `curly_braces_in_flow_control_structures` (líneas 62, 128 y 160).
- **Corrección:** Se envolvieron las 3 sentencias en bloques `{}`.
- **Resultado posterior:** `flutter analyze` volvió a `No issues found! (ran in 6.3s)`.

---

## 3. Tabla 13 — Matriz consolidada de pruebas funcionales (PF-01 a PF-11)

**Resumen numérico de esta ejecución (suma exacta = 11):**
- **Aprobado:** `6` (`PF-02`, `PF-03`, `PF-04`, `PF-05`, `PF-08`, `PF-09`)
- **No aprobado:** `1` (`PF-11`)
- **Bloqueado:** `4` (`PF-01`, `PF-06`, `PF-07`, `PF-10`)
- **No ejecutado:** `0`

| PF | RF | Escenario | Antecedente histórico (documento previo) | Ejecución actual (2026-12-20, rama `integracion/admin-actualizacion-20-diciembre`, `HEAD de15f83`) | Resultado esperado | Resultado observado | Evidencia verificable | Dictamen actual |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **PF-01** | **RF-01** | Registro, acceso, verificación de correo, recuperación de contraseña y Google OAuth | Documentado previamente en borrador; antecedente de 76 pruebas de autenticación | Local Windows + pruebas unitarias/widget de controladores, enlaces y Google OAuth simulado (sin SMTP real ni retorno OAuth Android físico) | Registro paciente/profesional válido, bloqueo de duplicados y cuenta desactivada, persistencia y cierre de sesión, enlaces válidos/vencidos/reutilizados y flujo OAuth seguro | Todas las pruebas automatizadas Flutter de registro, inicio de sesión, enlaces, recuperación, sesión persistente y Google OAuth simulado aprobaron; no se comprobó envío real de correos ni retorno OAuth nativo en Android | `controlador_registro_test.dart`, `controlador_inicio_sesion_test.dart`, `controlador_verificar_correo_test.dart`, `controlador_recuperar_clave_test.dart`, `controlador_nueva_clave_test.dart`, `controlador_enlaces_autenticacion_test.dart`, `controlador_sesion_test.dart`, `flujo_google_oauth_test.dart`, `enlace_autenticacion_test.dart`, `mensajes_validaciones_autenticacion_test.dart`, `registro_conectado_test.dart` (`491/491` en suite completa) | **Bloqueado** |
| **PF-02** | **RF-02** | Perfiles propios, permisos por rol, cuenta desactivada y gestión paciente ↔ administrador | Documentado previamente en borrador; antecedente de 62 pruebas de perfiles | Local Windows + Docker PostgreSQL (`SET LOCAL ROLE authenticated`, Script 50 + auditoría integral `ROLLBACK` + pruebas Flutter) | Edición y persistencia de perfil propio, menús exclusivos para los 3 roles, rechazo `42501` a datos ajenos/cuentas inactivas, registro público nunca asigna `administrador`, transiciones paciente↔admin con elegibilidad y protección del último administrador | Comprobado en Flutter y PostgreSQL local: registro público con `rol=administrador` degradado a `paciente`; cuenta desactivada rechazada (`42501`) y reactivable; Script 50 aprobó transiciones, protección del último administrador, bloqueo de auto-cambio y reasignación histórica. *Nota:* subida física de foto a Cloudinary queda en Tabla 14 / prueba nativa | `50_verificacion_gestion_roles_admin_paciente.sql` (`EXIT=0`), auditoría SQL integral `ROLLBACK` (`[OK RF-02]`), `controlador_perfil_paciente_test.dart`, `controlador_perfil_profesional_test.dart`, `servicio_perfil_profesional_test.dart`, `menu_roles_demo_admin_test.dart`, `ux_wcag_y_menu_profesional_test.dart` | **Aprobado** |
| **PF-03** | **RF-04** | Directorio público, búsqueda combinada, ficha y filtro real de disponibilidad | Documentado previamente sobre «Consulta de perfil disponible» (fichas consultables, no cupos reales) | Local Windows + Docker PostgreSQL (Script 57 aplicado localmente + Script 58 `ROLLBACK` + pruebas Flutter actualizadas) | Filtrar por nombre, especialidad, servicio, ubicación/cercanía, modalidad y **horarios libres reales** distinguiendo profesional con cupos de otro sin cupos, actualizándose al reservar/cancelar/bloquear sin exponer citas ni perfiles no autorizados | Defecto reproducido y corregido. Con Script 57 + cambios Flutter se distinguen cupos reales (`Con horarios disponibles`, `Hoy`, `Mañana`, `Esta semana` vs `Sin horarios disponibles`) y se actualiza tras reserva, cancelación, bloqueo y día no laborable; perfiles dentro/fuera de Riobamba y sin coordenadas validados. *Pendiente:* aplicar Script 57 en remoto cuando se autorice | `57_resumen_disponibilidad_directorio.sql`, `58_verificacion_resumen_disponibilidad_directorio.sql` (`EXIT=0`), `repositorio_profesionales_supabase_test.dart` (5/5), `controlador_buscar_profesionales_test.dart`, `pantalla_buscar_profesionales_test.dart`, `pantalla_inicio_paciente_test.dart` | **Aprobado** |
| **PF-04** | **RF-06** | Gestión de disponibilidad profesional y días no laborables | Documentado previamente en borrador | Local Windows + Docker PostgreSQL (`SET LOCAL ROLE authenticated`, auditoría SQL integral `ROLLBACK` + pruebas Flutter) | Crear, editar y eliminar intervalos libres, aceptar adyacentes, rechazar pasados/inválidos/duplicados/superpuestos, ocultar turnos en días no laborables y proteger horarios reservados con hora de Ecuador (`America/Guayaquil`) | Todos los casos positivos y negativos aprobaron en PostgreSQL local y Flutter: creación de adyacentes, rechazo de pasados, fin ≤ inicio y superpuestos, ocultación al paciente en día no laborable, eliminación de turno libre y protección de turno reservado | Auditoría SQL integral `ROLLBACK` (`[OK RF-06]`), `controlador_disponibilidad_profesional_test.dart`, `calendario_importacion_exportacion_test.dart` | **Aprobado** |
| **PF-05** | **RF-07** | Solicitud, ciclo de estados de cita y prevención de doble reserva concurrente | Pendiente en borrador previo | Local Windows + Docker PostgreSQL (`SET LOCAL ROLE authenticated`, auditoría SQL integral `ROLLBACK` + **prueba concurrente real con 2 conexiones `psql` independientes** + pruebas Flutter) | Cita inicia `pendiente`; flujos independientes para `confirmada`, `rechazada` y `cancelada`; tercero bloqueado (`42501`); no reversión inválida; liberación de horario; concurrencia real deja una sola cita activa | En la prueba concurrente real (2 sesiones `psql` simultáneas sobre turno `22222222-...`), Paciente 1 obtuvo `COMMIT` (`EXIT=0`) y Paciente 2 fue rechazado (`EXIT=3`, *"Este horario acaba de ser ocupado por otro paciente..."*); verificación posterior: `citas_activas = 1`, `estado_disp = reservada`. Terceros, no reversión, liberación y doble toque aprobados | Prueba concurrente 2 sesiones `psql` (limpiada tras verificación), auditoría SQL integral `ROLLBACK` (`[OK RF-07]`), `controlador_citas_paciente_test.dart`, `controlador_citas_profesional_test.dart`, `servicio_cancelaciones_citas_test.dart` | **Aprobado** |
| **PF-06** | **RF-05** | Mapa interactivo de Riobamba, geolocalización, agrupación y cálculo de rutas | Pendiente en borrador previo | Local Windows + pruebas Flutter con dobles de Geoapify/rutas (sin peticiones HTTP en vivo a proveedores externos ni GPS físico Android) | Mapa funcional con permiso concedido/denegado/GPS apagado (respaldo Riobamba sin MiniBloom), búsqueda manual, agrupación, coordenadas inválidas/externas, rutas a pie y auto con distancia/tiempo y manejo de caída de proveedor | Todas las pruebas locales aprobaron (permiso denegado, respaldo Riobamba, radio progresivo, agrupación de 30, modos a pie/auto y error de proveedor). Bloqueada la validación en vivo de teselas/autocompletado Geoapify, cálculo real OpenRouteService/Google Routes y sensor GPS físico | `pantalla_mapa_profesionales_test.dart`, `mapa_geoapify_test.dart`, `servicio_geoapify_test.dart`, `controlador_ruta_consultorio_test.dart`, `transporte_ruta_test.dart`, `area_mapa_profesionales_test.dart` | **Bloqueado** |
| **PF-07** | **RF-08** | Cuestionario de orientación preliminar sin diagnóstico | Pendiente en borrador previo | Local Windows + pruebas Flutter con función `orientacion-ia` simulada y contingencia por reglas locales (sin llamada viva a Gemini/OpenAI/Groq) | Validación de respuestas incompletas, aviso no diagnóstico, lenguaje no clínico, sin persistencia de respuestas, solo profesionales reales autorizados, manejo de demora/error/JSON inválido y distinción explícita del origen (`iaConfirmada` vs `reglasLocales`) | Comportamiento completo, contingencia local, aviso no diagnóstico, privacidad y distinción de origen aprobados en pruebas locales. Bloqueada la verificación en vivo de respuesta real desde proveedor LLM externo (Gemini/OpenAI/Groq) | `servicio_orientacion_ia_test.dart`, `controlador_cuestionario_orientacion_test.dart`, `pantalla_cuestionario_orientacion_test.dart`, `pantalla_cuestionario_completado_test.dart`, `idioma_bilingue_ux_wcag_test.dart` | **Bloqueado** |
| **PF-08** | **RF-10** | Módulo de administración: especialidades, cuentas, citas, auditoría y «Acciones automáticas» | Pendiente en borrador previo; antecedente de 32 pruebas de administración | Local Windows + Docker PostgreSQL (`SET LOCAL ROLE authenticated`, Scripts 47, 52, 54, 56 `ROLLBACK` + auditoría integral + pruebas Flutter) | Gestión de especialidades, activación/desactivación/reactivación con motivo y auditoría, supervisión, rechazo no-admin/inactivo (`42501`), «Acciones automáticas» aisladas con 10 casos ficticios, interruptor, filtros, corrección con motivo ≥ 5 caracteres, resultado original e idempotencia | Todas las verificaciones de backend y UI aprobaron: especialidades, auditoría con actor/fecha/motivo, rechazo no-admin (`42501`), 10 casos ficticios preservando correcciones al recargar (`Script 56`), aislamiento total frente a cuentas reales y paginación por cursor (`Script 47`) | `47_verificacion_historial_acciones_paginado.sql`, `52_verificacion_vista_previa_profesional_admin.sql`, `54_verificacion_validacion_automatica_correccion.sql`, `56_verificacion_ampliacion_casos_demo.sql` (`EXIT=0` todos), auditoría SQL integral (`[OK RF-10]`), `modulo_administrador_test.dart`, `controlador_administracion_test.dart`, `menu_roles_demo_admin_test.dart` | **Aprobado** |
| **PF-09** | **RF-03** | Registro, revisión administrativa y aprobación de profesional real | Pendiente en borrador previo | Local Windows + Docker PostgreSQL (`SET LOCAL ROLE authenticated`, cuenta profesional sintética en flujo ordinario, sin usar casos de demostración) | Profesional inicia `pendiente` (oculto), rechazo con motivo mantiene ocultación, aprobación por admin activo publica en directorio/mapa y habilita agenda, edición posterior conserva `aprobado`, desactivación lo oculta y bloquea | Flujo completo comprobado en PostgreSQL local y Flutter: `pendiente` oculto → paciente rechazado `42501` → admin rechaza con motivo (oculto) → admin aprueba → edición propia conserva `aprobado` → visible en directorio → desactivación oculta y bloquea (`42501`) → reactivación | Auditoría SQL integral `ROLLBACK` (`[OK RF-03]`), `52_verificacion_vista_previa_profesional_admin.sql`, `edicion_auditoria_profesional_admin_test.dart`, `modulo_administrador_test.dart`, `controlador_perfil_profesional_test.dart` | **Aprobado** |
| **PF-10** | **RF-09** | Notificaciones internas, preferencias, FCM, Telegram y recordatorios | Pendiente en borrador previo | Local Windows + Docker PostgreSQL (Script 42 `ROLLBACK` + auditoría integral + pruebas Flutter; sin envío real FCM/Telegram ni cron remoto) | Avisos para solicitud, confirmación, rechazo, cancelación y recordatorios con destinatario, lectura y deduplicación; registro/desvinculación de token al cerrar sesión; cita cancelada no genera recordatorios | Encolado, avisos internos (`3` generados), lectura, deduplicación (`Script 42`), preferencias, registro y desvinculación de token FCM y `0` recordatorios para cita cancelada (`encolar_recordatorios_citas_fcm()`) aprobados en local. Bloqueados el despacho y la recepción real vía FCM HTTP v1 en Android, Telegram Bot API y cron productivo | `42_verificacion_notificacion_calificaciones.sql` (`EXIT=0`), auditoría SQL integral `ROLLBACK` (`[OK RF-09]`), `notificaciones_push_y_preferencias_test.dart`, `servicio_avisos_telegram_test.dart`, `notificaciones_flotantes_y_profesional_test.dart` | **Bloqueado** |
| **PF-11** | **RF-11** | QR bancario, adelantos y comprobantes con verificación manual | Pendiente en borrador previo (Tabla 7 vs Tabla 12 / SQL 26 y 29) | Local Windows + Docker PostgreSQL (auditoría integral `ROLLBACK` sobre los 9 estados + sin adelanto + inspección SQL 22/26/29/31 + pruebas Flutter; sin `supabase_storage` activo en Docker local) | Carga privada de QR por titular, acceso por cita, denegación a terceros/inactivos, ciclo con/sin adelanto, revisión manual y coherencia entre requisito documental (Tabla 7: QR en cita confirmada) e implementación (SQL 26/29) | Lógica de adelantos/cancelaciones y bloqueos a terceros (`42501`, `_paciente_puede_ver_qr_cobro = false`) e inactivos (`42501`) funcionan correctamente. **Persiste la discrepancia normativa:** el paciente solo visualiza el QR mientras `estado_cita = pendiente` y `estado_adelanto ∈ {pendiente_adelanto, comprobante_en_revision, observado, incidencia_pago}`, y deja de verlo cuando la cita pasa a `confirmada` (`verificado`) o no tiene adelanto. Además, `supabase_storage` no corre en el Docker local | Auditoría SQL integral `ROLLBACK` (`[MATRIZ RF-11]`, `[OK RF-11]`), `22_configuracion_cobro_profesional.sql`, `26_flujo_adelantos_comprobantes_verificacion.sql`, `29_cierre_incidencias_adelanto.sql`, `31_cancelacion_y_devoluciones.sql`, `hoja_detalle_adelanto_cita.dart`, `servicio_cobro_profesional_test.dart`, `servicio_adelantos_citas_test.dart`, `integracion_citas_adelantos_test.dart` | **No aprobado** |

---

## 4. Análisis específico de RF-11 / PF-11 — Matriz real de visibilidad del QR

Comprobada en vivo sobre PostgreSQL local (`SET LOCAL ROLE authenticated`) contra `public.obtener_detalle_adelanto_cita(p_id_cita)` (SQL 29), la función de política de Storage `public._paciente_puede_ver_qr_cobro(ruta)` (SQL 26) y la interfaz `lib/nucleo/vistas/hoja_detalle_adelanto_cita.dart` (líneas 292–300, 603 y 833).

| Estado de cita (`Citas.estado`) | Estado de adelanto (`adelantos_citas.estado_adelanto`) | Rol autenticado | `ruta_qr_storage` en RPC (`obtener_detalle_adelanto_cita`) | Política Storage QR (`_paciente_puede_ver_qr_cobro` / propietario) | Visibilidad del QR en UI (`HojaDetalleAdelantoCita`) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `confirmada` | *Sin adelanto (sin fila)* | Paciente titular | `NULL` (RPC retorna `NULL`) | `false` | **No visible** |
| `pendiente` | `pendiente_aceptacion` | Paciente titular | `NULL` (`false`) | `false` | **No visible** |
| `pendiente` | `pendiente_aceptacion` | Profesional titular | Presente (`true`) | Propietario (`true`) | Visible (solo profesional) |
| `pendiente` | `pendiente_adelanto` | Paciente titular | **Presente (`true`)** | **`true`** | **Visible** (mientras no venza el plazo) |
| `pendiente` | `pendiente_adelanto` | Profesional titular | Presente (`true`) | Propietario (`true`) | Visible |
| `pendiente` | `comprobante_en_revision` | Paciente titular | **Presente (`true`)** | **`true`** | **Visible** |
| `pendiente` | `comprobante_en_revision` | Profesional titular | Presente (`true`) | Propietario (`true`) | Visible |
| `pendiente` | `observado` | Paciente titular | **Presente (`true`)** | **`true`** | **Visible** (permite reenvío) |
| `pendiente` | `observado` | Profesional titular | Presente (`true`) | Propietario (`true`) | Visible |
| `pendiente` | `incidencia_pago` | Paciente titular | **Presente (`true`)** | **`true`** | **Visible** |
| `pendiente` | `incidencia_pago` | Profesional titular | Presente (`true`) | Propietario (`true`) | Visible |
| **`confirmada`** | **`verificado`** | **Paciente titular** | **`NULL` (`false`)** | **`false`** | **No visible** *(punto de discrepancia con Tabla 7)* |
| `confirmada` | `verificado` | Profesional titular | Presente (`true`) | Propietario (`true`) | Visible (solo profesional) |
| `cancelada` | `vencido_sin_pago` | Paciente titular | `NULL` (`false`) | `false` | **No visible** |
| `cancelada` | `cancelado` | Paciente titular | `NULL` (`false`) | `false` | **No visible** |
| `rechazada` | `rechazado_sin_pago` | Paciente titular | `NULL` (`false`) | `false` | **No visible** |
| Cualquiera | Cualquiera | Tercero (`pac2`) | Rechazado (`42501`) | `false` | **Bloqueado** |
| Cualquiera | Cualquiera | Paciente inactivo | Rechazado (`42501`) | `false` | **Bloqueado** |

### Diagnóstico y propuesta mínima recomendada (sin alterar la secuencia financiera ni ampliar permisos)

- **Naturaleza del conflicto:** La Tabla 7 fue redactada antes de incorporar el flujo completo de adelantos con verificación previa (Tabla 12 y Scripts 26/29). En la implementación vigente, el adelanto es una **condición previa a la confirmación definitiva**: el profesional acepta la solicitud para pago (`pendiente_adelanto`), el paciente visualiza el QR privado, transfiere y sube el comprobante, y solo cuando el profesional verifica manualmente el comprobante (`verificado`) la cita cambia a `confirmada`, momento en el que se revoca automáticamente la exposición del QR bancario del profesional al paciente por principio de mínimo privilegio.
- **Redacción mínima sugerida para alinear la documentación (Tabla 7) sin debilitar la seguridad ni cambiar la lógica financiera:**
  > *"RF-11: Cuando el profesional exige adelanto, el sistema muestra su QR bancario privado al paciente titular únicamente durante la ventana activa de pago y verificación previa a la confirmación definitiva (`pendiente_adelanto`, `comprobante_en_revision`, `observado` e `incidencia_pago`), ocultándolo automáticamente una vez verificada y confirmada la cita, vencida, rechazada o cancelada. Para citas sin adelanto, el pago se acuerda directamente y no se expone QR."*
- **Alternativa solo si dirección del proyecto exige QR en citas confirmadas sin adelanto:** Requeriría definir explícitamente en un cambio de alcance posterior (fuera de esta revisión) una política de expiración acotada (p. ej., ocultar el QR al finalizar o cancelar la cita) y nunca habilitar lectura pública del bucket `qr-cobro-profesionales`. Mientras la decisión formal no se apruebe, **RF-11 permanece en estado `No aprobado`**.

---

## 5. Evaluación de Requisitos No Funcionales (RNF-01 a RNF-04)

| RNF | Criterio evaluado | Evidencia comprobada en esta ejecución | Estado y observaciones |
| :--- | :--- | :--- | :--- |
| **RNF-01 · Adecuación funcional** | Contraste pantalla–controlador–servicio–persistencia por caso; fórmula `AF = (RF aprobados con evidencia / 11) × 100` | **RF aprobados con evidencia completa:** `6 / 11` (`RF-02`, `RF-03`, `RF-04`, `RF-06`, `RF-07`, `RF-10`). **No aprobado:** `1` (`RF-11`). **Bloqueados por servicios externos/nativos:** `4` (`RF-01`, `RF-05`, `RF-08`, `RF-09`). **Cobertura automatizada local (separada de aceptación):** `491/491` pruebas Flutter + `8/8` scripts SQL `ROLLBACK` + concurrencia 2 sesiones + auditoría SQL integral | **`AF = 54,55 %` (indicador provisional)**. No representa porcentaje de avance de código ni certificación ISO; subirá una vez resuelta la definición de RF-11 y completada la verificación nativa/externa en Android |
| **RNF-02 · Confidencialidad e integridad** | Roles, propiedad, cuentas inactivas, RLS, permisos RPC/Storage, integridad de estado y ausencia de secretos en cliente | Pruebas positivas y negativas ejecutadas con `SET LOCAL ROLE authenticated` (nunca con rol privilegiado para acreditar restricciones): rechazo `42501` en accesos cruzados, terceros, no-admins y cuentas desactivadas; bloqueo de auto-asignación de `administrador` en registro público; protección de integridad en transiciones de citas y concurrencia real PostgreSQL; auditoría `Select-String` en `lib/**/*.dart` y `web_autenticacion/public/**/*.js` con **0 secretos privados expuestos** (`service_role`, `sk-`, `AIza`, `TELEGRAM_BOT_TOKEN`, `FCM_PRIVATE_KEY`, `CLOUDINARY_API_SECRET`) | **Cumplido en capa cliente y PostgreSQL local.** Pendiente verificación viva de Storage API (bucket privado y URLs firmadas) en entorno con `supabase_storage` activo |
| **RNF-03 · Compatibilidad** | Contratos, parámetros RPC/HTTP, JSON, HTTPS previsto, manejo de errores, timeouts y reintentos | Contratos verificados entre Flutter, Edge Functions (`11` funciones en `supabase/functions/`) y PostgreSQL (`supabase/sql/`); manejo verificado de `PGRST202`/`42883`, `401/403/429/503`, timeouts (p. ej. 25 s en `ServicioGeoapify`, 3 s al desvincular FCM) y reintentos acotados en `ClienteTeselasGeoapify` y colas push/Telegram. Ver detalle completo por integración en la Tabla 14 | **Cumplido en contratos locales; verificación de interoperabilidad viva pendiente** para servicios externos y despliegue remoto |
| **RNF-04 · Usabilidad y adaptabilidad** | Navegación por rol, español correcto, estados carga/vacío/éxito/error/reintento, accesibilidad, teclado y anchos `320`, `360`, `390` y `430` px con texto normal y ampliado | Verificado en `ux_wcag_y_menu_profesional_test.dart`, `idioma_bilingue_ux_wcag_test.dart`, `pantalla_mapa_profesionales_test.dart` y nueva prueba específica en `menu_roles_demo_admin_test.dart` que ensaya las **8 combinaciones** (`320`, `360`, `390`, `430` px × escalas `1.0` y `1.3`) más `320×640` con teclado abierto (`viewInsets.bottom = 260`): «Aprobada en demostración» se muestra completo (`softWrap: true`, `overflow: null`), permite guardar y muestra «Intervención administrativa» sin excepciones de desbordamiento | **Cumplido en pruebas automatizadas de widgets.** Validación física táctil y de teclado nativo reservada para la prueba final en Android |

---

## 6. Tabla 14 — Matriz de interoperabilidad e integraciones

| Integración | Proveedor planificado (propuesta inicial) | Tecnología/proveedor encontrado en código local | Mecanismo en código | Estado comprobado en esta ejecución | Pendiente de demostrar / desplegar |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Autenticación y Google OAuth** | Supabase Auth + Google OAuth | Supabase Auth + Google OAuth (`servicio_sesion.dart`, `web_autenticacion/public/`) | PKCE/enlaces profundos + puente web de retorno | Simulado y verificado en 11 archivos de prueba Flutter (`491/491` suite) | Envío real de correos Auth y retorno OAuth nativo en Android |
| **Persistencia, RPC y RLS** | Supabase PostgreSQL | Supabase PostgreSQL (`public` + `psicobloom_interno`, 58 scripts numerados) | RPC `SECURITY DEFINER`, triggers y RLS | **Probado en PostgreSQL local** (`8` scripts `ROLLBACK`, auditoría integral y concurrencia real 2 sesiones) | Confirmar estado en remoto y desplegar SQL `57` (y verificar `45`–`55`) sin ejecución ciega por lote |
| **Mapa y geocodificación** | Google Maps y Geocoding | **Geoapify** vía Edge Function `supabase/functions/geoapify` + `flutter_map` (`servicio_geoapify.dart`) | Proxy autenticado en servidor con cuota y caché acotada en cliente; sin clave en Flutter | Simulado en pruebas Flutter (`servicio_geoapify_test.dart`, `mapa_geoapify_test.dart`, `pantalla_mapa_profesionales_test.dart`) | Respuesta HTTP real de teselas y autocompletado en entorno conectado; no presuponer despliegue actualizado |
| **Cálculo de rutas** | OpenRouteService | **OpenRouteService** (primario) + **Google Routes** (opcional) vía `supabase/functions/calcular-ruta` (`servicio_rutas_consultorio.dart`) | Edge Function autenticada con `api.heigit.org` / `routes.googleapis.com` | Simulado en `controlador_ruta_consultorio_test.dart` y `transporte_ruta_test.dart` | Respuesta HTTP real por calles (a pie y en auto) y confirmación de despliegue/secretos de `calcular-ruta` |
| **Fotos de perfil** | Cloudinary | **Cloudinary** vía Edge Functions `gestionar-foto-paciente`, `subir-foto-profesional`, `subir-foto-profesional-admin` | Subida firmada en servidor sin exponer `CLOUDINARY_API_SECRET` en cliente | Simulado en pruebas de perfil/servicios; 0 secretos en cliente | Carga, reemplazo y borrado real contra Cloudinary y verificación de despliegue |
| **Orientación preliminar** | Gemini | **Gemini**, **OpenAI** o **Groq** vía `supabase/functions/orientacion-ia` + **contingencia determinística local** (`servicio_orientacion_ia.dart`) | Invocación remota con verificación estricta de `origen: ia` y respaldo local sin diagnóstico | Simulado en `servicio_orientacion_ia_test.dart` y pantallas de cuestionario; contingencia local probada | Respuesta real confirmada desde proveedor IA (`origen = ia`) y verificación de despliegue de `orientacion-ia` |
| **Avisos internos, FCM y Telegram** | FCM + Telegram | Avisos internos en PostgreSQL + **FCM HTTP v1** (`despachar-notificaciones-push`) + **Telegram Bot API** (`generar-codigo-telegram`, `telegram-webhook`, `despachar-avisos-telegram`) | Cola deduplicada en `psicobloom_interno` con reintentos y cabeceras `X-Dispatch-Secret` / `X-Telegram-Dispatch-Secret` | **Encolado, internos, lectura, deduplicación, token FCM y 0 recordatorios en canceladas probados en PostgreSQL local**; servicios cliente probados con dobles | Despacho real FCM a teléfono Android, envío/recepción real en bot de Telegram y ejecución de tareas programadas (cron) |
| **Storage privado (QR y comprobantes)** | Supabase Storage (agregado en formalización/implementación) | **Supabase Storage** privado: buckets `qr-cobro-profesionales`, `comprobantes-adelantos`, `comprobantes-devoluciones` (SQL `22`, `26`, `31`) | URLs firmadas temporales + políticas RLS (`_paciente_puede_ver_qr_cobro`, etc.) | **Lógica SQL de políticas y RPC probada en PostgreSQL local**; cliente probado con dobles | Subida binaria real y verificación HTTP 200/403 contra `supabase_storage` (no activo en el Docker local de pruebas) |

---

## 7. Anexo D — Fichas resumidas de ejecución (PF-01 a PF-11)

- **PF-01 (RF-01 — Bloqueado):** Verificados en local los controladores de registro, login, verificación de correo, recuperación, cambio de clave, enlaces profundos, persistencia de sesión y Google OAuth simulado (`0` fallos). Bloqueado por falta de prueba real de correos SMTP/Auth y retorno OAuth nativo Android.
- **PF-02 (RF-02 — Aprobado):** Verificados los 3 roles en Flutter y PostgreSQL local (`SET LOCAL ROLE authenticated`), bloqueo de escalación en registro público (`rol=administrador` → `paciente`), desactivación/reactivación (`42501`), y Script 50 (transiciones paciente↔admin, elegibilidad, último administrador y bloqueo de auto-cambio).
- **PF-03 (RF-04 — Aprobado):** Reproducido y corregido el defecto de disponibilidad fija. Con Script 57 + Script 58 (`ROLLBACK` aprobado) y la actualización de `RepositorioProfesionalesSupabase`, el filtro distingue profesionales con turnos futuros libres de profesionales sin cupos y reacciona a reservas, cancelaciones, bloqueos y días no laborables.
- **PF-04 (RF-06 — Aprobado):** Verificados intervalos adyacentes, rechazos de horarios pasados/inválidos/superpuestos, días no laborables ocultando turnos al paciente, eliminación de turnos libres y protección de turnos reservados en hora de Ecuador (`America/Guayaquil`).
- **PF-05 (RF-07 — Aprobado):** Verificados inicio en `pendiente`, confirmación, rechazo y cancelación en solicitudes independientes, bloqueo de terceros (`42501`), no reversión de estados, liberación de horarios y **prueba concurrente real con 2 sesiones PostgreSQL** (`1` cita activa creada, `1` rechazada con `EXIT=3`).
- **PF-06 (RF-05 — Bloqueado):** Verificados localmente permisos GPS concedido/denegado, respaldo Riobamba sin MiniBloom, agrupación, radio progresivo, coordenadas inválidas/externas y cálculo de rutas simulado a pie/auto. Bloqueado por ausencia de invocación viva a Geoapify, OpenRouteService/Google Routes y GPS físico.
- **PF-07 (RF-08 — Bloqueado):** Verificados localmente validaciones, aviso sin diagnóstico, no persistencia, filtrado de profesionales autorizados, manejo de fallos/JSON inválido y distinción `iaConfirmada` vs `reglasLocales`. Bloqueado por no haberse verificado respuesta viva de Gemini/OpenAI/Groq.
- **PF-08 (RF-10 — Aprobado):** Verificados especialidades, cuentas, auditoría con actor/fecha/motivo, rechazo a no-admin (`42501`), Scripts 47, 52, 54 y 56 (`10` casos ficticios aislados, interruptor, filtros, motivo ≥ 5 caracteres, preservación de resultado original e idempotencia al recargar) y pruebas Flutter.
- **PF-09 (RF-03 — Aprobado):** Verificado en PostgreSQL local sobre cuenta profesional sintética ordinaria (sin usar casos demo): `pendiente` oculto → rechazo con motivo (oculto) → aprobación → edición conserva `aprobado` → visible en directorio → desactivación oculta y bloquea (`42501`) → reactivación.
- **PF-10 (RF-09 — Bloqueado):** Verificados localmente avisos internos, lectura, deduplicación (Script 42), preferencias, registro/desvinculación de token FCM y `0` recordatorios en citas canceladas. Bloqueado por requerir entorno externo/dispositivo para recepción real FCM, Telegram y cron productivo.
- **PF-11 (RF-11 — No aprobado):** Verificada la lógica de adelantos y los bloqueos a terceros/inactivos (`42501`), pero permanece abierta la discrepancia entre la Tabla 7 (QR en cita confirmada) y los SQL 26/29 (QR visible en `pendiente_adelanto`..`incidencia_pago` y oculto al confirmarse como `verificado`), además de no contar con `supabase_storage` en Docker local.

---

## 8. Anexo C — Lista verificable de evidencias locales (sin capturas inventadas)

1. **Entorno y estado Git:**
   - `git rev-parse HEAD` → `de15f839c94c361c1ec7bf646566336e07c245e1` (`integracion/admin-actualizacion-20-diciembre`).
   - `flutter --version` → `Flutter 3.47.6 • channel stable` / `Dart 3.13.5`.
   - `git diff --check` → `DIFF_CHECK_EXIT=0` (solo avisos CRLF/LF informativos de Windows).
2. **Análisis estático y suite completa Flutter (ejecución final tras todos los cambios):**
   - `flutter analyze` → `No issues found! (ran in 6.3s)` (`ANALYZE_EXIT=0`).
   - `flutter test --reporter compact` → `01:07 +491: All tests passed!` (`TEST_EXIT=0`, `491` aprobadas, `0` fallidas, `0` omitidas; búsqueda `skip:` en `test/**/*.dart` retornó `0` coincidencias).
3. **Suite de 8 scripts SQL aislados con `ROLLBACK` en `supabase_db_psicobloom-pruebas-calificaciones`:**
   - `40_verificacion_calificaciones_profesionales.sql` → `EXIT=0` (`ROLLBACK`)
   - `42_verificacion_notificacion_calificaciones.sql` → `EXIT=0` (`ROLLBACK`, huella conservada)
   - `47_verificacion_historial_acciones_paginado.sql` → `EXIT=0` (`ROLLBACK`)
   - `50_verificacion_gestion_roles_admin_paciente.sql` → `EXIT=0` (`ROLLBACK`)
   - `52_verificacion_vista_previa_profesional_admin.sql` → `EXIT=0` (`ROLLBACK`)
   - `54_verificacion_validacion_automatica_correccion.sql` → `EXIT=0` (`ROLLBACK`)
   - `56_verificacion_ampliacion_casos_demo.sql` → `EXIT=0` (`ROLLBACK`, 10 casos e idempotencia)
   - `58_verificacion_resumen_disponibilidad_directorio.sql` → `EXIT=0` (`ROLLBACK`, nueva cobertura RF-04)
4. **Prueba de concurrencia real PostgreSQL (RF-07):**
   - Dos sesiones `docker exec -i supabase_db_psicobloom-pruebas-calificaciones psql` concurrentes con `SET LOCAL ROLE authenticated`: Sesión 1 `COMMIT` (`EXIT=0`, cita `e03e4f00-0eec-4233-9d66-c18196b4c06d`), Sesión 2 rechazada (`EXIT=3`), estado posterior `citas_activas = 1 | estado_disp = reservada`, limpieza verificada (`total_usuarios_tras_limpieza = 3`).
5. **Auditoría SQL integral `ROLLBACK` bajo `SET LOCAL ROLE authenticated`:**
   - Salida consolidada con `EXIT=0`: `[OK RF-02]`, `[OK RF-10]`, `[OK RF-03 & RF-10]`, `[OK RF-06]`, `[OK RF-07]`, `[OK RF-09]`, matriz completa de 9 estados + sin adelanto `[MATRIZ RF-11]` y `[OK RF-11]`.
6. **Auditoría estática de secretos (RNF-02):**
   - Búsqueda `Select-String` en `lib/**/*.dart` y `web_autenticacion/public/**/*.js` → `0` credenciales privadas incrustadas.
7. **Evidencia gráfica:** No se generaron ni inventaron capturas de pantalla en esta ejecución local. Las capturas finales del Anexo C deberán obtenerse durante la validación final en dispositivo Android real.

---

## 9. Textos breves listos para el documento técnico

### 9.1 Propuesta para el apartado 4.2.3 (Resultados de pruebas funcionales y no funcionales)

La verificación integral de la versión actual de PsicoBloom (rama `integracion/admin-actualizacion-20-diciembre`, commit base `de15f83`) se ejecutó sobre un entorno local aislado compuesto por Flutter 3.47.6, Dart 3.13.5 y una instancia Docker local de PostgreSQL/Supabase, complementando las pruebas automatizadas con verificaciones SQL transaccionales bajo el rol no privilegiado `authenticated` y una prueba real de concurrencia con dos conexiones simultáneas. El análisis estático concluyó sin incidencias (`0` alertas en `flutter analyze`) y la suite automatizada alcanzó `491/491` pruebas aprobadas (`0` fallos, `0` omitidas). Durante la auditoría se reprodujo y corrigió el defecto prioritario del filtro de disponibilidad del directorio (RF-04 / PF-03), sustituyendo el valor fijo previo por un resumen real de turnos futuros reservables (`57_resumen_disponibilidad_directorio.sql` y su verificación `58`).

En términos de aceptación funcional estricta (Tabla 13), **6 de los 11 requisitos funcionales** (`RF-02`, `RF-03`, `RF-04`, `RF-06`, `RF-07` y `RF-10`) obtuvieron el dictamen **Aprobado** con evidencia verificable de interfaz, servicios y base de datos; **4 requisitos** (`RF-01`, `RF-05`, `RF-08` y `RF-09`) quedaron **Bloqueados** únicamente por depender de servicios externos en vivo o capacidades nativas del teléfono Android excluidas del entorno aislado; y **1 requisito** (`RF-11`) quedó **No aprobado** al confirmarse una discrepancia vigente entre la Tabla 7 (que sitúa el QR en la cita confirmada) y las migraciones SQL 26 y 29 (que habilitan el QR únicamente durante la fase previa de adelanto y lo ocultan tras confirmar la cita), además de requerir validación viva contra Supabase Storage.

### 9.2 Propuesta para el apartado 4.3 (Análisis de adecuación funcional e interoperabilidad)

Aplicando el indicador definido en RNF-01, la adecuación funcional obtenida en el entorno local es $\text{AF} = (6 / 11) \times 100 = 54{,}55\text{ \%}$, valor que debe interpretarse de forma **provisional** y separado de la cobertura de pruebas unitarias/widget (`491/491`), pues cuatro casos dependen de servicios externos aún no ejercitados en vivo y un caso exige definición normativa de negocio. En RNF-02 se verificó la segregación por roles, el bloqueo de cuentas inactivas, la protección de secretos en servidor y la integridad ante reservas concurrentes en PostgreSQL. En RNF-04 se comprobó la adaptabilidad en pantallas de `320`, `360`, `390` y `430` px con texto normal y ampliado (`1.3×`), incluyendo la legibilidad completa del diálogo «Corregir resultado». Respecto a la interoperabilidad (Tabla 14), el código evidencia sustituciones técnicas justificadas frente a la propuesta preliminar: Geoapify mediante Edge Function autenticada en lugar de Google Maps/Geocoding directo, OpenRouteService con opción de Google Routes para trazado, orientación con contingencia local explícita frente a la dependencia exclusiva de Gemini, y Supabase Storage privado para QR y comprobantes.

### 9.3 Propuesta para el capítulo V (Conclusiones basadas en evidencia)

1. La arquitectura MVC de PsicoBloom, respaldada por funciones RPC `SECURITY DEFINER`, políticas RLS y controles de concurrencia en PostgreSQL, garantiza de forma verificable la integridad de agenda, la prevención de dobles reservas y la separación de privilegios entre paciente, profesional y administrador.
2. La verificación integral permitió corregir una limitación funcional crítica en la búsqueda por disponibilidad (RF-04), demostrando el valor de contrastar las pruebas históricas contra el comportamiento real de la base de datos.
3. Antes de la validación final en dispositivo Android y del cierre de aceptación funcional, es indispensable resolver documentalmente la regla de visibilidad del QR en RF-11, desplegar de forma controlada la migración incremental `57` (y verificar las migraciones recientes pendientes en remoto) y ejecutar la verificación nativa de integraciones externas.

---

## 10. Diferencias entre diseño e implementación, riesgos pendientes y correcciones sugeridas

### 10.1 Diferencias relevantes entre diseño preliminar e implementación actual
1. **Visibilidad del QR (RF-11):** Tabla 7 vs SQL 26/29 (documentado en la sección 4; no se alteró el código ni la secuencia financiera).
2. **Proveedores externos (Tabla 14):** Sustitución de Google Maps/Geocoding por Geoapify mediante Edge Function (`geoapify`); incorporación de contingencia determinística local en `orientacion-ia`; adición de Supabase Storage privado para QR, comprobantes y devoluciones; inclusión de calificación por estrellas y «Acciones automáticas» aisladas de demostración.
3. **Rol administrador:** Incorporado en la versión integrada y completamente respaldado en UI y PostgreSQL, diferenciando las cuentas reales de las 10 solicitudes ficticias de demostración.

### 10.2 Riesgos técnicos pendientes
1. **Prefijos SQL repetidos en `supabase/sql/`:** Existen prefijos duplicados (`03_`, `21_`, `22_`, `23_`, `24_`, `34_`, `35_`, `39_`, `40_`). **Riesgo:** ejecutar archivos en lote por numeración puede sobrescribir objetos o ejecutar scripts de prueba en producción. **Mitigación:** aplicar exclusivamente migraciones puntuales verificadas (nunca ejecutar scripts `*_verificacion_*.sql` en producción).
2. **Migraciones locales aún no aplicadas en Supabase remoto:** El Script `57_resumen_disponibilidad_directorio.sql` solo existe y está probado en local; igualmente, debe auditarse el estado remoto de los scripts `45`–`55` antes de liberar la versión. Mientras `57` no se despliegue en remoto, el cliente Flutter mantendrá el respaldo compatible (`Consulta de perfil disponible`) sin romperse, pero sin filtrar por turnos libres en producción.
3. **Ausencia de `supabase_storage` en el entorno Docker local:** Impide probar la subida física y las respuestas HTTP 200/403 reales del servicio Storage en local; debe probarse en una instancia Supabase completa o en la prueba controlada de staging/Android.
4. **Servicios externos y Edge Functions sin comprobar en vivo:** No se presupone que las 11 Edge Functions estén desplegadas con sus últimos cambios ni con secretos vigentes en el proyecto remoto.

---

## 11. Resumen final único y lista de verificaciones nativas en Android

### Dictamen final: **Requiere correcciones previas**

Aunque el análisis estático (`0` incidencias) y las pruebas locales (`491/491` Flutter, `8/8` SQL `ROLLBACK`, concurrencia real PostgreSQL y auditoría integral) aprobaron sin fallos, la aplicación **no debe declararse lista para entrega** ni pasar directamente al cierre final sin atender los puntos bloqueantes y las comprobaciones externas listadas abajo.

### A. Defectos o decisiones que bloquean el cierre
1. **RF-11 / PF-11 (No aprobado):** Aprobar formalmente la alineación documental de la Tabla 7 con el flujo de adelantos de SQL 26/29 (opción recomendada) o definir un cambio controlado de alcance si se exige QR en citas confirmadas sin adelanto.
2. **Despliegue remoto controlado (pendiente de autorización):** Verificar en modo lectura qué funciones de `45`–`55` existen en remoto y aplicar ordenadamente las migraciones faltantes junto con `57_resumen_disponibilidad_directorio.sql` (excluyendo todos los scripts de verificación `40`, `42`, `44`, `47`, `50`, `52`, `54`, `56`, `58`).

### B. Servicios externos aún sin comprobar en vivo
- Supabase Auth (envío real de correos de confirmación y restablecimiento) y retorno nativo de Google OAuth.
- Edge Functions en vivo y secretos vigentes: `geoapify` (teselas/autocompletado), `calcular-ruta` (OpenRouteService/Google Routes), `orientacion-ia` (Gemini/OpenAI/Groq con `origen = ia`), `gestionar-foto-paciente` / `subir-foto-profesional*` (Cloudinary), `despachar-notificaciones-push` (FCM HTTP v1) y `despachar-avisos-telegram` / `telegram-webhook` (Telegram Bot API).
- Supabase Storage privado real (`qr-cobro-profesionales`, `comprobantes-adelantos`, `comprobantes-devoluciones`) con subida, firma temporal y rechazo HTTP 403 a terceros.
- Ejecución real de tareas programadas (cron de recordatorios y despacho de colas).

### C. Lista única de verificaciones nativas finales en Android (ejecutar tras resolver A y desplegar B)
1. **RF-01 (Acceso y sesión):** Registrar cuenta nueva real de prueba, confirmar correo desde el enlace real, probar recuperación de contraseña (enlace válido y reutilizado), iniciar sesión con Google OAuth verificando retorno a la app, cerrar por completo la app y reabrir confirmando persistencia de sesión, y validar cierre de sesión explícito.
2. **RF-02 / RF-04 / RF-03:** Subir/cambiar foto de perfil (Cloudinary), verificar en **Buscar profesionales** que el filtro `Con horarios disponibles` / `Hoy` / `Mañana` / `Esta semana` refleje turnos reales tras aplicar SQL 57 en remoto, y confirmar visibilidad inmediata al aprobar/desactivar un profesional de prueba.
3. **RF-05 (Mapa y GPS físico):** Probar con permiso GPS denegado (carga Riobamba sin MiniBloom), con GPS concedido (centrado inicial y MiniBloom), búsqueda por dirección real en Riobamba y cálculo de ruta real por calles a pie y en auto.
4. **RF-08 (Orientación IA real):** Completar el cuestionario con conexión activa y comprobar si la respuesta confirma origen IA real o contingencia local, registrando evidencia honesta.
5. **RF-09 (Notificaciones nativas):** Conceder permiso de notificaciones en Android, recibir aviso push FCM en primer plano y segundo plano al cambiar el estado de una cita, verificar aviso en Telegram si está vinculado, cerrar sesión y comprobar que el dispositivo deja de recibir avisos de esa cuenta.
6. **RF-11 (Storage real QR y comprobantes):** Subir QR de prueba desde un profesional, verificar que el paciente autorizado carga la imagen firmada únicamente en los estados aprobados, comprobar rechazo a un segundo paciente no titular y probar subida/revisión manual de un comprobante ficticio.
7. **RNF-04 (Usabilidad táctil y capturas del Anexo C):** Comprobar en teléfono real con teclado abierto el diálogo «Corregir resultado» (`Aprobada en demostración` completo), la cabecera de Administración y la lectura cómoda en tamaño de fuente ampliado del sistema, recolectando las capturas oficiales del Anexo C.
