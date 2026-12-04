import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:boom/modelos/especialidad.dart';
import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/profesional/modelos/configuracion_cobro_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_avisos_telegram.dart';
import 'package:boom/modulos/profesional/servicios/servicio_cobro_profesional.dart';
import 'package:boom/repositorios/repositorio_especialidades.dart';
import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_inicio_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mis_citas_paciente.dart';
import 'package:boom/modulos/profesional/controladores/controlador_citas_profesional.dart';
import 'package:boom/modulos/profesional/controladores/controlador_disponibilidad_profesional.dart';
import 'package:boom/modulos/profesional/modelos/cita_profesional.dart';
import 'package:boom/modulos/profesional/modelos/horario_disponibilidad.dart';
import 'package:boom/modulos/profesional/modelos/perfil_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_disponibilidad_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_perfil_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_perfil_profesional.dart';
import 'package:boom/nucleo/componentes/calendario_mensual_bloom.dart';
import 'package:boom/nucleo/servicios/servicio_exportacion_agenda_citas.dart';
import 'package:boom/nucleo/servicios/servicio_importacion_horarios.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

class _BackendDisponibilidadSimple {
  _BackendDisponibilidadSimple({required this.ahoraUtc});

  final DateTime ahoraUtc;
  final List<Map<String, dynamic>> filas = <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> diasNoLab = <Map<String, dynamic>>[];
  int _secuencia = 1;

  ServicioDisponibilidadProfesional crearServicio() {
    return ServicioDisponibilidadProfesional(
      lectorUsuarioActualId: () => 'usr-prof-1',
      proveedorAhoraUtc: () => ahoraUtc,
      ejecutorRpc: (nombre, [params]) async {
        final mapa = params ?? const <String, dynamic>{};
        switch (nombre) {
          case 'listar_disponibilidad_profesional_propia':
            return filas.map((f) => Map<String, dynamic>.from(f)).toList();
          case 'listar_dias_no_laborables_profesional_propios':
            return diasNoLab.map((f) => Map<String, dynamic>.from(f)).toList();
          case 'crear_disponibilidad_profesional_propia':
            final id = 'disp-auto-${_secuencia++}';
            final nueva = <String, dynamic>{
              'id_disponibilidad': id,
              'id_profesional': 'prof-101',
              'fecha': mapa['p_fecha'],
              'hora_inicio': mapa['p_hora_inicio'],
              'hora_fin': mapa['p_hora_fin'],
              'estado': 'disponible',
              'tiene_cita_vinculada': false,
            };
            filas.add(nueva);
            return <Map<String, dynamic>>[nueva];
          case 'eliminar_disponibilidad_profesional_propia':
            final idEliminar = (mapa['p_id_disponibilidad'] ?? '').toString();
            final idx = filas.indexWhere(
              (f) =>
                  f['id_disponibilidad'].toString().toLowerCase() ==
                  idEliminar.toLowerCase(),
            );
            if (idx < 0) {
              throw Exception('No existe');
            }
            final eliminada = filas.removeAt(idx);
            return <Map<String, dynamic>>[eliminada];
          default:
            return const <Map<String, dynamic>>[];
        }
      },
    );
  }
}

class _RepositorioEspecialidadesMinimo implements RepositorioEspecialidades {
  const _RepositorioEspecialidadesMinimo();

  @override
  Future<List<Especialidad>> obtenerCatalogoEspecialidades() async =>
      const <Especialidad>[];

  @override
  Future<void> guardarEspecialidadesProfesional(
    List<String> especialidadesIds,
  ) async {}
}

class _ServicioTelegramMinimo extends ServicioAvisosTelegram {
  const _ServicioTelegramMinimo();

  @override
  Future<EstadoTelegramProfesional> obtenerEstado() async {
    return const EstadoTelegramProfesional(
      conectado: false,
      tieneCodigoPendiente: false,
    );
  }
}

class _ServicioCobroMinimo extends ServicioCobroProfesional {
  const _ServicioCobroMinimo();

  @override
  Future<ConfiguracionCobroProfesional> obtenerConfiguracionPropia() async {
    return const ConfiguracionCobroProfesional();
  }
}

class _ServicioPerfilProfesionalMinimo extends ServicioPerfilProfesional {
  const _ServicioPerfilProfesionalMinimo();

  @override
  Future<PerfilProfesional> obtenerPerfilPropio() async {
    return const PerfilProfesional(
      id: 'usr-prof-1',
      idProfesional: 'prof-101',
      nombre: 'Elena',
      apellido: 'Viteri',
      correo: 'elena@psicobloom.ec',
      aprobacion: 'aprobado',
      cuentaActiva: true,
      modalidad: 'Presencial',
      especialidadesIds: <String>[],
    );
  }
}

void main() {
  final ahoraUtcFijo = DateTime.utc(2026, 11, 15, 15, 0); // 10:00 Ecuador

  group('CalendarioMensualBloom (UX / W3C)', () {
    testWidgets(
      'muestra cuadricula mensual completa, navega meses y selecciona fecha',
      (tester) async {
        DateTime mesVisible = DateTime(2026, 11, 1);
        DateTime fechaSeleccionada = DateTime(2026, 11, 15);

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  body: SingleChildScrollView(
                    child: CalendarioMensualBloom(
                      claveContenedor: const Key('calendarioPrueba'),
                      claveBotonMesAnterior: const Key('btnPrevMes'),
                      claveBotonMesSiguiente: const Key('btnNextMes'),
                      claveBotonHoy: const Key('btnHoyMes'),
                      claveTextoMes: const Key('txtMes'),
                      prefijoClaveDia: 'diaPrueba',
                      mesVisible: mesVisible,
                      fechaSeleccionada: fechaSeleccionada,
                      fechaHoy: DateTime(2026, 11, 15),
                      alCambiarMes: (nuevo) =>
                          setState(() => mesVisible = nuevo),
                      alSeleccionarFecha: (f) =>
                          setState(() => fechaSeleccionada = f),
                      alIrAHoy: () => setState(() {
                        mesVisible = DateTime(2026, 11, 1);
                        fechaSeleccionada = DateTime(2026, 11, 15);
                      }),
                    ),
                  ),
                );
              },
            ),
          ),
        );

        expect(find.text('Noviembre 2026'), findsOneWidget);
        expect(find.text('Lun'), findsOneWidget);
        expect(find.text('Dom'), findsOneWidget);

        await tester.tap(find.byKey(const Key('btnNextMes')));
        await tester.pumpAndSettle();
        expect(find.text('Diciembre 2026'), findsOneWidget);

        await tester.tap(find.byKey(const Key('diaPrueba_2026-12-20')));
        await tester.pumpAndSettle();
        expect(fechaSeleccionada, DateTime(2026, 12, 20));

        await tester.tap(find.byKey(const Key('btnHoyMes')));
        await tester.pumpAndSettle();
        expect(find.text('Noviembre 2026'), findsOneWidget);
        expect(fechaSeleccionada, DateTime(2026, 11, 15));
      },
    );
  });

  group('Importacion multi-archivo (CSV y Excel) y eliminacion en bloque', () {
    test('importa simultaneamente CSV (punto y coma) y Excel (.xlsx plantilla), omite conflictos/pasados y permite eliminar libres en bloque', () async {
      final backend = _BackendDisponibilidadSimple(ahoraUtc: ahoraUtcFijo);
      // Dia no laborable en 2026-11-25 y un horario reservado en 2026-11-20
      backend.diasNoLab.add(<String, dynamic>{
        'id_dia_no_laborable': 'dnl-1',
        'id_profesional': 'prof-101',
        'fecha': '2026-11-25',
        'motivo': 'Feriado',
      });
      backend.filas.add(<String, dynamic>{
        'id_disponibilidad': 'disp-reservado-1',
        'id_profesional': 'prof-101',
        'fecha': '2026-11-20',
        'hora_inicio': '09:00',
        'hora_fin': '10:00',
        'estado': 'reservada',
        'tiene_cita_vinculada': true,
      });

      final controlador = ControladorDisponibilidadProfesional(
        servicio: backend.crearServicio(),
      );
      await controlador.cargarHorarios();

      // Archivo 1: CSV con delimitador ";" (formato Excel en español)
      const contenidoCsv =
          'fecha;hora_inicio;hora_fin;duracion_minutos;descanso_minutos\n'
          '2026-11-20;10:00;12:00;60;0\n' // 2 turnos validos: 10:00-11:00 y 11:00-12:00
          '2026-11-20;09:00;10:00;;\n' // conflicto con reservado
          '2026-11-25;08:00;09:00;;\n' // dia no laborable
          '2026-11-10;08:00;09:00;;\n'; // fecha pasada

      // Archivo 2: Excel (.xlsx) generado por nuestra propia plantilla oficial
      final plantillaExcel =
          ServicioExportacionAgendaCitas.generarPlantillaHorarios(
            formato: FormatoArchivoExportacion.excel,
            referenciaEcuador: DateTime(2026, 11, 15),
          );

      final resultado = await controlador.importarHorariosDesdeArchivos(
        <ArchivoHorarioEntrada>[
          ArchivoHorarioEntrada(
            nombreArchivo: 'horarios_semana.csv',
            bytes: Uint8List.fromList(utf8.encode(contenidoCsv)),
          ),
          ArchivoHorarioEntrada(
            nombreArchivo: plantillaExcel.nombreArchivo,
            bytes: plantillaExcel.bytes,
          ),
        ],
      );

      expect(resultado.archivosProcesados, 2);
      // CSV aporta 2 turnos (2026-11-20 10-11 y 11-12); plantilla Excel aporta 3 + 1 + 3 = 7 turnos
      expect(resultado.horariosCreados, 9);
      expect(resultado.horariosOmitidos, 3);
      expect(resultado.incidencias, hasLength(3));

      // En 2026-11-20 hay 1 reservado + 2 libres importados.
      // Eliminar libres en bloque borra los 2 libres y conserva el reservado.
      final eliminados = await controlador.eliminarHorariosLibresEnFecha(
        DateTime(2026, 11, 20),
      );
      expect(eliminados, 2);
      final restantes20 = controlador.horariosPorFecha(DateTime(2026, 11, 20));
      expect(restantes20, hasLength(1));
      expect(restantes20.single.idDisponibilidad, 'disp-reservado-1');

      controlador.dispose();
    });
  });

  group('Exportacion en CSV, Excel (.xlsx) y PDF (.pdf)', () {
    test('genera archivos validos para profesional y paciente en los tres formatos', () {
      final horarios = <HorarioDisponibilidad>[
        HorarioDisponibilidad(
          idDisponibilidad: 'd-1',
          idProfesional: 'prof-1',
          fecha: DateTime(2026, 11, 18),
          horaInicio: '09:00',
          horaFin: '10:00',
          estado: 'reservada',
          tieneCitaVinculada: true,
        ),
        HorarioDisponibilidad(
          idDisponibilidad: 'd-2',
          idProfesional: 'prof-1',
          fecha: DateTime(2026, 11, 18),
          horaInicio: '10:00',
          horaFin: '11:00',
          estado: 'disponible',
        ),
      ];
      final citasProf = <CitaProfesional>[
        CitaProfesional(
          idCita: 'c-1',
          idPaciente: 'pac-1',
          idProfesional: 'prof-1',
          idDisponibilidad: 'd-1',
          nombrePaciente: 'María José Núñez',
          modalidadProfesional: 'Presencial',
          fecha: DateTime(2026, 11, 18),
          horaInicio: '09:00',
          horaFin: '10:00',
          estado: 'confirmada',
        ),
      ];

      for (final formato in FormatoArchivoExportacion.values) {
        final archivoProf =
            ServicioExportacionAgendaCitas.generarReporteProfesional(
              formato: formato,
              horarios: horarios,
              citas: citasProf,
              nombreProfesional: 'Dra. Sofía Paredes',
              referenciaEcuador: DateTime(2026, 11, 15, 10, 0),
            );
        expect(archivoProf.totalRegistros, 2);
        expect(archivoProf.bytes.isNotEmpty, isTrue);

        if (formato == FormatoArchivoExportacion.csv) {
          final texto = utf8.decode(archivoProf.bytes);
          expect(texto, contains('María José Núñez'));
          expect(texto, contains('2026-11-18'));
        } else if (formato == FormatoArchivoExportacion.excel) {
          final zip = ZipDecoder().decodeBytes(archivoProf.bytes);
          expect(
            zip.files.any((f) => f.name == 'xl/worksheets/sheet1.xml'),
            isTrue,
          );
        } else if (formato == FormatoArchivoExportacion.pdf) {
          final textoPdf = latin1.decode(archivoProf.bytes);
          expect(textoPdf.startsWith('%PDF-1.4'), isTrue);
          expect(textoPdf.trim().endsWith('%%EOF'), isTrue);
        }
      }

      final citasPac = <CitaPaciente>[
        CitaPaciente(
          idCita: 'cp-1',
          idPaciente: 'pac-1',
          idProfesional: 'prof-1',
          idDisponibilidad: 'd-1',
          nombreProfesional: 'Dra. Sofía Paredes',
          especialidadProfesional: 'Psicología Clínica',
          modalidadProfesional: 'Virtual',
          direccionConsultorio: '',
          fecha: DateTime(2026, 11, 18),
          horaInicio: '09:00',
          horaFin: '10:00',
          estado: 'confirmada',
        ),
      ];

      for (final formato in FormatoArchivoExportacion.values) {
        final archivoPac =
            ServicioExportacionAgendaCitas.generarReportePaciente(
              formato: formato,
              citas: citasPac,
              nombrePaciente: 'Carlos Andrade',
              referenciaUtc: ahoraUtcFijo,
            );
        expect(archivoPac.totalRegistros, 1);
        expect(archivoPac.bytes.isNotEmpty, isTrue);
      }
    });
  });

  group('Integracion de roles: Perfil profesional y flujo del paciente', () {
    testWidgets(
      'Perfil profesional permite subir varios CSV/Excel, bajar plantilla y exportar en PDF/Excel/CSV',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final backend = _BackendDisponibilidadSimple(ahoraUtc: ahoraUtcFijo);
        final controladorDisp = ControladorDisponibilidadProfesional(
          servicio: backend.crearServicio(),
        );
        final controladorCitas = ControladorCitasProfesional();
        await controladorDisp.cargarHorarios();

        String? ultimoArchivoGuardado;
        Uint8List? ultimosBytesGuardados;

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaPerfilProfesional(
              servicio: const _ServicioPerfilProfesionalMinimo(),
              repositorioEspecialidades:
                  const _RepositorioEspecialidadesMinimo(),
              servicioTelegram: const _ServicioTelegramMinimo(),
              servicioCobro: const _ServicioCobroMinimo(),
              mostrarMapaInteractivo: false,
              controladorDisponibilidad: controladorDisp,
              controladorCitas: controladorCitas,
              selectorArchivos: () async => <ArchivoHorarioEntrada>[
                ArchivoHorarioEntrada(
                  nombreArchivo: 'lote1.csv',
                  bytes: Uint8List.fromList(
                    utf8.encode(
                      'fecha,hora_inicio,hora_fin\n2026-11-22,09:00,10:00\n',
                    ),
                  ),
                ),
              ],
              guardadorArchivo:
                  ({
                    required String nombreArchivo,
                    required Uint8List bytes,
                    required String tipoMime,
                    String? tituloDialogo,
                  }) async {
                    ultimoArchivoGuardado = nombreArchivo;
                    ultimosBytesGuardados = bytes;
                    return '/descargas/$nombreArchivo';
                  },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final botonImportar = find.byKey(
          const Key('botonImportarHorariosPerfilProfesional'),
        );
        await tester.scrollUntilVisible(
          botonImportar,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        await tester.tap(botonImportar);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dialogoResumenImportacionHorarios')),
          findsOneWidget,
        );
        expect(controladorDisp.horarios, hasLength(1));

        await tester.tap(
          find.byKey(const Key('botonCerrarResumenImportacion')),
        );
        await tester.pumpAndSettle();

        // Ahora descarga en PDF el horario recien importado
        final botonExportar = find.byKey(
          const Key('botonExportarHorariosPerfilProfesional'),
        );
        await tester.ensureVisible(botonExportar);
        await tester.pumpAndSettle();
        await tester.tap(botonExportar);
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('opcionExportarPerfilProfesional_pdf')),
        );
        await tester.pumpAndSettle();

        expect(ultimoArchivoGuardado, endsWith('.pdf'));
        expect(ultimosBytesGuardados, isNotNull);
        expect(
          latin1.decode(ultimosBytesGuardados!).startsWith('%PDF-1.4'),
          isTrue,
        );

        controladorDisp.dispose();
        controladorCitas.dispose();
      },
    );

    testWidgets(
      'Paciente visualiza calendario mensual conectado en Inicio y Mis citas, descarga citas y NO tiene controles para subir CSV/Excel',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final servicioCitasPac = ServicioCitasPaciente(
          lectorUsuarioActualId: () => 'usr-pac-1',
          proveedorAhoraUtc: () => ahoraUtcFijo,
          ejecutorRpc: (nombre, [params]) async {
            if (nombre == 'listar_citas_paciente_propias') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_cita': 'cita-pac-1',
                  'id_paciente': 'pac-1',
                  'id_profesional': 'prof-1',
                  'id_disponibilidad': 'disp-1',
                  'nombre_profesional': 'Dra. Elena Viteri',
                  'especialidad_profesional': 'Psicología Clínica',
                  'modalidad_profesional': 'Presencial',
                  'direccion_consultorio': 'Riobamba Centro',
                  'fecha': '2026-11-18',
                  'hora_inicio': '09:00',
                  'hora_fin': '10:00',
                  'estado': 'confirmada',
                },
              ];
            }
            return const <Map<String, dynamic>>[];
          },
        );

        String? archivoExportadoPaciente;

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioPaciente(
              perfilInicial: const PerfilUsuario(
                id: 'usr-pac-1',
                nombre: 'Ana',
                apellido: 'Gómez',
                rol: 'paciente',
                aprobacion: 'no_aplica',
                cuentaActiva: true,
              ),
              servicioCitas: servicioCitasPac,
              guardadorArchivo:
                  ({
                    required String nombreArchivo,
                    required Uint8List bytes,
                    required String tipoMime,
                    String? tituloDialogo,
                  }) async {
                    archivoExportadoPaciente = nombreArchivo;
                    return '/descargas/$nombreArchivo';
                  },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Calendario mensual visible en Inicio y conectado con Mis citas
        expect(
          find.byKey(const Key('calendarioMensualInicioPaciente')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('tarjetaResumenCitaInicioPaciente_cita-pac-1')),
          findsOneWidget,
        );
        // El paciente NO debe ver ningun boton de importar/subir CSV o Excel
        expect(find.textContaining('Importar CSV'), findsNothing);
        expect(find.textContaining('Subir archivos'), findsNothing);

        // Toca el resumen de su cita en Inicio -> navega a Mis citas con calendario mensual
        await tester.tap(
          find.byKey(const Key('tarjetaResumenCitaInicioPaciente_cita-pac-1')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(PantallaMisCitasPaciente), findsOneWidget);
        expect(
          find.byKey(const Key('calendarioMensualMisCitasPaciente')),
          findsOneWidget,
        );
        expect(find.textContaining('Importar CSV'), findsNothing);
        expect(find.textContaining('Subir archivos'), findsNothing);

        // Descarga sus citas en Excel (.xlsx)
        await tester.tap(find.byKey(const Key('botonDescargarCitasPaciente')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('opcionExportarPaciente_excel')));
        await tester.pumpAndSettle();

        expect(archivoExportadoPaciente, endsWith('.xlsx'));
      },
    );
  });
}
