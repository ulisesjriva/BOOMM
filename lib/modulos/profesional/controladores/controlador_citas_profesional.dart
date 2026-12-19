import 'package:flutter/foundation.dart';

import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';

import '../modelos/cita_profesional.dart';
import '../modelos/horario_disponibilidad.dart';
import '../servicios/servicio_citas_profesional.dart';

class ControladorCitasProfesional extends ChangeNotifier {
  ControladorCitasProfesional({ServicioCitasProfesional? servicio})
    : _servicio = servicio ?? const ServicioCitasProfesional();

  static const int citasPorPagina = 3;

  final ServicioCitasProfesional _servicio;

  List<CitaProfesional> _citas = const <CitaProfesional>[];
  FiltroEstadoCitaProfesional _filtroSeleccionado =
      FiltroEstadoCitaProfesional.pendientes;
  String _textoBusqueda = '';
  FiltroAvanzadoCitasProfesional _filtroAvanzado =
      FiltroAvanzadoCitasProfesional.vacio;
  int _paginaActual = 1;

  bool _estaCargando = false;
  bool _estaProcesandoRespuesta = false;
  String? _idCitaEnProceso;

  String? _mensajeErrorCarga;
  String? _mensajeErrorOperacion;
  String? _mensajeExito;

  List<CitaProfesional> get citas => _citas;
  FiltroEstadoCitaProfesional get filtroSeleccionado => _filtroSeleccionado;
  String get textoBusqueda => _textoBusqueda;
  FiltroAvanzadoCitasProfesional get filtroAvanzado => _filtroAvanzado;

  bool get tieneBusquedaActiva => _textoBusqueda.trim().isNotEmpty;

  bool get tieneBusquedaOFiltrosActivos =>
      tieneBusquedaActiva || _filtroAvanzado.tieneFiltrosActivos;

  /// Opciones de duracion en minutos basadas en estandares clinicos (45 y 60 min)
  /// mas cualquier otra duracion real existente en las citas del profesional.
  List<int> get opcionesDuracionDisponibles {
    final conjunto = <int>{45, 60};
    for (final cita in _citas) {
      if (cita.duracionMinutos > 0) {
        conjunto.add(cita.duracionMinutos);
      }
    }
    final lista = conjunto.toList()..sort();
    return List<int>.unmodifiable(lista);
  }

  List<CitaProfesional> get citasFiltradas {
    final estadoFiltro = _filtroSeleccionado.valorEstado;
    final ahoraUtc = obtenerAhoraUtc();
    final resultado = _citas
        .where(
          (cita) =>
              cita.estado.trim().toLowerCase() == estadoFiltro &&
              _cumpleBusquedaYFiltrosAvanzados(cita),
        )
        .toList();

    resultado.sort((a, b) => _compararCitasParaVista(a, b, ahoraUtc));
    return List<CitaProfesional>.unmodifiable(resultado);
  }

  int get totalPaginas {
    final total = citasFiltradas.length;
    if (total <= 0) {
      return 1;
    }
    return ((total - 1) ~/ citasPorPagina) + 1;
  }

  int get paginaActual => _paginaActual.clamp(1, totalPaginas);

  List<CitaProfesional> get citasPaginaActual {
    final todas = citasFiltradas;
    if (todas.isEmpty) {
      return const <CitaProfesional>[];
    }
    final inicio = (paginaActual - 1) * citasPorPagina;
    if (inicio >= todas.length) {
      return const <CitaProfesional>[];
    }
    final fin = (inicio + citasPorPagina) > todas.length
        ? todas.length
        : (inicio + citasPorPagina);
    return List<CitaProfesional>.unmodifiable(todas.sublist(inicio, fin));
  }

  int get indiceInicioPaginaActual {
    if (citasFiltradas.isEmpty) {
      return 0;
    }
    return ((paginaActual - 1) * citasPorPagina) + 1;
  }

  int get indiceFinPaginaActual {
    if (citasFiltradas.isEmpty) {
      return 0;
    }
    return indiceInicioPaginaActual + citasPaginaActual.length - 1;
  }

  void irAPagina(int nuevaPagina) {
    final destino = nuevaPagina.clamp(1, totalPaginas);
    if (_paginaActual == destino) {
      return;
    }
    _paginaActual = destino;
    notifyListeners();
  }

  int _compararCitasParaVista(
    CitaProfesional a,
    CitaProfesional b,
    DateTime ahoraUtc,
  ) {
    if (_filtroSeleccionado == FiltroEstadoCitaProfesional.pendientes) {
      // Primero las solicitudes activas por confirmar (de la mas cercana a la mas lejana),
      // y al final las ya vencidas (de la mas reciente a la mas antigua).
      final aActiva = a.puedeResponder(referenciaUtc: ahoraUtc);
      final bActiva = b.puedeResponder(referenciaUtc: ahoraUtc);
      if (aActiva != bActiva) {
        return aActiva ? -1 : 1;
      }
      if (aActiva) {
        return _compararAscendenteFechaHora(a, b);
      }
      return _compararAscendenteFechaHora(b, a);
    }

    if (_filtroSeleccionado == FiltroEstadoCitaProfesional.confirmadas) {
      // Primero las sesiones en curso o futuras (de la mas proxima a la mas lejana),
      // y al final las sesiones ya concluidas.
      final aConcluida = a.yaConcluyoEnEcuador(referenciaUtc: ahoraUtc);
      final bConcluida = b.yaConcluyoEnEcuador(referenciaUtc: ahoraUtc);
      if (aConcluida != bConcluida) {
        return aConcluida ? 1 : -1;
      }
      if (!aConcluida) {
        return _compararAscendenteFechaHora(a, b);
      }
      return _compararAscendenteFechaHora(b, a);
    }

    // En Rechazadas y Canceladas mostramos primero las mas recientes.
    return _compararAscendenteFechaHora(b, a);
  }

  int _compararAscendenteFechaHora(CitaProfesional a, CitaProfesional b) {
    final cmpFecha = a.fechaIso.compareTo(b.fechaIso);
    if (cmpFecha != 0) {
      return cmpFecha;
    }
    return a.minutosInicio.compareTo(b.minutosInicio);
  }

  int cantidadFiltradaPorEstado(FiltroEstadoCitaProfesional filtro) {
    final estadoObjetivo = filtro.valorEstado;
    return _citas
        .where(
          (cita) =>
              cita.estado.trim().toLowerCase() == estadoObjetivo &&
              _cumpleBusquedaYFiltrosAvanzados(cita),
        )
        .length;
  }

  int get totalPendientes => _citas.where((c) => c.esPendiente).length;
  int get totalConfirmadas => _citas.where((c) => c.esConfirmada).length;
  int get totalFinalizadas => _citas.where((c) => c.esFinalizada).length;
  int get totalRechazadas => _citas.where((c) => c.esRechazada).length;
  int get totalCanceladas => _citas.where((c) => c.esCancelada).length;

  bool get estaCargando => _estaCargando;
  bool get estaProcesandoRespuesta => _estaProcesandoRespuesta;
  String? get idCitaEnProceso => _idCitaEnProceso;

  String? get mensajeErrorCarga => _mensajeErrorCarga;
  String? get mensajeErrorOperacion => _mensajeErrorOperacion;
  String? get mensajeExito => _mensajeExito;

  DateTime obtenerAhoraUtc() => _servicio.obtenerAhoraUtc();

  DateTime obtenerAhoraEnEcuador() {
    return HorarioDisponibilidad.obtenerAhoraEnEcuador(
      referenciaUtc: _servicio.obtenerAhoraUtc(),
    );
  }

  void limpiarMensajesOperacion() {
    _mensajeErrorOperacion = null;
    _mensajeExito = null;
    notifyListeners();
  }

  void cambiarFiltro(FiltroEstadoCitaProfesional nuevoFiltro) {
    if (_filtroSeleccionado == nuevoFiltro) {
      return;
    }
    _filtroSeleccionado = nuevoFiltro;
    _paginaActual = 1;
    _mensajeErrorOperacion = null;
    _mensajeExito = null;
    notifyListeners();
  }

  void actualizarTextoBusqueda(String valor) {
    if (_textoBusqueda == valor) {
      return;
    }
    _textoBusqueda = valor;
    _paginaActual = 1;
    notifyListeners();
  }

  void aplicarFiltroAvanzado(FiltroAvanzadoCitasProfesional nuevoFiltro) {
    _filtroAvanzado = nuevoFiltro;
    _paginaActual = 1;
    notifyListeners();
  }

  void quitarFiltroModalidad() {
    if (!_filtroAvanzado.tieneModalidadActiva) {
      return;
    }
    _filtroAvanzado = _filtroAvanzado.copiarCon(
      modalidad: FiltroAvanzadoCitasProfesional.opcionTodasModalidades,
    );
    _paginaActual = 1;
    notifyListeners();
  }

  void quitarFiltroRangoFecha() {
    if (!_filtroAvanzado.tieneRangoFechaActivo) {
      return;
    }
    _filtroAvanzado = _filtroAvanzado.copiarCon(
      rangoFecha: FiltroRangoFechaCitaProfesional.todos,
      limpiarFechasPersonalizadas: true,
    );
    _paginaActual = 1;
    notifyListeners();
  }

  void quitarFiltroDuracion() {
    if (!_filtroAvanzado.tieneDuracionActiva) {
      return;
    }
    _filtroAvanzado = _filtroAvanzado.copiarCon(limpiarDuracion: true);
    _paginaActual = 1;
    notifyListeners();
  }

  void limpiarBusquedaYFiltros() {
    if (!tieneBusquedaOFiltrosActivos && _paginaActual == 1) {
      return;
    }
    _textoBusqueda = '';
    _filtroAvanzado = FiltroAvanzadoCitasProfesional.vacio;
    _paginaActual = 1;
    notifyListeners();
  }

  bool _cumpleBusquedaYFiltrosAvanzados(CitaProfesional cita) {
    return _coincideBusqueda(cita) &&
        _coincideModalidad(cita) &&
        _coincideRangoFecha(cita) &&
        _coincideDuracion(cita);
  }

  bool _coincideBusqueda(CitaProfesional cita) {
    final consulta = _normalizarTexto(_textoBusqueda);
    if (consulta.isEmpty) {
      return true;
    }
    final textoIndexado = _normalizarTexto(
      '${cita.nombrePaciente} ${cita.fechaLegible} ${cita.fechaIso} '
      '${cita.rangoHorarioTexto} ${cita.modalidadProfesional}',
    );
    return textoIndexado.contains(consulta);
  }

  bool _coincideModalidad(CitaProfesional cita) {
    if (!_filtroAvanzado.tieneModalidadActiva) {
      return true;
    }
    return _normalizarTexto(cita.modalidadProfesional) ==
        _normalizarTexto(_filtroAvanzado.modalidad);
  }

  bool _coincideRangoFecha(CitaProfesional cita) {
    if (!_filtroAvanzado.tieneRangoFechaActivo) {
      return true;
    }

    final fechaCita = DateTime(
      cita.fecha.year,
      cita.fecha.month,
      cita.fecha.day,
    );
    final ahoraEc = obtenerAhoraEnEcuador();
    final hoyEc = DateTime(ahoraEc.year, ahoraEc.month, ahoraEc.day);

    switch (_filtroAvanzado.rangoFecha) {
      case FiltroRangoFechaCitaProfesional.todos:
        return true;
      case FiltroRangoFechaCitaProfesional.hoy:
        return fechaCita == hoyEc;
      case FiltroRangoFechaCitaProfesional.estaSemana:
        final inicioSemana = hoyEc.subtract(Duration(days: hoyEc.weekday - 1));
        final finSemana = inicioSemana.add(const Duration(days: 6));
        return !fechaCita.isBefore(inicioSemana) &&
            !fechaCita.isAfter(finSemana);
      case FiltroRangoFechaCitaProfesional.mesActual:
        return fechaCita.year == hoyEc.year && fechaCita.month == hoyEc.month;
      case FiltroRangoFechaCitaProfesional.personalizado:
        final inicioRaw = _filtroAvanzado.fechaPersonalizadaInicio;
        final finRaw = _filtroAvanzado.fechaPersonalizadaFin;
        if (inicioRaw == null || finRaw == null) {
          return true;
        }
        final inicio = DateTime(inicioRaw.year, inicioRaw.month, inicioRaw.day);
        final fin = DateTime(finRaw.year, finRaw.month, finRaw.day);
        return !fechaCita.isBefore(inicio) && !fechaCita.isAfter(fin);
    }
  }

  bool _coincideDuracion(CitaProfesional cita) {
    if (!_filtroAvanzado.tieneDuracionActiva) {
      return true;
    }
    return cita.duracionMinutos == _filtroAvanzado.duracionMinutos;
  }

  static String _normalizarTexto(String texto) {
    return texto
        .trim()
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u');
  }

  Future<void> cargarCitasPropias({
    bool conservarMensajesOperacion = false,
  }) async {
    _estaCargando = true;
    _mensajeErrorCarga = null;
    if (!conservarMensajesOperacion) {
      _mensajeErrorOperacion = null;
      _mensajeExito = null;
    }
    notifyListeners();

    try {
      final lista = await _servicio.listarCitasPropias();
      _citas = List<CitaProfesional>.unmodifiable(lista);
    } on ErrorCitasProfesional catch (error) {
      _mensajeErrorCarga = error.mensaje;
    } catch (_) {
      _mensajeErrorCarga = TraduccionesPsicobloom.tr(
        'No se pudieron cargar las solicitudes de citas. Inténtalo de nuevo.',
        'Could not load appointment requests. Please try again.',
      );
    } finally {
      _estaCargando = false;
      notifyListeners();
    }
  }

  Future<bool> aceptarSolicitud(String idCita) {
    return _responderSolicitud(idCita: idCita, decision: 'confirmada');
  }

  Future<bool> rechazarSolicitud(String idCita) {
    return _responderSolicitud(idCita: idCita, decision: 'rechazada');
  }

  bool puedeEliminarCita(CitaProfesional cita) {
    return cita.puedeEliminarDeBandeja(referenciaUtc: obtenerAhoraUtc());
  }

  bool puedeConfirmarAtencion(CitaProfesional cita) {
    return cita.puedeConfirmarAtencion(referenciaUtc: obtenerAhoraUtc());
  }

  /// Confirma en el servidor que una cita confirmada fue atendida.
  /// La validacion definitiva de horario y permisos ocurre en Supabase.
  Future<bool> finalizarCita(String idCita) async {
    if (_estaProcesandoRespuesta) {
      return false;
    }

    final idLimpio = idCita.trim();
    final indice = _citas.indexWhere((c) => c.idCita == idLimpio);
    if (indice < 0) {
      _mensajeErrorOperacion = TraduccionesPsicobloom.tr(
        'No se encontró la cita seleccionada.',
        'The selected appointment was not found.',
      );
      notifyListeners();
      return false;
    }

    final citaActual = _citas[indice];
    if (citaActual.esFinalizada) {
      _mensajeErrorOperacion = TraduccionesPsicobloom.tr(
        'Esta cita ya fue registrada como atención realizada.',
        'This appointment was already marked as completed care.',
      );
      notifyListeners();
      return false;
    }
    if (!citaActual.esConfirmada) {
      _mensajeErrorOperacion = TraduccionesPsicobloom.tr(
        'Solo puedes confirmar la atención de citas que estén confirmadas.',
        'You can only confirm care for confirmed appointments.',
      );
      notifyListeners();
      return false;
    }

    _estaProcesandoRespuesta = true;
    _idCitaEnProceso = idLimpio;
    _mensajeErrorOperacion = null;
    _mensajeExito = null;
    notifyListeners();

    try {
      final resultado = await _servicio.finalizarCita(idCita: idLimpio);

      final nuevaLista = List<CitaProfesional>.from(_citas);
      final posicion = nuevaLista.indexWhere(
        (c) => c.idCita == resultado.idCita,
      );
      if (posicion >= 0) {
        nuevaLista[posicion] = nuevaLista[posicion].copiarCon(
          estado: resultado.estado,
          finalizadaEn: resultado.finalizadaEn,
          finalizadaPor: resultado.finalizadaPor,
        );
      }
      _citas = List<CitaProfesional>.unmodifiable(nuevaLista);
      _mensajeExito = resultado.yaFinalizada
          ? TraduccionesPsicobloom.tr(
              'Atención realizada confirmada anteriormente.',
              'Completed care was already confirmed earlier.',
            )
          : TraduccionesPsicobloom.tr(
              'Atención realizada registrada. El paciente ya puede calificar su atención.',
              'Completed care recorded. The patient can now rate their care.',
            );
      _estaProcesandoRespuesta = false;
      _idCitaEnProceso = null;
      notifyListeners();

      await cargarCitasPropias(conservarMensajesOperacion: true);
      return true;
    } on ErrorCitasProfesional catch (error) {
      _mensajeErrorOperacion = error.mensaje;
      _estaProcesandoRespuesta = false;
      _idCitaEnProceso = null;
      notifyListeners();
      return false;
    } catch (_) {
      _mensajeErrorOperacion = TraduccionesPsicobloom.tr(
        'No se pudo confirmar la atención realizada. Inténtalo nuevamente.',
        'Could not confirm completed care. Please try again.',
      );
      _estaProcesandoRespuesta = false;
      _idCitaEnProceso = null;
      notifyListeners();
      return false;
    }
  }

  Future<bool> eliminarCitaDeBandeja(String idCita) async {
    final idLimpio = idCita.trim();
    final indice = _citas.indexWhere((c) => c.idCita == idLimpio);
    if (indice < 0) {
      return false;
    }

    final citaObjetivo = _citas[indice];
    if (!puedeEliminarCita(citaObjetivo)) {
      _mensajeErrorOperacion =
          citaObjetivo.estaEnCursoEnEcuador(referenciaUtc: obtenerAhoraUtc())
          ? TraduccionesPsicobloom.tr(
              'No puedes eliminar una cita mientras se encuentra en curso.',
              'You cannot hide an appointment while it is in progress.',
            )
          : TraduccionesPsicobloom.tr(
              'Solo puedes eliminar citas vencidas, canceladas, rechazadas o ya atendidas.',
              'You can only hide expired, cancelled, declined, or completed appointments.',
            );
      notifyListeners();
      return false;
    }

    final nuevaLista = List<CitaProfesional>.from(_citas)..removeAt(indice);
    _citas = List<CitaProfesional>.unmodifiable(nuevaLista);
    _paginaActual = _paginaActual.clamp(1, totalPaginas);
    _mensajeErrorOperacion = null;
    notifyListeners();

    await _servicio.ocultarCitaDeBandeja(idLimpio);
    return true;
  }

  Future<void> restaurarCitaEnBandeja(CitaProfesional cita) async {
    await _servicio.restaurarCitaEnBandeja(cita.idCita);
    if (_citas.any((c) => c.idCita == cita.idCita)) {
      return;
    }
    final nuevaLista = List<CitaProfesional>.from(_citas)..add(cita);
    nuevaLista.sort(_compararAscendenteFechaHora);
    _citas = List<CitaProfesional>.unmodifiable(nuevaLista);
    _paginaActual = _paginaActual.clamp(1, totalPaginas);
    notifyListeners();
  }

  Future<bool> _responderSolicitud({
    required String idCita,
    required String decision,
  }) async {
    if (_estaProcesandoRespuesta) {
      return false;
    }

    final idLimpio = idCita.trim();
    final indice = _citas.indexWhere((c) => c.idCita == idLimpio);
    if (indice < 0) {
      _mensajeErrorOperacion =
          'No se encontró la solicitud de cita seleccionada.';
      notifyListeners();
      return false;
    }

    final citaActual = _citas[indice];
    if (!citaActual.esPendiente) {
      _mensajeErrorOperacion = 'Esta solicitud ya fue respondida anteriormente y no puede modificarse.';
      notifyListeners();
      return false;
    }

    final sigueEnFuturo = citaActual.esFuturoEnEcuador(
      referenciaUtc: _servicio.obtenerAhoraUtc(),
    );
    if (!sigueEnFuturo) {
      _mensajeErrorOperacion = 'No puedes responder una solicitud cuyo horario ya ha comenzado (hora de Ecuador continental).';
      notifyListeners();
      return false;
    }

    _estaProcesandoRespuesta = true;
    _idCitaEnProceso = idLimpio;
    _mensajeErrorOperacion = null;
    _mensajeExito = null;
    notifyListeners();

    try {
      final citaActualizada = await _servicio.responderSolicitudCita(
        idCita: idLimpio,
        decision: decision,
      );

      final nuevaLista = List<CitaProfesional>.from(_citas);
      final posicion = nuevaLista.indexWhere(
        (c) => c.idCita == citaActualizada.idCita,
      );
      if (posicion >= 0) {
        nuevaLista[posicion] = citaActualizada;
      }
      _citas = List<CitaProfesional>.unmodifiable(nuevaLista);

      final decisionNormalizada = decision.trim().toLowerCase();
      final esAceptacion =
          decisionNormalizada == 'confirmada' ||
          decisionNormalizada == 'aceptar' ||
          decisionNormalizada == 'aceptada';

      String? mensajeResultado;
      if (citaActualizada.esConfirmada) {
        mensajeResultado = 'Solicitud aceptada. La cita quedó confirmada y el horario permanece reservado.';
      } else if (citaActualizada.esRechazada) {
        mensajeResultado = 'Solicitud rechazada. La cita se conservó en el historial y el horario quedó nuevamente disponible.';
      } else if (citaActualizada.esPendiente && esAceptacion) {
        mensajeResultado = 'Solicitud aceptada. Quedó pendiente de adelanto y el horario permanece reservado mientras el paciente envía su comprobante.';
      } else {
        _mensajeErrorOperacion =
            'El servidor devolvió un estado inesperado (${citaActualizada.estado}) al registrar tu respuesta. Actualiza las solicitudes para verificar el estado real.';
        _estaProcesandoRespuesta = false;
        _idCitaEnProceso = null;
        notifyListeners();
        await cargarCitasPropias(conservarMensajesOperacion: true);
        return false;
      }

      _mensajeExito = mensajeResultado;
      _estaProcesandoRespuesta = false;
      _idCitaEnProceso = null;
      notifyListeners();

      await cargarCitasPropias(conservarMensajesOperacion: true);
      return true;
    } on ErrorCitasProfesional catch (error) {
      _mensajeErrorOperacion = error.mensaje;
      _estaProcesandoRespuesta = false;
      _idCitaEnProceso = null;
      if (error.esSolicitudYaRespondida) {
        notifyListeners();
        await cargarCitasPropias(conservarMensajesOperacion: true);
      } else {
        notifyListeners();
      }
      return false;
    } catch (_) {
      _mensajeErrorOperacion = 'No se pudo registrar tu respuesta sobre la solicitud. Inténtalo nuevamente.';
      _estaProcesandoRespuesta = false;
      _idCitaEnProceso = null;
      notifyListeners();
      return false;
    }
  }
}
