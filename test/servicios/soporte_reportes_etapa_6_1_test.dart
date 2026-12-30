import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_inicio_administrador.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_reportes_soporte_admin.dart';
import 'package:boom/nucleo/componentes/hoja_historial_notificaciones.dart';
import 'package:boom/nucleo/componentes/hoja_notificaciones_sistema.dart';
import 'package:boom/nucleo/controladores/controlador_soporte_usuario.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/modelos/reporte_soporte.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_soporte_reportes.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_ayuda_soporte.dart';

// PNG valido minimo de 1x1 pixel para pasar la validacion de firma real.
final Uint8List _pngValido = Uint8List.fromList(const <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
]);

Map<String, dynamic> _crearReporteMapa({
  required String id,
  String rol = 'paciente',
  String asunto = 'Problema con adelanto',
  String tipo = 'pago',
  String descripcion = 'Tuve un problema al adjuntar el comprobante de pago.',
  String estado = 'pendiente',
  String? evidenciaRuta,
  String? idCita,
  String? respuestaAdmin,
  String? nombreUsuario = 'Ana López',
  String? correoUsuario = 'ana@psicobloom.ec',
}) {
  return <String, dynamic>{
    'id_reporte': id,
    'id_usuario': 'usr-1',
    'nombre_usuario': nombreUsuario,
    'correo_usuario': correoUsuario,
    'rol': rol,
    'asunto': asunto,
    'tipo_inconveniente': tipo,
    'descripcion': descripcion,
    'evidencia_ruta': evidenciaRuta,
    'id_cita': idCita,
    'estado': estado,
    'creado_en': '2026-12-29T16:30:00Z',
    'actualizado_en': '2026-12-29T16:30:00Z',
    'resuelto_en': estado == 'resuelto' ? '2026-12-29T18:00:00Z' : null,
    'respuesta_admin': respuestaAdmin,
  };
}

void main() {
  setUp(() {
    ServicioSoporteReportes.contadorPendientesAdmin.value = 0;
  });

  group('Etapa 6.1 - Servicio RPC, validaciones y evidencias privadas', () {
    test('valida asunto, descripcion, 6 tipos permitidos y no envia id_usuario ni rol', () async {
      Map<String, dynamic>? paramsEnviados;
      final servicio = ServicioSoporteReportes(
        ejecutorRpc: (nombre, {parametros}) async {
          if (nombre == 'crear_reporte_soporte_propio') {
            paramsEnviados = parametros;
            return 'rep-uuid-1';
          }
          if (nombre == 'obtener_contacto_soporte') {
            return 'adminpsicobloom@gmail.com';
          }
          return null;
        },
      );

      expect(TipoInconvenienteSoporte.opciones.length, 6);
      expect(
        TipoInconvenienteSoporte.etiquetaVisible('comportamiento'),
        'Comportamiento inapropiado',
      );
      expect(
        () => servicio.crearReportePropio(
          asunto: 'abc',
          tipoInconveniente: 'cita',
          descripcion: 'Descripcion valida de mas de diez caracteres.',
          claveIdempotencia: 'k1',
        ),
        throwsA(isA<ErrorReporteSoporte>()),
      );
      expect(
        () => servicio.crearReportePropio(
          asunto: 'Asunto valido',
          tipoInconveniente: 'cita',
          descripcion: 'corto',
          claveIdempotencia: 'k2',
        ),
        throwsA(isA<ErrorReporteSoporte>()),
      );
      expect(
        () => servicio.crearReportePropio(
          asunto: 'Asunto valido',
          tipoInconveniente: 'tipo_invalido',
          descripcion: 'Descripcion suficientemente larga.',
          claveIdempotencia: 'k3',
        ),
        throwsA(isA<ErrorReporteSoporte>()),
      );

      final id = await servicio.crearReportePropio(
        asunto: 'Error al confirmar cita',
        tipoInconveniente: 'error_app',
        descripcion: 'La app se cerró cuando confirmaba el horario.',
        claveIdempotencia: 'sop-123',
        idCita: 'cita-55',
      );
      expect(id, 'rep-uuid-1');
      expect(paramsEnviados!.containsKey('p_id_usuario'), isFalse);
      expect(paramsEnviados!.containsKey('p_rol'), isFalse);
      expect(
        paramsEnviados,
        equals(<String, dynamic>{
          'p_asunto': 'Error al confirmar cita',
          'p_tipo_inconveniente': 'error_app',
          'p_descripcion': 'La app se cerró cuando confirmaba el horario.',
          'p_clave_idempotencia': 'sop-123',
          'p_id_cita': 'cita-55',
        }),
      );

      final contacto = await servicio.obtenerContactoSoporte();
      expect(contacto, 'adminpsicobloom@gmail.com');
    });

    test('sube evidencia a evidencias-soporte con ruta obligatoria, upsert: false y createSignedUrl', () async {
      String? bucketUsado;
      String? rutaSubida;
      bool? upsertUsado;
      String? bucketUrl;
      String? rutaUrl;

      final servicio = ServicioSoporteReportes(
        lectorUsuarioActualId: () => 'uid-pac-1',
        generadorUuidArchivo: () => 'uuid-archivo-1',
        subidorEvidenciaPrivada:
            ({
              required bucket,
              required rutaObjeto,
              required bytes,
              required tipoMime,
              required upsert,
            }) async {
              bucketUsado = bucket;
              rutaSubida = rutaObjeto;
              upsertUsado = upsert;
              return rutaObjeto;
            },
        generadorUrlTemporal: (bucket, rutaObjeto) async {
          bucketUrl = bucket;
          rutaUrl = rutaObjeto;
          return 'https://signed.example.com/temp.png';
        },
      );

      final archivo = ArchivoComprobanteSeleccionado(
        bytes: _pngValido,
        extensionArchivo: 'png',
        tipoMime: 'image/png',
      );

      final ruta = await servicio.subirEvidenciaPrivada(
        idReporte: 'rep-99',
        archivo: archivo,
      );
      expect(bucketUsado, 'evidencias-soporte');
      expect(rutaSubida, 'rep-99/uid-pac-1/uuid-archivo-1.png');
      expect(ruta, 'rep-99/uid-pac-1/uuid-archivo-1.png');
      expect(upsertUsado, isFalse);

      final url = await servicio.obtenerUrlTemporalEvidencia(ruta);
      expect(bucketUrl, 'evidencias-soporte');
      expect(rutaUrl, ruta);
      expect(url, contains('signed.example.com'));

      expect(
        () => ServicioSoporteReportes.validarRutaEvidencia(
          'https://public.example.com/a.png',
        ),
        throwsA(isA<ErrorReporteSoporte>()),
      );
    });

    test('fallo al subir evidencia conserva idReporte y reintento no duplica reporte ni permite adjuntar si resuelto', () async {
      var llamadasCrear = 0;
      var llamadasAdjuntar = 0;
      var fallarSubida = true;

      final servicio = ServicioSoporteReportes(
        lectorUsuarioActualId: () => 'uid-1',
        generadorUuidArchivo: () => 'uuid-1',
        ejecutorRpc: (nombre, {parametros}) async {
          if (nombre == 'crear_reporte_soporte_propio') {
            llamadasCrear++;
            return 'rep-creado-1';
          }
          if (nombre == 'adjuntar_evidencia_reporte_propio') {
            llamadasAdjuntar++;
            return true;
          }
          if (nombre == 'listar_reportes_soporte_propios') {
            return <Map<String, dynamic>>[
              _crearReporteMapa(id: 'rep-creado-1', estado: 'pendiente'),
            ];
          }
          return null;
        },
        subidorEvidenciaPrivada:
            ({
              required bucket,
              required rutaObjeto,
              required bytes,
              required tipoMime,
              required upsert,
            }) async {
              if (fallarSubida) {
                throw Exception('Storage unavailable');
              }
              return rutaObjeto;
            },
      );

      final controlador = ControladorSoporteUsuario(servicio: servicio);
      addTearDown(controlador.dispose);

      final archivo = ArchivoComprobanteSeleccionado(
        bytes: _pngValido,
        extensionArchivo: 'png',
        tipoMime: 'image/png',
      );

      final r1 = await controlador.enviarReporte(
        asunto: 'No sube comprobante',
        tipoInconveniente: 'pago',
        descripcion: 'Intenté subir el comprobante tres veces sin éxito.',
        evidencia: archivo,
      );
      expect(r1.reporteCreado, isTrue);
      expect(r1.evidenciaPendiente, isTrue);
      expect(llamadasCrear, 1);
      expect(llamadasAdjuntar, 0);

      // Reintentar solo evidencia -> no vuelve a llamar crear_reporte_soporte_propio
      fallarSubida = false;
      final okReintento = await controlador.reintentarAdjuntarEvidencia(
        idReporte: 'rep-creado-1',
        archivo: archivo,
      );
      expect(okReintento, isTrue);
      expect(llamadasCrear, 1);
      expect(llamadasAdjuntar, 1);

      // Reporte resuelto no permite adjuntar evidencia
      final bloqueado = await controlador.reintentarAdjuntarEvidencia(
        idReporte: 'rep-resuelto',
        archivo: archivo,
        estaResuelto: true,
      );
      expect(bloqueado, isFalse);
      expect(llamadasAdjuntar, 1);
    });

    test('DestinoNotificacionPush reconoce id_reporte y rutas reportes_admin / soporte_usuario', () {
      final destAdmin = DestinoNotificacionPush.desdeMapa(<String, dynamic>{
        'tipo_evento': 'soporte_nuevo_reporte',
        'ruta': 'reportes_admin',
        'id_reporte': 'rep-adm-1',
      });
      expect(destAdmin.esDestinoSoporteAdmin, isTrue);
      expect(destAdmin.idReporte, 'rep-adm-1');

      final destUsuario = DestinoNotificacionPush.desdeMapa(<String, dynamic>{
        'tipo_evento': 'soporte_reporte_resuelto',
        'ruta': 'soporte_usuario',
        'id_reporte': 'rep-usr-2',
      });
      expect(destUsuario.esDestinoSoporteUsuario, isTrue);
      expect(destUsuario.idReporte, 'rep-usr-2');
    });
  });

  group('Etapa 6.1 - UI Usuario, Bandeja Admin y Notificaciones', () {
    testWidgets(
      'PantallaAyudaSoporte muestra correo real, confirma antes de enviar, muestra aviso exacto y filtra Mis reportes',
      (tester) async {
        final reportes = <Map<String, dynamic>>[
          _crearReporteMapa(
            id: 'rep-res-1',
            asunto: 'Consulta resuelta',
            estado: 'resuelto',
            respuestaAdmin: 'Revisamos tu caso y ya quedó solucionado.',
          ),
        ];
        final llamadas = <String>[];

        final servicio = ServicioSoporteReportes(
          lectorUsuarioActualId: () => 'usr-pac',
          ejecutorRpc: (nombre, {parametros}) async {
            llamadas.add(nombre);
            if (nombre == 'obtener_contacto_soporte') {
              return 'adminpsicobloom@gmail.com';
            }
            if (nombre == 'crear_reporte_soporte_propio') {
              reportes.insert(
                0,
                _crearReporteMapa(
                  id: 'rep-new-1',
                  asunto: parametros?['p_asunto'] as String? ?? '',
                  descripcion: parametros?['p_descripcion'] as String? ?? '',
                  tipo:
                      parametros?['p_tipo_inconveniente'] as String? ?? 'otro',
                  estado: 'pendiente',
                ),
              );
              return 'rep-new-1';
            }
            if (nombre == 'listar_reportes_soporte_propios') {
              final estado = parametros?['p_estado'] as String?;
              if (estado == null) {
                return List<Map<String, dynamic>>.from(reportes);
              }
              return reportes
                  .where((r) => r['estado'] == estado)
                  .toList(growable: false);
            }
            return null;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaAyudaSoporte(
              servicio: servicio,
              correoUsuario: 'paciente@correo.ec',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('adminpsicobloom@gmail.com'),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('campoAsuntoSoporte')),
          'Falla en comprobante',
        );
        await tester.enterText(
          find.byKey(const Key('campoDescripcionSoporte')),
          'Subí mi comprobante pero no apareció registrado en la cita.',
        );
        await tester.scrollUntilVisible(
          find.byKey(const Key('botonEnviarReporteSoporte')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const Key('botonEnviarReporteSoporte')));
        await tester.pumpAndSettle();

        // Dialogo de confirmacion previa
        expect(
          find.byKey(const Key('dialogoConfirmarEnvioReporte')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('botonConfirmarEnvioReporte')));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Tu reporte fue enviado correctamente. Podrás consultar la respuesta en Mis reportes',
          ),
          findsOneWidget,
        );
        expect(find.text('Falla en comprobante'), findsOneWidget);

        // Filtrar por Resueltos y abrir detalle con respuesta administrativa
        await tester.tap(find.byKey(const Key('filtroMisReportes_resueltos')));
        await tester.pumpAndSettle();
        expect(find.text('Consulta resuelta'), findsOneWidget);
        expect(find.text('Falla en comprobante'), findsNothing);

        await tester.tap(
          find.byKey(const Key('botonVerReporteUsuario_rep-res-1')),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Revisamos tu caso y ya quedó solucionado.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'PantallaReportesSoporteAdmin muestra contador, filtra, resuelve con confirmacion y deja resueltos en solo lectura',
      (tester) async {
        final reportes = <Map<String, dynamic>>[
          _crearReporteMapa(
            id: 'rep-p1',
            rol: 'profesional',
            nombreUsuario: 'Dr. Carlos Pérez',
            correoUsuario: 'carlos@psicobloom.ec',
            asunto: 'Error de agenda',
            estado: 'pendiente',
            idCita: 'cita-88',
          ),
          _crearReporteMapa(
            id: 'rep-r1',
            rol: 'paciente',
            nombreUsuario: 'Lucía Vera',
            correoUsuario: 'lucia@psicobloom.ec',
            asunto: 'Duda resuelta',
            estado: 'resuelto',
            respuestaAdmin: 'Respuesta anterior ya enviada.',
          ),
        ];

        final servicio = ServicioSoporteReportes(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'contar_reportes_pendientes_admin') {
              return reportes.where((r) => r['estado'] == 'pendiente').length;
            }
            if (nombre == 'listar_reportes_soporte_admin') {
              final idBuscado = parametros?['p_id_reporte'] as String?;
              if (idBuscado != null) {
                return reportes
                    .where((r) => r['id_reporte'] == idBuscado)
                    .toList(growable: false);
              }
              final estado = parametros?['p_estado'] as String?;
              if (estado == null) {
                return List<Map<String, dynamic>>.from(reportes);
              }
              return reportes
                  .where((r) => r['estado'] == estado)
                  .toList(growable: false);
            }
            if (nombre == 'resolver_reporte_soporte_admin') {
              final id = parametros?['p_id_reporte'] as String;
              final respuesta = parametros?['p_respuesta_admin'] as String;
              final fila = reportes.firstWhere((r) => r['id_reporte'] == id);
              fila['estado'] = 'resuelto';
              fila['respuesta_admin'] = respuesta;
              fila['resuelto_en'] = '2026-12-29T19:00:00Z';
              return true;
            }
            return null;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaReportesSoporteAdmin(servicio: servicio),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('contadorPendientesReportesAdmin')),
          findsOneWidget,
        );
        expect(find.text('Pendientes (1)'), findsOneWidget);
        expect(find.text('De: Dr. Carlos Pérez • Profesional'), findsOneWidget);

        await tester.tap(find.byKey(const Key('botonVerReporteAdmin_rep-p1')));
        await tester.pumpAndSettle();

        expect(find.text('Correo: carlos@psicobloom.ec'), findsOneWidget);
        expect(find.text('Cita relacionada: cita-88'), findsOneWidget);

        await tester.tap(find.byKey(const Key('botonResolverReporteAdmin')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('campoRespuestaAdminReporte')),
          'Incidencia revisada y corregida en el sistema.',
        );
        await tester.tap(
          find.byKey(const Key('botonContinuarResolverReporte')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('botonConfirmarResolucionReporte')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('tarjetaSoloLecturaReporteResueltoAdmin')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonResolverReporteAdmin')),
          findsNothing,
        );
        expect(ServicioSoporteReportes.contadorPendientesAdmin.value, 0);
      },
    );

    testWidgets(
      'notificaciones de soporte muestran boton fijo "Ver reporte →" en popover e historial y admin muestra badge',
      (tester) async {
        final servicioNotif = ServicioNotificacionesSistema(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'listar_notificaciones_propias_v2') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_evento': 'ev-sop-1',
                  'tipo_evento': 'soporte_reporte_resuelto',
                  'titulo': 'Tu reporte fue resuelto',
                  'titulo_corto': 'Reporte resuelto',
                  'cuerpo': 'Administración respondió tu reporte.',
                  'detalle_completo': 'Administración respondió tu reporte.',
                  'categoria': 'soporte',
                  'datos_json': <String, dynamic>{
                    'tipo_evento': 'soporte_reporte_resuelto',
                    'ruta': 'soporte_usuario',
                    'id_reporte': 'rep-notif-1',
                  },
                  'es_critico': false,
                  'leida': false,
                  'creado_en': '2026-12-29T16:30:00Z',
                  'oculta_at': null,
                  'cita_id': null,
                },
              ];
            }
            if (nombre == 'contar_notificaciones_no_leidas_propias') return 1;
            return null;
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    ElevatedButton(
                      key: const Key('abrirPopSoporte'),
                      onPressed: () => HojaNotificacionesSistema.mostrarPopover(
                        context,
                        servicio: servicioNotif,
                        alSeleccionarNotificacion: (_) {},
                      ),
                      child: const Text('Popover'),
                    ),
                    ElevatedButton(
                      key: const Key('abrirHistSoporte'),
                      onPressed: () => HojaHistorialNotificaciones.mostrar(
                        context,
                        servicio: servicioNotif,
                      ),
                      child: const Text('Historial'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('abrirPopSoporte')));
        await tester.pumpAndSettle();
        expect(find.text('Ver reporte →'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('botonCerrarHojaNotificacionesSistema')),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('abrirHistSoporte')));
        await tester.pumpAndSettle();
        expect(find.text('Ver reporte →'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('botonRegresarHistorialNotificaciones')),
        );
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'PantallaInicioAdministrador muestra badge real de reportes pendientes',
      (tester) async {
        final servicioSoporteAdmin = ServicioSoporteReportes(
          ejecutorRpc: (nombre, {parametros}) async {
            if (nombre == 'contar_reportes_pendientes_admin') return 3;
            return <Map<String, dynamic>>[];
          },
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioAdministrador(
              perfilInicial: const PerfilUsuario(
                id: 'adm-1',
                nombre: 'Admin',
                apellido: 'PsicoBloom',
                correo: 'adminpsicobloom@gmail.com',
                rol: 'administrador',
                aprobacion: 'aprobado',
                cuentaActiva: true,
              ),
              servicioSoporte: servicioSoporteAdmin,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('botonReportesSoporteAdmin')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('badgeReportesPendientesAdmin')),
          findsOneWidget,
        );
      },
    );
  });
}
