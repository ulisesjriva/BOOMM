import '../modelos/profesional.dart';
import '../modelos/filtro_profesional.dart';
import '../datos/profesionales_simulados.dart';
import 'repositorio_profesionales.dart';

/// Implementacion en memoria del contrato de repositorio de profesionales.
/// Proporciona busqueda textual y filtrado multicriterio sobre los registros
/// de prueba locales, simulando operaciones asincronas para una facil migracion a Supabase.
class RepositorioProfesionalesSimulado implements RepositorioProfesionales {
  final List<Profesional> _fuenteDatos;

  RepositorioProfesionalesSimulado({List<Profesional>? fuenteDatos})
    : _fuenteDatos = fuenteDatos ?? profesionalesSimulados;

  @override
  Future<List<Profesional>> obtenerProfesionales() async {
    // Retorna una copia de la lista simulada
    return List<Profesional>.from(_fuenteDatos);
  }

  @override
  Future<List<Profesional>> buscarProfesionales(
    FiltroProfesional filtro,
  ) async {
    final textoLimpio = _normalizarTexto(filtro.textoBusqueda.trim());
    final especialidadLimpia = _normalizarTexto(filtro.especialidad.trim());
    final modalidadLimpia = _normalizarTexto(filtro.modalidad.trim());
    final disponibilidadLimpia = _normalizarTexto(filtro.disponibilidad.trim());

    final resultados = _fuenteDatos.where((profesional) {
      // 1. Filtro por busqueda textual (nombre, especialidad, descripcion, servicios y consultorio)
      if (textoLimpio.isNotEmpty &&
          !_coincideBusquedaTextual(profesional, textoLimpio)) {
        return false;
      }

      // 2. Filtro por especialidad
      if (especialidadLimpia.isNotEmpty && especialidadLimpia != 'todas') {
        final especialidadProfLimpia = _normalizarTexto(
          profesional.especialidad,
        );
        final coincideEspecialidad =
            especialidadProfLimpia == especialidadLimpia ||
            profesional.especialidades.any(
              (item) => _normalizarTexto(item) == especialidadLimpia,
            );
        if (!coincideEspecialidad) return false;
      }

      // 3. Filtro por modalidad de atencion
      if (modalidadLimpia.isNotEmpty && modalidadLimpia != 'todas') {
        final modalidadProfLimpia = _normalizarTexto(profesional.modalidad);
        if (modalidadProfLimpia != modalidadLimpia) return false;
      }

      // 4. Filtro por disponibilidad
      if (disponibilidadLimpia.isNotEmpty &&
          disponibilidadLimpia != 'todas' &&
          disponibilidadLimpia != 'cualquiera') {
        final disponibilidadProfLimpia = _normalizarTexto(
          profesional.disponibilidadTexto,
        );
        if (!disponibilidadProfLimpia.contains(disponibilidadLimpia)) {
          return false;
        }
      }

      return true;
    }).toList();

    // 5. Ordenamiento segun el criterio seleccionado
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
    try {
      return _fuenteDatos.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<String>> obtenerEspecialidades() async {
    final conjunto = <String>{'Todas'};
    for (final p in _fuenteDatos) {
      if (p.especialidad.isNotEmpty) {
        conjunto.add(p.especialidad);
      }
    }
    return conjunto.toList();
  }

  @override
  Future<List<String>> obtenerModalidades() async {
    return const ['Todas', 'Presencial', 'Virtual', 'Híbrida'];
  }

  @override
  Future<List<String>> obtenerDisponibilidades() async {
    return const ['Todas', 'Hoy', 'Mañana', 'Esta semana'];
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

  /// Elimina tildes, dieresis y pasa a minusculas para comparaciones insensibles.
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
