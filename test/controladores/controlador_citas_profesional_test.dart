import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/paciente/controladores/controlador_citas_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/profesional/controladores/controlador_citas_profesional.dart';
import 'package:boom/modulos/profesional/modelos/cita_profesional.dart';
import 'package:boom/modulos/profesional/modelos/horario_disponibilidad.dart';
import 'package:boom/modulos/profesional/servicios/servicio_citas_profesional.dart';
import 'package:boom/modulos/profesional/servicios/servicio_disponibilidad_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_citas_profesional.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_inicio_profesional.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Simulador en memoria del contrato compartido entre `08_solicitud_citas_paciente.sql`
/// y `10_respuesta_citas_profesional.sql`.
/// Distingue id_usuario (auth.uid), id_profesional e id_paciente, valida rol,
/// cuenta activa, aprobacion del profesional, zona horaria America/Guayaquil,
/// reversion atomica ante fallo y conservacion historica de citas rechazadas.
class _BackendRespuestaCitasFalso {
  _BackendRespuestaCitasFalso({required this.ahoraUtc});

  DateTime ahoraUtc;
  bool migracion10Aplicada = true;
  bool forzarFalloAlActualizarDisponibilidad = false;
  Duration latenciaRpc = Duration.zero;

  final Map<String, Map<String, dynamic>> usuariosPorId =
      <String, Map<String, dynamic>>{
        'usr-prof-1': <String, dynamic>{
          'rol': 'profesional',
          'activa': true,
          'aprobacion': 'aprobado',
          'id_profesional': 'prof-distinto-101',
          'nombre_completo': 'Dra. Elena Viteri',
          'modalidad': 'Híbrida',
        },
        'usr-prof-2': <String, dynamic>{
          'rol': 'profesional',
          'activa': true,
          'aprobacion': 'aprobado',
          'id_profesional': 'prof-distinto-202',
          'nombre_completo': 'Dr. Carlos Mena',
          'modalidad': 'Presencial',
        },
        'usr-prof-inactivo': <String, dynamic>{
          'rol': 'profesional',
          'activa': false,
          'aprobacion': 'aprobado',
          'id_profesional': 'prof-distinto-303',
          'nombre_completo': 'Dr. Dario Paredes',
          'modalidad': 'Virtual',
        },
        'usr-prof-pendiente': <String, dynamic>{
          'rol': 'profesional',
          'activa': true,
          'aprobacion': 'pendiente',
          'id_profesional': 'prof-distinto-404',
          'nombre_completo': 'Dra. Sofia Lara',
          'modalidad': 'Presencial',
        },
        'usr-pac-1': <String, dynamic>{
          'rol': 'paciente',
          'activa': true,
          'id_paciente': 'pac-distinto-101',
          'nombre_completo': 'Lucia Andrade',
        },
        'usr-pac-2': <String, dynamic>{
          'rol': 'paciente',
          'activa': true,
          'id_paciente': 'pac-distinto-202',
          'nombre_completo': 'Mateo Salazar',
        },
      };

  final List<Map<String, dynamic>> filasDisponibilidad =
      <Map<String, dynamic>>[];
  final List<Map<String, dynamic>> filasCitas = <Map<String, dynamic>>[];
  int _secuenciaCita = 10;

  ServicioCitasProfesional crearServicioProfesional(String? idUsuario) {
    return ServicioCitasProfesional(
      lectorUsuarioActualId: () => idUsuario,
      proveedorAhoraUtc: () => ahoraUtc,
      ejecutorRpc: (nombreFuncion, [parametros]) => ejecutarRpcComoUsuario(
        idUsuario: idUsuario,
        nombreFuncion: nombreFuncion,
        parametros: parametros,
      ),
    );
  }

  ServicioCitasPaciente crearServicioPaciente(String? idUsuario) {
    return ServicioCitasPaciente(
      lectorUsuarioActualId: () => idUsuario,
      proveedorAhoraUtc: () => ahoraUtc,
      ejecutorRpc: (nombreFuncion, [parametros]) => ejecutarRpcComoUsuario(
        idUsuario: idUsuario,
        nombreFuncion: nombreFuncion,
        parametros: parametros,
      ),
    );
  }

  Map<String, dynamic> _validarProfesionalActivoYAprobado(String? idUsuario) {
    if (idUsuario == null || idUsuario.trim().isEmpty) {
      throw const PostgrestException(
        message: 'Se requiere una cuenta de profesional activa.',
        code: '42501',
      );
    }
    final cuenta = usuariosPorId[idUsuario];
    if (cuenta == null ||
        cuenta['rol'] != 'profesional' ||
        cuenta['activa'] != true) {
      throw const PostgrestException(
        message: 'Se requiere una cuenta de profesional activa para gestionar solicitudes de citas.',
        code: '42501',
      );
    }
    if (cuenta['aprobacion'] != 'aprobado') {
      throw const PostgrestException(
        message: 'Tu perfil profesional debe estar aprobado y activo para gestionar solicitudes de citas.',
        code: '42501',
      );
    }
    return cuenta;
  }

  Map<String, dynamic> _validarPacienteActivo(String? idUsuario) {
    if (idUsuario == null || idUsuario.trim().isEmpty) {
      throw const PostgrestException(
        message: 'Se requiere una cuenta de paciente activa.',
        code: '42501',
      );
    }
    final cuenta = usuariosPorId[idUsuario];
    if (cuenta == null ||
        cuenta['rol'] != 'paciente' ||
        cuenta['activa'] != true) {
      throw const PostgrestException(
        message: 'Se requiere una cuenta de paciente activa.',
        code: '42501',
      );
    }
    return cuenta;
  }

  Future<dynamic> ejecutarRpcComoUsuario({
    required String? idUsuario,
    required String nombreFuncion,
    Map<String, dynamic>? parametros,
  }) async {
    if (latenciaRpc > Duration.zero) {
      await Future<void>.delayed(latenciaRpc);
    }

    final params = parametros ?? const <String, dynamic>{};

    switch (nombreFuncion) {
      case 'listar_citas_profesional_propias':
        if (!migracion10Aplicada) {
          throw const PostgrestException(
            message: 'Could not find the function public.listar_citas_profesional_propias in the schema cache',
            code: 'PGRST202',
          );
        }
        final cuentaProf = _validarProfesionalActivoYAprobado(idUsuario);
        final idProf = cuentaProf['id_profesional'] as String;

        final propias = filasCitas
            .where((c) => c['id_profesional'] == idProf)
            .map((c) {
              final disp = filasDisponibilidad.firstWhere(
                (d) => d['id_disponibilidad'] == c['id_disponibilidad'],
              );
              return <String, dynamic>{
                ...c,
                'fecha': disp['fecha'],
                'hora_inicio': disp['hora_inicio'],
                'hora_fin': disp['hora_fin'],
                'estado_disponibilidad': disp['estado'],
                'modalidad_profesional': cuentaProf['modalidad'],
              };
            })
            .toList();

        propias.sort((a, b) {
          final cmpFecha = (a['fecha'] as String).compareTo(
            b['fecha'] as String,
          );
          if (cmpFecha != 0) return cmpFecha;
          return (a['hora_inicio'] as String).compareTo(
            b['hora_inicio'] as String,
          );
        });
        return propias;

      case 'responder_solicitud_cita_profesional':
        if (!migracion10Aplicada) {
          throw const PostgrestException(
            message: 'Could not find the function public.responder_solicitud_cita_profesional in the schema cache',
            code: 'PGRST202',
          );
        }
        final cuentaProf = _validarProfesionalActivoYAprobado(idUsuario);
        final idProf = cuentaProf['id_profesional'] as String;
        final idCita = (params['p_id_cita'] ?? '').toString().trim();
        final decision = (params['p_decision'] ?? '')
            .toString()
            .trim()
            .toLowerCase();

        if (decision != 'confirmada' && decision != 'rechazada') {
          throw const PostgrestException(
            message: 'La decisión indicada no es válida.',
            code: '22023',
          );
        }

        final indiceCita = filasCitas.indexWhere(
          (c) => c['id_cita'] == idCita && c['id_profesional'] == idProf,
        );
        if (indiceCita < 0) {
          throw const PostgrestException(
            message: 'La solicitud indicada no existe o no pertenece a tu perfil profesional.',
            code: '42501',
          );
        }

        final citaActual = filasCitas[indiceCita];
        final indiceDisp = filasDisponibilidad.indexWhere(
          (d) =>
              d['id_disponibilidad'] == citaActual['id_disponibilidad'] &&
              d['id_profesional'] == idProf,
        );
        if (indiceDisp < 0) {
          throw const PostgrestException(
            message: 'No se encontró el horario asociado a la solicitud.',
            code: '22023',
          );
        }

        final dispActual = filasDisponibilidad[indiceDisp];

        if (citaActual['estado'] != 'pendiente') {
          throw PostgrestException(
            message:
                'Esta solicitud ya fue respondida anteriormente (estado actual: ${citaActual['estado']}) y no puede modificarse.',
            code: '23P01',
          );
        }

        final horario = HorarioDisponibilidad.desdeMapa(dispActual);
        if (!horario.esFuturoEnEcuador(referenciaUtc: ahoraUtc)) {
          throw const PostgrestException(
            message: 'No se puede responder una solicitud cuyo intervalo ya ha comenzado (hora de Ecuador).',
            code: '22023',
          );
        }

        // Transaccion atomica con reversion completa en caso de fallo
        final respaldoCita = Map<String, dynamic>.from(citaActual);
        final respaldoDisp = Map<String, dynamic>.from(dispActual);

        try {
          if (decision == 'confirmada') {
            if (dispActual['estado'] != 'reservada') {
              throw const PostgrestException(
                message: 'El horario asociado no se encuentra reservado.',
                code: '23P01',
              );
            }
            if (forzarFalloAlActualizarDisponibilidad) {
              throw const PostgrestException(
                message: 'Fallo forzado durante la transacción de respuesta.',
                code: 'XX000',
              );
            }
            filasCitas[indiceCita] = <String, dynamic>{
              ...citaActual,
              'estado': 'confirmada',
            };
          } else {
            filasCitas[indiceCita] = <String, dynamic>{
              ...citaActual,
              'estado': 'rechazada',
            };

            if (forzarFalloAlActualizarDisponibilidad) {
              throw const PostgrestException(
                message: 'Fallo forzado al liberar disponibilidad en la transacción.',
                code: 'XX000',
              );
            }

            final existeOtraCitaActiva = filasCitas.any(
              (c) =>
                  c['id_disponibilidad'] == dispActual['id_disponibilidad'] &&
                  c['id_profesional'] == idProf &&
                  c['id_cita'] != idCita &&
                  (c['estado'] == 'pendiente' || c['estado'] == 'confirmada'),
            );

            if (!existeOtraCitaActiva) {
              filasDisponibilidad[indiceDisp] = <String, dynamic>{
                ...dispActual,
                'estado': 'disponible',
              };
            }
          }
        } catch (_) {
          filasCitas[indiceCita] = respaldoCita;
          filasDisponibilidad[indiceDisp] = respaldoDisp;
          rethrow;
        }

        final citaFinal = filasCitas[indiceCita];
        final dispFinal = filasDisponibilidad[indiceDisp];
        return <Map<String, dynamic>>[
          <String, dynamic>{
            ...citaFinal,
            'fecha': dispFinal['fecha'],
            'hora_inicio': dispFinal['hora_inicio'],
            'hora_fin': dispFinal['hora_fin'],
            'estado_disponibilidad': dispFinal['estado'],
            'modalidad_profesional': cuentaProf['modalidad'],
          },
        ];

      case 'listar_citas_paciente_propias':
        final cuentaPac = _validarPacienteActivo(idUsuario);
        final idPac = cuentaPac['id_paciente'] as String;
        return filasCitas.where((c) => c['id_paciente'] == idPac).map((c) {
          final disp = filasDisponibilidad.firstWhere(
            (d) => d['id_disponibilidad'] == c['id_disponibilidad'],
          );
          return <String, dynamic>{
            ...c,
            'nombre_profesional': 'Dra. Elena Viteri',
            'especialidad_profesional': 'Psicología Clínica',
            'modalidad_profesional': 'Híbrida',
            'direccion_consultorio': 'Av. Daniel León Borja, Riobamba',
            'fecha': disp['fecha'],
            'hora_inicio': disp['hora_inicio'],
            'hora_fin': disp['hora_fin'],
          };
        }).toList();

      case 'solicitar_cita_paciente':
        final cuentaPac = _validarPacienteActivo(idUsuario);
        final idPac = cuentaPac['id_paciente'] as String;
        final idProfesional = (params['p_id_profesional'] ?? '')
            .toString()
            .trim();
        final idDisponibilidad = (params['p_id_disponibilidad'] ?? '')
            .toString()
            .trim();

        final indiceDisp = filasDisponibilidad.indexWhere(
          (d) =>
              d['id_disponibilidad'] == idDisponibilidad &&
              d['id_profesional'] == idProfesional,
        );
        if (indiceDisp < 0) {
          throw const PostgrestException(
            message: 'Horario no encontrado.',
            code: '22023',
          );
        }
        final disp = filasDisponibilidad[indiceDisp];
        final ocupadaActiva = filasCitas.any(
          (c) =>
              c['id_disponibilidad'] == idDisponibilidad &&
              (c['estado'] == 'pendiente' || c['estado'] == 'confirmada'),
        );
        if (disp['estado'] != 'disponible' || ocupadaActiva) {
          throw const PostgrestException(
            message: 'Este horario ya está ocupado.',
            code: '23P01',
          );
        }

        final nuevaCita = <String, dynamic>{
          'id_cita': 'cita-${_secuenciaCita++}',
          'id_paciente': idPac,
          'id_profesional': idProfesional,
          'id_disponibilidad': idDisponibilidad,
          'nombre_paciente': cuentaPac['nombre_completo'],
          'estado': 'pendiente',
          'fecha_solicitud': ahoraUtc.toIso8601String(),
        };
        filasCitas.add(nuevaCita);
        filasDisponibilidad[indiceDisp] = <String, dynamic>{
          ...disp,
          'estado': 'reservada',
        };
        return <Map<String, dynamic>>[
          <String, dynamic>{
            ...nuevaCita,
            'nombre_profesional': 'Dra. Elena Viteri',
            'especialidad_profesional': 'Psicología Clínica',
            'modalidad_profesional': 'Híbrida',
            'direccion_consultorio': 'Av. Daniel León Borja, Riobamba',
            'fecha': disp['fecha'],
            'hora_inicio': disp['hora_inicio'],
            'hora_fin': disp['hora_fin'],
          },
        ];

      default:
        throw PostgrestException(
          message: 'Función no soportada: $nombreFuncion',
          code: 'PGRST202',
        );
    }
  }
}

void main() {
  // 2026-11-15 15:00:00 UTC equivale a 2026-11-15 10:00:00 en America/Guayaquil (UTC-05:00)
  final referenciaUtcBase = DateTime.utc(2026, 11, 15, 15, 0, 0);

  late _BackendRespuestaCitasFalso backend;

  setUp(() {
    ServicioCitasProfesional.limpiarCitasOcultasMemoriaParaPruebas();
    backend = _BackendRespuestaCitasFalso(ahoraUtc: referenciaUtcBase);

    backend.filasDisponibilidad.addAll(<Map<String, dynamic>>[
      <String, dynamic>{
        'id_disponibilidad': 'disp-1',
        'id_profesional': 'prof-distinto-101',
        'fecha': '2026-11-16',
        'hora_inicio': '09:00',
        'hora_fin': '09:50',
        'estado': 'reservada',
      },
      <String, dynamic>{
        'id_disponibilidad': 'disp-2',
        'id_profesional': 'prof-distinto-101',
        'fecha': '2026-11-17',
        'hora_inicio': '15:00',
        'hora_fin': '16:00',
        'estado': 'reservada',
      },
      <String, dynamic>{
        'id_disponibilidad': 'disp-pasado',
        'id_profesional': 'prof-distinto-101',
        'fecha': '2026-11-15',
        'hora_inicio': '09:30',
        'hora_fin': '10:15',
        'estado': 'reservada',
      },
      <String, dynamic>{
        'id_disponibilidad': 'disp-ajeno',
        'id_profesional': 'prof-distinto-202',
        'fecha': '2026-11-16',
        'hora_inicio': '11:00',
        'hora_fin': '12:00',
        'estado': 'reservada',
      },
    ]);

    backend.filasCitas.addAll(<Map<String, dynamic>>[
      <String, dynamic>{
        'id_cita': 'cita-1',
        'id_paciente': 'pac-distinto-101',
        'id_profesional': 'prof-distinto-101',
        'id_disponibilidad': 'disp-1',
        'nombre_paciente': 'Lucia Andrade',
        'estado': 'pendiente',
        'fecha_solicitud': '2026-11-14T12:00:00Z',
      },
      <String, dynamic>{
        'id_cita': 'cita-2',
        'id_paciente': 'pac-distinto-101',
        'id_profesional': 'prof-distinto-101',
        'id_disponibilidad': 'disp-2',
        'nombre_paciente': 'Lucia Andrade',
        'estado': 'pendiente',
        'fecha_solicitud': '2026-11-14T12:05:00Z',
      },
      <String, dynamic>{
        'id_cita': 'cita-pasada',
        'id_paciente': 'pac-distinto-101',
        'id_profesional': 'prof-distinto-101',
        'id_disponibilidad': 'disp-pasado',
        'nombre_paciente': 'Lucia Andrade',
        'estado': 'pendiente',
        'fecha_solicitud': '2026-11-13T12:00:00Z',
      },
      <String, dynamic>{
        'id_cita': 'cita-ajena',
        'id_paciente': 'pac-distinto-202',
        'id_profesional': 'prof-distinto-202',
        'id_disponibilidad': 'disp-ajeno',
        'nombre_paciente': 'Mateo Salazar',
        'estado': 'pendiente',
        'fecha_solicitud': '2026-11-14T12:10:00Z',
      },
    ]);
  });

  group('I3-03 ControladorCitasProfesional y ServicioCitasProfesional', () {
    test('consulta exclusivamente las citas propias del profesional autenticado y filtra por estado', () async {
      final controlador = ControladorCitasProfesional(
        servicio: backend.crearServicioProfesional('usr-prof-1'),
      );

      await controlador.cargarCitasPropias();

      expect(controlador.mensajeErrorCarga, isNull);
      expect(controlador.citas.length, 3);
      expect(controlador.citas.any((c) => c.idCita == 'cita-ajena'), isFalse);
      expect(controlador.totalPendientes, 3);
      expect(controlador.totalConfirmadas, 0);
      expect(controlador.totalRechazadas, 0);
    });

    test('aceptar solicitud cambia la cita a confirmada, mantiene el horario reservado y actualiza Mis citas del paciente', () async {
      final controladorProf = ControladorCitasProfesional(
        servicio: backend.crearServicioProfesional('usr-prof-1'),
      );
      await controladorProf.cargarCitasPropias();

      final exito = await controladorProf.aceptarSolicitud('cita-1');
      expect(exito, isTrue);
      expect(controladorProf.totalPendientes, 2);
      expect(controladorProf.totalConfirmadas, 1);

      controladorProf.cambiarFiltro(FiltroEstadoCitaProfesional.confirmadas);
      expect(controladorProf.citasFiltradas.length, 1);
      expect(controladorProf.citasFiltradas.first.idCita, 'cita-1');
      expect(controladorProf.citasFiltradas.first.esConfirmada, isTrue);

      final disp = backend.filasDisponibilidad.firstWhere(
        (d) => d['id_disponibilidad'] == 'disp-1',
      );
      expect(disp['estado'], 'reservada');

      // El paciente ve su cita confirmada al cargar o actualizar Mis citas
      final controladorPac = ControladorCitasPaciente(
        servicio: backend.crearServicioPaciente('usr-pac-1'),
      );
      await controladorPac.cargarCitasPropias();
      final citaPac = controladorPac.citasPropias.firstWhere(
        (c) => c.idCita == 'cita-1',
      );
      expect(citaPac.esConfirmada, isTrue);
      expect(citaPac.etiquetaEstado, 'Confirmada');
    });

    test('rechazar solicitud conserva la cita como rechazada, libera el horario y permite una nueva solicitud sin alterar la anterior', () async {
      final controladorProf = ControladorCitasProfesional(
        servicio: backend.crearServicioProfesional('usr-prof-1'),
      );
      await controladorProf.cargarCitasPropias();

      final exito = await controladorProf.rechazarSolicitud('cita-2');
      expect(exito, isTrue);
      expect(controladorProf.totalRechazadas, 1);

      controladorProf.cambiarFiltro(FiltroEstadoCitaProfesional.rechazadas);
      expect(controladorProf.citasFiltradas.length, 1);
      expect(controladorProf.citasFiltradas.first.idCita, 'cita-2');
      expect(controladorProf.citasFiltradas.first.esRechazada, isTrue);

      final dispLiberada = backend.filasDisponibilidad.firstWhere(
        (d) => d['id_disponibilidad'] == 'disp-2',
      );
      expect(dispLiberada['estado'], 'disponible');

      // Paciente 1 ve la cita rechazada en Mis citas
      final controladorPac1 = ControladorCitasPaciente(
        servicio: backend.crearServicioPaciente('usr-pac-1'),
      );
      await controladorPac1.cargarCitasPropias();
      final citaRechazada = controladorPac1.citasPropias.firstWhere(
        (c) => c.idCita == 'cita-2',
      );
      expect(citaRechazada.esRechazada, isTrue);
      expect(citaRechazada.etiquetaEstado, 'Rechazada');

      // Paciente 2 envia una nueva solicitud sobre el horario liberado 'disp-2'
      final servicioPac2 = backend.crearServicioPaciente('usr-pac-2');
      final nuevaCita = await servicioPac2.solicitarCita(
        idProfesional: 'prof-distinto-101',
        idDisponibilidad: 'disp-2',
      );
      expect(nuevaCita.esPendiente, isTrue);

      // La cita rechazada anterior permanece intacta en el historial
      final filaHistorica = backend.filasCitas.firstWhere(
        (c) => c['id_cita'] == 'cita-2',
      );
      expect(filaHistorica['estado'], 'rechazada');
    });

    test('al rechazar no libera el horario si otra cita activa ocupa ese mismo intervalo', () async {
      // Simulamos que otra cita activa ocupa disp-2
      backend.filasCitas.add(<String, dynamic>{
        'id_cita': 'cita-activa-extra',
        'id_paciente': 'pac-distinto-202',
        'id_profesional': 'prof-distinto-101',
        'id_disponibilidad': 'disp-2',
        'nombre_paciente': 'Mateo Salazar',
        'estado': 'confirmada',
        'fecha_solicitud': '2026-11-14T13:00:00Z',
      });

      final controladorProf = ControladorCitasProfesional(
        servicio: backend.crearServicioProfesional('usr-prof-1'),
      );
      await controladorProf.cargarCitasPropias();

      final exito = await controladorProf.rechazarSolicitud('cita-2');
      expect(exito, isTrue);

      final disp = backend.filasDisponibilidad.firstWhere(
        (d) => d['id_disponibilidad'] == 'disp-2',
      );
      expect(disp['estado'], 'reservada');
    });

    test('rechaza acceso ajeno, rol incorrecto, cuenta inactiva, profesional no aprobado, solicitud pasada o migracion 10 pendiente', () async {
      final servicioProf1 = backend.crearServicioProfesional('usr-prof-1');

      // Acceso ajeno
      await expectLater(
        () => servicioProf1.responderSolicitudCita(
          idCita: 'cita-ajena',
          decision: 'confirmada',
        ),
        throwsA(isA<ErrorCitasProfesional>()),
      );

      // Rol incorrecto (paciente intentando usar el servicio del profesional)
      final controladorRolPaciente = ControladorCitasProfesional(
        servicio: backend.crearServicioProfesional('usr-pac-1'),
      );
      await controladorRolPaciente.cargarCitasPropias();
      expect(
        controladorRolPaciente.mensajeErrorCarga,
        contains('profesional activa'),
      );

      // Cuenta inactiva
      final controladorInactivo = ControladorCitasProfesional(
        servicio: backend.crearServicioProfesional('usr-prof-inactivo'),
      );
      await controladorInactivo.cargarCitasPropias();
      expect(
        controladorInactivo.mensajeErrorCarga,
        contains('profesional activa'),
      );

      // Profesional no aprobado
      final controladorPendiente = ControladorCitasProfesional(
        servicio: backend.crearServicioProfesional('usr-prof-pendiente'),
      );
      await controladorPendiente.cargarCitasPropias();
      expect(
        controladorPendiente.mensajeErrorCarga,
        contains('aprobado y activo'),
      );

      // Solicitud cuyo intervalo ya comenzo en America/Guayaquil
      final controladorProf = ControladorCitasProfesional(
        servicio: servicioProf1,
      );
      await controladorProf.cargarCitasPropias();
      final exitoPasada = await controladorProf.aceptarSolicitud('cita-pasada');
      expect(exitoPasada, isFalse);
      expect(
        controladorProf.mensajeErrorOperacion,
        contains('ya ha comenzado'),
      );

      // Migracion 10 pendiente no simula exito
      backend.migracion10Aplicada = false;
      final controladorSinMigracion = ControladorCitasProfesional(
        servicio: backend.crearServicioProfesional('usr-prof-1'),
      );
      await controladorSinMigracion.cargarCitasPropias();
      expect(
        controladorSinMigracion.mensajeErrorCarga,
        contains('10_respuesta_citas_profesional.sql'),
      );
    });

    test('revierte completamente la transaccion si falla la actualizacion de disponibilidad y protege frente a doble toque o respuestas simultaneas', () async {
      final controlador1 = ControladorCitasProfesional(
        servicio: backend.crearServicioProfesional('usr-prof-1'),
      );
      await controlador1.cargarCitasPropias();

      // 1. Reversion completa si falla el ajuste de disponibilidad al rechazar
      backend.forzarFalloAlActualizarDisponibilidad = true;
      final exitoFallo = await controlador1.rechazarSolicitud('cita-2');
      expect(exitoFallo, isFalse);

      final citaTrasFallo = backend.filasCitas.firstWhere(
        (c) => c['id_cita'] == 'cita-2',
      );
      final dispTrasFallo = backend.filasDisponibilidad.firstWhere(
        (d) => d['id_disponibilidad'] == 'disp-2',
      );
      expect(citaTrasFallo['estado'], 'pendiente');
      expect(dispTrasFallo['estado'], 'reservada');

      // 2. Doble toque sobre el mismo controlador y dos respuestas simultaneas contradictorias
      backend.forzarFalloAlActualizarDisponibilidad = false;
      backend.latenciaRpc = const Duration(milliseconds: 20);

      final resultadosDobleToque = await Future.wait<bool>(<Future<bool>>[
        controlador1.aceptarSolicitud('cita-1'),
        controlador1.rechazarSolicitud('cita-1'),
      ]);
      expect(resultadosDobleToque.where((r) => r).length, 1);
      final cita1 = backend.filasCitas.firstWhere(
        (c) => c['id_cita'] == 'cita-1',
      );
      expect(cita1['estado'], 'confirmada');

      // Dos instancias separadas respondiendo simultaneamente sobre cita-2 (aceptar vs rechazar)
      final controlador2 = ControladorCitasProfesional(
        servicio: backend.crearServicioProfesional('usr-prof-1'),
      );
      await controlador2.cargarCitasPropias();

      final resultadosSimultaneos = await Future.wait<bool>(<Future<bool>>[
        controlador1.aceptarSolicitud('cita-2'),
        controlador2.rechazarSolicitud('cita-2'),
      ]);
      expect(resultadosSimultaneos.where((r) => r).length, 1);
      expect(resultadosSimultaneos.where((r) => !r).length, 1);

      // Intentar revertir una solicitud ya respondida es rechazado
      final reintentoRevertir = await controlador2.rechazarSolicitud('cita-1');
      expect(reintentoRevertir, isFalse);
      expect(
        backend.filasCitas.firstWhere(
          (c) => c['id_cita'] == 'cita-1',
        )['estado'],
        'confirmada',
      );
    });
  });

  group('I3-03 Flujo visual del profesional en widgets', () {
    testWidgets(
      'desde Inicio profesional consulta semana, abre Solicitudes pendientes, responde citas y actualiza conteos, tarjetas y navegacion',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final servicio = backend.crearServicioProfesional('usr-prof-1');
        const perfilProfesional = PerfilUsuario(
          id: 'usr-prof-1',
          nombre: 'Elena',
          apellido: 'Viteri',
          correo: 'elena@psicobloom.ec',
          rol: 'profesional',
          aprobacion: 'aprobado',
          cuentaActiva: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioProfesional(
              perfilInicial: perfilProfesional,
              servicioCitas: servicio,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Cabecera: icono original, marca PsicoBloom, campana de notificaciones y SIN boton de salir en cabecera
        expect(
          find.byKey(const Key('iconoMarcaCabeceraProfesional')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('textoMarcaCabeceraProfesional')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonNotificacionesProfesional')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonCerrarSesionProfesional')),
          findsNothing,
        );

        // Pulsar la campana abre el centro real de notificaciones y NUNCA cierra sesion
        await tester.tap(
          find.byKey(const Key('botonNotificacionesProfesional')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('hojaNotificacionesProfesional')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('botonCerrarHojaNotificacionesProfesional')),
        );
        await tester.pumpAndSettle();

        // 2. Bienvenida compacta con nombre real y sin insignia de aprobacion en Inicio
        expect(find.text('Hola, Elena 👋'), findsOneWidget);
        expect(find.text('Estas son tus citas de hoy'), findsOneWidget);
        expect(
          find.byKey(const Key('insigniaEstadoAprobacionProfesional')),
          findsNothing,
        );

        // 3. Calendario mensual ("Tu calendario"): abre en el mes y fecha actual en America/Guayaquil (Domingo 15 nov 2026)
        expect(
          find.byKey(const Key('tituloTuCalendarioProfesional')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('calendarioMensualInicioProfesional')),
          findsOneWidget,
        );
        expect(find.text('Tu calendario'), findsOneWidget);
        expect(find.text('Tu semana'), findsNothing);
        expect(find.text('Noviembre 2026'), findsOneWidget);
        expect(find.text('Hoy · Domingo 15'), findsOneWidget);
        expect(
          find.byKey(const Key('estadoSinCitasDiaSeleccionado')),
          findsOneWidget,
        );
        expect(
          find.text('No tienes citas confirmadas para este día'),
          findsOneWidget,
        );

        // Las 3 citas iniciales estan pendientes, por lo que no hay badge de confirmadas en el dia 15
        expect(
          find.byKey(const Key('conteoConfirmadasDia_2026-11-15')),
          findsNothing,
        );

        // 4. Acceso compacto a Solicitudes pendientes con conteo real (3)
        expect(find.text('Solicitudes pendientes'), findsOneWidget);
        expect(
          find.byKey(const Key('contadorSolicitudesPendientesInicio')),
          findsOneWidget,
        );
        final botonGestionarCitas = find.byKey(
          const Key('botonIrACitasProfesional'),
        );
        expect(botonGestionarCitas, findsOneWidget);

        await tester.ensureVisible(botonGestionarCitas);
        await tester.pumpAndSettle();
        await tester.tap(botonGestionarCitas);
        await tester.pumpAndSettle();

        // Verifica que aparecen las tarjetas propias pendientes con paciente y modalidad
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-1')),
          findsOneWidget,
        );
        expect(find.text('Lucia Andrade'), findsWidgets);
        expect(find.text('Híbrida'), findsWidgets);

        // Pulsa Aceptar en cita-1 (2026-11-16 09:00-09:50) y confirma en el dialogo
        await tester.tap(find.byKey(const Key('botonAceptarCita_cita-1')));
        await tester.pumpAndSettle();
        expect(find.text('Confirmar aceptación de cita'), findsOneWidget);

        await tester.tap(find.byKey(const Key('botonConfirmarAceptacionCita')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('avisoCitaConfirmadaProfesional')),
          findsOneWidget,
        );

        // Pulsa Rechazar en cita-2 (2026-11-17) y confirma en el dialogo
        await tester.tap(find.byKey(const Key('botonRechazarCita_cita-2')));
        await tester.pumpAndSettle();
        expect(find.text('Confirmar rechazo de solicitud'), findsOneWidget);

        await tester.tap(find.byKey(const Key('botonConfirmarRechazoCita')));
        await tester.pumpAndSettle();

        // Cambia al filtro Confirmadas
        await tester.tap(
          find.byKey(const Key('filtroCitasProfesional_confirmada')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-1')),
          findsOneWidget,
        );

        // Cambia al filtro Rechazadas
        final pestanaRechazadas = find.byKey(
          const Key('filtroCitasProfesional_rechazada'),
        );
        await tester.ensureVisible(pestanaRechazadas);
        await tester.pumpAndSettle();
        await tester.tap(pestanaRechazadas);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-2')),
          findsOneWidget,
        );

        // 5. Regresa a la pestaña Inicio desde la barra inferior:
        //    - Hoy sigue siendo Domingo 15 (sin citas confirmadas hoy), pero ahora muestra el acceso compacto
        //      a la proxima cita confirmada futura (Lunes 16 nov 2026).
        await tester.tap(find.byKey(const Key('pestanaProfesional_inicio')));
        await tester.pumpAndSettle();

        expect(find.text('Hoy · Domingo 15'), findsOneWidget);
        expect(
          find.byKey(const Key('tarjetaProximaCitaConfirmada')),
          findsOneWidget,
        );
        expect(find.text('Próxima cita confirmada'), findsOneWidget);

        // 6. Selecciona el lunes 16 de noviembre directamente en el calendario mensual:
        //    - El titulo del dia NO muestra "Hoy" porque es 16 de noviembre (muestra "Lunes, 16 de noviembre").
        //    - El conteo de Lunes 16 es 1 y el de Martes 17 (rechazada) no muestra badge confirmado.
        final selectorLun16 = find.byKey(
          const Key('selectorDiaInicioProfesional_2026-11-16'),
        );
        await tester.ensureVisible(selectorLun16);
        await tester.pumpAndSettle();
        await tester.tap(selectorLun16);
        await tester.pumpAndSettle();

        expect(find.text('Noviembre 2026'), findsOneWidget);
        expect(find.text('Lunes, 16 de noviembre'), findsOneWidget);
        expect(find.textContaining('Hoy ·'), findsNothing);
        expect(find.text('1 cita confirmada'), findsOneWidget);

        expect(
          find.descendant(
            of: find.byKey(const Key('conteoConfirmadasDia_2026-11-16')),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('conteoConfirmadasDia_2026-11-17')),
          findsNothing,
        );

        // Verifica la tarjeta de cita confirmada en el Lunes 16 con insignia "Proxima",
        // avatar con iniciales "LA", modalidad real "Hibrida" y acceso "Ver detalle"
        expect(
          find.byKey(const Key('tarjetaCitaConfirmadaInicio_cita-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('insigniaProximaCita_cita-1')),
          findsOneWidget,
        );
        expect(find.text('09:00–09:50'), findsOneWidget);
        expect(find.text('LA'), findsOneWidget);
        expect(find.text('Lucia Andrade'), findsOneWidget);
        expect(find.text('Híbrida'), findsOneWidget);

        final botonVerCita = find.byKey(
          const Key('botonVerProximaCitaConfirmada'),
        );
        expect(botonVerCita, findsOneWidget);

        await tester.tap(botonVerCita);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('dialogoDetalleProximaCitaProfesional')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('botonCerrarDetalleProximaCita')),
        );
        await tester.pumpAndSettle();

        // 7. Pulsar "Hoy" regresa al mes actual y fecha de hoy (Domingo 15)
        final botonHoy = find.byKey(const Key('botonHoyInicioProfesional'));
        await tester.ensureVisible(botonHoy);
        await tester.pumpAndSettle();
        await tester.tap(botonHoy);
        await tester.pumpAndSettle();
        expect(find.text('Noviembre 2026'), findsOneWidget);
        expect(find.text('Hoy · Domingo 15'), findsOneWidget);

        // 8. En la pestaña Perfil se conserva la consulta del estado de aprobacion y el boton Cerrar sesion
        await tester.tap(find.byKey(const Key('pestanaProfesional_perfil')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('insigniaEstadoAprobacionPerfilProfesional')),
          findsOneWidget,
        );
        final botonCerrarSesionPerfil = find.byKey(
          const Key('botonCerrarSesionDesdePerfilProfesional'),
        );
        await tester.scrollUntilVisible(
          botonCerrarSesionPerfil,
          300.0,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(botonCerrarSesionPerfil, findsOneWidget);
      },
    );

    testWidgets(
      'ordena citas confirmadas del dia, destaca Proxima solo en la futura mas cercana, soporta error/reintento y pantallas pequenas',
      (tester) async {
        // Probamos en pantalla compacta (340 px) con texto ampliado para comprobar que no hay desbordamientos
        tester.view.physicalSize = const Size(340, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // En hoy (2026-11-15, hora actual 10:00 en Ecuador):
        // - disp-pasado (09:30-10:15): cita confirmada cuyo inicio ya paso -> NO debe marcarse como Proxima
        // - disp-hoy-tarde (14:00-15:00): cita confirmada futura mas lejana
        // - disp-hoy-proxima (11:00-12:00): cita confirmada futura mas cercana -> UNICA que lleva "Proxima"
        backend.filasDisponibilidad.addAll(<Map<String, dynamic>>[
          <String, dynamic>{
            'id_disponibilidad': 'disp-hoy-tarde',
            'id_profesional': 'prof-distinto-101',
            'fecha': '2026-11-15',
            'hora_inicio': '14:00',
            'hora_fin': '15:00',
            'estado': 'reservada',
          },
          <String, dynamic>{
            'id_disponibilidad': 'disp-hoy-proxima',
            'id_profesional': 'prof-distinto-101',
            'fecha': '2026-11-15',
            'hora_inicio': '11:00',
            'hora_fin': '12:00',
            'estado': 'reservada',
          },
        ]);

        backend.filasCitas
          ..clear()
          ..addAll(<Map<String, dynamic>>[
            <String, dynamic>{
              'id_cita': 'cita-hoy-pasada',
              'id_paciente': 'pac-distinto-101',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-pasado',
              'nombre_paciente': 'Lucia Andrade',
              'estado': 'confirmada',
              'fecha_solicitud': '2026-11-13T12:00:00Z',
            },
            <String, dynamic>{
              'id_cita': 'cita-hoy-tarde',
              'id_paciente': 'pac-distinto-202',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-hoy-tarde',
              'nombre_paciente': 'Mateo Salazar',
              'estado': 'confirmada',
              'fecha_solicitud': '2026-11-14T10:00:00Z',
            },
            <String, dynamic>{
              'id_cita': 'cita-hoy-proxima',
              'id_paciente': 'pac-distinto-101',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-hoy-proxima',
              'nombre_paciente': 'Juan Pérez',
              'estado': 'confirmada',
              'fecha_solicitud': '2026-11-14T11:00:00Z',
            },
          ]);

        // 1. Simulamos primero un fallo de carga para verificar el estado de error y el boton Reintentar
        backend.migracion10Aplicada = false;
        final servicio = backend.crearServicioProfesional('usr-prof-1');
        const perfilProfesional = PerfilUsuario(
          id: 'usr-prof-1',
          nombre: 'Sara',
          apellido: 'Altamirano',
          correo: 'sara@psicobloom.ec',
          rol: 'profesional',
          aprobacion: 'aprobado',
          cuentaActiva: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.2)),
              child: child!,
            ),
            home: PantallaInicioProfesional(
              perfilInicial: perfilProfesional,
              servicioCitas: servicio,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        expect(find.text('Hola, Sara 👋'), findsOneWidget);
        expect(
          find.byKey(const Key('avatarBienvenidaProfesional')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('inicialesBienvenidaProfesional')),
          findsOneWidget,
        );
        expect(find.text('SA'), findsOneWidget);
        expect(find.byIcon(Icons.favorite_border_rounded), findsNothing);
        expect(
          find.byKey(const Key('estadoErrorCitasInicioProfesional')),
          findsOneWidget,
        );
        expect(
          find.text('No tienes citas confirmadas para este día'),
          findsNothing,
        );

        // 2. Reactivamos el backend y pulsamos Reintentar
        backend.migracion10Aplicada = true;
        final botonReintentar = find.byKey(
          const Key('botonReintentarCitasInicioProfesional'),
        );
        await tester.ensureVisible(botonReintentar);
        await tester.pumpAndSettle();
        await tester.tap(botonReintentar);
        await tester.pumpAndSettle();

        expect(find.text('3 citas confirmadas'), findsOneWidget);
        expect(
          find.byKey(const Key('insigniaProximaCita_cita-hoy-proxima')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('insigniaProximaCita_cita-hoy-pasada')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('insigniaProximaCita_cita-hoy-tarde')),
          findsNothing,
        );
        expect(find.text('Atendida'), findsNothing);

        // Comprueba orden ascendente por hora (09:30–10:15 arriba de 11:00–12:00 y 11:00–12:00 arriba de 14:00–15:00)
        final posPasada = tester.getTopLeft(find.text('09:30–10:15')).dy;
        final posProxima = tester.getTopLeft(find.text('11:00–12:00')).dy;
        final posTarde = tester.getTopLeft(find.text('14:00–15:00')).dy;
        expect(posPasada, lessThan(posProxima));
        expect(posProxima, lessThan(posTarde));
      },
    );

    testWidgets(
      'calendario mensual navega entre meses y años, cubre meses de 28/29/30/31 días, actualiza citas por período y regresa con Hoy',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // Agregamos citas confirmadas en diciembre 2026 y enero 2027 para comprobar
        // cambio de mes y cambio de año con contadores reales.
        backend.filasDisponibilidad.addAll(<Map<String, dynamic>>[
          <String, dynamic>{
            'id_disponibilidad': 'disp-dic-2026',
            'id_profesional': 'prof-distinto-101',
            'fecha': '2026-12-10',
            'hora_inicio': '10:00',
            'hora_fin': '10:50',
            'estado': 'reservada',
          },
          <String, dynamic>{
            'id_disponibilidad': 'disp-ene-2027',
            'id_profesional': 'prof-distinto-101',
            'fecha': '2027-01-15',
            'hora_inicio': '15:00',
            'hora_fin': '15:50',
            'estado': 'reservada',
          },
        ]);
        backend.filasCitas.addAll(<Map<String, dynamic>>[
          <String, dynamic>{
            'id_cita': 'cita-dic-2026',
            'id_paciente': 'pac-distinto-101',
            'id_profesional': 'prof-distinto-101',
            'id_disponibilidad': 'disp-dic-2026',
            'nombre_paciente': 'Camila Rojas',
            'estado': 'confirmada',
            'fecha_solicitud': '2026-11-15T12:00:00Z',
          },
          <String, dynamic>{
            'id_cita': 'cita-ene-2027',
            'id_paciente': 'pac-distinto-202',
            'id_profesional': 'prof-distinto-101',
            'id_disponibilidad': 'disp-ene-2027',
            'nombre_paciente': 'Diego Paredes',
            'estado': 'confirmada',
            'fecha_solicitud': '2026-11-15T13:00:00Z',
          },
        ]);

        final servicio = backend.crearServicioProfesional('usr-prof-1');
        const perfilProfesional = PerfilUsuario(
          id: 'usr-prof-1',
          nombre: 'Elena',
          apellido: 'Viteri',
          correo: 'elena@psicobloom.ec',
          rol: 'profesional',
          aprobacion: 'aprobado',
          cuentaActiva: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioProfesional(
              perfilInicial: perfilProfesional,
              servicioCitas: servicio,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Mes actual (Noviembre 2026: 30 días) con columnas Lun..Dom y días de relleno
        expect(find.text('Tu calendario'), findsOneWidget);
        expect(find.text('Noviembre 2026'), findsOneWidget);
        for (final dia in const [
          'Lun',
          'Mar',
          'Mié',
          'Jue',
          'Vie',
          'Sáb',
          'Dom',
        ]) {
          expect(find.text(dia), findsOneWidget);
        }
        expect(
          find.byKey(const Key('selectorDiaInicioProfesional_2026-10-26')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('selectorDiaInicioProfesional_2026-11-30')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('selectorDiaInicioProfesional_2026-12-06')),
          findsOneWidget,
        );

        // 2. Avanza a Diciembre 2026 (31 días) y muestra automáticamente su cita confirmada
        await tester.tap(
          find.byKey(const Key('botonMesSiguienteInicioProfesional')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Diciembre 2026'), findsOneWidget);
        expect(
          find.byKey(const Key('selectorDiaInicioProfesional_2026-12-31')),
          findsOneWidget,
        );
        expect(find.text('Jueves, 10 de diciembre'), findsOneWidget);
        expect(find.text('1 cita confirmada'), findsOneWidget);
        expect(find.text('Camila Rojas'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('conteoConfirmadasDia_2026-12-10')),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );

        // 3. Avanza a Enero 2027 (cambio de año, 31 días) y muestra su cita confirmada
        await tester.tap(
          find.byKey(const Key('botonMesSiguienteInicioProfesional')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Enero 2027'), findsOneWidget);
        expect(
          find.byKey(const Key('selectorDiaInicioProfesional_2027-01-31')),
          findsOneWidget,
        );
        expect(find.text('Viernes, 15 de enero'), findsOneWidget);
        expect(find.text('Diego Paredes'), findsOneWidget);

        // 4. Avanza a Febrero 2027 (28 días) y comprueba que no existe 29 de febrero
        await tester.tap(
          find.byKey(const Key('botonMesSiguienteInicioProfesional')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Febrero 2027'), findsOneWidget);
        expect(
          find.byKey(const Key('selectorDiaInicioProfesional_2027-02-28')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('selectorDiaInicioProfesional_2027-02-29')),
          findsNothing,
        );

        // 5. Avanza 12 meses hasta Febrero 2028 (año bisiesto: 29 días)
        for (var i = 0; i < 12; i++) {
          await tester.tap(
            find.byKey(const Key('botonMesSiguienteInicioProfesional')),
          );
          await tester.pumpAndSettle();
        }
        expect(find.text('Febrero 2028'), findsOneWidget);
        expect(
          find.byKey(const Key('selectorDiaInicioProfesional_2028-02-29')),
          findsOneWidget,
        );

        // 6. Botón "Hoy" regresa a Noviembre 2026 y selecciona Domingo 15
        await tester.tap(find.byKey(const Key('botonHoyInicioProfesional')));
        await tester.pumpAndSettle();

        expect(find.text('Noviembre 2026'), findsOneWidget);
        expect(find.text('Hoy · Domingo 15'), findsOneWidget);

        // 7. Seleccionar un día atenuado del mes anterior (31 oct 2026) navega a Octubre 2026
        await tester.tap(
          find.byKey(const Key('selectorDiaInicioProfesional_2026-10-31')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Octubre 2026'), findsOneWidget);
        expect(find.text('Sábado, 31 de octubre'), findsOneWidget);
      },
    );

    testWidgets(
      'muestra bandera de Ecuador, buscador, panel modal de filtros con chips removibles e ilustraciones amigables en estados vacios',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final servicio = backend.crearServicioProfesional('usr-prof-1');

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaCitasProfesional(servicio: servicio),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Cabecera con bandera de Ecuador y sin boton manual de recarga
        expect(find.text('Solicitudes de citas'), findsOneWidget);
        expect(
          find.byKey(const Key('iconoBanderaEcuadorSolicitudes')),
          findsOneWidget,
        );
        expect(
          find.text('Horario de Ecuador (América/Guayaquil)'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonActualizarSolicitudesProfesional')),
          findsNothing,
        );

        // 2. En Confirmadas y Rechazadas (0 citas) muestra ilustraciones diferenciadas
        await tester.tap(
          find.byKey(const Key('filtroCitasProfesional_confirmada')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ilustracionConfirmadasVacio')),
          findsOneWidget,
        );
        expect(find.text('Sin sesiones confirmadas aún'), findsOneWidget);

        final pestanaRechazadas = find.byKey(
          const Key('filtroCitasProfesional_rechazada'),
        );
        await tester.ensureVisible(pestanaRechazadas);
        await tester.pumpAndSettle();
        await tester.tap(pestanaRechazadas);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ilustracionRechazadasVacio')),
          findsOneWidget,
        );
        expect(find.text('Sin solicitudes rechazadas'), findsOneWidget);

        // Regresamos a Pendientes (3 citas: primero activas cita-1 y cita-2, y al final cita-pasada como Vencida)
        final pestanaPendientes = find.byKey(
          const Key('filtroCitasProfesional_pendiente'),
        );
        await tester.ensureVisible(pestanaPendientes);
        await tester.pumpAndSettle();
        await tester.tap(pestanaPendientes);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-2')),
          findsOneWidget,
        );

        // 3. Busqueda por fecha filtra en vivo y muestra conteo de resultados
        await tester.enterText(
          find.byKey(const Key('campoBusquedaSolicitudesProfesional')),
          '17 nov',
        );
        await tester.pumpAndSettle();
        expect(find.text('Mostrando 1 resultado'), findsOneWidget);
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-2')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-1')),
          findsNothing,
        );

        // Limpia texto de busqueda desde el icono X
        await tester.tap(
          find.byKey(const Key('botonLimpiarBusquedaSolicitudes')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-1')),
          findsOneWidget,
        );

        // 4. Abre panel modal de filtros y selecciona Modalidad Híbrida + Duración 60 min
        await tester.tap(find.byKey(const Key('botonAbrirFiltrosSolicitudes')));
        await tester.pumpAndSettle();
        expect(find.text('Filtrar solicitudes'), findsOneWidget);
        expect(find.text('Limpiar todo'), findsOneWidget);

        await tester.tap(find.byKey(const Key('opcionModalModalidad_Híbrida')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('opcionModalDuracion_60')));
        await tester.pump();
        expect(find.text('Aplicar filtros (2)'), findsOneWidget);

        await tester.tap(find.byKey(const Key('botonAplicarFiltrosModal')));
        await tester.pumpAndSettle();

        // Muestra insignia "2", chips removibles y 1 resultado (cita-2 de 60 min)
        expect(
          find.byKey(const Key('insigniaCantidadFiltrosSolicitudes')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('chipFiltroActivo_modalidad')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('chipFiltroActivo_duracion')),
          findsOneWidget,
        );
        expect(find.text('Mostrando 1 resultado'), findsOneWidget);
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-2')),
          findsOneWidget,
        );

        // 5. Si filtramos por Modalidad Virtual (ninguna cita coincide), muestra ilustracion de filtros sin resultados y boton Borrar filtros
        await tester.tap(find.byKey(const Key('botonAbrirFiltrosSolicitudes')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('opcionModalModalidad_Virtual')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('botonAplicarFiltrosModal')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('ilustracionSinResultadosFiltros')),
          findsOneWidget,
        );
        expect(find.text('Sin resultados para estos filtros'), findsOneWidget);
        expect(
          find.text(
            'Intenta cambiar la modalidad o el rango de fecha para encontrar lo que buscas.',
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('botonBorrarFiltrosSolicitudes')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('contenedorChipsFiltrosActivos')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-1')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'pagina de 3 en 3 con botones circulares numerados (1, 2, 3), prioriza solicitudes activas antes de vencidas y muestra ilustracion de Pendientes vacio',
      (tester) async {
        tester.view.physicalSize = const Size(430, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // Agregamos 4 solicitudes futuras adicionales para tener 7 pendientes en total (3 paginas: 3 + 3 + 1)
        for (var i = 3; i <= 6; i++) {
          final idDisp = 'disp-extra-$i';
          backend.filasDisponibilidad.add(<String, dynamic>{
            'id_disponibilidad': idDisp,
            'id_profesional': 'prof-distinto-101',
            'fecha': '2026-11-${16 + i}',
            'hora_inicio': '10:00',
            'hora_fin': '11:00',
            'estado': 'reservada',
          });
          backend.filasCitas.add(<String, dynamic>{
            'id_cita': 'cita-extra-$i',
            'id_paciente': 'pac-distinto-202',
            'id_profesional': 'prof-distinto-101',
            'id_disponibilidad': idDisp,
            'nombre_paciente': 'Paciente Pagina $i',
            'estado': 'pendiente',
            'fecha_solicitud': '2026-11-14T15:00:00Z',
          });
        }

        final servicio = backend.crearServicioProfesional('usr-prof-1');
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaCitasProfesional(servicio: servicio),
          ),
        );
        await tester.pumpAndSettle();

        // Pagina 1 muestra exactamente las 3 primeras activas y los botones circulares 1, 2 y 3
        expect(
          find.byKey(const Key('barraPaginacionSolicitudes')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonPaginaSolicitudes_1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonPaginaSolicitudes_2')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonPaginaSolicitudes_3')),
          findsOneWidget,
        );
        expect(find.text('Página 1 de 3 · Citas 1–3 de 7'), findsOneWidget);
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-2')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-extra-3')),
          findsOneWidget,
        );
        // La solicitud vencida (cita-pasada) NO ensucia la primera pagina
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-pasada')),
          findsNothing,
        );

        // Clic en el circulo "2": desplaza al segundo grupo (citas 4-6)
        final botonPagina2 = find.byKey(const Key('botonPaginaSolicitudes_2'));
        await tester.ensureVisible(botonPagina2);
        await tester.pumpAndSettle();
        await tester.tap(botonPagina2);
        await tester.pumpAndSettle();

        expect(find.text('Página 2 de 3 · Citas 4–6 de 7'), findsOneWidget);
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-extra-4')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-extra-6')),
          findsOneWidget,
        );

        // Clic en el circulo "3": muestra la 7ma cita (la solicitud vencida etiquetada como "Vencida")
        final botonPagina3 = find.byKey(const Key('botonPaginaSolicitudes_3'));
        await tester.ensureVisible(botonPagina3);
        await tester.pumpAndSettle();
        await tester.tap(botonPagina3);
        await tester.pumpAndSettle();

        expect(find.text('Página 3 de 3 · Citas 7–7 de 7'), findsOneWidget);
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-pasada')),
          findsOneWidget,
        );
        expect(find.text('Vencida'), findsOneWidget);

        // Si no hay solicitudes pendientes, muestra la ilustracion propia de Pendientes al dia
        backend.filasCitas.clear();
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaCitasProfesional(
              key: const ValueKey<String>('bandeja-vacia'),
              servicio: servicio,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ilustracionSolicitudesAlDia')),
          findsOneWidget,
        );
        expect(find.text('Todo al día por aquí'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'muestra icono intuitivo de historial y boton Eliminar solo en citas vencidas, canceladas o atendidas, ocultandolo mientras la cita esta en curso o futura',
      (tester) async {
        tester.view.physicalSize = const Size(430, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // Hora de referencia: 2026-11-15 10:00 en Ecuador (15:00 UTC)
        backend.filasDisponibilidad
          ..clear()
          ..addAll(<Map<String, dynamic>>[
            // 1. Pendiente futura -> NO debe mostrar Eliminar
            <String, dynamic>{
              'id_disponibilidad': 'disp-pend-futura',
              'id_profesional': 'prof-distinto-101',
              'fecha': '2026-11-16',
              'hora_inicio': '09:00',
              'hora_fin': '10:00',
              'estado': 'reservada',
            },
            // 2. Pendiente vencida sin confirmar -> SI debe mostrar Eliminar
            <String, dynamic>{
              'id_disponibilidad': 'disp-pend-vencida',
              'id_profesional': 'prof-distinto-101',
              'fecha': '2026-11-14',
              'hora_inicio': '11:00',
              'hora_fin': '12:00',
              'estado': 'reservada',
            },
            // 3. Confirmada EN CURSO (09:30 a 10:30, ahora 10:00) -> NO debe mostrar Eliminar
            <String, dynamic>{
              'id_disponibilidad': 'disp-conf-encurso',
              'id_profesional': 'prof-distinto-101',
              'fecha': '2026-11-15',
              'hora_inicio': '09:30',
              'hora_fin': '10:30',
              'estado': 'reservada',
            },
            // 4. Confirmada YA ATENDIDA (08:00 a 09:00, ahora 10:00) -> SI debe mostrar Eliminar
            <String, dynamic>{
              'id_disponibilidad': 'disp-conf-atendida',
              'id_profesional': 'prof-distinto-101',
              'fecha': '2026-11-15',
              'hora_inicio': '08:00',
              'hora_fin': '09:00',
              'estado': 'reservada',
            },
            // 5. Cancelada -> SI debe mostrar Eliminar
            <String, dynamic>{
              'id_disponibilidad': 'disp-cancelada',
              'id_profesional': 'prof-distinto-101',
              'fecha': '2026-11-17',
              'hora_inicio': '15:00',
              'hora_fin': '16:00',
              'estado': 'disponible',
            },
          ]);

        backend.filasCitas
          ..clear()
          ..addAll(<Map<String, dynamic>>[
            <String, dynamic>{
              'id_cita': 'cita-pend-futura',
              'id_paciente': 'pac-distinto-101',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-pend-futura',
              'nombre_paciente': 'Lucia Andrade',
              'estado': 'pendiente',
            },
            <String, dynamic>{
              'id_cita': 'cita-pend-vencida',
              'id_paciente': 'pac-distinto-202',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-pend-vencida',
              'nombre_paciente': 'John Chimbolema',
              'estado': 'pendiente',
            },
            <String, dynamic>{
              'id_cita': 'cita-conf-encurso',
              'id_paciente': 'pac-distinto-101',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-conf-encurso',
              'nombre_paciente': 'Paciente En Curso',
              'estado': 'confirmada',
            },
            <String, dynamic>{
              'id_cita': 'cita-conf-atendida',
              'id_paciente': 'pac-distinto-202',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-conf-atendida',
              'nombre_paciente': 'Paciente Atendido',
              'estado': 'confirmada',
            },
            <String, dynamic>{
              'id_cita': 'cita-cancelada',
              'id_paciente': 'pac-distinto-101',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-cancelada',
              'nombre_paciente': 'Paciente Cancelado',
              'estado': 'cancelada',
            },
          ]);

        final servicio = backend.crearServicioProfesional('usr-prof-1');
        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaCitasProfesional(servicio: servicio),
          ),
        );
        await tester.pumpAndSettle();

        // Icono antiguo de pluma/pergamino ya no existe; se usa Icons.history_rounded
        expect(find.byIcon(Icons.history_edu_outlined), findsNothing);
        expect(find.byIcon(Icons.history_rounded), findsWidgets);

        // En Pendientes: futura NO tiene Eliminar; vencida SI tiene Eliminar alineado a la derecha
        expect(
          find.byKey(
            const Key('botonEliminarCitaProfesional_cita-pend-futura'),
          ),
          findsNothing,
        );
        final botonEliminarVencida = find.byKey(
          const Key('botonEliminarCitaProfesional_cita-pend-vencida'),
        );
        expect(botonEliminarVencida, findsOneWidget);
        final xHistorial = tester
            .getTopLeft(
              find.byKey(const Key('gestionCancelacion_cita-pend-vencida')),
            )
            .dx;
        final xEliminar = tester.getTopLeft(botonEliminarVencida).dx;
        expect(xEliminar, greaterThan(xHistorial));

        // Elimina la solicitud vencida -> confirma en dialogo -> muestra aviso limpio sin Deshacer que desaparece solo en pocos segundos
        await tester.ensureVisible(botonEliminarVencida);
        await tester.pumpAndSettle();
        await tester.tap(botonEliminarVencida);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('dialogoConfirmarEliminarCitaProfesional')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('botonConfirmarEliminarCitaProfesional')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-pend-vencida')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('avisoCitaEliminadaLista')),
          findsOneWidget,
        );
        expect(find.text('Deshacer'), findsNothing);

        // Pasados ~2.4s el aviso desaparece automaticamente sin quedarse fijo
        await tester.pump(const Duration(milliseconds: 2500));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('avisoCitaEliminadaLista')), findsNothing);

        // En Confirmadas: la cita EN CURSO NO muestra Eliminar; la cita ATENDIDA SI muestra Eliminar
        await tester.tap(
          find.byKey(const Key('filtroCitasProfesional_confirmada')),
        );
        await tester.pumpAndSettle();
        expect(find.text('En curso ahora'), findsOneWidget);
        expect(find.text('Atendida'), findsOneWidget);
        expect(
          find.byKey(
            const Key('botonEliminarCitaProfesional_cita-conf-encurso'),
          ),
          findsNothing,
        );
        expect(
          find.byKey(
            const Key('botonEliminarCitaProfesional_cita-conf-atendida'),
          ),
          findsOneWidget,
        );

        // En Canceladas: SI muestra Eliminar y al eliminar permanece oculta tras recargar
        final pestanaCanceladas = find.byKey(
          const Key('filtroCitasProfesional_cancelada'),
        );
        await tester.ensureVisible(pestanaCanceladas);
        await tester.pumpAndSettle();
        await tester.tap(pestanaCanceladas);
        await tester.pumpAndSettle();

        final botonEliminarCancelada = find.byKey(
          const Key('botonEliminarCitaProfesional_cita-cancelada'),
        );
        expect(botonEliminarCancelada, findsOneWidget);
        await tester.tap(botonEliminarCancelada);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('botonConfirmarEliminarCitaProfesional')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-cancelada')),
          findsNothing,
        );
        // Tambien permite descartar el aviso deslizando horizontalmente
        await tester.drag(
          find.byKey(const Key('avisoCitaEliminadaLista')),
          const Offset(360, 0),
        );
        await tester.pump(const Duration(milliseconds: 2500));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('avisoCitaEliminadaLista')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'muestra fotografia real del paciente en Solicitudes e Inicio profesional y conserva iniciales si no tiene foto',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        const urlFotoPaciente =
            'https://res.cloudinary.com/demo/image/upload/v1/psicobloom/pacientes/pac-101_foto.jpg';

        // Verificacion unitaria del modelo CitaProfesional.desdeMapa
        final citaConFoto = CitaProfesional.desdeMapa(const <String, dynamic>{
          'id_cita': 'cita-modelo-1',
          'id_paciente': 'pac-1',
          'id_profesional': 'prof-1',
          'id_disponibilidad': 'disp-1',
          'nombre_paciente': 'Lucia Andrade',
          'foto_paciente_url': urlFotoPaciente,
          'modalidad_profesional': 'Virtual',
          'fecha': '2026-11-15',
          'hora_inicio': '11:00',
          'hora_fin': '12:00',
          'estado': 'confirmada',
        });
        expect(citaConFoto.tieneFotoPaciente, isTrue);
        expect(citaConFoto.fotoPacienteUrl, equals(urlFotoPaciente));

        final citaSinFoto = CitaProfesional.desdeMapa(const <String, dynamic>{
          'id_cita': 'cita-modelo-2',
          'id_paciente': 'pac-2',
          'id_profesional': 'prof-1',
          'id_disponibilidad': 'disp-2',
          'nombre_paciente': 'Mateo Salazar',
          'foto_paciente_url': null,
          'modalidad_profesional': 'Presencial',
          'fecha': '2026-11-15',
          'hora_inicio': '14:00',
          'hora_fin': '15:00',
          'estado': 'pendiente',
        });
        expect(citaSinFoto.tieneFotoPaciente, isFalse);
        expect(citaSinFoto.fotoPacienteUrl, isNull);

        // Preparamos citas en todos los estados (pendiente, confirmada hoy, rechazada, cancelada)
        backend.filasDisponibilidad.addAll(<Map<String, dynamic>>[
          <String, dynamic>{
            'id_disponibilidad': 'disp-hoy-conf-foto',
            'id_profesional': 'prof-distinto-101',
            'fecha': '2026-11-15',
            'hora_inicio': '11:00',
            'hora_fin': '12:00',
            'estado': 'reservada',
          },
          <String, dynamic>{
            'id_disponibilidad': 'disp-rech-foto',
            'id_profesional': 'prof-distinto-101',
            'fecha': '2026-11-18',
            'hora_inicio': '10:00',
            'hora_fin': '11:00',
            'estado': 'disponible',
          },
          <String, dynamic>{
            'id_disponibilidad': 'disp-canc-foto',
            'id_profesional': 'prof-distinto-101',
            'fecha': '2026-11-19',
            'hora_inicio': '10:00',
            'hora_fin': '11:00',
            'estado': 'disponible',
          },
        ]);

        backend.filasCitas
          ..clear()
          ..addAll(<Map<String, dynamic>>[
            <String, dynamic>{
              'id_cita': 'cita-pend-foto',
              'id_paciente': 'pac-distinto-101',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-1',
              'nombre_paciente': 'Lucia Andrade',
              'foto_paciente_url': urlFotoPaciente,
              'estado': 'pendiente',
              'fecha_solicitud': '2026-11-15T12:00:00Z',
            },
            <String, dynamic>{
              'id_cita': 'cita-pend-sin-foto',
              'id_paciente': 'pac-distinto-202',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-2',
              'nombre_paciente': 'Mateo Salazar',
              'foto_paciente_url': null,
              'estado': 'pendiente',
              'fecha_solicitud': '2026-11-15T12:30:00Z',
            },
            <String, dynamic>{
              'id_cita': 'cita-conf-foto',
              'id_paciente': 'pac-distinto-101',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-hoy-conf-foto',
              'nombre_paciente': 'Lucia Andrade',
              'foto_paciente_url': urlFotoPaciente,
              'estado': 'confirmada',
              'fecha_solicitud': '2026-11-15T11:00:00Z',
            },
            <String, dynamic>{
              'id_cita': 'cita-rech-foto',
              'id_paciente': 'pac-distinto-101',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-rech-foto',
              'nombre_paciente': 'Lucia Andrade',
              'foto_paciente_url': urlFotoPaciente,
              'estado': 'rechazada',
              'fecha_solicitud': '2026-11-15T10:00:00Z',
            },
            <String, dynamic>{
              'id_cita': 'cita-canc-foto',
              'id_paciente': 'pac-distinto-101',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-canc-foto',
              'nombre_paciente': 'Lucia Andrade',
              'foto_paciente_url': urlFotoPaciente,
              'estado': 'cancelada',
              'fecha_solicitud': '2026-11-15T09:00:00Z',
            },
          ]);

        final servicio = backend.crearServicioProfesional('usr-prof-1');
        const perfilProfesional = PerfilUsuario(
          id: 'usr-prof-1',
          nombre: 'Elena',
          apellido: 'Viteri',
          correo: 'elena@psicobloom.ec',
          rol: 'profesional',
          aprobacion: 'aprobado',
          cuentaActiva: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioProfesional(
              perfilInicial: perfilProfesional,
              servicioCitas: servicio,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. En Inicio profesional (citas confirmadas de hoy) muestra la fotografia real del paciente
        final claveFotoInicio = const ValueKey(
          'fotoPacienteInicio_cita-conf-foto_$urlFotoPaciente',
        );
        expect(find.byKey(claveFotoInicio), findsOneWidget);
        expect(
          tester.widget<Image>(find.byKey(claveFotoInicio)).fit,
          BoxFit.cover,
        );

        // 2. Ir a Solicitudes -> Pendientes: muestra foto real en cita-pend-foto e iniciales MS en cita-pend-sin-foto
        await tester.tap(
          find.byKey(const Key('pestanaProfesional_solicitudes')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(
            const ValueKey('fotoPacienteCita_cita-pend-foto_$urlFotoPaciente'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('avatarPacienteCita_cita-pend-sin-foto')),
            matching: find.text('MS'),
          ),
          findsOneWidget,
        );

        // 3. Confirmadas, Rechazadas y Canceladas tambien muestran la foto real
        await tester.tap(
          find.byKey(const Key('filtroCitasProfesional_confirmada')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(
            const ValueKey('fotoPacienteCita_cita-conf-foto_$urlFotoPaciente'),
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('filtroCitasProfesional_rechazada')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(
            const ValueKey('fotoPacienteCita_cita-rech-foto_$urlFotoPaciente'),
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('filtroCitasProfesional_cancelada')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(
            const ValueKey('fotoPacienteCita_cita-canc-foto_$urlFotoPaciente'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'calendario mensual distingue citas confirmadas y pendientes sin contar horarios libres, y sincroniza Agenda al cambiar de pestaña',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // Fecha controlada: 2026-11-15 (hoy en backend simulado).
        // Agregamos 1 cita confirmada y 2 citas pendientes el 2026-11-16,
        // mas un horario disponible sin cita ese mismo dia (NO debe contarse como cita).
        backend.filasDisponibilidad.addAll(<Map<String, dynamic>>[
          <String, dynamic>{
            'id_disponibilidad': 'disp-16-conf',
            'id_profesional': 'prof-distinto-101',
            'fecha': '2026-11-16',
            'hora_inicio': '11:00',
            'hora_fin': '12:00',
            'estado': 'reservada',
          },
          <String, dynamic>{
            'id_disponibilidad': 'disp-16-pend-2',
            'id_profesional': 'prof-distinto-101',
            'fecha': '2026-11-16',
            'hora_inicio': '15:00',
            'hora_fin': '16:00',
            'estado': 'reservada',
          },
          <String, dynamic>{
            'id_disponibilidad': 'disp-16-libre',
            'id_profesional': 'prof-distinto-101',
            'fecha': '2026-11-16',
            'hora_inicio': '17:00',
            'hora_fin': '18:00',
            'estado': 'disponible',
          },
        ]);

        backend.filasCitas
          ..clear()
          ..addAll(<Map<String, dynamic>>[
            <String, dynamic>{
              'id_cita': 'cita-16-conf',
              'id_paciente': 'pac-distinto-101',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-16-conf',
              'nombre_paciente': 'Lucia Andrade',
              'estado': 'confirmada',
              'fecha_solicitud': '2026-11-14T10:00:00Z',
            },
            <String, dynamic>{
              'id_cita': 'cita-16-pend-1',
              'id_paciente': 'pac-distinto-202',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-1',
              'nombre_paciente': 'Mateo Salazar',
              'estado': 'pendiente',
              'fecha_solicitud': '2026-11-14T11:00:00Z',
            },
            <String, dynamic>{
              'id_cita': 'cita-16-pend-2',
              'id_paciente': 'pac-distinto-101',
              'id_profesional': 'prof-distinto-101',
              'id_disponibilidad': 'disp-16-pend-2',
              'nombre_paciente': 'Camila Rojas',
              'estado': 'pendiente',
              'fecha_solicitud': '2026-11-14T12:00:00Z',
            },
          ]);

        var llamadasListarAgenda = 0;
        final servicioDisp = ServicioDisponibilidadProfesional(
          lectorUsuarioActualId: () => 'usr-prof-1',
          proveedorAhoraUtc: () => DateTime.utc(2026, 11, 15, 15, 0),
          ejecutorRpc: (nombreFuncion, [parametros]) async {
            if (nombreFuncion == 'listar_disponibilidad_profesional_propia') {
              llamadasListarAgenda++;
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_disponibilidad': 'disp-16-libre',
                  'id_profesional': 'prof-distinto-101',
                  'fecha': '2026-11-16',
                  'hora_inicio': '17:00',
                  'hora_fin': '18:00',
                  'estado': 'disponible',
                  'tiene_cita_vinculada': false,
                },
              ];
            }
            if (nombreFuncion ==
                'listar_dias_no_laborables_profesional_propios') {
              return const <Map<String, dynamic>>[];
            }
            return const <Map<String, dynamic>>[];
          },
        );

        final servicio = backend.crearServicioProfesional('usr-prof-1');
        const perfilProfesional = PerfilUsuario(
          id: 'usr-prof-1',
          nombre: 'Elena',
          apellido: 'Viteri',
          correo: 'elena@psicobloom.ec',
          rol: 'profesional',
          aprobacion: 'aprobado',
          cuentaActiva: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaInicioProfesional(
              perfilInicial: perfilProfesional,
              servicioCitas: servicio,
              servicioDisponibilidad: servicioDisp,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. En el calendario mensual, el 2026-11-16 muestra 1 confirmada y 2 pendientes
        //    (el horario libre disp-16-libre NO se cuenta como cita).
        expect(
          find.descendant(
            of: find.byKey(const Key('conteoConfirmadasDia_2026-11-16')),
            matching: find.text('1'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('conteoPendientesDia_2026-11-16')),
            matching: find.text('2'),
          ),
          findsOneWidget,
        );

        // 2. Seleccionar el 2026-11-16 muestra ambas insignias (1 cita confirmada y 2 pendientes)
        await tester.tap(
          find.byKey(const Key('selectorDiaInicioProfesional_2026-11-16')),
        );
        await tester.pumpAndSettle();
        expect(find.text('1 cita confirmada'), findsOneWidget);
        expect(find.text('2 pendientes'), findsOneWidget);

        // 3. Al cambiar a la pestaña Agenda, recarga horarios desde el servicio (sincronizacion)
        await tester.tap(find.byKey(const Key('pestanaProfesional_agenda')));
        await tester.pumpAndSettle();
        expect(llamadasListarAgenda, greaterThanOrEqualTo(1));
      },
    );
  });

  group('Etapa 3 Confirmar atencion realizada (profesional)', () {
    testWidgets(
      'Finalizacion correcta desde widget: muestra boton solo en confirmada concluida, pide confirmacion, invoca finalizar_cita_profesional y muestra Atencion realizada',
      (tester) async {
        // 2026-11-16 15:00 UTC = 10:00 America/Guayaquil
        final referenciaUtc = DateTime.utc(2026, 11, 16, 15, 0);
        String estadoCitaConcluida = 'confirmada';
        final llamadasRpc = <Map<String, dynamic>>[];

        final servicio = ServicioCitasProfesional(
          lectorUsuarioActualId: () => 'usr-prof-1',
          proveedorAhoraUtc: () => referenciaUtc,
          ejecutorRpc: (nombre, [parametros]) async {
            if (nombre == 'listar_citas_profesional_propias') {
              return <Map<String, dynamic>>[
                <String, dynamic>{
                  'id_cita': 'cita-concluida-1',
                  'id_paciente': 'pac-1',
                  'id_profesional': 'prof-1',
                  'id_disponibilidad': 'disp-1',
                  'nombre_paciente': 'Camila Rojas',
                  'modalidad_profesional': 'Presencial',
                  'fecha': '2026-11-16',
                  'hora_inicio': '08:00:00',
                  'hora_fin': '09:00:00',
                  'estado': estadoCitaConcluida,
                  'estado_disponibilidad': 'reservada',
                },
                <String, dynamic>{
                  'id_cita': 'cita-futura-1',
                  'id_paciente': 'pac-2',
                  'id_profesional': 'prof-1',
                  'id_disponibilidad': 'disp-2',
                  'nombre_paciente': 'Luis Mera',
                  'modalidad_profesional': 'Virtual',
                  'fecha': '2026-11-18',
                  'hora_inicio': '11:00:00',
                  'hora_fin': '12:00:00',
                  'estado': 'confirmada',
                  'estado_disponibilidad': 'reservada',
                },
              ];
            }
            if (nombre == 'finalizar_cita_profesional') {
              llamadasRpc.add(<String, dynamic>{
                'nombre': nombre,
                'parametros': parametros,
              });
              estadoCitaConcluida = 'finalizada';
              return <String, dynamic>{
                'id_cita': 'cita-concluida-1',
                'estado': 'finalizada',
                'finalizada_en': '2026-11-16T15:00:00Z',
                'finalizada_por': 'usr-prof-1',
                'ya_finalizada': false,
              };
            }
            return const <dynamic>[];
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaCitasProfesional(servicio: servicio),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('filtroCitasProfesional_confirmada')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('botonAtencionRealizada_cita-concluida-1')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('botonAtencionRealizada_cita-futura-1')),
          findsNothing,
        );

        await tester.ensureVisible(
          find.byKey(const Key('botonAtencionRealizada_cita-concluida-1')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('botonAtencionRealizada_cita-concluida-1')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dialogoConfirmarAtencionRealizada')),
          findsOneWidget,
        );
        expect(find.text('¿La atención se realizó?'), findsOneWidget);
        expect(
          find.text(
            'Confirma que atendiste esta cita. Después, el paciente podrá calificar su atención.',
          ),
          findsOneWidget,
        );
        expect(find.text('Volver'), findsOneWidget);
        expect(find.text('Confirmar atención'), findsOneWidget);

        await tester.tap(find.byKey(const Key('botonConfirmarAtencion')));
        await tester.pumpAndSettle();

        expect(llamadasRpc, hasLength(1));
        expect(
          llamadasRpc.first['parametros'],
          equals(<String, dynamic>{'p_id_cita': 'cita-concluida-1'}),
        );

        await tester.ensureVisible(
          find.byKey(const Key('filtroCitasProfesional_finalizada')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('filtroCitasProfesional_finalizada')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-concluida-1')),
          findsOneWidget,
        );
        expect(find.text('Atención realizada'), findsOneWidget);
        expect(
          find.byKey(const Key('botonAtencionRealizada_cita-concluida-1')),
          findsNothing,
        );
        expect(find.text('Cancelar o ver historial'), findsNothing);
        expect(find.text('Ver historial de la reserva'), findsOneWidget);
      },
    );

    test('Error del servidor conserva estado confirmada y permite reintentar; doble pulsacion bloquea envios repetidos', () async {
      final referenciaUtc = DateTime.utc(2026, 11, 16, 15, 0);
      final completerRpc = Completer<dynamic>();
      var intentosRpc = 0;
      var debeFallar = true;
      var estadoServidor = 'confirmada';

      final servicio = ServicioCitasProfesional(
        lectorUsuarioActualId: () => 'usr-prof-1',
        proveedorAhoraUtc: () => referenciaUtc,
        ejecutorRpc: (nombre, [parametros]) async {
          if (nombre == 'listar_citas_profesional_propias') {
            return <Map<String, dynamic>>[
              <String, dynamic>{
                'id_cita': 'cita-1',
                'id_paciente': 'pac-1',
                'id_profesional': 'prof-1',
                'id_disponibilidad': 'disp-1',
                'nombre_paciente': 'Camila Rojas',
                'modalidad_profesional': 'Presencial',
                'fecha': '2026-11-16',
                'hora_inicio': '08:00:00',
                'hora_fin': '09:00:00',
                'estado': estadoServidor,
              },
            ];
          }
          if (nombre == 'finalizar_cita_profesional') {
            intentosRpc++;
            if (debeFallar) {
              throw const PostgrestException(
                message: 'Error temporal de red',
                code: '500',
              );
            }
            return completerRpc.future;
          }
          return const <dynamic>[];
        },
      );

      final controlador = ControladorCitasProfesional(servicio: servicio);
      await controlador.cargarCitasPropias();

      // 1. Error conserva estado anterior ('confirmada')
      final primerIntento = await controlador.finalizarCita('cita-1');
      expect(primerIntento, isFalse);
      expect(controlador.citas.single.esConfirmada, isTrue);
      expect(controlador.mensajeErrorOperacion, isNotNull);

      // 2. Reintento exitoso con bloqueo contra doble pulsacion
      debeFallar = false;
      final futuroA = controlador.finalizarCita('cita-1');
      final futuroB = controlador.finalizarCita('cita-1');
      expect(controlador.estaProcesandoRespuesta, isTrue);
      expect(await futuroB, isFalse);
      expect(intentosRpc, equals(2));

      estadoServidor = 'finalizada';
      completerRpc.complete(<String, dynamic>{
        'id_cita': 'cita-1',
        'estado': 'finalizada',
        'finalizada_en': '2026-11-16T15:05:00Z',
        'finalizada_por': 'usr-prof-1',
        'ya_finalizada': false,
      });

      expect(await futuroA, isTrue);
      expect(controlador.citas.single.esFinalizada, isTrue);
      expect(controlador.totalFinalizadas, equals(1));
    });

    test('Rechaza cita futura del servidor y estados no permitidos sin alterar estado', () async {
      final referenciaUtc = DateTime.utc(2026, 11, 16, 15, 0);
      final servicio = ServicioCitasProfesional(
        lectorUsuarioActualId: () => 'usr-prof-1',
        proveedorAhoraUtc: () => referenciaUtc,
        ejecutorRpc: (nombre, [parametros]) async {
          if (nombre == 'listar_citas_profesional_propias') {
            return <Map<String, dynamic>>[
              <String, dynamic>{
                'id_cita': 'cita-futura',
                'id_paciente': 'pac-1',
                'id_profesional': 'prof-1',
                'id_disponibilidad': 'disp-1',
                'nombre_paciente': 'Camila',
                'modalidad_profesional': 'Presencial',
                'fecha': '2026-11-20',
                'hora_inicio': '10:00:00',
                'hora_fin': '11:00:00',
                'estado': 'confirmada',
              },
              <String, dynamic>{
                'id_cita': 'cita-pendiente',
                'id_paciente': 'pac-2',
                'id_profesional': 'prof-1',
                'id_disponibilidad': 'disp-2',
                'nombre_paciente': 'Luis',
                'modalidad_profesional': 'Virtual',
                'fecha': '2026-11-15',
                'hora_inicio': '10:00:00',
                'hora_fin': '11:00:00',
                'estado': 'pendiente',
              },
            ];
          }
          if (nombre == 'finalizar_cita_profesional') {
            throw const PostgrestException(
              message: 'Solo puedes finalizar una cita cuando su horario haya concluido.',
              code: '22023',
            );
          }
          return const <dynamic>[];
        },
      );

      final controlador = ControladorCitasProfesional(servicio: servicio);
      await controlador.cargarCitasPropias();

      expect(controlador.puedeConfirmarAtencion(controlador.citas[0]), isFalse);
      expect(controlador.puedeConfirmarAtencion(controlador.citas[1]), isFalse);

      final resFutura = await controlador.finalizarCita('cita-futura');
      expect(resFutura, isFalse);
      final citaFutura = controlador.citas.firstWhere(
        (c) => c.idCita == 'cita-futura',
      );
      expect(citaFutura.esConfirmada, isTrue);

      final resPendiente = await controlador.finalizarCita('cita-pendiente');
      expect(resPendiente, isFalse);
      final citaPendiente = controlador.citas.firstWhere(
        (c) => c.idCita == 'cita-pendiente',
      );
      expect(citaPendiente.esPendiente, isTrue);
    });

    testWidgets(
      'Ocultar cita finalizada cambia textos a Ocultar de mi lista, no modifica Citas y conserva historial y elegibilidad del paciente',
      (tester) async {
        final referenciaUtc = DateTime.utc(2026, 11, 16, 15, 0);
        final citasOcultas = <String>{};
        final citasPersistidas = <Map<String, dynamic>>[
          <String, dynamic>{
            'id_cita': 'cita-fin-ocultar',
            'id_paciente': 'pac-1',
            'id_profesional': 'prof-1',
            'id_disponibilidad': 'disp-1',
            'nombre_paciente': 'Camila Rojas',
            'modalidad_profesional': 'Presencial',
            'fecha': '2026-11-15',
            'hora_inicio': '09:00:00',
            'hora_fin': '10:00:00',
            'estado': 'finalizada',
            'estado_disponibilidad': 'reservada',
          },
        ];
        final rpcsInvocadas = <String>[];

        final servicio = ServicioCitasProfesional(
          lectorUsuarioActualId: () => 'usr-prof-ocultar',
          proveedorAhoraUtc: () => referenciaUtc,
          lectorCitasOcultas: (_) async => Set<String>.from(citasOcultas),
          guardadorCitasOcultas: (_, ids) async {
            citasOcultas
              ..clear()
              ..addAll(ids);
          },
          ejecutorRpc: (nombre, [parametros]) async {
            rpcsInvocadas.add(nombre);
            if (nombre == 'listar_citas_profesional_propias') {
              return citasPersistidas;
            }
            return const <dynamic>[];
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaCitasProfesional(servicio: servicio),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('filtroCitasProfesional_finalizada')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('filtroCitasProfesional_finalizada')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ocultar de mi lista'), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(
            const Key('botonEliminarCitaProfesional_cita-fin-ocultar'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(
            const Key('botonEliminarCitaProfesional_cita-fin-ocultar'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('¿Ocultar esta cita de tu lista?'), findsOneWidget);
        expect(
          find.text(
            'La cita seguirá guardada en el historial del paciente y conservará sus datos.',
          ),
          findsOneWidget,
        );
        expect(find.text('Ocultar'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('botonConfirmarEliminarCitaProfesional')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Cita ocultada de tu lista'), findsOneWidget);
        expect(
          find.byKey(const Key('tarjetaCitaProfesional_cita-fin-ocultar')),
          findsNothing,
        );
        // Solo se guardo localmente/metadata del profesional; no se llamo ninguna RPC destructiva
        expect(citasOcultas, contains('cita-fin-ocultar'));
        expect(
          rpcsInvocadas,
          equals(<String>['listar_citas_profesional_propias']),
        );
        expect(citasPersistidas.single['estado'], equals('finalizada'));
      },
    );
  });
}
