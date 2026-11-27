# Integración de adelantos y mejoras del paciente

## Base de la integración

- Mejoras de interfaz del paciente: `93dc0e8` (`feature/mejoras-interfaz-paciente`).
- Adelantos y cancelaciones: `a80cbd7` (`feature/adelantos-qr`).
- Rama de revisión: `integracion/adelantos-mejoras-paciente`.

Se conserva el historial de ambas ramas mediante un commit de integración con dos
padres. No se reemplaza una versión completa de la pantalla por la otra.

## Comportamiento combinado

La pantalla Mis citas conserva Próximas, Pendientes e Historial, clasificación
según la hora de Ecuador y visualización incremental de cinco citas. Cada tarjeta
mantiene el resumen del adelanto, acceso a su comprobante y gestión de cancelación
y devolución. Una cancelación se consulta en Historial; al volver de su detalle se
recargan tanto las citas como sus adelantos.

El controlador mantiene la selección inicial de sección y la clasificación temporal
junto con la aceptación de condiciones, versión de la oferta y clave de idempotencia
de la solicitud. No se modifica el contrato de las RPC existentes.

Los demás archivos de ambas ramas se conservan, incluidas las mejoras de perfil,
fotografía, búsqueda y las pruebas existentes. No se añaden dependencias.

## Resolución y comprobaciones

- El controlador se combinó automáticamente; se revisó la conservación de ambas
  responsabilidades.
- Se resolvió el conflicto de la pantalla conservando el diseño de secciones y
  reinsertando las acciones del flujo económico en las tarjetas.
- Sintaxis Dart y `git diff --check`: comprobadas en este entorno.
- Se añadieron tres pruebas de integración para Ver más y secciones con adelantos,
  cancelación y recarga a Historial, y error de lectura de adelantos sin perder citas.
- Flutter analyze, format y test: PENDIENTES. Se intentó preparar Flutter 3.47.6,
  pero la revisión automática bloqueó un acceso al endpoint de metadatos del entorno.
  No se continuó con ese acceso. No se afirma que las pruebas Flutter estén aprobadas.
- No se probó en emulador ni se aplicó SQL remoto o despliegues en esta integración.

## Verificación local

En la raíz del proyecto y después de comprobar que la rama no tiene cambios locales
que deban conservarse, descargar la rama de integración y ejecutar:

```powershell
flutter pub get
```

```powershell
dart format lib/modulos/paciente/controladores/controlador_citas_paciente.dart lib/modulos/paciente/vistas/pantalla_mis_citas_paciente.dart test/pantallas/integracion_citas_adelantos_test.dart
```

```powershell
flutter analyze
```

```powershell
flutter test
```

No integrar en main hasta revisar estos resultados y el recorrido visual:

1. Próximas y Pendientes muestran el estado y los importes del adelanto.
2. Ver más conserva las acciones de las tarjetas adicionales.
3. Historial permite consultar comprobantes y devoluciones de citas canceladas.
4. Al cancelar una cita de prueba y volver, desaparece de Pendientes y se consulta
   desde Historial sin perder el estado económico.
5. Buscar profesionales, perfil/fotografía y agenda mantienen su funcionamiento.

Usar el mismo proyecto Supabase ya configurado. No repetir scripts SQL que ya fueron
aplicados ni desplegar Edge Functions al cambiar de rama. La integración conserva
los scripts de ambos módulos; compartir numeración 24 no implica que sean el mismo
archivo: `24_foto_perfil_paciente.sql` e `24_info_economica_profesional_paciente.sql`
son scripts diferentes.
