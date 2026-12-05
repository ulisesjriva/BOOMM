import 'package:flutter/foundation.dart';

import 'package:boom/nucleo/servicios/servicio_importacion_horarios.dart';

import '../modelos/horario_disponibilidad.dart';
import '../servicios/servicio_disponibilidad_profesional.dart';

class ControladorDisponibilidadProfesional extends ChangeNotifier {
  ControladorDisponibilidadProfesional({
    ServicioDisponibilidadProfesional? servicio,
  }) : _servicio = servicio ?? const ServicioDisponibilidadProfesional();

  final ServicioDisponibilidadProfesional _servicio;

  List<HorarioDisponibilidad> _horarios = const <HorarioDisponibilidad>[];
  Map<String, DiaNoLaborableProfesional> _diasNoLaborablesPorFecha =
      const <String, DiaNoLaborableProfesional>{};
  bool _estaCargando = false;
  bool _estaProcesandoAccion = false;
  bool _cargaInicialRealizada = false;
  String? _mensajeError;
  String? _mensajeExito;
  bool _fueDisposed = false;
  final Set<String> _idsEliminacionEnCurso = <String>{};

  List<HorarioDisponibilidad> get horarios =>
      List<HorarioDisponibilidad>.unmodifiable(_horarios);
  List<DiaNoLaborableProfesional> get diasNoLaborables =>
      List<DiaNoLaborableProfesional>.unmodifiable(
        _diasNoLaborablesPorFecha.values,
      );
  Map<String, DiaNoLaborableProfesional> get mapaDiasNoLaborables =>
      Map<String, DiaNoLaborableProfesional>.unmodifiable(
        _diasNoLaborablesPorFecha,
      );
  bool get estaCargando => _estaCargando;
  bool get estaProcesandoAccion => _estaProcesandoAccion;
  bool get cargaInicialRealizada => _cargaInicialRealizada;
  String? get mensajeError => _mensajeError;
  String? get mensajeExito => _mensajeExito;
  bool get tieneHorarios => _horarios.isNotEmpty;

  DateTime get ahoraUtcReferencia => _servicio.obtenerAhoraUtc();

  DateTime get ahoraEnEcuador => HorarioDisponibilidad.obtenerAhoraEnEcuador(
    referenciaUtc: ahoraUtcReferencia,
  );

  /// Devuelve los horarios registrados para [fecha] ordenados por hora de inicio.
  List<HorarioDisponibilidad> horariosPorFecha(DateTime fecha) {
    final fechaIso = HorarioDisponibilidad.formatearFechaIso(fecha);
    return _horarios
        .where((horario) => horario.fechaIso == fechaIso)
        .toList(growable: false);
  }

  bool esDiaNoLaborable(DateTime fecha) {
    final fechaIso = HorarioDisponibilidad.formatearFechaIso(fecha);
    return _diasNoLaborablesPorFecha.containsKey(fechaIso);
  }

  DiaNoLaborableProfesional? obtenerDiaNoLaborable(DateTime fecha) {
    final fechaIso = HorarioDisponibilidad.formatearFechaIso(fecha);
    return _diasNoLaborablesPorFecha[fechaIso];
  }

  int contarDisponiblesEnFecha(DateTime fecha) {
    return horariosPorFecha(fecha)
        .where((horario) => horario.esDisponible)
        .length;
  }

  int contarReservadosEnFecha(DateTime fecha) {
    return horariosPorFecha(fecha)
        .where((horario) => horario.esReservada)
        .length;
  }

  /// Devuelve los horarios pertenecientes al mes y año de [mesReferencia].
  List<HorarioDisponibilidad> horariosPorMes(DateTime mesReferencia) {
    return _horarios
        .where(
          (horario) =>
              horario.fecha.year == mesReferencia.year &&
              horario.fecha.month == mesReferencia.month,
        )
        .toList(growable: false);
  }

  /// Devuelve los horarios eliminables (sin reserva ni cita vinculada) de [fecha].
  List<HorarioDisponibilidad> horariosEliminablesPorFecha(DateTime fecha) {
    return horariosPorFecha(fecha)
        .where((horario) => horario.puedeEliminar)
        .toList(growable: false);
  }

  void limpiarMensajes() {
    if (_mensajeError == null && _mensajeExito == null) {
      return;
    }
    _mensajeError = null;
    _mensajeExito = null;
    _notificarSeguro();
  }

  /// Previsualiza los intervalos completos que se generarán para una jornada.
  List<IntervaloHorarioPropuesto> previsualizarIntervalosJornada({
    required DateTime fecha,
    required String horaInicio,
    required String horaFin,
    required int duracionMinutos,
    required int descansoMinutos,
  }) {
    final existentes = horariosPorFecha(fecha);
    return HorarioDisponibilidad.generarIntervalosJornada(
      horaInicioJornada: horaInicio,
      horaFinJornada: horaFin,
      duracionMinutos: duracionMinutos,
      descansoMinutos: descansoMinutos,
      fecha: fecha,
      horariosExistentesEnFecha: existentes,
    );
  }

  /// Valida localmente un intervalo individual antes de enviarlo al servidor.
  /// Devuelve un mensaje de error en español o `null` si es válido.
  String? validarIntervaloPropuesto({
    required DateTime fecha,
    required String horaInicio,
    required String horaFin,
    String? idExcluir,
  }) {
    final inicioMinutos = HorarioDisponibilidad.convertirHoraAMinutos(
      horaInicio,
    );
    final finMinutos = HorarioDisponibilidad.convertirHoraAMinutos(horaFin);
    if (inicioMinutos == null || finMinutos == null) {
      return 'Selecciona una hora de inicio y una hora de fin válidas en formato HH:mm.';
    }
    if (finMinutos <= inicioMinutos) {
      return 'La hora de finalización debe ser posterior a la hora de inicio.';
    }

    final fechaSoloDia = HorarioDisponibilidad.normalizarFechaSoloDia(fecha);
    if (esDiaNoLaborable(fechaSoloDia)) {
      return 'La fecha seleccionada está marcada como día no laborable. Retira primero la excepción si deseas habilitar horarios.';
    }

    final esFuturo = HorarioDisponibilidad.esIntervaloEnFuturoEcuador(
      fecha: fechaSoloDia,
      horaInicio: horaInicio,
      referenciaUtc: ahoraUtcReferencia,
    );
    if (!esFuturo) {
      return 'No se pueden registrar ni modificar horarios en fechas u horas pasadas (hora de Ecuador continental).';
    }

    final idIgnorar = idExcluir?.trim();
    for (final existente in _horarios) {
      if (idIgnorar != null &&
          idIgnorar.isNotEmpty &&
          existente.idDisponibilidad == idIgnorar) {
        continue;
      }
      final seSuperpone = existente.seSuperponeCon(
        otraFecha: fechaSoloDia,
        otroInicioMinutos: inicioMinutos,
        otroFinMinutos: finMinutos,
      );
      if (seSuperpone) {
        return 'El horario ${HorarioDisponibilidad.normalizarHoraTexto(horaInicio)} - '
            '${HorarioDisponibilidad.normalizarHoraTexto(horaFin)} se superpone con el intervalo existente '
            '${existente.rangoHorarioTexto} en esa misma fecha.';
      }
    }

    return null;
  }

  /// Valida una jornada de uno o varios intervalos antes de enviarla al servidor.
  String? validarJornadaPropuesta({
    required DateTime fecha,
    required String horaInicio,
    required String horaFin,
    required int duracionMinutos,
    required int descansoMinutos,
  }) {
    final inicioMinutos = HorarioDisponibilidad.convertirHoraAMinutos(
      horaInicio,
    );
    final finMinutos = HorarioDisponibilidad.convertirHoraAMinutos(horaFin);
    if (inicioMinutos == null || finMinutos == null) {
      return 'Selecciona una hora de inicio y una hora de fin válidas en formato HH:mm.';
    }
    if (finMinutos <= inicioMinutos) {
      return 'La hora de finalización debe ser posterior a la hora de inicio.';
    }
    if (duracionMinutos <= 0) {
      return 'La duración de cada cita debe ser mayor a 0 minutos.';
    }
    if (descansoMinutos < 0) {
      return 'El descanso entre citas no puede ser negativo.';
    }

    final fechaSoloDia = HorarioDisponibilidad.normalizarFechaSoloDia(fecha);
    if (esDiaNoLaborable(fechaSoloDia)) {
      return 'La fecha seleccionada está marcada como día no laborable. Retira primero la excepción si deseas agregar horarios.';
    }

    final esFuturo = HorarioDisponibilidad.esIntervaloEnFuturoEcuador(
      fecha: fechaSoloDia,
      horaInicio: horaInicio,
      referenciaUtc: ahoraUtcReferencia,
    );
    if (!esFuturo) {
      return 'No se pueden registrar ni modificar horarios en fechas u horas pasadas (hora de Ecuador continental).';
    }

    final propuestos = previsualizarIntervalosJornada(
      fecha: fechaSoloDia,
      horaInicio: horaInicio,
      horaFin: horaFin,
      duracionMinutos: duracionMinutos,
      descansoMinutos: descansoMinutos,
    );
    if (propuestos.isEmpty) {
      return 'La duración de la cita ($duracionMinutos min) supera el rango horario seleccionado. Ajusta las horas o la duración.';
    }
    if (propuestos.length >
        HorarioDisponibilidad.maximoIntervalosPorOperacion) {
      return 'La jornada genera ${propuestos.length} intervalos y supera el máximo permitido de '
          '${HorarioDisponibilidad.maximoIntervalosPorOperacion} intervalos por operación.';
    }

    final enConflicto = propuestos
        .where((item) => item.enConflicto)
        .map((item) => item.rangoCompacto)
        .toList(growable: false);
    if (enConflicto.isNotEmpty) {
      return 'No se guardaron horarios porque existen intervalos en conflicto en esa fecha: ${enConflicto.join(', ')}.';
    }

    return null;
  }

  Future<bool> cargarHorarios({bool conservarMensajeExito = false}) async {
    if (_estaCargando) {
      return false;
    }
    _estaCargando = true;
    _mensajeError = null;
    if (!conservarMensajeExito) {
      _mensajeExito = null;
    }
    _notificarSeguro();

    try {
      final lista = await _servicio.listarHorariosPropios();
      Map<String, DiaNoLaborableProfesional> mapaNoLaborables =
          _diasNoLaborablesPorFecha;
      try {
        final diasNoLab = await _servicio.listarDiasNoLaborablesPropios();
        mapaNoLaborables = <String, DiaNoLaborableProfesional>{
          for (final dia in diasNoLab) dia.fechaIso: dia,
        };
      } on ErrorDisponibilidadProfesional catch (error) {
        if (error.codigo != 'PGRST202' && error.codigo != '42883') {
          rethrow;
        }
        mapaNoLaborables = const <String, DiaNoLaborableProfesional>{};
      }

      if (_fueDisposed) {
        return false;
      }
      _horarios = _ordenarHorarios(lista);
      _diasNoLaborablesPorFecha = mapaNoLaborables;
      _cargaInicialRealizada = true;
      return true;
    } on ErrorDisponibilidadProfesional catch (error) {
      if (!_fueDisposed) {
        _mensajeError = error.mensaje;
      }
      return false;
    } catch (_) {
      if (!_fueDisposed) {
        _mensajeError = 'No se pudieron cargar tus horarios de disponibilidad. Inténtalo nuevamente.';
      }
      return false;
    } finally {
      if (!_fueDisposed) {
        _estaCargando = false;
        _notificarSeguro();
      }
    }
  }

  Future<bool> crearHorario({
    required DateTime fecha,
    required String horaInicio,
    required String horaFin,
  }) async {
    if (_estaProcesandoAccion) {
      return false;
    }

    final errorValidacion = validarIntervaloPropuesto(
      fecha: fecha,
      horaInicio: horaInicio,
      horaFin: horaFin,
    );
    if (errorValidacion != null) {
      _mensajeError = errorValidacion;
      _mensajeExito = null;
      _notificarSeguro();
      return false;
    }

    _estaProcesandoAccion = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notificarSeguro();

    try {
      final nuevo = await _servicio.crearHorarioPropio(
        fecha: fecha,
        horaInicio: horaInicio,
        horaFin: horaFin,
      );
      if (_fueDisposed) {
        return false;
      }
      _horarios = _ordenarHorarios(<HorarioDisponibilidad>[
        ..._horarios.where(
          (item) => item.idDisponibilidad != nuevo.idDisponibilidad,
        ),
        nuevo,
      ]);
      _mensajeExito =
          'Horario ${nuevo.rangoHorarioTexto} registrado correctamente para el ${nuevo.fechaLegible}.';
      return true;
    } on ErrorDisponibilidadProfesional catch (error) {
      if (!_fueDisposed) {
        _mensajeError = error.mensaje;
      }
      return false;
    } catch (_) {
      if (!_fueDisposed) {
        _mensajeError = 'No se pudo registrar el horario de disponibilidad. Inténtalo nuevamente.';
      }
      return false;
    } finally {
      if (!_fueDisposed) {
        _estaProcesandoAccion = false;
        _notificarSeguro();
      }
    }
  }

  /// Crea varios intervalos dentro de una jornada en una sola transacción.
  /// Si alguno entra en conflicto, no guarda parcialmente la tanda e informa los intervalos afectados.
  Future<bool> crearHorariosEnJornada({
    required DateTime fecha,
    required String horaInicio,
    required String horaFin,
    required int duracionMinutos,
    int descansoMinutos = 0,
  }) async {
    if (_estaProcesandoAccion) {
      return false;
    }

    final errorValidacion = validarJornadaPropuesta(
      fecha: fecha,
      horaInicio: horaInicio,
      horaFin: horaFin,
      duracionMinutos: duracionMinutos,
      descansoMinutos: descansoMinutos,
    );
    if (errorValidacion != null) {
      _mensajeError = errorValidacion;
      _mensajeExito = null;
      _notificarSeguro();
      return false;
    }

    _estaProcesandoAccion = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notificarSeguro();

    try {
      final creados = await _servicio.crearIntervalosJornadaPropia(
        fecha: fecha,
        horaInicio: horaInicio,
        horaFin: horaFin,
        duracionMinutos: duracionMinutos,
        descansoMinutos: descansoMinutos,
      );
      if (_fueDisposed) {
        return false;
      }
      final idsCreados = creados.map((item) => item.idDisponibilidad).toSet();
      _horarios = _ordenarHorarios(<HorarioDisponibilidad>[
        ..._horarios.where(
          (item) => !idsCreados.contains(item.idDisponibilidad),
        ),
        ...creados,
      ]);
      if (creados.length == 1) {
        final unico = creados.first;
        _mensajeExito =
            'Horario ${unico.rangoHorarioTexto} registrado correctamente para el ${unico.fechaLegible}.';
      } else {
        final fechaLegible = HorarioDisponibilidad.formatearFechaLegible(fecha);
        _mensajeExito =
            'Se agregaron ${creados.length} horarios correctamente para el $fechaLegible.';
      }
      return true;
    } on ErrorDisponibilidadProfesional catch (error) {
      if (!_fueDisposed) {
        _mensajeError = error.mensaje;
      }
      return false;
    } catch (_) {
      if (!_fueDisposed) {
        _mensajeError = 'No se pudieron registrar los horarios de la jornada. Inténtalo nuevamente.';
      }
      return false;
    } finally {
      if (!_fueDisposed) {
        _estaProcesandoAccion = false;
        _notificarSeguro();
      }
    }
  }

  /// Crea un subconjunto especifico de intervalos seleccionados de la vista
  /// previa (por ejemplo, cuando el profesional quito algunos con "×").
  /// Valida cada intervalo antes de guardar y nunca borra horarios existentes.
  Future<bool> crearHorariosSeleccionados({
    required DateTime fecha,
    required List<IntervaloHorarioPropuesto> intervalos,
  }) async {
    if (_estaProcesandoAccion) {
      return false;
    }
    if (intervalos.isEmpty) {
      _mensajeError =
          'Selecciona al menos un intervalo válido antes de agregar horarios.';
      _mensajeExito = null;
      _notificarSeguro();
      return false;
    }
    if (intervalos.length >
        HorarioDisponibilidad.maximoIntervalosPorOperacion) {
      _mensajeError =
          'La selección contiene ${intervalos.length} intervalos y supera el máximo permitido de '
          '${HorarioDisponibilidad.maximoIntervalosPorOperacion} intervalos por operación.';
      _mensajeExito = null;
      _notificarSeguro();
      return false;
    }

    final fechaSoloDia = HorarioDisponibilidad.normalizarFechaSoloDia(fecha);
    for (var i = 0; i < intervalos.length; i++) {
      final actual = intervalos[i];
      final error = validarIntervaloPropuesto(
        fecha: fechaSoloDia,
        horaInicio: actual.horaInicio,
        horaFin: actual.horaFin,
      );
      if (error != null) {
        _mensajeError = error;
        _mensajeExito = null;
        _notificarSeguro();
        return false;
      }
      final inicioA = HorarioDisponibilidad.convertirHoraAMinutos(
        actual.horaInicio,
      )!;
      final finA = HorarioDisponibilidad.convertirHoraAMinutos(actual.horaFin)!;
      for (var j = i + 1; j < intervalos.length; j++) {
        final otro = intervalos[j];
        final inicioB = HorarioDisponibilidad.convertirHoraAMinutos(
          otro.horaInicio,
        )!;
        final finB = HorarioDisponibilidad.convertirHoraAMinutos(otro.horaFin)!;
        if (inicioA < finB && inicioB < finA) {
          _mensajeError =
              'Los intervalos seleccionados ${actual.rangoCompacto} y ${otro.rangoCompacto} se superponen.';
          _mensajeExito = null;
          _notificarSeguro();
          return false;
        }
      }
    }

    _estaProcesandoAccion = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notificarSeguro();

    try {
      final creados = <HorarioDisponibilidad>[];
      for (final intervalo in intervalos) {
        final nuevo = await _servicio.crearHorarioPropio(
          fecha: fechaSoloDia,
          horaInicio: intervalo.horaInicio,
          horaFin: intervalo.horaFin,
        );
        creados.add(nuevo);
      }
      if (_fueDisposed) {
        return false;
      }
      final idsCreados = creados.map((item) => item.idDisponibilidad).toSet();
      _horarios = _ordenarHorarios(<HorarioDisponibilidad>[
        ..._horarios.where(
          (item) => !idsCreados.contains(item.idDisponibilidad),
        ),
        ...creados,
      ]);
      if (creados.length == 1) {
        final unico = creados.first;
        _mensajeExito =
            'Horario ${unico.rangoHorarioTexto} registrado correctamente para el ${unico.fechaLegible}.';
      } else {
        final fechaLegible = HorarioDisponibilidad.formatearFechaLegible(
          fechaSoloDia,
        );
        _mensajeExito =
            'Se agregaron ${creados.length} horarios correctamente para el $fechaLegible.';
      }
      return true;
    } on ErrorDisponibilidadProfesional catch (error) {
      if (!_fueDisposed) {
        _mensajeError = error.mensaje;
      }
      return false;
    } catch (_) {
      if (!_fueDisposed) {
        _mensajeError = 'No se pudieron registrar los horarios seleccionados. Inténtalo nuevamente.';
      }
      return false;
    } finally {
      if (!_fueDisposed) {
        _estaProcesandoAccion = false;
        _notificarSeguro();
      }
    }
  }

  Future<bool> editarHorario({
    required String idDisponibilidad,
    required DateTime fecha,
    required String horaInicio,
    required String horaFin,
  }) async {
    if (_estaProcesandoAccion) {
      return false;
    }

    final idLimpio = idDisponibilidad.trim();
    final actual = _buscarPorId(idLimpio);
    if (actual != null) {
      if (esDiaNoLaborable(actual.fecha)) {
        _mensajeError = 'No se pueden editar horarios en una fecha marcada como día no laborable.';
        _mensajeExito = null;
        _notificarSeguro();
        return false;
      }
      if (actual.estaProtegidoPorReservaOCita) {
        _mensajeError =
            'No se puede editar un horario reservado o vinculado a una cita.';
        _mensajeExito = null;
        _notificarSeguro();
        return false;
      }
      if (!actual.esDisponible) {
        _mensajeError = 'Solo se pueden editar horarios futuros que estén en estado disponible.';
        _mensajeExito = null;
        _notificarSeguro();
        return false;
      }
      if (!actual.esFuturoEnEcuador(referenciaUtc: ahoraUtcReferencia)) {
        _mensajeError = 'No se puede editar un horario cuya fecha u hora ya pasó en Ecuador continental.';
        _mensajeExito = null;
        _notificarSeguro();
        return false;
      }
    }

    final errorValidacion = validarIntervaloPropuesto(
      fecha: fecha,
      horaInicio: horaInicio,
      horaFin: horaFin,
      idExcluir: idLimpio,
    );
    if (errorValidacion != null) {
      _mensajeError = errorValidacion;
      _mensajeExito = null;
      _notificarSeguro();
      return false;
    }

    _estaProcesandoAccion = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notificarSeguro();

    try {
      final actualizado = await _servicio.actualizarHorarioPropio(
        idDisponibilidad: idLimpio,
        fecha: fecha,
        horaInicio: horaInicio,
        horaFin: horaFin,
      );
      if (_fueDisposed) {
        return false;
      }
      _reemplazarHorarioEnLista(actualizado);
      _mensajeExito =
          'Horario actualizado a ${actualizado.rangoHorarioTexto} (${actualizado.fechaLegible}).';
      return true;
    } on ErrorDisponibilidadProfesional catch (error) {
      if (!_fueDisposed) {
        _mensajeError = error.mensaje;
      }
      return false;
    } catch (_) {
      if (!_fueDisposed) {
        _mensajeError = 'No se pudo actualizar el horario seleccionado. Inténtalo nuevamente.';
      }
      return false;
    } finally {
      if (!_fueDisposed) {
        _estaProcesandoAccion = false;
        _notificarSeguro();
      }
    }
  }

  Future<bool> cambiarEstadoHorario({
    required String idDisponibilidad,
    required String nuevoEstado,
  }) async {
    if (_estaProcesandoAccion) {
      return false;
    }

    final idLimpio = idDisponibilidad.trim();
    final estadoDestino = nuevoEstado.trim().toLowerCase();

    if (estadoDestino == 'reservada') {
      _mensajeError = 'El estado "reservada" está reservado exclusivamente para el flujo de agendamiento de citas.';
      _mensajeExito = null;
      _notificarSeguro();
      return false;
    }
    if (estadoDestino != 'disponible' && estadoDestino != 'bloqueada') {
      _mensajeError = 'Solo puedes cambiar manualmente el horario entre "disponible" y "bloqueada".';
      _mensajeExito = null;
      _notificarSeguro();
      return false;
    }

    final actual = _buscarPorId(idLimpio);
    if (actual != null) {
      if (actual.esReservada) {
        _mensajeError = 'No se puede bloquear ni desbloquear un horario reservado o vinculado a una cita.';
        _mensajeExito = null;
        _notificarSeguro();
        return false;
      }
      if (estadoDestino == 'disponible' && esDiaNoLaborable(actual.fecha)) {
        _mensajeError = 'No se puede desbloquear un horario en una fecha marcada como día no laborable. Retira primero la excepción.';
        _mensajeExito = null;
        _notificarSeguro();
        return false;
      }
      if (!actual.esFuturoEnEcuador(referenciaUtc: ahoraUtcReferencia)) {
        _mensajeError = 'No se puede cambiar el estado de un horario cuya fecha u hora ya pasó en Ecuador continental.';
        _mensajeExito = null;
        _notificarSeguro();
        return false;
      }
    }

    _estaProcesandoAccion = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notificarSeguro();

    try {
      final actualizado = await _servicio.cambiarEstadoHorarioPropio(
        idDisponibilidad: idLimpio,
        nuevoEstado: estadoDestino,
      );
      if (_fueDisposed) {
        return false;
      }
      _reemplazarHorarioEnLista(actualizado);
      _mensajeExito = actualizado.esBloqueada
          ? 'Horario ${actualizado.rangoHorarioTexto} bloqueado correctamente.'
          : 'Horario ${actualizado.rangoHorarioTexto} habilitado nuevamente como disponible.';
      return true;
    } on ErrorDisponibilidadProfesional catch (error) {
      if (!_fueDisposed) {
        _mensajeError = error.mensaje;
      }
      return false;
    } catch (_) {
      if (!_fueDisposed) {
        _mensajeError = 'No se pudo actualizar el estado del horario. Inténtalo nuevamente.';
      }
      return false;
    } finally {
      if (!_fueDisposed) {
        _estaProcesandoAccion = false;
        _notificarSeguro();
      }
    }
  }

  Future<bool> alternarBloqueoHorario(HorarioDisponibilidad horario) {
    final destino = horario.esBloqueada ? 'disponible' : 'bloqueada';
    return cambiarEstadoHorario(
      idDisponibilidad: horario.idDisponibilidad,
      nuevoEstado: destino,
    );
  }

  Future<bool> eliminarHorario(HorarioDisponibilidad horario) {
    return eliminarHorarioPorId(
      horario.idDisponibilidad,
      respaldoHorario: horario,
    );
  }

  Future<bool> eliminarHorarioPorId(
    String idDisponibilidad, {
    HorarioDisponibilidad? respaldoHorario,
  }) async {
    final idLimpio = idDisponibilidad.trim();
    final claveId = idLimpio.toLowerCase();
    if (_estaProcesandoAccion ||
        (claveId.isNotEmpty && _idsEliminacionEnCurso.contains(claveId))) {
      return false;
    }

    if (idLimpio.isEmpty) {
      _mensajeError =
          'Debes indicar el identificador del horario que deseas eliminar.';
      _mensajeExito = null;
      _notificarSeguro();
      return false;
    }

    final actual = _buscarPorId(idLimpio) ?? respaldoHorario;
    if (actual != null && actual.estaProtegidoPorReservaOCita) {
      _mensajeError = 'No se puede eliminar un horario reservado o con historial de citas vinculadas.';
      _mensajeExito = null;
      _notificarSeguro();
      return false;
    }

    _estaProcesandoAccion = true;
    _idsEliminacionEnCurso.add(claveId);
    _mensajeError = null;
    _mensajeExito = null;
    _notificarSeguro();

    try {
      await _servicio.eliminarHorarioPropio(idLimpio);
      if (_fueDisposed) {
        return false;
      }
      _horarios = _ordenarHorarios(
        _horarios
            .where(
              (item) =>
                  item.idDisponibilidad.toLowerCase() != idLimpio.toLowerCase(),
            )
            .toList(growable: false),
      );
      _mensajeExito = actual != null
          ? 'Horario ${actual.rangoHorarioTexto} del ${actual.fechaLegible} eliminado correctamente.'
          : 'Horario eliminado correctamente.';
      return true;
    } on ErrorDisponibilidadProfesional catch (error) {
      if (!_fueDisposed) {
        _mensajeError = error.mensaje;
      }
      return false;
    } catch (_) {
      if (!_fueDisposed) {
        _mensajeError = 'No se pudo eliminar el horario seleccionado. Inténtalo nuevamente.';
      }
      return false;
    } finally {
      _idsEliminacionEnCurso.remove(claveId);
      if (!_fueDisposed) {
        _estaProcesandoAccion = false;
        _notificarSeguro();
      }
    }
  }

  /// Elimina en bloque todos los horarios libres (sin reservas ni historial) de [fecha].
  Future<int> eliminarHorariosLibresEnFecha(DateTime fecha) async {
    if (_estaProcesandoAccion) {
      return 0;
    }

    final candidatos = horariosEliminablesPorFecha(fecha);
    if (candidatos.isEmpty) {
      _mensajeError = 'No hay horarios libres sin citas vinculadas para eliminar en esa fecha.';
      _mensajeExito = null;
      _notificarSeguro();
      return 0;
    }

    _estaProcesandoAccion = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notificarSeguro();

    final idsEliminados = <String>{};
    String? primerError;

    try {
      for (final horario in candidatos) {
        try {
          await _servicio.eliminarHorarioPropio(horario.idDisponibilidad);
          idsEliminados.add(horario.idDisponibilidad.toLowerCase());
        } on ErrorDisponibilidadProfesional catch (error) {
          primerError ??= error.mensaje;
        } catch (_) {
          primerError ??= 'No se pudieron eliminar algunos horarios de la fecha seleccionada.';
        }
      }

      if (_fueDisposed) {
        return idsEliminados.length;
      }

      if (idsEliminados.isNotEmpty) {
        _horarios = _ordenarHorarios(
          _horarios
              .where(
                (item) => !idsEliminados.contains(
                  item.idDisponibilidad.toLowerCase(),
                ),
              )
              .toList(growable: false),
        );
      }

      final fechaLegible = HorarioDisponibilidad.formatearFechaLegible(fecha);
      if (idsEliminados.isNotEmpty && primerError == null) {
        _mensajeExito =
            'Se eliminaron ${idsEliminados.length} horario(s) del $fechaLegible correctamente.';
      } else if (idsEliminados.isNotEmpty && primerError != null) {
        _mensajeExito =
            'Se eliminaron ${idsEliminados.length} horario(s) del $fechaLegible.';
        _mensajeError = primerError;
      } else {
        _mensajeError =
            primerError ??
            'No se pudo eliminar ningún horario en $fechaLegible.';
      }
      return idsEliminados.length;
    } finally {
      if (!_fueDisposed) {
        _estaProcesandoAccion = false;
        _notificarSeguro();
      }
    }
  }

  /// Procesa e integra automaticamente varios archivos `.csv` o `.xlsx` en la agenda.
  Future<ResultadoImportacionHorarios> importarHorariosDesdeArchivos(
    List<ArchivoHorarioEntrada> archivos,
  ) async {
    if (archivos.isEmpty) {
      return const ResultadoImportacionHorarios(
        archivosProcesados: 0,
        horariosCreados: 0,
        horariosOmitidos: 0,
        horariosNuevos: <HorarioDisponibilidad>[],
        incidencias: <IncidenciaImportacionHorario>[],
      );
    }

    if (!_cargaInicialRealizada && !_estaCargando) {
      await cargarHorarios();
    }

    if (_estaProcesandoAccion) {
      return ResultadoImportacionHorarios(
        archivosProcesados: archivos.length,
        horariosCreados: 0,
        horariosOmitidos: 0,
        horariosNuevos: const <HorarioDisponibilidad>[],
        incidencias: const <IncidenciaImportacionHorario>[
          IncidenciaImportacionHorario(
            nombreArchivo: 'Importación',
            numeroFila: 0,
            motivo: 'Ya hay otra operación en curso. Espera unos segundos.',
          ),
        ],
      );
    }

    _estaProcesandoAccion = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notificarSeguro();

    try {
      final extraccion =
          ServicioImportacionHorarios.extraerCandidatosDesdeArchivos(archivos);
      final incidencias = List<IncidenciaImportacionHorario>.from(
        extraccion.incidencias,
      );
      final horariosCreados = <HorarioDisponibilidad>[];
      final horariosEnMemoria = List<HorarioDisponibilidad>.from(_horarios);
      var omitidos = extraccion.incidencias.length;

      for (final candidato in extraccion.candidatos) {
        if (esDiaNoLaborable(candidato.fecha)) {
          omitidos++;
          incidencias.add(
            IncidenciaImportacionHorario(
              nombreArchivo: candidato.nombreArchivo,
              numeroFila: candidato.numeroFila,
              motivo:
                  'La fecha ${candidato.fechaIso} está marcada como día no laborable.',
            ),
          );
          continue;
        }

        final esFuturo = HorarioDisponibilidad.esIntervaloEnFuturoEcuador(
          fecha: candidato.fecha,
          horaInicio: candidato.horaInicio,
          referenciaUtc: ahoraUtcReferencia,
        );
        if (!esFuturo) {
          omitidos++;
          incidencias.add(
            IncidenciaImportacionHorario(
              nombreArchivo: candidato.nombreArchivo,
              numeroFila: candidato.numeroFila,
              motivo:
                  'El horario ${candidato.rangoCompacto} del ${candidato.fechaIso} pertenece al pasado en hora de Ecuador.',
            ),
          );
          continue;
        }

        final minIni = candidato.minutosInicio;
        final minFin = candidato.minutosFin;
        final seSuperpone = horariosEnMemoria.any(
          (existente) => existente.seSuperponeCon(
            otraFecha: candidato.fecha,
            otroInicioMinutos: minIni,
            otroFinMinutos: minFin,
          ),
        );
        if (seSuperpone) {
          omitidos++;
          incidencias.add(
            IncidenciaImportacionHorario(
              nombreArchivo: candidato.nombreArchivo,
              numeroFila: candidato.numeroFila,
              motivo:
                  'Conflicto o duplicado en ${candidato.fechaIso} (${candidato.rangoCompacto}).',
            ),
          );
          continue;
        }

        try {
          final creado = await _servicio.crearHorarioPropio(
            fecha: candidato.fecha,
            horaInicio: candidato.horaInicio,
            horaFin: candidato.horaFin,
          );
          horariosCreados.add(creado);
          horariosEnMemoria.add(creado);
        } on ErrorDisponibilidadProfesional catch (error) {
          omitidos++;
          incidencias.add(
            IncidenciaImportacionHorario(
              nombreArchivo: candidato.nombreArchivo,
              numeroFila: candidato.numeroFila,
              motivo: error.mensaje,
            ),
          );
        } catch (_) {
          omitidos++;
          incidencias.add(
            IncidenciaImportacionHorario(
              nombreArchivo: candidato.nombreArchivo,
              numeroFila: candidato.numeroFila,
              motivo:
                  'Error inesperado al registrar ${candidato.rangoCompacto} (${candidato.fechaIso}).',
            ),
          );
        }
      }

      final resultado = ResultadoImportacionHorarios(
        archivosProcesados: archivos.length,
        horariosCreados: horariosCreados.length,
        horariosOmitidos: omitidos,
        horariosNuevos: horariosCreados,
        incidencias: incidencias,
      );

      if (!_fueDisposed) {
        if (horariosCreados.isNotEmpty) {
          _horarios = _ordenarHorarios(horariosEnMemoria);
          _mensajeExito = resultado.mensajeResumen;
          _mensajeError = null;
        } else {
          _mensajeError = resultado.mensajeResumen;
          _mensajeExito = null;
        }
      }
      return resultado;
    } finally {
      if (!_fueDisposed) {
        _estaProcesandoAccion = false;
        _notificarSeguro();
      }
    }
  }

  Future<bool> registrarDiaNoLaborable({
    required DateTime fecha,
    String? motivo,
  }) async {
    if (_estaProcesandoAccion) {
      return false;
    }

    _estaProcesandoAccion = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notificarSeguro();

    try {
      final registrado = await _servicio.registrarDiaNoLaborablePropio(
        fecha: fecha,
        motivo: motivo,
      );
      if (_fueDisposed) {
        return false;
      }
      final fechaIso = registrado.fechaIso;
      _diasNoLaborablesPorFecha = <String, DiaNoLaborableProfesional>{
        ..._diasNoLaborablesPorFecha,
        fechaIso: registrado,
      };
      // Bloquea los intervalos libres de esa fecha en memoria, conservando los reservados y su historial.
      _horarios = _ordenarHorarios(
        _horarios
            .map((horario) {
              if (horario.fechaIso == fechaIso && horario.esDisponible) {
                return horario.copiarCon(estado: 'bloqueada');
              }
              return horario;
            })
            .toList(growable: false),
      );

      if (registrado.tieneCitasPorGestionar) {
        _mensajeExito =
            'Día no laborable registrado (${registrado.fechaCompletaDia}). '
            'Se bloquearon ${registrado.intervalosBloqueados} horarios libres y tienes '
            '${registrado.citasActivasPorGestionar} cita(s) activa(s) por gestionar en Solicitudes.';
      } else {
        _mensajeExito =
            'Día no laborable registrado (${registrado.fechaCompletaDia}). '
            'Se bloquearon ${registrado.intervalosBloqueados} horario(s) libre(s).';
      }
      return true;
    } on ErrorDisponibilidadProfesional catch (error) {
      if (!_fueDisposed) {
        _mensajeError = error.mensaje;
      }
      return false;
    } catch (_) {
      if (!_fueDisposed) {
        _mensajeError =
            'No se pudo registrar el día no laborable. Inténtalo nuevamente.';
      }
      return false;
    } finally {
      if (!_fueDisposed) {
        _estaProcesandoAccion = false;
        _notificarSeguro();
      }
    }
  }

  Future<bool> retirarDiaNoLaborable(DateTime fecha) async {
    if (_estaProcesandoAccion) {
      return false;
    }

    _estaProcesandoAccion = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notificarSeguro();

    try {
      await _servicio.retirarDiaNoLaborablePropio(fecha);
      if (_fueDisposed) {
        return false;
      }
      final fechaIso = HorarioDisponibilidad.formatearFechaIso(fecha);
      final copia = Map<String, DiaNoLaborableProfesional>.from(
        _diasNoLaborablesPorFecha,
      )..remove(fechaIso);
      _diasNoLaborablesPorFecha = copia;
      // No se desbloquean automaticamente los intervalos bloqueados para respetar bloqueos manuales.
      _mensajeExito =
          'Se retiró la excepción de día no laborable del ${HorarioDisponibilidad.formatearFechaLegible(fecha)}. '
          'Los horarios bloqueados se conservan hasta que decidas habilitarlos.';
      return true;
    } on ErrorDisponibilidadProfesional catch (error) {
      if (!_fueDisposed) {
        _mensajeError = error.mensaje;
      }
      return false;
    } catch (_) {
      if (!_fueDisposed) {
        _mensajeError = 'No se pudo retirar la excepción de día no laborable. Inténtalo nuevamente.';
      }
      return false;
    } finally {
      if (!_fueDisposed) {
        _estaProcesandoAccion = false;
        _notificarSeguro();
      }
    }
  }

  Future<VistaPreviaRepeticionSemana?> previsualizarRepeticionSemana({
    required DateTime lunesOrigen,
    required int semanasPosteriores,
  }) async {
    _mensajeError = null;
    _notificarSeguro();

    try {
      final vistaPrevia = await _servicio.previsualizarRepeticionSemanaPropia(
        lunesOrigen: lunesOrigen,
        semanasPosteriores: semanasPosteriores,
      );
      return vistaPrevia;
    } on ErrorDisponibilidadProfesional catch (error) {
      if (!_fueDisposed) {
        _mensajeError = error.mensaje;
        _notificarSeguro();
      }
      return null;
    } catch (_) {
      if (!_fueDisposed) {
        _mensajeError = 'No se pudo calcular la vista previa para repetir la semana. Inténtalo nuevamente.';
        _notificarSeguro();
      }
      return null;
    }
  }

  Future<bool> confirmarRepeticionSemana({
    required DateTime lunesOrigen,
    required int semanasPosteriores,
    required String huellaVistaPrevia,
  }) async {
    if (_estaProcesandoAccion) {
      return false;
    }

    _estaProcesandoAccion = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notificarSeguro();

    try {
      final creados = await _servicio.confirmarRepeticionSemanaPropia(
        lunesOrigen: lunesOrigen,
        semanasPosteriores: semanasPosteriores,
        huellaVistaPrevia: huellaVistaPrevia,
      );
      if (_fueDisposed) {
        return false;
      }
      final idsCreados = creados.map((item) => item.idDisponibilidad).toSet();
      _horarios = _ordenarHorarios(<HorarioDisponibilidad>[
        ..._horarios.where(
          (item) => !idsCreados.contains(item.idDisponibilidad),
        ),
        ...creados,
      ]);
      _mensajeExito =
          'Se copiaron ${creados.length} horario(s) disponible(s) en las próximas $semanasPosteriores semana(s).';
      return true;
    } on ErrorDisponibilidadProfesional catch (error) {
      if (!_fueDisposed) {
        _mensajeError = error.mensaje;
      }
      return false;
    } catch (_) {
      if (!_fueDisposed) {
        _mensajeError = 'No se pudo confirmar la repetición de horarios. Inténtalo nuevamente.';
      }
      return false;
    } finally {
      if (!_fueDisposed) {
        _estaProcesandoAccion = false;
        _notificarSeguro();
      }
    }
  }

  HorarioDisponibilidad? _buscarPorId(String idDisponibilidad) {
    for (final horario in _horarios) {
      if (horario.idDisponibilidad == idDisponibilidad) {
        return horario;
      }
    }
    return null;
  }

  void _reemplazarHorarioEnLista(HorarioDisponibilidad actualizado) {
    final reemplazados = <HorarioDisponibilidad>[
      ..._horarios.where(
        (item) => item.idDisponibilidad != actualizado.idDisponibilidad,
      ),
      actualizado,
    ];
    _horarios = _ordenarHorarios(reemplazados);
  }

  List<HorarioDisponibilidad> _ordenarHorarios(
    List<HorarioDisponibilidad> lista,
  ) {
    final copia = List<HorarioDisponibilidad>.from(lista);
    copia.sort((a, b) {
      final comparacionFecha = a.fechaIso.compareTo(b.fechaIso);
      if (comparacionFecha != 0) {
        return comparacionFecha;
      }
      return a.minutosInicio.compareTo(b.minutosInicio);
    });
    return copia;
  }

  void _notificarSeguro() {
    if (!_fueDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _fueDisposed = true;
    super.dispose();
  }
}
