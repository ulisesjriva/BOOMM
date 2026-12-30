import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/modelos/especialidad.dart';
import 'package:boom/modelos/pago_completo_cita.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_info_economica_profesional.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_horarios_profesional_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mis_citas_paciente.dart';
import 'package:boom/modulos/profesional/modelos/configuracion_cobro_profesional.dart';
import 'package:boom/modulos/profesional/modelos/perfil_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_avisos_telegram.dart';
import 'package:boom/modulos/profesional/servicios/servicio_citas_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_cobro_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_perfil_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_citas_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_perfil_profesional.dart';
import 'package:boom/nucleo/componentes/hoja_pago_completo_cita.dart';
import 'package:boom/nucleo/controladores/controlador_pagos_completos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_pagos_completos_citas.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/repositorios/repositorio_especialidades.dart';

final Uint8List _bytesPngValido = Uint8List.fromList([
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

final Uint8List _bytesJpgValido = Uint8List.fromList([
  0xFF,
  0xD8,
  0xFF,
  0xE0,
  0x00,
  0x10,
]);

Map<String, dynamic> _filaCitaPaciente({
  required String id,
  required String fecha,
  required String estado,
}) => {
  'id_cita': id,
  'id_paciente': 'pac-1',
  'id_profesional': 'prof-1',
  'id_disponibilidad': 'disp-$id',
  'nombre_profesional': 'Dra. Sofía Paredes',
  'especialidad_profesional': 'Psicología Clínica',
  'modalidad_profesional': 'Virtual',
  'direccion_consultorio': '',
  'fecha': fecha,
  'hora_inicio': '10:00:00',
  'hora_fin': '11:00:00',
  'estado': estado,
};

Map<String, dynamic> _filaCitaProfesional({
  required String id,
  required String fecha,
  required String estado,
}) => {
  'id_cita': id,
  'id_paciente': 'pac-1',
  'id_profesional': 'prof-1',
  'id_disponibilidad': 'disp-$id',
  'nombre_paciente': 'Juan Pérez',
  'modalidad_profesional': 'Virtual',
  'fecha': fecha,
  'hora_inicio': '10:00:00',
  'hora_fin': '11:00:00',
  'estado': estado,
  'fecha_solicitud': '2026-11-10T15:00:00Z',
};

Map<String, dynamic> _filaPagoCompleto({
  required String idCita,
  String precio = '20.00',
  String? rutaQr = 'prof-1/qr_cobro.png',
  String? banco = 'Banco Pichincha',
  String? titular = 'Sofía Paredes',
  String? comprobanteRuta,
  String? comprobanteEn,
  required bool puedeAdjuntar,
}) => {
  'id_cita': idCita,
  'precio_consulta': precio,
  'moneda': 'USD',
  'ruta_qr_storage': rutaQr,
  'banco_beneficiario': banco,
  'titular_beneficiario': titular,
  'comprobante_ruta': comprobanteRuta,
  'comprobante_en': comprobanteEn,
  'puede_adjuntar': puedeAdjuntar,
};

class _ServicioPerfilPrueba extends ServicioPerfilProfesional {
  const _ServicioPerfilPrueba();

  @override
  Future<PerfilProfesional> obtenerPerfilPropio() async =>
      const PerfilProfesional(
        id: 'prof-1',
        nombre: 'Sofía',
        apellido: 'Paredes',
        correo: 'sofia@psicobloom.test',
        cuentaActiva: true,
        aprobacion: 'aprobado',
        modalidad: 'Virtual',
        especialidadesIds: ['esp-1'],
        especialidadesNombres: ['Psicología Clínica'],
      );
}

class _RepositorioEspecialidadesPrueba implements RepositorioEspecialidades {
  const _RepositorioEspecialidadesPrueba();

  @override
  Future<List<Especialidad>> obtenerCatalogoEspecialidades() async => const [
    Especialidad(id: 'esp-1', nombre: 'Psicología Clínica', activa: true),
  ];

  @override
  Future<void> guardarEspecialidadesProfesional(
    List<String> especialidadesIds,
  ) async {}
}

class _ServicioTelegramPrueba extends ServicioAvisosTelegram {
  const _ServicioTelegramPrueba();

  @override
  Future<EstadoTelegramProfesional> obtenerEstado() async =>
      const EstadoTelegramProfesional(
        conectado: false,
        tieneCodigoPendiente: false,
      );
}

class _ServicioCobroPrueba extends ServicioCobroProfesional {
  _ServicioCobroPrueba(this.configuracionActual);

  ConfiguracionCobroProfesional configuracionActual;
  Map<String, dynamic>? ultimosParametros;
  int llamadasGuardar = 0;

  @override
  Future<ConfiguracionCobroProfesional> obtenerConfiguracionPropia() async =>
      configuracionActual;

  @override
  Future<String?> obtenerUrlTemporalVistaQr(String rutaObjeto) async => null;

  @override
  Future<ConfiguracionCobroProfesional> guardarConfiguracionPropia(
    ConfiguracionCobroProfesional configuracion,
  ) async {
    llamadasGuardar++;
    ultimosParametros = {
      'p_requiere_adelanto': configuracion.requiereAdelanto,
      'p_precio_consulta': configuracion.precioConsulta,
      'p_monto_adelanto': configuracion.montoAdelanto,
      'p_ruta_qr_storage': configuracion.rutaQrStorage,
      'p_banco_beneficiario': configuracion.bancoBeneficiario,
      'p_titular_beneficiario': configuracion.titularBeneficiario,
    };
    configuracionActual = configuracion;
    return configuracion;
  }
}

void main() {
  setUp(() {
    ControladorPagosCompletosCitas.limpiarRutasPendientesParaPruebas();
  });

  group('Etapa 2 - Modelo, servicio y controlador de pago completo', () {
    test('PagoCompletoCita parsea exactamente el contrato de la RPC y valida USD y precio', () {
      final pago = PagoCompletoCita.desdeMapa(
        _filaPagoCompleto(
          idCita: 'cita-1',
          precio: '20.00',
          comprobanteRuta: 'cita-1/pac-1/abc.png',
          comprobanteEn: '2026-11-16T15:00:00Z',
          puedeAdjuntar: false,
        ),
      );

      expect(pago.idCita, 'cita-1');
      expect(pago.precioConsultaCentavos, 2000);
      expect(pago.textoPrecioConsulta, '\$20.00');
      expect(pago.moneda, 'USD');
      expect(pago.tieneQrConfigurado, isTrue);
      expect(pago.tieneDatosBancarios, isTrue);
      expect(pago.tieneComprobante, isTrue);
      expect(pago.puedeAdjuntar, isFalse);
      expect(pago.textoComprobanteEnEcuador, contains('(Ecuador)'));

      expect(
        () => PagoCompletoCita.desdeMapa({
          ..._filaPagoCompleto(idCita: 'cita-1', puedeAdjuntar: true),
          'moneda': 'EUR',
        }),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => PagoCompletoCita.desdeMapa({
          ..._filaPagoCompleto(idCita: 'cita-1', puedeAdjuntar: true),
          'puede_adjuntar': 'si',
        }),
        throwsA(isA<FormatException>()),
      );
    });

    test('subir y registrar comprobante usa bucket privado, upsert: false, ruta id_cita/uid/uuid.ext y reintenta sin resubir', () async {
      var llamadasSubida = 0;
      String? bucketSubida;
      String? rutaSubida;
      bool? upsertUsado;
      var llamadasRegistrar = 0;
      Map<String, dynamic>? paramsRegistro;
      var fallarPrimerRegistro = true;
      var registroConfirmado = false;

      final servicio = ServicioPagosCompletosCitas(
        lectorUsuarioActualId: () => 'uid-pac-1',
        generadorUuidArchivo: () => '11111111-2222-4333-8444-555555555555',
        subidorComprobantePrivado:
            ({
              required String bucket,
              required String rutaObjeto,
              required Uint8List bytes,
              required String tipoMime,
              required bool upsert,
            }) async {
              llamadasSubida++;
              bucketSubida = bucket;
              rutaSubida = rutaObjeto;
              upsertUsado = upsert;
              return rutaObjeto;
            },
        ejecutorRpc: (nombre, {parametros}) async {
          if (nombre == 'listar_pagos_completos_propios') {
            return [
              _filaPagoCompleto(
                idCita: 'cita-10',
                comprobanteRuta: registroConfirmado ? rutaSubida : null,
                comprobanteEn: registroConfirmado
                    ? '2026-11-16T15:00:00Z'
                    : null,
                puedeAdjuntar: !registroConfirmado,
              ),
            ];
          }
          if (nombre == 'registrar_comprobante_pago_completo') {
            llamadasRegistrar++;
            paramsRegistro = parametros;
            if (fallarPrimerRegistro) {
              fallarPrimerRegistro = false;
              throw const PostgrestException(
                message: 'Error temporal de conexión.',
                code: 'XX000',
              );
            }
            registroConfirmado = true;
            return true;
          }
          throw StateError('RPC inesperada: $nombre');
        },
      );

      final controlador = ControladorPagosCompletosCitas(servicio: servicio);
      await controlador.cargarPagosPropios();

      final archivo = ArchivoComprobanteSeleccionado(
        bytes: _bytesPngValido,
        extensionArchivo: 'png',
        tipoMime: 'image/png',
      );

      // 1. Storage tiene exito, pero RPC falla temporalmente: conserva la ruta.
      final primerIntento = await controlador.subirYRegistrarComprobante(
        idCita: 'cita-10',
        archivo: archivo,
      );
      expect(primerIntento, isFalse);
      expect(llamadasSubida, 1);
      expect(bucketSubida, 'comprobantes-pago-completo');
      expect(upsertUsado, isFalse);
      expect(
        rutaSubida,
        'cita-10/uid-pac-1/11111111-2222-4333-8444-555555555555.png',
      );
      expect(
        controlador.rutaPendienteRegistro('cita-10'),
        'cita-10/uid-pac-1/11111111-2222-4333-8444-555555555555.png',
      );
      expect(paramsRegistro, {
        'p_id_cita': 'cita-10',
        'p_ruta': 'cita-10/uid-pac-1/11111111-2222-4333-8444-555555555555.png',
      });

      // 2. Reintento: NO vuelve a subir el archivo y completa el registro.
      final segundoIntento = await controlador
          .reintentarRegistroComprobantePendiente('cita-10');
      expect(segundoIntento, isTrue);
      expect(llamadasSubida, 1);
      expect(llamadasRegistrar, 2);
      expect(controlador.rutaPendienteRegistro('cita-10'), isNull);
      expect(controlador.pagoDeCita('cita-10')?.tieneComprobante, isTrue);
      expect(controlador.pagoDeCita('cita-10')?.puedeAdjuntar, isFalse);
      controlador.dispose();
    });

    test('maneja errores de validacion y Storage sin registrar comprobante', () async {
      // Validacion de bytes: vacio, > 5 MiB y formato no soportado (PDF).
      expect(
        () => ServicioPagosCompletosCitas.validarBytesComprobante(Uint8List(0)),
        throwsA(isA<ErrorPagoCompletoCita>()),
      );
      expect(
        () => ServicioPagosCompletosCitas.validarBytesComprobante(
          Uint8List(ServicioPagosCompletosCitas.limiteBytesComprobante + 1),
        ),
        throwsA(isA<ErrorPagoCompletoCita>()),
      );
      expect(
        () => ServicioPagosCompletosCitas.validarBytesComprobante(
          Uint8List.fromList([0x25, 0x50, 0x44, 0x46]),
        ),
        throwsA(isA<ErrorPagoCompletoCita>()),
      );

      // JPEG valido genera extension .jpg.
      final jpgValidado = ServicioPagosCompletosCitas.validarBytesComprobante(
        _bytesJpgValido,
      );
      expect(jpgValidado.extensionArchivo, 'jpg');

      // Rechaza URL firmada como ruta permanente.
      expect(
        () => ServicioPagosCompletosCitas.validarRutaComprobante(
          'https://ejemplo.supabase.co/storage/v1/object/sign/comprobante.png',
        ),
        throwsA(isA<ErrorPagoCompletoCita>()),
      );

      var llamadasRegistrar = 0;
      final servicioErrorStorage = ServicioPagosCompletosCitas(
        lectorUsuarioActualId: () => 'uid-pac-1',
        subidorComprobantePrivado:
            ({
              required String bucket,
              required String rutaObjeto,
              required Uint8List bytes,
              required String tipoMime,
              required bool upsert,
            }) async {
              throw const StorageException('Bucket error');
            },
        ejecutorRpc: (nombre, {parametros}) async {
          if (nombre == 'registrar_comprobante_pago_completo') {
            llamadasRegistrar++;
          }
          return true;
        },
      );

      final controlador = ControladorPagosCompletosCitas(
        servicio: servicioErrorStorage,
      );
      final ok = await controlador.subirYRegistrarComprobante(
        idCita: 'cita-err',
        archivo: ArchivoComprobanteSeleccionado(
          bytes: _bytesPngValido,
          extensionArchivo: 'png',
          tipoMime: 'image/png',
        ),
      );
      expect(ok, isFalse);
      expect(llamadasRegistrar, 0);
      expect(controlador.rutaPendienteRegistro('cita-err'), isNull);
      expect(controlador.mensajeErrorOperacion, isNotNull);
      controlador.dispose();
    });
  });

  group('Etapa 2 - Solicitud sin adelanto y configuracion profesional', () {
    testWidgets(
      'solicitud sin adelanto con horario menor a 24h no exige casilla y envia p_acepta_condiciones_adelanto: false',
      (tester) async {
        Map<String, dynamic>? paramsEnviados;
        final ahoraUtc = DateTime.utc(2026, 11, 25, 13, 0); // 08:00 Ecuador

        final servicioCitas = ServicioCitasPaciente(
          lectorUsuarioActualId: () => 'pac-1',
          proveedorAhoraUtc: () => ahoraUtc,
          ejecutorRpc: (nombre, [parametros]) async {
            if (nombre == 'listar_horarios_disponibles_profesional') {
              // Solo 4 horas despues (< 24h): debe permitirse sin adelanto.
              return [
                {
                  'id_disponibilidad': 'disp-sin-adelanto',
                  'id_profesional': 'prof-1',
                  'fecha': '2026-11-25',
                  'hora_inicio': '12:00:00',
                  'hora_fin': '13:00:00',
                  'estado': 'disponible',
                },
              ];
            }
            if (nombre == 'solicitar_cita_paciente') {
              paramsEnviados = parametros;
              return [
                _filaCitaPaciente(
                  id: 'cita-nueva-sin-adelanto',
                  fecha: '2026-11-25',
                  estado: 'pendiente',
                ),
              ];
            }
            return const [];
          },
        );

        final servicioInfo = ServicioInfoEconomicaProfesional(
          lectorUsuarioActualId: () => 'pac-1',
          ejecutorRpc: (nombre, {parametros}) async => [
            {
              'tiene_configuracion': true,
              'moneda': 'USD',
              'precio_consulta': '20.00',
              'requiere_adelanto': false,
              'monto_adelanto_exigible': '0.00',
              'saldo_despues_adelanto': '20.00',
              'version_oferta': 'ver-sin-adelanto-1',
            },
          ],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaHorariosProfesionalPaciente(
              profesional: const Profesional(
                id: 'prof-1',
                idProfesional: 'prof-1',
                nombre: 'Dra. Sofía Paredes',
                especialidad: 'Psicología Clínica',
                modalidad: 'Virtual',
                direccionConsultorio: '',
                disponibilidadTexto: '',
                distanciaTexto: '',
                latitud: 0,
                longitud: 0,
              ),
              servicioCitas: servicioCitas,
              servicioInfoEconomica: servicioInfo,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('opcionHorarioDisponible_disp-sin-adelanto')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Valor de consulta: \$20.00'), findsOneWidget);
        expect(
          find.byKey(const Key('casillaAceptarCondicionesAdelanto')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('avisoCondicionesAdelantoSolicitud')),
          findsNothing,
        );

        final botonEnviar = find.byKey(const Key('botonEnviarSolicitudCita'));
        await tester.ensureVisible(botonEnviar);
        await tester.pumpAndSettle();
        expect(tester.widget<ElevatedButton>(botonEnviar).onPressed, isNotNull);

        await tester.tap(botonEnviar);
        await tester.pumpAndSettle();

        expect(paramsEnviados?['p_acepta_condiciones_adelanto'], isFalse);
        expect(
          paramsEnviados?['p_version_oferta_adelanto'],
          'ver-sin-adelanto-1',
        );
        expect(paramsEnviados?['p_clave_idempotencia'], isNotNull);
      },
    );

    testWidgets(
      'al desactivar adelanto oculta solo el campo monto de adelanto y conserva precio, QR, banco y titular',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2200);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final servicioCobro = _ServicioCobroPrueba(
          const ConfiguracionCobroProfesional(
            requiereAdelanto: true,
            precioConsulta: 20.0,
            montoAdelanto: 5.0,
            rutaQrStorage: 'prof-1/qr_vigente.png',
            bancoBeneficiario: 'Banco Pichincha',
            titularBeneficiario: 'Sofía Paredes',
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaPerfilProfesional(
              perfilInicial: const PerfilProfesional(
                id: 'prof-1',
                nombre: 'Sofía',
                apellido: 'Paredes',
                correo: 'sofia@psicobloom.test',
                cuentaActiva: true,
                aprobacion: 'aprobado',
                modalidad: 'Virtual',
                especialidadesIds: ['esp-1'],
                especialidadesNombres: ['Psicología Clínica'],
              ),
              servicio: const _ServicioPerfilPrueba(),
              repositorioEspecialidades:
                  const _RepositorioEspecialidadesPrueba(),
              servicioTelegram: const _ServicioTelegramPrueba(),
              servicioCobro: servicioCobro,
              mostrarMapaInteractivo: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const Key('botonGuardarConfiguracionCobro')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('campoMontoAdelantoUsd')), findsOneWidget);

        await tester.tap(find.byKey(const Key('interruptorRequiereAdelanto')));
        await tester.pumpAndSettle();

        // Se oculta solo el monto del adelanto; los demas campos siguen visibles.
        expect(find.byKey(const Key('campoMontoAdelantoUsd')), findsNothing);
        expect(find.byKey(const Key('campoPrecioConsultaUsd')), findsOneWidget);
        expect(find.byKey(const Key('campoBancoBeneficiario')), findsOneWidget);
        expect(
          find.byKey(const Key('campoTitularBeneficiario')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('botonCargarQrCobro')), findsOneWidget);

        final botonGuardar = find.byKey(
          const Key('botonGuardarConfiguracionCobro'),
        );
        await tester.ensureVisible(botonGuardar);
        await tester.pumpAndSettle();
        await tester.tap(botonGuardar);
        await tester.pumpAndSettle();

        expect(servicioCobro.llamadasGuardar, 1);
        expect(
          servicioCobro.ultimosParametros?['p_requiere_adelanto'],
          isFalse,
        );
        expect(servicioCobro.ultimosParametros?['p_monto_adelanto'], isNull);
        expect(servicioCobro.ultimosParametros?['p_precio_consulta'], 20.0);
        expect(
          servicioCobro.ultimosParametros?['p_ruta_qr_storage'],
          'prof-1/qr_vigente.png',
        );
        expect(
          servicioCobro.ultimosParametros?['p_banco_beneficiario'],
          'Banco Pichincha',
        );
        expect(
          servicioCobro.ultimosParametros?['p_titular_beneficiario'],
          'Sofía Paredes',
        );
      },
    );
  });

  group(
    'Etapa 2 - UI Paciente, Profesional y compatibilidad Etapa 1/adelantos',
    () {
      testWidgets(
        'paciente ve reglas exactas por estado, no inventa importes antiguos, conserva adelanto y conserva ocultacion Etapa 1',
        (tester) async {
          tester.view.physicalSize = const Size(1080, 2400);
          tester.view.devicePixelRatio = 2.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final ahoraUtc = DateTime.utc(2026, 11, 20, 15, 0); // 10:00 Ecuador
          final filasCitas = <Map<String, dynamic>>[
            _filaCitaPaciente(
              id: 'pc-pend',
              fecha: '2026-11-25',
              estado: 'pendiente',
            ),
            _filaCitaPaciente(
              id: 'pc-conf',
              fecha: '2026-11-24',
              estado: 'confirmada',
            ),
            _filaCitaPaciente(
              id: 'pc-fin-pagar',
              fecha: '2026-11-18',
              estado: 'finalizada',
            ),
            _filaCitaPaciente(
              id: 'pc-fin-bloqueada',
              fecha: '2026-11-17',
              estado: 'finalizada',
            ),
            _filaCitaPaciente(
              id: 'pc-fin-comp',
              fecha: '2026-11-16',
              estado: 'finalizada',
            ),
            _filaCitaPaciente(
              id: 'pc-cancelada',
              fecha: '2026-11-15',
              estado: 'cancelada',
            ),
            _filaCitaPaciente(
              id: 'cita-antigua',
              fecha: '2026-11-14',
              estado: 'finalizada',
            ),
            _filaCitaPaciente(
              id: 'cita-con-adelanto',
              fecha: '2026-11-13',
              estado: 'finalizada',
            ),
          ];
          final idsOcultados = <String>[];

          final servicioCitas = ServicioCitasPaciente(
            lectorUsuarioActualId: () => 'pac-1',
            proveedorAhoraUtc: () => ahoraUtc,
            ejecutorRpc: (nombre, [parametros]) async {
              if (nombre == 'listar_citas_paciente_propias') {
                return filasCitas
                    .where((f) => !idsOcultados.contains(f['id_cita']))
                    .toList();
              }
              if (nombre == 'ocultar_cita_paciente_propia') {
                idsOcultados.add(parametros!['p_id_cita'] as String);
                return true;
              }
              return const [];
            },
          );

          final servicioAdelantos = ServicioAdelantosCitas(
            lectorUsuarioActualId: () => 'pac-1',
            ejecutorRpc: (nombre, {parametros}) async {
              if (nombre == 'listar_adelantos_citas_visibles') {
                return [
                  {
                    'id_cita': 'cita-con-adelanto',
                    'estado_adelanto': 'verificado',
                    'moneda': 'USD',
                    'precio_consulta': '30.00',
                    'monto_adelanto': '10.00',
                    'saldo_despues_adelanto': '20.00',
                  },
                ];
              }
              return const [];
            },
          );

          final servicioPagosCompletos = ServicioPagosCompletosCitas(
            lectorUsuarioActualId: () => 'pac-1',
            ejecutorRpc: (nombre, {parametros}) async {
              if (nombre == 'listar_pagos_completos_propios') {
                return [
                  _filaPagoCompleto(idCita: 'pc-pend', puedeAdjuntar: false),
                  _filaPagoCompleto(idCita: 'pc-conf', puedeAdjuntar: false),
                  _filaPagoCompleto(
                    idCita: 'pc-fin-pagar',
                    puedeAdjuntar: true,
                  ),
                  _filaPagoCompleto(
                    idCita: 'pc-fin-bloqueada',
                    puedeAdjuntar: false,
                  ),
                  _filaPagoCompleto(
                    idCita: 'pc-fin-comp',
                    comprobanteRuta: 'pc-fin-comp/pac-1/comp.png',
                    comprobanteEn: '2026-11-16T15:00:00Z',
                    puedeAdjuntar: false,
                  ),
                  _filaPagoCompleto(
                    idCita: 'pc-cancelada',
                    puedeAdjuntar: false,
                  ),
                ];
              }
              return const [];
            },
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: TemaPsicobloom.obtenerTema(),
              home: PantallaMisCitasPaciente(
                servicioCitas: servicioCitas,
                servicioAdelantos: servicioAdelantos,
                servicioPagosCompletos: servicioPagosCompletos,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Confirmada: en tarjeta compacta no muestra boton de pago; en detalle muestra valor sin Adelanto $0.00.
          expect(
            find.byKey(const Key('botonPagoCompletoPaciente_pc-conf')),
            findsNothing,
          );
          await tester.tap(
            find.byKey(const Key('botonVerMasDetalleCita_pc-conf')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Valor de la consulta: \$20.00'), findsOneWidget);
          expect(find.textContaining('Adelanto: \$0.00'), findsNothing);
          expect(find.textContaining('Saldo después'), findsNothing);
          expect(
            find.byKey(const Key('botonRealizarPagoCompletoDetalle_pc-conf')),
            findsNothing,
          );
          await tester.pageBack();
          await tester.pumpAndSettle();

          // Pendiente: sin boton de pago en tarjeta ni en detalle; muestra valor en detalle.
          await tester.tap(find.byKey(const Key('pestanaCitasPendientes')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('botonPagoCompletoPaciente_pc-pend')),
            findsNothing,
          );
          await tester.tap(
            find.byKey(const Key('botonVerMasDetalleCita_pc-pend')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Valor de la consulta: \$20.00'), findsOneWidget);
          expect(
            find.byKey(const Key('botonRealizarPagoCompletoDetalle_pc-pend')),
            findsNothing,
          );
          await tester.pageBack();
          await tester.pumpAndSettle();

          // Historial:
          await tester.tap(find.byKey(const Key('pestanaCitasHistorial')));
          await tester.pumpAndSettle();

          // Finalizada con puede_adjuntar = true -> boton verde Realizar pago apilado bajo Ver mas ->.
          expect(
            find.byKey(const Key('botonPagoCompletoPaciente_pc-fin-pagar')),
            findsOneWidget,
          );
          // Finalizada con puede_adjuntar = false -> sin boton de pago.
          expect(
            find.byKey(const Key('botonPagoCompletoPaciente_pc-fin-bloqueada')),
            findsNothing,
          );
          // Cancelada -> sin boton de pago.
          expect(
            find.byKey(const Key('botonPagoCompletoPaciente_pc-cancelada')),
            findsNothing,
          );

          // Finalizada con comprobante -> dentro de Ver mas -> muestra boton menta "Ver comprobante".
          await tester.tap(
            find.byKey(const Key('botonVerMasDetalleCita_pc-fin-comp')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(
              const Key('botonVerComprobantePagoCompleto_pc-fin-comp'),
            ),
            findsOneWidget,
          );
          await tester.pageBack();
          await tester.pumpAndSettle();

          // Cita antigua sin registro -> en detalle no inventa importe.
          final verMasAntigua = find.byKey(
            const Key('botonVerMasDetalleCita_cita-antigua'),
          );
          await tester.scrollUntilVisible(
            verMasAntigua,
            250,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(verMasAntigua);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('resumenPagoCompletoPaciente_cita-antigua')),
            findsNothing,
          );
          expect(
            find.byKey(const Key('resumenAdelantoPaciente_cita-antigua')),
            findsNothing,
          );
          await tester.pageBack();
          await tester.pumpAndSettle();

          // Historial muestra 5 citas por bloque; carga la 6ta (con adelanto).
          final botonVerMas = find.byKey(const Key('botonVerMasCitas'));
          await tester.scrollUntilVisible(
            botonVerMas,
            300,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(botonVerMas);
          await tester.pumpAndSettle();

          // Cita con adelanto conserva su flujo intacto dentro del detalle completo.
          final verMasAdelanto = find.byKey(
            const Key('botonVerMasDetalleCita_cita-con-adelanto'),
          );
          await tester.scrollUntilVisible(
            verMasAdelanto,
            300,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(verMasAdelanto);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('resumenAdelantoPaciente_cita-con-adelanto')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('botonVerAdelantoPaciente_cita-con-adelanto')),
            findsOneWidget,
          );
          await tester.pageBack();
          await tester.pumpAndSettle();

          // Conserva flecha de descarga y boton X roja de Etapa 1.
          await tester.drag(find.byType(ListView), const Offset(0, 3500));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('botonDescargarCitasPaciente')),
            findsOneWidget,
          );
          final botonOcultar = find.byKey(
            const Key('botonOcultarCitaPaciente_pc-fin-pagar'),
          );
          await tester.ensureVisible(botonOcultar);
          await tester.pumpAndSettle();
          expect(botonOcultar, findsOneWidget);
          await tester.tap(botonOcultar);
          await tester.pumpAndSettle();
          expect(idsOcultados, equals(<String>['pc-fin-pagar']));
          expect(
            find.byKey(const Key('tarjetaCitaPaciente_pc-fin-pagar')),
            findsNothing,
          );
        },
      );

      testWidgets(
        'HojaPagoCompletoCita muestra aviso sin QR, permite adjuntar y visualizar comprobante sin verificacion automatica',
        (tester) async {
          var bucketSolicitadoQr = '';
          var bucketSolicitadoComp = '';
          var comprobanteSubido = false;

          final servicio = ServicioPagosCompletosCitas(
            lectorUsuarioActualId: () => 'pac-1',
            generadorUuidArchivo: () => 'uuid-test-1',
            selectorComprobante: (_) async => ArchivoComprobanteSeleccionado(
              bytes: _bytesPngValido,
              extensionArchivo: 'png',
              tipoMime: 'image/png',
            ),
            subidorComprobantePrivado:
                ({
                  required String bucket,
                  required String rutaObjeto,
                  required Uint8List bytes,
                  required String tipoMime,
                  required bool upsert,
                }) async {
                  comprobanteSubido = true;
                  return rutaObjeto;
                },
            generadorUrlTemporal: (bucket, ruta) async {
              if (bucket == 'qr-cobro-profesionales') {
                bucketSolicitadoQr = bucket;
              }
              if (bucket == 'comprobantes-pago-completo') {
                bucketSolicitadoComp = bucket;
              }
              return null; // Simula error al firmar sin romper la pantalla
            },
            ejecutorRpc: (nombre, {parametros}) async {
              if (nombre == 'listar_pagos_completos_propios') {
                return [
                  _filaPagoCompleto(
                    idCita: 'cita-hoja',
                    rutaQr: comprobanteSubido ? 'prof-1/qr.png' : null,
                    banco: null,
                    titular: null,
                    comprobanteRuta: comprobanteSubido
                        ? 'cita-hoja/pac-1/uuid-test-1.png'
                        : null,
                    comprobanteEn: comprobanteSubido
                        ? '2026-11-20T15:00:00Z'
                        : null,
                    puedeAdjuntar: !comprobanteSubido,
                  ),
                ];
              }
              if (nombre == 'registrar_comprobante_pago_completo') {
                return true;
              }
              return const [];
            },
          );

          final controlador = ControladorPagosCompletosCitas(
            servicio: servicio,
          );
          await controlador.cargarPagosPropios();

          await tester.pumpWidget(
            MaterialApp(
              theme: TemaPsicobloom.obtenerTema(),
              home: HojaPagoCompletoCita(
                idCita: 'cita-hoja',
                esProfesional: false,
                controlador: controlador,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('avisoSinQrPagoCompleto')),
            findsOneWidget,
          );
          expect(
            find.text('Valor de la consulta: \$20.00 USD'),
            findsOneWidget,
          );
          expect(
            find.text('Datos bancarios no configurados por el profesional.'),
            findsOneWidget,
          );

          // 1. Al elegir imagen aparece dialogo de advertencia; al pulsar "Cancelar" no sube ni registra.
          await tester.tap(
            find.byKey(const Key('botonAdjuntarComprobantePagoCompleto')),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('dialogoConfirmarEnvioComprobante')),
            findsOneWidget,
          );
          expect(
            find.text('¿Enviar comprobante de transferencia?'),
            findsOneWidget,
          );
          expect(
            find.text(
              'Verifica que la imagen sea correcta. Una vez cargado y enviado el comprobante, no podrás cambiarlo ni eliminarlo.',
            ),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const Key('botonCancelarEnvioComprobante')),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('dialogoConfirmarEnvioComprobante')),
            findsNothing,
          );
          expect(comprobanteSubido, isFalse);
          expect(bucketSolicitadoComp, isEmpty);

          // 2. Al volver a elegir y pulsar "Confirmar y enviar", sube y registra el comprobante.
          await tester.tap(
            find.byKey(const Key('botonAdjuntarComprobantePagoCompleto')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const Key('botonConfirmarEnvioComprobante')),
          );
          await tester.pumpAndSettle();

          expect(comprobanteSubido, isTrue);
          expect(bucketSolicitadoComp, 'comprobantes-pago-completo');
          expect(bucketSolicitadoQr, isEmpty);
          expect(
            find.byKey(const Key('avisoNoVerificacionAutomaticaPagoCompleto')),
            findsOneWidget,
          );
          expect(find.text('Comprobante adjuntado'), findsOneWidget);
          controlador.dispose();
        },
      );

      testWidgets(
        'profesional visualiza el importe y comprobante de pago completo de sus citas finalizadas sin marcarlo como verificado',
        (tester) async {
          tester.view.physicalSize = const Size(1080, 2200);
          tester.view.devicePixelRatio = 2.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final servicioCitasProf = ServicioCitasProfesional(
            lectorUsuarioActualId: () => 'prof-1',
            proveedorAhoraUtc: () => DateTime.utc(2026, 11, 20, 15, 0),
            ejecutorRpc: (nombre, [parametros]) async {
              if (nombre == 'listar_citas_profesional_propias') {
                return [
                  _filaCitaProfesional(
                    id: 'cita-fin-prof',
                    fecha: '2026-11-18',
                    estado: 'finalizada',
                  ),
                ];
              }
              return const [];
            },
          );

          final servicioPagosCompletos = ServicioPagosCompletosCitas(
            lectorUsuarioActualId: () => 'prof-1',
            generadorUrlTemporal: (bucket, ruta) async => null,
            ejecutorRpc: (nombre, {parametros}) async {
              if (nombre == 'listar_pagos_completos_propios') {
                return [
                  _filaPagoCompleto(
                    idCita: 'cita-fin-prof',
                    precio: '25.00',
                    comprobanteRuta: 'cita-fin-prof/pac-1/comp.png',
                    comprobanteEn: '2026-11-19T15:00:00Z',
                    puedeAdjuntar: false,
                  ),
                ];
              }
              return const [];
            },
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: TemaPsicobloom.obtenerTema(),
              home: PantallaCitasProfesional(
                servicio: servicioCitasProf,
                servicioPagosCompletos: servicioPagosCompletos,
              ),
            ),
          );
          await tester.pumpAndSettle();

          final pestanaFinalizadas = find.byKey(
            const Key('filtroCitasProfesional_finalizada'),
          );
          await tester.ensureVisible(pestanaFinalizadas);
          await tester.pumpAndSettle();
          await tester.tap(pestanaFinalizadas);
          await tester.pumpAndSettle();

          expect(
            find.byKey(
              const Key('bloquePagoCompletoProfesional_cita-fin-prof'),
            ),
            findsOneWidget,
          );
          expect(find.text('Valor de la consulta: \$25.00'), findsOneWidget);
          expect(
            find.textContaining('verifica el ingreso en tu cuenta bancaria'),
            findsOneWidget,
          );
          expect(find.text('Verificado'), findsNothing);

          final botonVer = find.byKey(
            const Key(
              'botonVerComprobantePagoCompletoProfesional_cita-fin-prof',
            ),
          );
          expect(botonVer, findsOneWidget);
          await tester.tap(botonVer);
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('seccionVerComprobantePagoCompleto')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('avisoNoVerificacionAutomaticaPagoCompleto')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('botonAdjuntarComprobantePagoCompleto')),
            findsNothing,
          );
        },
      );
    },
  );
}
