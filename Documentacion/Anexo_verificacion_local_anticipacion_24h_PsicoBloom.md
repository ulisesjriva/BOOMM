# Anexo local de verificación — Sincronización de anticipación (24 h), directorio y estado de migraciones

**Fecha:** 2026-12-20  
**Raíz:** `C:\Users\SARA ALTAMIRANO\Desktop\APPS MOVIL\BOOMM`  
**Rama Git:** `integracion/admin-actualizacion-20-diciembre` (`HEAD` base `de15f839c94c361c1ec7bf646566336e07c245e1`)  
**Antecedente conservado intacto:** [Verificacion_integral_PsicoBloom.md](file:///C:/Users/SARA%20ALTAMIRANO/Desktop/APPS%20MOVIL/BOOMM/documentacion/Verificacion_integral_PsicoBloom.md)  
**Instancia local verificada:** `supabase_db_psicobloom-pruebas-calificaciones` (Docker local aislado; sin conexiones a producción, sin despliegues, sin APK y sin `git commit`/`push`).

> **Nota sobre indicadores y alcance:** Este anexo cierra un defecto de coherencia interna en **RF-04 / RF-06 / RF-07** detectado tras la verificación anterior. No suma requisitos nuevos ni modifica el indicador provisional de adecuación funcional (**AF = 6/11 = 54,55 %**), ni cambia el dictamen de **RF-11 (`No aprobado`)** ni el de los 4 requisitos bloqueados por servicios externos/nativos (`RF-01`, `RF-05`, `RF-08`, `RF-09`).

---

## 1. Antes y después — Regla de anticipación de 24 horas con adelanto

### 1.1 Diagnóstico inicial y reproducción (antes de Script 59)
1. **Verificación de definiciones vigentes en el PostgreSQL local (`PsicoBloom_Diagnostico_solo_lectura (1).sql`):**
   - `public.resumen_disponibilidad_directorio()` (SQL 57): huella `36c8a75abd979e3fc5a49030caa39b5f0f1fe1c27815ce239b7f18edc11ba09a` (**Coincide con la referencia**).
   - `public.listar_horarios_disponibles_profesional(uuid)` (SQL 14): huella `9a15dbb5f8fa5e7addec2cfda6cc0ac1811f0c9b2c25709e082bf1aab770f711` (**Coincide con la referencia**).
   - `public.solicitar_cita_paciente(uuid,uuid,text,boolean,text)` (SQL 26): huella `e927d6d342db5115c4cbb96cd0307f1778616b05462f7bc2390daad9c893d249` (**Coincide con la referencia**).
   - Ninguna migración posterior redefinió esas tres funciones. La regla de negocio de SQL 26 (`v_inicio_cita_tz <= v_ahora_tz + INTERVAL '24 hours'` en `America/Guayaquil` cuando `requiere_adelanto IS TRUE`) sigue vigente sin cambios.
2. **Reproducción en transacción `ROLLBACK` (con los 5 turnos de la evidencia: `24h - 1s`, `24h`, `24h + 1s`, `55h` y `56h` reservado):**
   - **Antes de corregir:**
     - `resumen_disponibilidad_directorio()` reportó `cantidad_horarios_disponibles = 4` y `proximo_horario` correspondiente al turno `24h - 1s`.
     - `listar_horarios_disponibles_profesional(uuid)` listó `4` cupos (incluyendo `24h - 1s` y `24h`).
     - `solicitar_cita_paciente(...)` con condiciones aceptadas y versión de oferta vigente rechazó el turno de `24h` exactas con `SQLSTATE = 22023` (*«Para citas con adelanto debes solicitar con más de 24 horas de anticipación (hora de Ecuador).»*) y aceptó el de `24h + 1s`.

### 1.2 Corrección incremental aplicada en local (Script 59 y Script 60)
- **Migración incremental creada:** [59_sincronizar_anticipacion_adelanto_horarios.sql](file:///C:/Users/SARA%20ALTAMIRANO/Desktop/APPS%20MOVIL/BOOMM/supabase/sql/59_sincronizar_anticipacion_adelanto_horarios.sql) (siguiente prefijo libre tras `58`).
  - Mantiene intactas las firmas, los tipos de retorno, `solicitar_cita_paciente` y todo el flujo financiero/QR.
  - Conserva el bloque `$validar$` de verificación por huellas SHA-256 antes de reemplazar las dos funciones.
  - **Hallazgo de seguridad detectado por el control `$permisos$`:** Al restaurar en local el volcado `pg_dump --no-owner` sobre Supabase Docker, los *default privileges* de `public` habían dejado `EXECUTE` concedido a `anon` en `listar_horarios_disponibles_profesional(uuid)`. El control `$permisos$` abortó la primera ejecución impidiendo aplicar con permisos laxos. Se añadieron los `REVOKE ALL ... FROM PUBLIC, anon, authenticated` y `GRANT EXECUTE ... TO authenticated` explícitos (idénticos a Scripts 14 y 57) **antes** de `$permisos$`, manteniendo íntegro el guard de verificación y las huellas exactas de los cuerpos.
  - **Nota operativa de codificación:** En Windows PowerShell 5.1, `Get-Content` sin `-Encoding UTF8` altera acentos (`más` → `mÃ¡s`) y cambia la huella SHA-256. La aplicación en UTF-8 puro (`docker cp` + `psql -f`) produjo coincidencia exacta en primera ejecución y en segunda ejecución (idempotencia confirmada).
- **Prueba transaccional de regresión creada:** [60_verificacion_anticipacion_adelanto_horarios.sql](file:///C:/Users/SARA%20ALTAMIRANO/Desktop/APPS%20MOVIL/BOOMM/supabase/sql/60_verificacion_anticipacion_adelanto_horarios.sql) (exclusiva para entorno aislado, con `ROLLBACK` y `SET LOCAL ROLE authenticated`):
  - **Con adelanto obligatorio (`requiere_adelanto = TRUE`):** `2 h`, `23 h 59 min`, `23 h 59 min 59 s` y `24 h` exactas quedan fuera del resumen y de la agenda; `solicitar_cita_paciente` falla con `SQLSTATE 22023` sin insertar citas ni alterar `"Disponibilidad"`. Los turnos a `24 h + 1 s`, `24 h + 1 min` y `25 h` coinciden en indicadores, conteo, primer horario y agenda, y se reservan correctamente con condiciones aceptadas y versión de oferta vigente.
  - **Combinación exacta de 5 turnos (`24h-1s`, `24h`, `24h+1s`, `55h`, `56h reservado`):** Resumen y agenda ofrecen exactamente **2 cupos** (`24h+1s` y `55h`), con primer horario igual a `24h+1s`.
  - **Sin adelanto (sin fila de configuración y con `requiere_adelanto = FALSE`):** Un turno futuro libre a `2 h` se ofrece en resumen y agenda y se reserva normalmente.
  - **Ventana móvil de 7 días (`+1` domingo→lunes en 2026-12-20, `+6` incluido y `+7` excluido de `tiene_esta_semana`):** Comprobado con exactitud.
  - **Regresiones previas de SQL 58 preservadas:** Cancelación, bloqueo, día no laborable, perfiles pendientes/inactivos excluidos y rechazo `42501` a usuario inactivo.
- **Resultado del diagnóstico de metadatos posterior a Script 59:**
  - `Directorio (57)` → **`Coincide con la propuesta de cupos`**
  - `Horarios (14)` → **`Coincide con la propuesta de cupos`**
  - `Solicitud (26)` → **`Coincide con la referencia`**
  - `Ejecución del resumen` → **`Permisos de ejecución esperados para anon y authenticated`**

---

## 2. Ajustes en Flutter (refresco, errores de conexión y «Próximos 7 días»)

### 2.1 Etiqueta «Próximos 7 días» / «Next 7 days» (conservando claves y ventana)
- Se verificó en todo el repositorio que no existe ninguna definición de «semana calendario» (lunes a domingo) para el filtro de disponibilidad del directorio; el intervalo de SQL 57 (`BETWEEN v_hoy_ecuador AND v_hoy_ecuador + 6`) representa hoy y los 6 días siguientes (7 días móviles).
- Se conservó el intervalo en SQL, la columna `tiene_esta_semana`, el campo Dart `tieneHorariosEstaSemana` y el valor técnico `'Esta semana'` en `obtenerDisponibilidades()` y `FiltroProfesional`.
- Se ajustó el texto visible en:
  - [pantalla_buscar_profesionales.dart](file:///C:/Users/SARA%20ALTAMIRANO/Desktop/APPS%20MOVIL/BOOMM/lib/modulos/paciente/vistas/pantalla_buscar_profesionales.dart): `_etiquetaFiltroVisible('Esta semana')` muestra **`Próximos 7 días`** en español y **`Next 7 days`** en inglés.
  - [profesional.dart](file:///C:/Users/SARA%20ALTAMIRANO/Desktop/APPS%20MOVIL/BOOMM/lib/modelos/profesional.dart): `textoDisponibilidadDesdeResumen(...)` retorna `'Próximos 7 días'`.
  - [repositorio_profesionales_supabase.dart](file:///C:/Users/SARA%20ALTAMIRANO/Desktop/APPS%20MOVIL/BOOMM/lib/repositorios/repositorio_profesionales_supabase.dart): `_coincideDisponibilidad(...)` acepta tanto `'esta semana'` como `'proximos 7 dias'`.

### 2.2 Último cupo, refresco entre pantallas/reanudación y separación error de conexión vs cero turnos
- [repositorio_profesionales_supabase.dart](file:///C:/Users/SARA%20ALTAMIRANO/Desktop/APPS%20MOVIL/BOOMM/lib/repositorios/repositorio_profesionales_supabase.dart): Registra `ultimoErrorResumenDisponibilidad` cuando `resumen_disponibilidad_directorio` falla por red/servidor (manteniendo respaldo silencioso únicamente ante `PGRST202`/`42883`).
- [controlador_buscar_profesionales.dart](file:///C:/Users/SARA%20ALTAMIRANO/Desktop/APPS%20MOVIL/BOOMM/lib/modulos/paciente/controladores/controlador_buscar_profesionales.dart): Expone `errorResumenDisponibilidad`, `reintentarResumenDisponibilidad()` y `refrescarDesdeServidor()`.
- [pantalla_buscar_profesionales.dart](file:///C:/Users/SARA%20ALTAMIRANO/Desktop/APPS%20MOVIL/BOOMM/lib/modulos/paciente/vistas/pantalla_buscar_profesionales.dart):
  - Incorpora `WidgetsBindingObserver` para refrescar desde el servidor al reanudar la aplicación (`AppLifecycleState.resumed`) y al regresar desde `PantallaPerfilPublicoProfesional`.
  - Cuando falla la conexión del resumen con un filtro de disponibilidad activo, muestra `estadoErrorDisponibilidadDirectorio` con **Reintentar** y **nunca** el estado vacío de cero profesionales/cupos; con `'Todas'` muestra el aviso `avisoErrorResumenDisponibilidad` con **Reintentar** manteniendo usable el directorio.
- [controlador_citas_paciente.dart](file:///C:/Users/SARA%20ALTAMIRANO/Desktop/APPS%20MOVIL/BOOMM/lib/modulos/paciente/controladores/controlador_citas_paciente.dart) y [pantalla_horarios_profesional_paciente.dart](file:///C:/Users/SARA%20ALTAMIRANO/Desktop/APPS%20MOVIL/BOOMM/lib/modulos/paciente/vistas/pantalla_horarios_profesional_paciente.dart):
  - Ante conflicto `23P01` por reserva concurrente del último cupo desde otra sesión, notifica `RepositorioProfesionalesSupabase.notificarActualizacionDisponibilidad()` y recarga los horarios reales.
  - Incorpora `WidgetsBindingObserver` en `PantallaHorariosProfesionalPaciente` para recargar al reanudar la app y al volver de `PantallaMisCitasPaciente`, conservando la regla de anticipación exclusivamente en el servidor y distinguiendo `estadoErrorHorariosPaciente` de `estadoSinHorariosDisponiblesPaciente`.

---

## 3. RF-11 (separado de RF-04) y distinción de RF-08

### 3.1 RF-11 / PF-11 — Pendiente de aceptación y de verificación viva de Storage
- **Estado conservado:** **`No aprobado`** (sin modificar requisitos oficiales, sin alterar la secuencia financiera y sin improvisar permisos).
- **Texto propuesto para decisión formal del equipo (alineación de Tabla 7 con SQL 26 y 29):**
  > *«Cuando el profesional solicite un adelanto, el sistema permitirá al paciente titular consultar el QR privado tras la aceptación de la solicitud, adjuntar un comprobante y recibir el resultado de la revisión manual. La aplicación ocultará el QR al paciente después de la confirmación o al finalizar el plazo o la solicitud. Las citas sin adelanto no mostrarán el QR al paciente. La aplicación no procesará ni validará transferencias bancarias».*
- **Bloqueo de Supabase Storage local:** La consulta de metadatos confirma `Storage | No constan ambas tablas de Storage` (`storage.buckets` y `storage.objects` no existen en `supabase_db_psicobloom-pruebas-calificaciones` por ausencia del contenedor `supabase_storage`). Quedan pendientes en un entorno con Storage operativo:
  1. Carga privada de QR y comprobantes con imágenes ficticias.
  2. Lectura por el titular y denegación HTTP `403` a terceros.
  3. Verificación explícita de una URL firmada previamente emitida y su caducidad (distinguiendo lo que la UI deja de mostrar al cambiar de estado frente a la ventana de vigencia temporal de una URL firmada ya emitida).

### 3.2 RF-08 / PF-07 — Distinción explícita entre lógica funcional y proveedor externo
- **Aprobado en pruebas locales:** Flujo completo del cuestionario de orientación sin diagnóstico, validaciones de respuestas incompletas, aviso no diagnóstico visible, lenguaje no clínico, no persistencia de respuestas personales, filtrado exclusivo de profesionales reales y autorizados, contingencia local determinística y etiquetado estricto de origen (`iaConfirmada` vs `reglasLocales`).
- **Pendiente (motivo por el que RF-08 permanece `Bloqueado` en Tabla 13):** Evidencia en vivo de respuesta real del proveedor externo de IA (Gemini/OpenAI/Groq) a través de la Edge Function `orientacion-ia` desplegada.

---

## 4. Inventario local de scripts 45 a 55 (y 57/59) para comprobación por nombre y firma

> **Advertencia:** No asumir que todos faltan en el proyecto remoto; capturas previas ya evidenciaron la existencia de la corrección de Script 53 y los 10 casos de demostración de Script 55. **Nunca** ejecutar en producción los scripts de verificación (`47`, `50`, `52`, `54`, `56`, `58`, `60`).

| Script | Tipo | Objetos / firmas exactas que aporta | Notas para comprobación remota |
| :--- | :--- | :--- | :--- |
| `45_historial_acciones_administrativas.sql` | Migración | `public.listar_historial_estado_cuenta_administracion(p_usuario_id uuid, p_limite integer)`, `public.listar_acciones_administrativas_admin(p_limite integer)` | Comprobar ambas firmas en `pg_proc` |
| `46_historial_acciones_paginado_cursor.sql` | Migración | Índices `idx_auditoria_administracion_cursor`, `idx_auditoria_administracion_entidad_cursor`; `public.listar_acciones_administrativas_paginado_admin(p_busqueda text, p_categoria text, p_desde timestamptz, p_hasta_exclusiva timestamptz, p_cursor_fecha timestamptz, p_cursor_id uuid, p_limite integer)` | Redefinida luego en `48` y `49` (aplicar `46` crea índices) |
| `47_verificacion_historial_acciones_paginado.sql` | **Solo pruebas** | Bloque `DO ... ROLLBACK` | **No ejecutar en producción** |
| `48_ajuste_categorias_historial_admin.sql` | Migración | Actualiza `public.listar_acciones_administrativas_paginado_admin(...)` (categorías `pacientes` / `demostracion`) | Superada por la versión final en `49` si se aplica `49` |
| `49_gestion_roles_admin_paciente.sql` | Migración | Columna `public."Administradores".fecha_retiro`; tabla `psicobloom_interno.periodos_administrador` + índice `idx_periodos_admin_usuario_fechas`; funciones `psicobloom_interno._trg_proteger_ultimo_administrador()`, `psicobloom_interno._evaluar_elegibilidad_asignacion_admin(p_correo_o_id text, p_por_id boolean)`, `public.asignar_rol_administrador(p_id_usuario uuid)`, `public.cambiar_administrador_a_paciente(p_id_usuario uuid)` y actualización final de `public.listar_acciones_administrativas_paginado_admin(...)` | Comprobar columna `fecha_retiro`, tabla `periodos_administrador` y firmas en `pg_proc` |
| `50_verificacion_gestion_roles_admin_paciente.sql` | **Solo pruebas** | Bloque `DO ... ROLLBACK` | **No ejecutar en producción** |
| `51_vista_previa_profesional_admin.sql` | Migración | `public.obtener_vista_previa_profesional_admin(p_id_usuario uuid)` | Comprobar firma exacta en `pg_proc` |
| `52_verificacion_vista_previa_profesional_admin.sql` | **Solo pruebas** | Bloque `DO ... ROLLBACK` | **No ejecutar en producción** |
| `53_validacion_automatica_correccion_admin.sql` | Migración | Columnas en `psicobloom_interno.demo_solicitudes_validacion` (`estado_original`, `decision_manual_aplicada`, `estado_manual`, `motivo_manual`, `corregida_por`, `corregida_en`); `psicobloom_interno._trg_demo_auto_evaluar_solicitud()`, `public.obtener_estado_validacion_demo()`, `public.cambiar_validacion_automatica_demo(p_activa boolean)`, `public.corregir_resultado_validacion_automatica_admin(p_id_solicitud uuid, p_nuevo_estado text, p_motivo text)` | Indicio previo positivo en capturas; confirmar por firma y columnas |
| `54_verificacion_validacion_automatica_correccion.sql` | **Solo pruebas** | Bloque `DO ... ROLLBACK` | **No ejecutar en producción** |
| `55_ampliacion_casos_validacion_demo.sql` | Migración idempotente (datos demo) | Inserciones `ON CONFLICT DO NOTHING` en `psicobloom_interno.demo_registros_senescyt` y `psicobloom_interno.demo_solicitudes_validacion` (amplía a 10 casos ficticios preservando correcciones previas) | Indicio previo positivo (10 casos visibles); no reejecutar sin revisar antes |
| `56_verificacion_ampliacion_casos_demo.sql` | **Solo pruebas** | Bloque `DO ... ROLLBACK` | **No ejecutar en producción** |
| `57_resumen_disponibilidad_directorio.sql` | Migración nueva | `public.resumen_disponibilidad_directorio()` | Requisito previo a `59` |
| `58_verificacion_resumen_disponibilidad_directorio.sql` | **Solo pruebas** | Bloque `DO ... ROLLBACK` | **No ejecutar en producción** |
| `59_sincronizar_anticipacion_adelanto_horarios.sql` | Migración nueva | Actualiza `public.resumen_disponibilidad_directorio()` y `public.listar_horarios_disponibles_profesional(p_id_profesional uuid)` con filtro >24 h para adelanto obligatorio + guardas SHA-256 y `REVOKE/GRANT` explícitos | Aplicar **solo** tras confirmar huellas en solo lectura y existencia de `57` |
| `60_verificacion_anticipacion_adelanto_horarios.sql` | **Solo pruebas** | Bloque `DO ... ROLLBACK` | **No ejecutar en producción** |

### Orden propuesto de comprobación y migración futura (NO ejecutado en remoto)
1. Ejecutar únicamente en modo solo lectura la consulta `SELECT` de diagnóstico (`PsicoBloom_Diagnostico_solo_lectura (1).sql`) en el proyecto remoto para confirmar qué objetos de `45`–`55` ya existen y las huellas exactas de `14`, `26` y `57`.
2. Aplicar **solo las migraciones faltantes** en orden estricto (omitiendo cualquier script ya presente y todos los `*_verificacion_*`):
   - De `45`–`55` únicamente las que resulten ausentes en el diagnóstico (`45` → `46` → `49` [ya incluye los ajustes de `48`] → `51` → `53` → `55`).
   - Luego `57_resumen_disponibilidad_directorio.sql`.
   - Finalmente `59_sincronizar_anticipacion_adelanto_horarios.sql` (verificando previamente con el diagnóstico que las huellas de `14`, `26` y `57` coincidan con la referencia).

---

## 5. Comparación de resultados de pruebas (antes vs después)

| Verificación | Resultado anterior (`Verificacion_integral_PsicoBloom.md`) | Resultado actual (2026-12-20, tras Script 59 y ajustes Flutter) | Variación |
| :--- | :--- | :--- | :--- |
| `flutter analyze` | `No issues found! (ran in 6.3s)` (`EXIT=0`) | `No issues found! (ran in 6.6s)` (`EXIT=0`) | Sin incidencias |
| `flutter test --reporter compact` | **491 / 491** aprobadas (`0` fallos, `0` omitidas, `EXIT=0`) | **495 / 495** aprobadas (`0` fallos, `0` omitidas, `EXIT=0`) | **+4** pruebas nuevas |
| `git diff --check` | `EXIT=0` | `EXIT=0` | Limpio |
| Scripts SQL locales `ROLLBACK` | 8/8 aprobados (`40, 42, 47, 50, 52, 54, 56, 58`) | **9/9 aprobados** (re-ejecutados `58` y nuevo `60`, ambos `EXIT=0`) | **+1** prueba SQL integral 24 h |
| Coherencia agenda / directorio / reserva (con adelanto) | Divergencia comprobada: 4 ofrecidos vs 2 reservables | **Coincidencia exacta:** 2 ofrecidos = 2 reservables (`24h+1s` y `55h`), `<=24h` oculto y rechazado (`22023`) | Defecto cerrado en local |
| Adecuación funcional provisional (RNF-01) | **54,55 %** (`6` aprobados, `1` no aprobado, `4` bloqueados, `0` no ejecutados) | **54,55 %** (`6` aprobados, `1` no aprobado, `4` bloqueados, `0` no ejecutados) | Sin inflación artificial |

---

## 6. Bloqueos vigentes y comprobaciones nativas finales en Android

### Bloqueos vigentes (impiden declarar cierre definitivo todavía)
1. **Decisión formal de RF-11 (QR):** Aprobar la redacción propuesta de Tabla 7 o definir formalmente otro comportamiento.
2. **Supabase Storage real:** Ausente en el Docker local (`storage.buckets`/`storage.objects` inexistentes); falta validar subida privada, acceso del titular, `403` a terceros y caducidad de URL firmada previa.
3. **Despliegue remoto autorizado:** Confirmar estado de `45`–`55` en solo lectura y desplegar `57` + `59` (sin ejecutar pruebas en producción).
4. **Servicios externos sin prueba viva:** Correos Auth reales, Google OAuth nativo, Geoapify/rutas en vivo, proveedor LLM real (`orientacion-ia`), Cloudinary, FCM HTTP v1, Telegram Bot API y cron productivo.

### Comprobaciones nativas finales en Android (tras resolver los bloqueos anteriores)
1. **RF-01:** Registro con correo real, verificación, recuperación (enlace válido y reutilizado), Google OAuth nativo, persistencia al reabrir y cierre de sesión.
2. **RF-02 / RF-03 / RF-04 / RF-06 / RF-07:** Foto real en Cloudinary; con un profesional que exige adelanto verificar que los turnos `<= 24 h` no aparecen ni en el filtro «Próximos 7 días» ni en su agenda y que un turno `> 24 h` sí se muestra y reserva; comprobar refresco al volver de la agenda o reanudar la app tras reservar el último cupo desde otra sesión y validar que desconectar la red muestra aviso de error con **Reintentar** y no cero cupos.
3. **RF-05:** Permiso GPS denegado (Riobamba sin MiniBloom) y concedido, autocompletado real y ruta por calles a pie y en auto.
4. **RF-08:** Cuestionario con red activa registrando si responde proveedor externo (`origen = ia`) o contingencia local.
5. **RF-09:** Recepción push FCM en primer y segundo plano, aviso Telegram si está vinculado y ausencia de avisos tras cerrar sesión.
6. **RF-11:** Carga privada de QR y comprobante ficticio en Storage real, lectura del titular, rechazo `403` a tercero y prueba de caducidad de una URL firmada emitida antes de confirmarse o vencerse la cita.
7. **RNF-04 y Anexo C:** Validación táctil con teclado abierto de «Corregir resultado», cabecera administrativa y texto ampliado del sistema, recopilando las capturas oficiales del Anexo C.
