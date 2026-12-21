import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/filtro_profesional.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/servicios/servicio_calificaciones_paciente.dart';
import 'package:boom/nucleo/utilidades/traductor_errores_supabase.dart';
import 'package:boom/repositorios/repositorio_especialidades.dart';
import 'package:boom/repositorios/repositorio_profesionales.dart';

class ErrorDirectorioProfesionales implements Exception {
  final String mensaje;
  const ErrorDirectorioProfesionales(this.mensaje);

  @override
  String toString() => mensaje;
}

/// Implementacion real del repositorio de profesionales conectada con Supabase.
/// Consulta el directorio autorizado mediante `directorio_profesionales_completo`
/// (con respaldo a `directorio_profesionales`) y el catalogo real `public."Especialidades"`.
/// No cae silenciosamente a datos simulados.
class RepositorioProfesionalesSupabase implements RepositorioProfesionales {
  static final ValueNotifier<int> versionResumenesCalificaciones =
      ValueNotifier<int>(0);
  static final ValueNotifier<int> versionDisponibilidadDirectorio =
      ValueNotifier<int>(0);

  static void notificarActualizacionCalificaciones() {
    versionResumenesCalificaciones.value++;
  }

  static void notificarActualizacionDisponibilidad() {
    versionDisponibilidadDirectorio.value++;
  }

  final RepositorioEspecialidades repositorioEspecialidades;
  final ServicioCalificacionesPaciente servicioCalificaciones;
  final Future<List<Map<String, dynamic>>> Function()? proveedorFilasDirectorio;
  final Future<List<Map<String, dynamic>>> Function()?
  proveedorResumenDisponibilidad;
  final bool consultarResumenCalificaciones;
  final bool consultarResumenDisponibilidad;
  List<Profesional>? _cacheProfesionales;
  String? _idUsuarioCache;
  String? _ultimoErrorResumenCalificaciones;
  String? _ultimoErrorResumenDisponibilidad;
  int _epocaConsulta = 0;

  RepositorioProfesionalesSupabase({
    this.repositorioEspecialidades = const RepositorioEspecialidadesSupabase(),
    this.servicioCalificaciones = const ServicioCalificacionesPaciente(),
    this.proveedorFilasDirectorio,
    this.proveedorResumenDisponibilidad,
    this.consultarResumenCalificaciones = true,
    this.consultarResumenDisponibilidad = true,
  });

  String? get ultimoErrorResumenCalificaciones =>
      _ultimoErrorResumenCalificaciones;

  String? get ultimoErrorResumenDisponibilidad =>
      _ultimoErrorResumenDisponibilidad;

  /// Limpia la cache en memoria para forzar una nueva consulta al servidor.
  void limpiarCache() {
    _epocaConsulta++;
    _cacheProfesionales = null;
    _ultimoErrorResumenCalificaciones = null;
    _ultimoErrorResumenDisponibilidad = null;
  }

  SupabaseClient get _cliente {
    if (!ConfiguracionSupabase.estaConfigurado) {
      throw const ErrorDirectorioProfesionales(
        'Falta la configuración de Supabase para consultar el directorio real.',
      );
    }
    return Supabase.instance.client;
  }

  @override
  Future<List<Profesional>> obtenerProfesionales() async {
    final usuarioInicio = servicioCalificaciones.obtenerIdUsuarioActual();
    if (usuarioInicio != _idUsuarioCache) {
      _idUsuarioCache = usuarioInicio;
      _cacheProfesionales = null;
    }
    final epocaCaptura = ++_epocaConsulta;
    _ultimoErrorResumenCalificaciones = null;
    _ultimoErrorResumenDisponibilidad = null;

    try {
      dynamic respuesta;
      if (proveedorFilasDirectorio != null) {
        respuesta = await proveedorFilasDirectorio!();
      } else {
        try {
          respuesta = await _cliente.rpc('directorio_profesionales_completo');
        } on PostgrestException catch (error) {
          // Si la RPC extendida del Script 05 aun no fue ejecutada, usa la
          // funcion base `directorio_profesionales` existente en el proyecto remoto.
          if (error.code == 'PGRST202' || error.code == '42883') {
            respuesta = await _cliente.rpc('directorio_profesionales');
          } else {
            rethrow;
          }
        }
      }
      if (respuesta is! List) {
        _cacheProfesionales = const [];
        return const [];
      }
      var lista = respuesta
          .whereType<Map>()
          .map((fila) => Profesional.desdeMapa(Map<String, dynamic>.from(fila)))
          .toList();

      final debeConsultarDisponibilidad =
          consultarResumenDisponibilidad &&
          (proveedorResumenDisponibilidad != null ||
              proveedorFilasDirectorio == null);

      if (debeConsultarDisponibilidad && lista.isNotEmpty) {
        try {
          dynamic respuestaDisp;
          if (proveedorResumenDisponibilidad != null) {
            respuestaDisp = await proveedorResumenDisponibilidad!();
          } else {
            respuestaDisp = await _cliente.rpc(
              'resumen_disponibilidad_directorio',
            );
          }
          if (respuestaDisp is List &&
              _epocaConsulta == epocaCaptura &&
              servicioCalificaciones.obtenerIdUsuarioActual() ==
                  usuarioInicio) {
            final porId = <String, Map<String, dynamic>>{};
            for (final item in respuestaDisp.whereType<Map>()) {
              final mapa = Map<String, dynamic>.from(item);
              final idProf = (mapa['id_profesional'] as String?)?.trim() ?? '';
              final idUsr = (mapa['id_usuario'] as String?)?.trim() ?? '';
              if (idProf.isNotEmpty) porId[idProf] = mapa;
              if (idUsr.isNotEmpty) porId[idUsr] = mapa;
            }
            lista = lista.map((prof) {
              final resumen =
                  porId[prof.idProfesionalEfectivo] ?? porId[prof.id];
              if (resumen == null) return prof;
              final tieneDisp =
                  resumen['tiene_horarios_disponibles'] as bool? ?? false;
              final tieneHoy = resumen['tiene_hoy'] as bool? ?? false;
              final tieneManana = resumen['tiene_manana'] as bool? ?? false;
              final tieneSemana =
                  resumen['tiene_esta_semana'] as bool? ?? false;
              final cantidad =
                  (resumen['cantidad_horarios_disponibles'] as num?)?.toInt() ??
                  0;
              return prof.copiarCon(
                tieneHorariosDisponibles: tieneDisp,
                tieneHorariosHoy: tieneHoy,
                tieneHorariosManana: tieneManana,
                tieneHorariosEstaSemana: tieneSemana,
                cantidadHorariosDisponibles: cantidad,
                disponibilidadTexto:
                    Profesional.textoDisponibilidadDesdeResumen(
                      tieneHorariosDisponibles: tieneDisp,
                      tieneHoy: tieneHoy,
                      tieneManana: tieneManana,
                      tieneEstaSemana: tieneSemana,
                    ),
              );
            }).toList();
          }
        } on PostgrestException catch (error) {
          // Mantiene compatibilidad si la RPC del Script 57 aun no existe en el servidor.
          if (error.code != 'PGRST202' && error.code != '42883') {
            debugPrint(
              '[PsicoBloom][Directorio] Error consultando disponibilidad real: ${error.code}',
            );
            if (_epocaConsulta == epocaCaptura) {
              _ultimoErrorResumenDisponibilidad = 'No pudimos consultar los horarios disponibles. Revisa tu conexión e inténtalo nuevamente.';
            }
          }
        } catch (_) {
          // Conserva el directorio utilizable, pero informa fallo de conexion sin confundirlo con cero turnos.
          if (_epocaConsulta == epocaCaptura) {
            _ultimoErrorResumenDisponibilidad = 'No pudimos consultar los horarios disponibles. Revisa tu conexión e inténtalo nuevamente.';
          }
        }
      }

      final debeConsultarResumen =
          consultarResumenCalificaciones &&
          (proveedorFilasDirectorio == null ||
              servicioCalificaciones.ejecutorRpc != null ||
              servicioCalificaciones.lectorUsuarioActualId != null);

      if (debeConsultarResumen && lista.isNotEmpty) {
        try {
          final resumenes = await servicioCalificaciones
              .obtenerResumenesCalificaciones();
          if (_epocaConsulta == epocaCaptura &&
              servicioCalificaciones.obtenerIdUsuarioActual() ==
                  usuarioInicio) {
            lista = lista.map((prof) {
              final resumen = resumenes[prof.idProfesionalEfectivo];
              if (resumen == null) {
                return prof;
              }
              return prof.copiarCon(
                calificacion: resumen.promedioCalificacion,
                limpiarCalificacion: resumen.promedioCalificacion == null,
                cantidadCalificaciones: resumen.cantidadCalificaciones,
              );
            }).toList();
          }
        } on ErrorCalificacionesPaciente catch (error) {
          if (_epocaConsulta == epocaCaptura) {
            _ultimoErrorResumenCalificaciones = error.mensaje;
          }
        } catch (_) {
          if (_epocaConsulta == epocaCaptura) {
            _ultimoErrorResumenCalificaciones =
                'No pudimos cargar las calificaciones en este momento.';
          }
        }
      }

      if (_epocaConsulta == epocaCaptura &&
          servicioCalificaciones.obtenerIdUsuarioActual() == usuarioInicio) {
        _cacheProfesionales = List.unmodifiable(lista);
        return _cacheProfesionales!;
      }
      return List<Profesional>.unmodifiable(lista);
    } on PostgrestException catch (error) {
      if (error.code == '42501') {
        throw const ErrorDirectorioProfesionales(
          'Tu cuenta debe estar activa para consultar el directorio de profesionales.',
        );
      }
      throw ErrorDirectorioProfesionales(
        TraductorErroresSupabase.traducirErrorBaseDatos(
          error,
          accionPorDefecto: 'No pudimos cargar el directorio de profesionales en este momento. Inténtalo nuevamente.',
        ),
      );
    } catch (error) {
      if (error is ErrorDirectorioProfesionales) rethrow;
      throw ErrorDirectorioProfesionales(
        TraductorErroresSupabase.traducirErrorBaseDatos(
          error,
          accionPorDefecto: 'No se pudo conectar con el servidor para cargar los profesionales. Revisa tu conexión e inténtalo nuevamente.',
        ),
      );
    }
  }

  @override
  Future<List<Profesional>> buscarProfesionales(
    FiltroProfesional filtro,
  ) async {
    // Reutiliza el directorio cargado en memoria para evitar solicitudes de red
    // innecesarias en cada pulsacion del buscador o cambio de filtro.
    final listado = _cacheProfesionales ?? await obtenerProfesionales();
    final textoLimpio = _normalizarTexto(filtro.textoBusqueda.trim());
    final especialidadLimpia = _normalizarTexto(filtro.especialidad.trim());
    final modalidadLimpia = _normalizarTexto(filtro.modalidad.trim());
    final disponibilidadLimpia = _normalizarTexto(filtro.disponibilidad.trim());

    final resultados = listado.where((profesional) {
      // 1. Filtro por nombre, especialidad, descripcion, servicios y datos del consultorio
      if (textoLimpio.isNotEmpty &&
          !_coincideBusquedaTextual(profesional, textoLimpio)) {
        return false;
      }

      // 2. Filtro por especialidad del catalogo
      if (especialidadLimpia.isNotEmpty && especialidadLimpia != 'todas') {
        final coincideEspecialidad =
            _normalizarTexto(profesional.especialidad) == especialidadLimpia ||
            _normalizarTexto(profesional.especialidad)
                .contains(especialidadLimpia) ||
            profesional.especialidades.any(
              (item) => _normalizarTexto(item) == especialidadLimpia,
            );
        if (!coincideEspecialidad) return false;
      }

      // 3. Filtro por modalidad
      if (modalidadLimpia.isNotEmpty && modalidadLimpia != 'todas') {
        final modalidadProfLimpia = _normalizarTexto(profesional.modalidad);
        if (modalidadProfLimpia != modalidadLimpia) return false;
      }

      // 4. Filtro por disponibilidad real autorizada (distingue ficha consultable de poder agendar)
      if (disponibilidadLimpia.isNotEmpty &&
          disponibilidadLimpia != 'todas' &&
          disponibilidadLimpia != 'cualquiera') {
        if (!_coincideDisponibilidad(profesional, disponibilidadLimpia)) {
          return false;
        }
      }

      return true;
    }).toList();

    switch (filtro.ordenamiento) {
      case CriterioOrdenamiento.nombreAscendente:
        resultados.sort(
          (a, b) => _compararNombresAlfabeticamente(a.nombre, b.nombre),
        );
        break;
      case CriterioOrdenamiento.calificacionDescendente:
        resultados.sort((a, b) {
          final aTiene = a.tieneCalificaciones;
          final bTiene = b.tieneCalificaciones;
          if (aTiene != bTiene) {
            return aTiene ? -1 : 1;
          }
          if (aTiene && bTiene) {
            final compProm = b.calificacion!.compareTo(a.calificacion!);
            if (compProm != 0) return compProm;
            final compCant = (b.cantidadCalificaciones ?? 0).compareTo(
              a.cantidadCalificaciones ?? 0,
            );
            if (compCant != 0) return compCant;
          }
          final compNombre = _compararNombresAlfabeticamente(
            a.nombre,
            b.nombre,
          );
          if (compNombre != 0) return compNombre;
          return a.id.compareTo(b.id);
        });
        break;
      case CriterioOrdenamiento.especialidadAscendente:
        resultados.sort((a, b) {
          final compEspecialidad = _compararTextosAlfabeticamente(
            a.especialidad,
            b.especialidad,
          );
          if (compEspecialidad != 0) return compEspecialidad;
          return _compararNombresAlfabeticamente(a.nombre, b.nombre);
        });
        break;
    }

    return resultados;
  }

  @override
  Future<Profesional?> obtenerProfesionalPorId(String id) async {
    final profesionales = _cacheProfesionales ?? await obtenerProfesionales();
    for (final p in profesionales) {
      if (p.id == id) return p;
    }
    return null;
  }

  @override
  Future<List<String>> obtenerEspecialidades() async {
    final opciones = <String>{'Todas'};
    try {
      final catalogo = await repositorioEspecialidades
          .obtenerCatalogoEspecialidades();
      for (final item in catalogo) {
        if (item.activa && item.nombre.trim().isNotEmpty) {
          opciones.add(item.nombre.trim());
        }
      }
    } catch (_) {
      // Si el catalogo no pudo consultarse, usa las especialidades de los perfiles aprobados.
    }
    if (opciones.length == 1) {
      final profesionales = _cacheProfesionales ?? await obtenerProfesionales();
      for (final p in profesionales) {
        for (final esp in p.especialidades) {
          if (esp.trim().isNotEmpty) {
            opciones.add(esp.trim());
          }
        }
      }
    }
    return opciones.toList();
  }

  @override
  Future<List<String>> obtenerModalidades() async {
    return const ['Todas', 'Presencial', 'Virtual', 'Híbrida'];
  }

  @override
  Future<List<String>> obtenerDisponibilidades() async {
    return const [
      'Todas',
      'Con horarios disponibles',
      'Hoy',
      'Mañana',
      'Esta semana',
    ];
  }

  bool _coincideDisponibilidad(
    Profesional profesional,
    String disponibilidadLimpia,
  ) {
    final dispProf = _normalizarTexto(profesional.disponibilidadTexto);
    final tieneConfirmado = profesional.tieneHorariosDisponibles;

    if (disponibilidadLimpia == 'con horarios disponibles') {
      if (tieneConfirmado != null) return tieneConfirmado;
      return !dispProf.contains('sin horarios') &&
          !dispProf.contains('sin disponibilidad') &&
          !dispProf.contains('consulta de perfil disponible');
    }
    if (disponibilidadLimpia == 'hoy' ||
        disponibilidadLimpia == 'disponible hoy') {
      if (tieneConfirmado != null) {
        return tieneConfirmado && profesional.tieneHorariosHoy;
      }
      return dispProf.contains('hoy');
    }
    if (disponibilidadLimpia == 'manana') {
      if (tieneConfirmado != null) {
        return tieneConfirmado && profesional.tieneHorariosManana;
      }
      return dispProf.contains('manana');
    }
    if (disponibilidadLimpia == 'esta semana' ||
        disponibilidadLimpia == 'proximos 7 dias') {
      if (tieneConfirmado != null) {
        return tieneConfirmado &&
            (profesional.tieneHorariosEstaSemana ||
                profesional.tieneHorariosHoy ||
                profesional.tieneHorariosManana);
      }
      return dispProf.contains('esta semana') ||
          dispProf.contains('proximos 7 dias') ||
          dispProf.contains('hoy') ||
          dispProf.contains('manana');
    }
    return dispProf.contains(disponibilidadLimpia);
  }

  bool _coincideBusquedaTextual(Profesional profesional, String textoLimpio) {
    final terminos = textoLimpio
        .split(RegExp(r'\s+'))
        .where((termino) => termino.isNotEmpty)
        .toList(growable: false);
    if (terminos.isEmpty) return true;

    final textoBuscable = _normalizarTexto(
      <String>[
        profesional.nombre,
        profesional.especialidad,
        ...profesional.especialidades,
        profesional.descripcion,
        profesional.servicios,
        profesional.modalidad,
        profesional.direccionConsultorio,
      ].join(' '),
    );

    return terminos.every(textoBuscable.contains);
  }

  int _compararTextosAlfabeticamente(String a, String b) {
    final normA = _normalizarTexto(a.trim());
    final normB = _normalizarTexto(b.trim());
    final comp = normA.compareTo(normB);
    if (comp != 0) return comp;
    return a.trim().compareTo(b.trim());
  }

  int _compararNombresAlfabeticamente(String a, String b) {
    final sinPrefijoA = _quitarPrefijoProfesional(a);
    final sinPrefijoB = _quitarPrefijoProfesional(b);
    final compSinPrefijo = sinPrefijoA.compareTo(sinPrefijoB);
    if (compSinPrefijo != 0) return compSinPrefijo;
    return _compararTextosAlfabeticamente(a, b);
  }

  String _quitarPrefijoProfesional(String nombre) {
    final norm = _normalizarTexto(nombre.trim());
    if (norm.isEmpty) return '';
    final limpio = norm
        .replaceFirst(
          RegExp(
            r'^(?:(?:dra|dr|lic|lcda|lcdo|psic|ps|mgs|mgtr|msc|mg)\b\.?\s+)+',
          ),
          '',
        )
        .trim();
    return limpio.isNotEmpty ? limpio : norm;
  }

  String _normalizarTexto(String entrada) {
    var resultado = entrada.toLowerCase();
    resultado = resultado.replaceAll(RegExp(r'[áàäâ]'), 'a');
    resultado = resultado.replaceAll(RegExp(r'[éèëê]'), 'e');
    resultado = resultado.replaceAll(RegExp(r'[íìïî]'), 'i');
    resultado = resultado.replaceAll(RegExp(r'[óòöô]'), 'o');
    resultado = resultado.replaceAll(RegExp(r'[úùüû]'), 'u');
    return resultado;
  }
}
