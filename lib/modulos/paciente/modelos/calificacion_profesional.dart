/// Valoracion vigente de un profesional registrada por el paciente autenticado
/// y citas atendidas elegibles para registrar o actualizar dicha valoracion.
class CalificacionProfesionalPaciente {
  const CalificacionProfesionalPaciente({
    required this.idProfesional,
    this.idUltimaCita,
    this.estrellas,
    this.actualizadoEn,
    this.citasCalificables = const <String>[],
  });

  final String idProfesional;
  final String? idUltimaCita;
  final int? estrellas;
  final DateTime? actualizadoEn;
  final List<String> citasCalificables;

  bool get tieneValoracion =>
      estrellas != null && estrellas! >= 1 && estrellas! <= 5;

  bool puedeCalificarCita(String idCita) {
    final idLimpio = idCita.trim();
    if (idLimpio.isEmpty) {
      return false;
    }
    return citasCalificables.contains(idLimpio);
  }

  factory CalificacionProfesionalPaciente.desdeMapa(Map<String, dynamic> mapa) {
    final idProfesional = (mapa['id_profesional'] ?? '').toString().trim();
    final idUltimaCitaRaw = (mapa['id_ultima_cita'] ?? '').toString().trim();
    final estrellasRaw = mapa['estrellas'];
    final int? estrellasParseadas;
    if (estrellasRaw is int) {
      estrellasParseadas = estrellasRaw;
    } else if (estrellasRaw is num) {
      estrellasParseadas = estrellasRaw.toInt();
    } else {
      estrellasParseadas = int.tryParse((estrellasRaw ?? '').toString());
    }

    final actualizadoRaw = (mapa['actualizado_en'] ?? '').toString().trim();
    final actualizadoEn = actualizadoRaw.isNotEmpty
        ? DateTime.tryParse(actualizadoRaw)
        : null;

    final listaCitas = <String>[];
    final crudas = mapa['citas_calificables'];
    if (crudas is Iterable) {
      for (final elemento in crudas) {
        final limpio = (elemento ?? '').toString().trim();
        if (limpio.isNotEmpty && !listaCitas.contains(limpio)) {
          listaCitas.add(limpio);
        }
      }
    }

    return CalificacionProfesionalPaciente(
      idProfesional: idProfesional,
      idUltimaCita: idUltimaCitaRaw.isNotEmpty ? idUltimaCitaRaw : null,
      estrellas: estrellasParseadas,
      actualizadoEn: actualizadoEn,
      citasCalificables: List<String>.unmodifiable(listaCitas),
    );
  }
}

/// Resultado devuelto por el servidor al guardar o actualizar una calificacion.
class ResultadoEnvioCalificacion {
  const ResultadoEnvioCalificacion({
    required this.idCalificacion,
    required this.idProfesional,
    required this.idCita,
    required this.estrellas,
    required this.actualizada,
  });

  final String idCalificacion;
  final String idProfesional;
  final String idCita;
  final int estrellas;
  final bool actualizada;

  factory ResultadoEnvioCalificacion.desdeMapa(Map<String, dynamic> mapa) {
    final estrellasRaw = mapa['estrellas'];
    final int estrellas = estrellasRaw is int
        ? estrellasRaw
        : (estrellasRaw is num
              ? estrellasRaw.toInt()
              : int.tryParse((estrellasRaw ?? '').toString()) ?? 0);

    return ResultadoEnvioCalificacion(
      idCalificacion: (mapa['id_calificacion'] ?? '').toString().trim(),
      idProfesional: (mapa['id_profesional'] ?? '').toString().trim(),
      idCita: (mapa['id_cita'] ?? '').toString().trim(),
      estrellas: estrellas,
      actualizada: mapa['actualizada'] == true,
    );
  }
}

/// Conjunto indexado por profesional de calificaciones y citas elegibles.
class EstadoCalificacionesPaciente {
  const EstadoCalificacionesPaciente({
    this.porProfesional = const <String, CalificacionProfesionalPaciente>{},
  });

  static const EstadoCalificacionesPaciente vacio =
      EstadoCalificacionesPaciente();

  final Map<String, CalificacionProfesionalPaciente> porProfesional;

  CalificacionProfesionalPaciente? paraProfesional(String idProfesional) {
    return porProfesional[idProfesional.trim()];
  }

  bool esCitaCalificable(String idProfesional, String idCita) {
    final registro = paraProfesional(idProfesional);
    if (registro == null) {
      return false;
    }
    return registro.puedeCalificarCita(idCita);
  }
}
