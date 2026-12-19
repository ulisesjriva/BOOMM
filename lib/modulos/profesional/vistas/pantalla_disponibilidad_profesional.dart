import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/calendario_mensual_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/hoja_exportacion_horarios_citas.dart';
import 'package:boom/nucleo/componentes/ilustracion_adaptativa_bloom.dart';
import 'package:boom/nucleo/servicios/servicio_exportacion_agenda_citas.dart';
import 'package:boom/nucleo/servicios/servicio_importacion_horarios.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

import '../controladores/controlador_citas_profesional.dart';
import '../controladores/controlador_disponibilidad_profesional.dart';
import '../modelos/cita_profesional.dart';
import '../modelos/horario_disponibilidad.dart';
import '../servicios/servicio_disponibilidad_profesional.dart';

enum _AccionDetalleHorario { editar, eliminar }

class PantallaDisponibilidadProfesional extends StatefulWidget {
  const PantallaDisponibilidadProfesional({
    super.key,
    this.controlador,
    this.controladorCitas,
    this.servicio,
    this.nombreProfesional,
    this.fechaInicialEnfocada,
    this.estaPendienteAprobacion = false,
    this.esVistaIntegrada = false,
    this.alIrASolicitudes,
    this.botonMenuIzquierdo,
    this.botonNotificacionesDerecho,
    this.selectorArchivos =
        ServicioImportacionHorarios.seleccionarArchivosCsvOExcel,
    this.guardadorArchivo =
        ServicioExportacionAgendaCitas.guardarArchivoEnDispositivo,
  });

  final ControladorDisponibilidadProfesional? controlador;
  final ControladorCitasProfesional? controladorCitas;
  final ServicioDisponibilidadProfesional? servicio;
  final String? nombreProfesional;
  final DateTime? fechaInicialEnfocada;
  final bool estaPendienteAprobacion;
  final bool esVistaIntegrada;
  final VoidCallback? alIrASolicitudes;
  final Widget? botonMenuIzquierdo;
  final Widget? botonNotificacionesDerecho;
  final SelectorArchivosHorarios selectorArchivos;
  final GuardadorArchivoExportacion guardadorArchivo;

  @override
  State<PantallaDisponibilidadProfesional> createState() =>
      _PantallaDisponibilidadProfesionalState();
}

class _PantallaDisponibilidadProfesionalState
    extends State<PantallaDisponibilidadProfesional>
    with WidgetsBindingObserver {
  static const int _minutosMinimosHorarioHoy = 30;
  static const int _ultimoMinutoDelDia = 23 * 60 + 59;
  static const String _mensajeSinHorasHoy =
      'Ya no quedan horas disponibles para agregar hoy. Elige otro día.';

  late final ControladorDisponibilidadProfesional _controlador;
  late final bool _esControladorPropio;

  late final TextEditingController _controladorFecha;
  late final TextEditingController _controladorHoraInicio;
  late final TextEditingController _controladorHoraFin;
  late final TextEditingController _controladorDuracionMinutos;
  late final TextEditingController _controladorDescansoMinutos;
  late final TextEditingController _controladorMotivoDiaNoLaborable;

  final ScrollController _controladorScrollAgenda = ScrollController();
  final GlobalKey _claveTarjetaHoy = GlobalKey();
  final Map<String, GlobalKey> _clavesTarjetasPorFecha = <String, GlobalKey>{};
  late DateTime _mesVisible;
  late DateTime _fechaSeleccionada;
  late DateTime _lunesSemanaVisible;
  late String _ultimaFechaObservadaIso;
  String? _fechaEnfocadaIso;
  String? _idHorarioEnEdicion;
  String? _errorFormularioLocal;
  bool _usarIntervaloUnicoLibre = false;
  bool _mostrarTodosLosDiasDelMes = false;
  bool _hayModalAbierto = false;
  bool _eliminacionEnCurso = false;
  String? _ultimoMensajeExitoMostrado;
  final Set<String> _clavesIntervalosDescartados = <String>{};

  String _claveIntervaloPropuesto(IntervaloHorarioPropuesto intervalo) =>
      '${intervalo.horaInicio}-${intervalo.horaFin}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.controlador != null) {
      _controlador = widget.controlador!;
      _esControladorPropio = false;
    } else {
      _controlador = ControladorDisponibilidadProfesional(
        servicio: widget.servicio,
      );
      _esControladorPropio = true;
    }

    final ahoraEcuador = _controlador.ahoraEnEcuador;
    final hoySoloDia = HorarioDisponibilidad.normalizarFechaSoloDia(
      ahoraEcuador,
    );
    _ultimaFechaObservadaIso = HorarioDisponibilidad.formatearFechaIso(
      hoySoloDia,
    );
    final fechaInicial = widget.fechaInicialEnfocada != null
        ? HorarioDisponibilidad.normalizarFechaSoloDia(
            widget.fechaInicialEnfocada!,
          )
        : hoySoloDia;
    _fechaSeleccionada = fechaInicial;
    _mesVisible = CalendarioMensualBloom.obtenerPrimerDiaDelMes(fechaInicial);
    _fechaEnfocadaIso = HorarioDisponibilidad.formatearFechaIso(fechaInicial);
    _lunesSemanaVisible = HorarioDisponibilidad.obtenerLunesDeSemana(
      fechaInicial,
    );

    final mananaEcuador = ahoraEcuador.add(const Duration(days: 1));
    _controladorFecha = TextEditingController(
      text: HorarioDisponibilidad.formatearFechaIso(mananaEcuador),
    );
    _controladorHoraInicio = TextEditingController();
    _controladorHoraFin = TextEditingController();
    _controladorDuracionMinutos = TextEditingController();
    _controladorDescansoMinutos = TextEditingController();
    _controladorMotivoDiaNoLaborable = TextEditingController();
    _controlador.addListener(_alCambiarControladorDisponibilidad);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (_esControladorPropio ||
          (!_controlador.tieneHorarios && !_controlador.estaCargando)) {
        _controlador.cargarHorarios().then((_) {
          _programarDesplazamientoATarjetaHoy();
        });
      } else {
        _programarDesplazamientoATarjetaHoy();
      }
    });
  }

  void _alCambiarControladorDisponibilidad() {
    if (!mounted) return;
    final mensajeExitoActual = _controlador.mensajeExito;
    if (mensajeExitoActual == null) {
      _ultimoMensajeExitoMostrado = null;
    } else if (mensajeExitoActual != _ultimoMensajeExitoMostrado) {
      _ultimoMensajeExitoMostrado = mensajeExitoActual;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        AvisoTemporalBloom.mostrarExito(
          context,
          mensaje: mensajeExitoActual,
          clave: const Key('bannerExitoDisponibilidad'),
        );
      });
    }
  }

  @override
  void dispose() {
    _controlador.removeListener(_alCambiarControladorDisponibilidad);
    WidgetsBinding.instance.removeObserver(this);
    _controladorScrollAgenda.dispose();
    _controladorFecha.dispose();
    _controladorHoraInicio.dispose();
    _controladorHoraFin.dispose();
    _controladorDuracionMinutos.dispose();
    _controladorDescansoMinutos.dispose();
    _controladorMotivoDiaNoLaborable.dispose();
    if (_esControladorPropio) {
      _controlador.dispose();
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant PantallaDisponibilidadProfesional oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nuevaFecha = widget.fechaInicialEnfocada;
    if (nuevaFecha != null && nuevaFecha != oldWidget.fechaInicialEnfocada) {
      final normalizada = HorarioDisponibilidad.normalizarFechaSoloDia(
        nuevaFecha,
      );
      setState(() {
        _fechaSeleccionada = normalizada;
        _mesVisible = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
          normalizada,
        );
        _lunesSemanaVisible = HorarioDisponibilidad.obtenerLunesDeSemana(
          normalizada,
        );
        _fechaEnfocadaIso = HorarioDisponibilidad.formatearFechaIso(
          normalizada,
        );
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _sincronizarConFechaActualAlReanudar();
    }
  }

  void _sincronizarConFechaActualAlReanudar() {
    final ahoraEcuador = _controlador.ahoraEnEcuador;
    final hoySoloDia = HorarioDisponibilidad.normalizarFechaSoloDia(
      ahoraEcuador,
    );
    final hoyIsoActual = HorarioDisponibilidad.formatearFechaIso(hoySoloDia);
    final primerDiaMesActual = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
      hoySoloDia,
    );

    final cambioDia = hoyIsoActual != _ultimaFechaObservadaIso;
    final mesVisibleQuedoPasado = _mesVisible.isBefore(primerDiaMesActual);

    setState(() {
      _ultimaFechaObservadaIso = hoyIsoActual;
      if (mesVisibleQuedoPasado) {
        _mesVisible = primerDiaMesActual;
        _fechaSeleccionada = hoySoloDia;
        _lunesSemanaVisible = HorarioDisponibilidad.obtenerLunesDeSemana(
          hoySoloDia,
        );
        _fechaEnfocadaIso = hoyIsoActual;
      } else if (cambioDia && _mesVisible == primerDiaMesActual) {
        _fechaSeleccionada = hoySoloDia;
        _lunesSemanaVisible = HorarioDisponibilidad.obtenerLunesDeSemana(
          hoySoloDia,
        );
        _fechaEnfocadaIso = hoyIsoActual;
      }
    });
    if (cambioDia || mesVisibleQuedoPasado) {
      _programarDesplazamientoATarjetaHoy();
    }
  }

  Future<void> _recargarAgendaDesdeGesto() async {
    _sincronizarConFechaActualAlReanudar();
    await _controlador.cargarHorarios();
  }

  GlobalKey _obtenerClaveTarjetaDia(String fechaIso, {required bool esHoy}) {
    if (esHoy) {
      return _claveTarjetaHoy;
    }
    return _clavesTarjetasPorFecha.putIfAbsent(fechaIso, GlobalKey.new);
  }

  void _seleccionarDiaEnCalendario(DateTime fechaDia) {
    final normalizada = HorarioDisponibilidad.normalizarFechaSoloDia(fechaDia);
    final fechaIso = HorarioDisponibilidad.formatearFechaIso(normalizada);
    setState(() {
      _fechaSeleccionada = normalizada;
      _mesVisible = CalendarioMensualBloom.obtenerPrimerDiaDelMes(normalizada);
      _lunesSemanaVisible = HorarioDisponibilidad.obtenerLunesDeSemana(
        normalizada,
      );
      _fechaEnfocadaIso = fechaIso;
    });
  }

  void _cambiarMesAgenda(DateTime nuevoMes) {
    final primerDiaMesActual = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
      _controlador.ahoraEnEcuador,
    );
    final mesNormalizado = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
      nuevoMes,
    );
    final destinoMes = mesNormalizado.isBefore(primerDiaMesActual)
        ? primerDiaMesActual
        : mesNormalizado;

    final hoySoloDia = HorarioDisponibilidad.normalizarFechaSoloDia(
      _controlador.ahoraEnEcuador,
    );
    DateTime nuevaSeleccion;
    if (destinoMes.year == hoySoloDia.year &&
        destinoMes.month == hoySoloDia.month) {
      nuevaSeleccion = hoySoloDia;
    } else {
      final horariosMes = _controlador.horariosPorMes(destinoMes);
      nuevaSeleccion = horariosMes.isNotEmpty
          ? HorarioDisponibilidad.normalizarFechaSoloDia(
              horariosMes.first.fecha,
            )
          : destinoMes;
    }

    _controlador.limpiarMensajes();
    setState(() {
      _errorFormularioLocal = null;
      _mesVisible = destinoMes;
      _fechaSeleccionada = nuevaSeleccion;
      _lunesSemanaVisible = HorarioDisponibilidad.obtenerLunesDeSemana(
        nuevaSeleccion,
      );
      _fechaEnfocadaIso = HorarioDisponibilidad.formatearFechaIso(
        nuevaSeleccion,
      );
    });
  }

  void _irAMesActual() {
    final hoySoloDia = HorarioDisponibilidad.normalizarFechaSoloDia(
      _controlador.ahoraEnEcuador,
    );
    final hoyIso = HorarioDisponibilidad.formatearFechaIso(hoySoloDia);
    _controlador.limpiarMensajes();
    setState(() {
      _errorFormularioLocal = null;
      _mesVisible = CalendarioMensualBloom.obtenerPrimerDiaDelMes(hoySoloDia);
      _fechaSeleccionada = hoySoloDia;
      _lunesSemanaVisible = HorarioDisponibilidad.obtenerLunesDeSemana(
        hoySoloDia,
      );
      _fechaEnfocadaIso = hoyIso;
    });
    _programarDesplazamientoATarjetaHoy();
  }

  Future<void> _importarArchivosHorariosEnAgenda() async {
    if (_controlador.estaProcesandoAccion || _controlador.estaCargando) {
      return;
    }
    _controlador.limpiarMensajes();
    List<ArchivoHorarioEntrada> archivos;
    try {
      archivos = await widget.selectorArchivos();
    } catch (_) {
      if (!mounted) return;
      _mostrarAvisoRapido(
        'No se pudo abrir el selector de archivos. Inténtalo nuevamente.',
        esError: true,
      );
      return;
    }
    if (archivos.isEmpty || !mounted) {
      return;
    }

    final resultado = await _controlador.importarHorariosDesdeArchivos(
      archivos,
    );
    if (!mounted) return;

    if (resultado.horariosNuevos.isNotEmpty) {
      final primeraFecha = HorarioDisponibilidad.normalizarFechaSoloDia(
        resultado.horariosNuevos.first.fecha,
      );
      setState(() {
        _fechaSeleccionada = primeraFecha;
        _mesVisible = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
          primeraFecha,
        );
        _lunesSemanaVisible = HorarioDisponibilidad.obtenerLunesDeSemana(
          primeraFecha,
        );
        _fechaEnfocadaIso = HorarioDisponibilidad.formatearFechaIso(
          primeraFecha,
        );
      });
    }

    await DialogosArchivosAgendaBloom.mostrarResumenImportacion(
      context: context,
      resultado: resultado,
    );
  }

  Future<void> _descargarPlantillaDesdeAgenda() async {
    final formato =
        await DialogosArchivosAgendaBloom.mostrarSelectorFormatoPlantilla(
          context: context,
        );
    if (formato == null || !mounted) return;

    final plantilla = ServicioExportacionAgendaCitas.generarPlantillaHorarios(
      formato: formato,
      referenciaEcuador: _controlador.ahoraEnEcuador,
    );
    try {
      final ruta = await widget.guardadorArchivo(
        nombreArchivo: plantilla.nombreArchivo,
        bytes: plantilla.bytes,
        tipoMime: plantilla.formato.tipoMime,
        tituloDialogo: 'Guardar plantilla de horarios',
      );
      if (!mounted || ruta == null) return;
      _mostrarAvisoRapido(
        'Plantilla ${plantilla.formato.nombreCorto} descargada (${plantilla.nombreArchivo}).',
        esError: false,
      );
    } catch (_) {
      if (!mounted) return;
      _mostrarAvisoRapido(
        'No se pudo guardar la plantilla en el dispositivo.',
        esError: true,
      );
    }
  }

  Future<void> _exportarHorariosDesdeAgenda() async {
    final citasActuales =
        widget.controladorCitas?.citas ?? const <CitaProfesional>[];
    final totalRegistros = _controlador.horarios.length;
    final formato =
        await DialogosArchivosAgendaBloom.mostrarSelectorFormatoExportacion(
          context: context,
          titulo: context.tr('Descargar mis horarios', 'Download my schedule'),
          subtitulo: context.tr(
            'Exporta tus horarios y citas vinculadas siempre actualizados.',
            'Export your up-to-date time slots and linked appointments.',
          ),
          totalRegistros: totalRegistros,
          prefijoClaveOpcion: 'opcionExportarAgenda',
        );
    if (formato == null || !mounted) return;

    final archivo = ServicioExportacionAgendaCitas.generarReporteProfesional(
      formato: formato,
      horarios: _controlador.horarios,
      citas: citasActuales,
      diasNoLaborables: _controlador.mapaDiasNoLaborables,
      nombreProfesional: widget.nombreProfesional ?? 'Profesional PsicoBloom',
      referenciaEcuador: _controlador.ahoraEnEcuador,
    );

    try {
      final ruta = await widget.guardadorArchivo(
        nombreArchivo: archivo.nombreArchivo,
        bytes: archivo.bytes,
        tipoMime: archivo.formato.tipoMime,
        tituloDialogo: 'Guardar reporte de horarios',
      );
      if (!mounted || ruta == null) return;
      _mostrarAvisoRapido(
        'Horarios exportados en ${archivo.formato.nombreCorto} (${archivo.nombreArchivo}).',
        esError: false,
      );
    } catch (_) {
      if (!mounted) return;
      _mostrarAvisoRapido(
        'No se pudo guardar el archivo exportado. Inténtalo nuevamente.',
        esError: true,
      );
    }
  }

  void _mostrarAvisoRapido(String mensaje, {required bool esError}) {
    if (!mounted) return;
    AvisoTemporalBloom.mostrar(
      context,
      mensaje: mensaje,
      tipo: esError ? TipoAvisoTemporal.error : TipoAvisoTemporal.exito,
    );
  }

  Future<void> _confirmarYLimpiarHorariosDelDia(DateTime fechaDia) async {
    final eliminables = _controlador.horariosEliminablesPorFecha(fechaDia);
    if (eliminables.isEmpty || _controlador.estaProcesandoAccion) {
      return;
    }

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) {
        return AlertDialog(
          key: const Key('dialogoConfirmarLimpiarHorariosDia'),
          backgroundColor: context.paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Row(
            children: <Widget>[
              Icon(
                Icons.delete_sweep_outlined,
                color: context.paleta.colorError,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Eliminar horarios libres del día',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'Se eliminarán ${eliminables.length} horario(s) sin citas vinculadas del '
            '${HorarioDisponibilidad.formatearFechaCompletaDia(fechaDia)}.\n\n'
            'Los intervalos reservados o con citas activas se conservarán intactos.',
            style: TextStyle(
              fontSize: 13.5,
              color: context.paleta.colorTexto,
              height: 1.35,
            ),
          ),
          actions: <Widget>[
            TextButton(
              key: const Key('botonCancelarLimpiarHorariosDia'),
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              key: const Key('botonConfirmarLimpiarHorariosDia'),
              style: ElevatedButton.styleFrom(
                backgroundColor: context.paleta.colorError,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 40),
              ),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              child: Text('Eliminar (${eliminables.length})'),
            ),
          ],
        );
      },
    );

    if (confirmado == true && mounted) {
      await _controlador.eliminarHorariosLibresEnFecha(fechaDia);
    }
  }

  void _programarDesplazamientoATarjetaHoy() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (_controladorScrollAgenda.hasClients &&
          _controladorScrollAgenda.offset > 0) {
        _controladorScrollAgenda.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  bool _esFechaDeHoy(DateTime fecha) {
    final hoy = HorarioDisponibilidad.normalizarFechaSoloDia(
      _controlador.ahoraEnEcuador,
    );
    return HorarioDisponibilidad.normalizarFechaSoloDia(fecha) == hoy;
  }

  bool _quedanHorasDisponiblesHoy([DateTime? referencia]) {
    final ahora = referencia ?? _controlador.ahoraEnEcuador;
    final minutosActuales = ahora.hour * 60 + ahora.minute;
    return minutosActuales + _minutosMinimosHorarioHoy <= _ultimoMinutoDelDia;
  }

  DateTime? _parsearFechaTexto(String texto) {
    final limpio = texto.trim();
    final partes = limpio.split('-');
    if (partes.length != 3) {
      return null;
    }
    final anio = int.tryParse(partes[0]);
    final mes = int.tryParse(partes[1]);
    final dia = int.tryParse(partes[2]);
    if (anio == null ||
        mes == null ||
        dia == null ||
        mes < 1 ||
        mes > 12 ||
        dia < 1 ||
        dia > 31) {
      return null;
    }
    final fecha = DateTime(anio, mes, dia);
    if (fecha.year != anio || fecha.month != mes || fecha.day != dia) {
      return null;
    }
    return fecha;
  }

  Future<void> _seleccionarFechaConCalendario({
    VoidCallback? alActualizarModal,
  }) async {
    final hoyEcuador = HorarioDisponibilidad.normalizarFechaSoloDia(
      _controlador.ahoraEnEcuador,
    );
    final fechaActualCampo =
        _parsearFechaTexto(_controladorFecha.text) ??
        hoyEcuador.add(const Duration(days: 1));
    final fechaLimite = hoyEcuador.add(const Duration(days: 365));
    final fechaInicial = fechaActualCampo.isBefore(hoyEcuador)
        ? hoyEcuador
        : (fechaActualCampo.isAfter(fechaLimite)
              ? fechaLimite
              : fechaActualCampo);

    final seleccionada = await showDatePicker(
      context: context,
      initialDate: fechaInicial,
      firstDate: hoyEcuador,
      lastDate: fechaLimite,
      helpText: 'Selecciona la fecha del horario',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (seleccionada != null && mounted) {
      setState(() {
        _controladorFecha.text = HorarioDisponibilidad.formatearFechaIso(
          seleccionada,
        );
        _errorFormularioLocal = null;
      });
      alActualizarModal?.call();
    }
  }

  Future<void> _seleccionarHoraConReloj({
    required bool esInicio,
    VoidCallback? alActualizarModal,
  }) async {
    final textoActual = esInicio
        ? _controladorHoraInicio.text
        : _controladorHoraFin.text;
    final minutos = HorarioDisponibilidad.convertirHoraAMinutos(textoActual);
    final horaInicial = minutos != null
        ? TimeOfDay(hour: minutos ~/ 60, minute: minutos % 60)
        : (esInicio
              ? const TimeOfDay(hour: 9, minute: 0)
              : const TimeOfDay(hour: 12, minute: 0));

    final seleccionada = await showTimePicker(
      context: context,
      initialTime: horaInicial,
      helpText: esInicio
          ? 'Selecciona la hora de inicio'
          : 'Selecciona la hora de finalización',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (seleccionada != null && mounted) {
      final textoFormateado =
          '${seleccionada.hour.toString().padLeft(2, '0')}:'
          '${seleccionada.minute.toString().padLeft(2, '0')}';
      setState(() {
        if (esInicio) {
          _controladorHoraInicio.text = textoFormateado;
        } else {
          _controladorHoraFin.text = textoFormateado;
        }
        _clavesIntervalosDescartados.clear();
        _errorFormularioLocal = null;
      });
      alActualizarModal?.call();
    }
  }

  void _prepararNuevoHorario({DateTime? fechaPreseleccionada}) {
    final fechaBase =
        fechaPreseleccionada ??
        _controlador.ahoraEnEcuador.add(const Duration(days: 1));
    _controlador.limpiarMensajes();
    setState(() {
      _idHorarioEnEdicion = null;
      _usarIntervaloUnicoLibre = false;
      _controladorFecha.text = HorarioDisponibilidad.formatearFechaIso(
        fechaBase,
      );
      _controladorHoraInicio.text = '00:00';
      _controladorHoraFin.text = '00:00';
      _controladorDuracionMinutos.text = '0';
      _controladorDescansoMinutos.text = '0';
      _clavesIntervalosDescartados.clear();
      _errorFormularioLocal = null;
    });
  }

  Future<void> _abrirModalFormularioHorario({
    HorarioDisponibilidad? horarioParaEditar,
    DateTime? fechaPreseleccionada,
  }) async {
    if (horarioParaEditar != null) {
      _controlador.limpiarMensajes();
      setState(() {
        _idHorarioEnEdicion = horarioParaEditar.idDisponibilidad;
        _usarIntervaloUnicoLibre = true;
        _controladorFecha.text = horarioParaEditar.fechaIso;
        _controladorHoraInicio.text = horarioParaEditar.horaInicioNormalizada;
        _controladorHoraFin.text = horarioParaEditar.horaFinNormalizada;
        _controladorDuracionMinutos.text = horarioParaEditar.duracionMinutos
            .toString();
        _clavesIntervalosDescartados.clear();
        _errorFormularioLocal = null;
      });
    } else {
      _prepararNuevoHorario(
        fechaPreseleccionada: fechaPreseleccionada ?? _fechaSeleccionada,
      );
    }

    setState(() => _hayModalAbierto = true);
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: context.paleta.colorSuperficie,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (contextoModal) {
          return StatefulBuilder(
            builder: (contextoEstadoModal, actualizarModal) {
              return AnimatedBuilder(
                animation: _controlador,
                builder: (_, _) {
                  final rellenoTeclado = MediaQuery.viewInsetsOf(contextoModal)
                      .bottom;
                  return Padding(
                    padding: EdgeInsets.only(bottom: rellenoTeclado),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                      child: _construirContenidoFormularioModal(
                        contextoModal: contextoModal,
                        alActualizarModal: () => actualizarModal(() {}),
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      );
    } finally {
      if (mounted) {
        if (_controlador.mensajeError != null) {
          _controlador.limpiarMensajes();
        }
        setState(() {
          _hayModalAbierto = false;
          _errorFormularioLocal = null;
        });
      }
    }
  }

  Future<void> _guardarHorarioDesdeFormulario({
    BuildContext? contextoModal,
    VoidCallback? alActualizarModal,
  }) async {
    final fechaParseada = _parsearFechaTexto(_controladorFecha.text);
    if (fechaParseada == null) {
      setState(() {
        _errorFormularioLocal = 'Ingresa una fecha válida en formato AAAA-MM-DD (por ejemplo, 2026-11-20).';
      });
      alActualizarModal?.call();
      return;
    }

    final hoySoloDia = HorarioDisponibilidad.normalizarFechaSoloDia(
      _controlador.ahoraEnEcuador,
    );
    if (HorarioDisponibilidad.normalizarFechaSoloDia(fechaParseada)
        .isBefore(hoySoloDia)) {
      setState(() {
        _errorFormularioLocal =
            'No puedes seleccionar una fecha anterior a hoy.';
      });
      alActualizarModal?.call();
      return;
    }

    if (_idHorarioEnEdicion == null &&
        _esFechaDeHoy(fechaParseada) &&
        !_quedanHorasDisponiblesHoy()) {
      setState(() {
        _errorFormularioLocal = _mensajeSinHorasHoy;
      });
      alActualizarModal?.call();
      return;
    }

    setState(() {
      _errorFormularioLocal = null;
    });
    alActualizarModal?.call();

    final horaInicio = _controladorHoraInicio.text.trim();
    final horaFin = _controladorHoraFin.text.trim();

    if (_idHorarioEnEdicion != null) {
      final exito = await _controlador.editarHorario(
        idDisponibilidad: _idHorarioEnEdicion!,
        fecha: fechaParseada,
        horaInicio: horaInicio,
        horaFin: horaFin,
      );
      if (exito && mounted) {
        final normalizada = HorarioDisponibilidad.normalizarFechaSoloDia(
          fechaParseada,
        );
        setState(() {
          _idHorarioEnEdicion = null;
          _fechaSeleccionada = normalizada;
          _mesVisible = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
            normalizada,
          );
          _fechaEnfocadaIso = HorarioDisponibilidad.formatearFechaIso(
            normalizada,
          );
          _lunesSemanaVisible = HorarioDisponibilidad.obtenerLunesDeSemana(
            normalizada,
          );
        });
        if (contextoModal != null && contextoModal.mounted) {
          Navigator.of(contextoModal).pop();
        }
        _mostrarAvisoRapido(
          _controlador.mensajeExito ?? 'Horario agregado correctamente.',
          esError: false,
        );
      } else {
        alActualizarModal?.call();
      }
      return;
    }

    if (_usarIntervaloUnicoLibre) {
      final exito = await _controlador.crearHorario(
        fecha: fechaParseada,
        horaInicio: horaInicio,
        horaFin: horaFin,
      );
      if (exito && mounted) {
        final normalizada = HorarioDisponibilidad.normalizarFechaSoloDia(
          fechaParseada,
        );
        setState(() {
          _fechaSeleccionada = normalizada;
          _mesVisible = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
            normalizada,
          );
          _fechaEnfocadaIso = HorarioDisponibilidad.formatearFechaIso(
            normalizada,
          );
          _lunesSemanaVisible = HorarioDisponibilidad.obtenerLunesDeSemana(
            normalizada,
          );
        });
        if (contextoModal != null && contextoModal.mounted) {
          Navigator.of(contextoModal).pop();
        }
        _mostrarAvisoRapido(
          _controlador.mensajeExito ?? 'Horario agregado correctamente.',
          esError: false,
        );
      } else {
        alActualizarModal?.call();
      }
      return;
    }

    final duracionMinutos = int.tryParse(
      _controladorDuracionMinutos.text.trim(),
    );
    final textoDescanso = _controladorDescansoMinutos.text.trim();
    final descansoMinutos = textoDescanso.isEmpty
        ? 0
        : int.tryParse(textoDescanso);

    if (duracionMinutos == null || duracionMinutos <= 0) {
      setState(() {
        _errorFormularioLocal =
            'Ingresa una duración válida mayor a 0 minutos para cada cita.';
      });
      alActualizarModal?.call();
      return;
    }
    if (descansoMinutos == null || descansoMinutos < 0) {
      setState(() {
        _errorFormularioLocal =
            'Ingresa un descanso válido mayor o igual a 0 minutos.';
      });
      alActualizarModal?.call();
      return;
    }

    final intervalosGenerados = _controlador.previsualizarIntervalosJornada(
      fecha: fechaParseada,
      horaInicio: horaInicio,
      horaFin: horaFin,
      duracionMinutos: duracionMinutos,
      descansoMinutos: descansoMinutos,
    );
    final intervalosRestantes = intervalosGenerados
        .where(
          (item) => !_clavesIntervalosDescartados.contains(
            _claveIntervaloPropuesto(item),
          ),
        )
        .toList(growable: false);

    if (intervalosGenerados.isNotEmpty && intervalosRestantes.isEmpty) {
      setState(() {
        _errorFormularioLocal = 'Quitaste todos los intervalos de la vista previa. Selecciona al menos uno para agregar.';
      });
      alActualizarModal?.call();
      return;
    }

    final bool exito;
    if (_clavesIntervalosDescartados.isNotEmpty &&
        intervalosRestantes.length < intervalosGenerados.length) {
      exito = await _controlador.crearHorariosSeleccionados(
        fecha: fechaParseada,
        intervalos: intervalosRestantes,
      );
    } else {
      exito = await _controlador.crearHorariosEnJornada(
        fecha: fechaParseada,
        horaInicio: horaInicio,
        horaFin: horaFin,
        duracionMinutos: duracionMinutos,
        descansoMinutos: descansoMinutos,
      );
    }
    if (exito && mounted) {
      final normalizada = HorarioDisponibilidad.normalizarFechaSoloDia(
        fechaParseada,
      );
      setState(() {
        _fechaSeleccionada = normalizada;
        _mesVisible = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
          normalizada,
        );
        _fechaEnfocadaIso = HorarioDisponibilidad.formatearFechaIso(
          normalizada,
        );
        _lunesSemanaVisible = HorarioDisponibilidad.obtenerLunesDeSemana(
          normalizada,
        );
      });
      if (contextoModal != null && contextoModal.mounted) {
        Navigator.of(contextoModal).pop();
      }
      _mostrarAvisoRapido(
        _controlador.mensajeExito ?? 'Horarios de la jornada agregados.',
        esError: false,
      );
    } else {
      alActualizarModal?.call();
    }
  }

  Future<bool> _confirmarYEliminarHorario(HorarioDisponibilidad horario) async {
    if (!horario.puedeEliminar ||
        _eliminacionEnCurso ||
        _controlador.estaProcesandoAccion) {
      return false;
    }

    setState(() {
      _eliminacionEnCurso = true;
    });

    try {
      var dialogoRespondido = false;
      final confirmado = await showDialog<bool>(
        context: context,
        builder: (contextoDialogo) {
          return AlertDialog(
            key: const Key('dialogoConfirmarEliminacionHorario'),
            backgroundColor: context.paleta.colorSuperficie,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: Row(
              children: <Widget>[
                Icon(
                  Icons.delete_outline_rounded,
                  color: context.paleta.colorError,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Eliminar horario',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: context.paleta.colorTexto,
                    ),
                  ),
                ),
              ],
            ),
            content: Text(
              '¿Deseas eliminar el intervalo ${horario.rangoHorarioCompacto} del ${horario.fechaCompletaDia}?\n\n'
              'Esta acción se guardará de inmediato.',
              style: TextStyle(
                fontSize: 14,
                color: context.paleta.colorTexto,
                height: 1.35,
              ),
            ),
            actions: <Widget>[
              TextButton(
                key: const Key('botonCancelarEliminacionHorario'),
                onPressed: () {
                  if (dialogoRespondido) return;
                  dialogoRespondido = true;
                  Navigator.of(contextoDialogo).pop(false);
                },
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                key: const Key('botonConfirmarEliminacionHorario'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.paleta.colorError,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  if (dialogoRespondido) return;
                  dialogoRespondido = true;
                  Navigator.of(contextoDialogo).pop(true);
                },
                child: const Text('Eliminar'),
              ),
            ],
          );
        },
      );

      if (confirmado != true || !mounted) {
        return false;
      }

      // El aviso flotante de exito lo emite una sola vez _alCambiarControladorDisponibilidad
      // tras la confirmacion real del servidor; aqui solo mostramos error si fallo.
      final eliminado = await _controlador.eliminarHorario(horario);
      if (mounted && !eliminado && _controlador.mensajeError != null) {
        _mostrarAvisoRapido(_controlador.mensajeError!, esError: true);
      }
      return eliminado;
    } finally {
      if (mounted) {
        setState(() {
          _eliminacionEnCurso = false;
        });
      }
    }
  }

  Future<void> _abrirModalDetalleHorario(HorarioDisponibilidad horario) async {
    _controlador.limpiarMensajes();
    setState(() {
      _hayModalAbierto = true;
    });

    _AccionDetalleHorario? accionPendiente;
    HorarioDisponibilidad horarioSeleccionado = horario;

    try {
      accionPendiente = await showModalBottomSheet<_AccionDetalleHorario>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: context.paleta.colorSuperficie,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (contextoModal) {
          return AnimatedBuilder(
            animation: _controlador,
            builder: (_, _) {
              final horarioActual =
                  _controlador.horarios
                      .where(
                        (item) =>
                            item.idDisponibilidad == horario.idDisponibilidad,
                      )
                      .firstOrNull ??
                  horario;
              horarioSeleccionado = horarioActual;
              final referenciaUtc = _controlador.ahoraUtcReferencia;
              final esNoLaborable = _controlador.esDiaNoLaborable(
                horarioActual.fecha,
              );
              final puedeEditar = horarioActual.puedeEditar(
                referenciaUtc: referenciaUtc,
                esDiaNoLaborable: esNoLaborable,
              );
              final puedeCambiarBloqueo = horarioActual.puedeCambiarBloqueo(
                referenciaUtc: referenciaUtc,
                esDiaNoLaborable: esNoLaborable,
              );
              final esFuturo = horarioActual.esFuturoEnEcuador(
                referenciaUtc: referenciaUtc,
              );
              final deshabilitado = _controlador.estaProcesandoAccion;
              final estiloEstado = _obtenerEstiloEstado(horarioActual);

              return Padding(
                key: Key(
                  'modalDetalleHorario_${horarioActual.idDisponibilidad}',
                ),
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: context.paleta.colorBorde,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.schedule_rounded,
                          color: context.paleta.colorPrincipal,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Detalle del intervalo',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: context.paleta.colorTexto,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: context.tr('Cerrar', 'Close'),
                          onPressed: deshabilitado
                              ? null
                              : () => Navigator.of(contextoModal).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: context.paleta.colorFondo,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: context.paleta.colorBorde),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            horarioActual.fechaCompletaDia,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: context.paleta.colorTextoSecundario,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  '${horarioActual.rangoHorarioCompacto} (${horarioActual.duracionMinutos} min)',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: context.paleta.colorTexto,
                                  ),
                                ),
                              ),
                              _construirInsigniaEstado(
                                horario: horarioActual,
                                estilo: estiloEstado,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (esNoLaborable) ...<Widget>[
                      const SizedBox(height: 12),
                      _construirNotaEstadoModal(
                        icono: Icons.event_busy_rounded,
                        color: context.paleta.colorAdvertencia,
                        texto: 'No atiendes este día. Primero vuelve a habilitarlo para cambiar sus horarios.',
                      ),
                    ],
                    if (horarioActual.esReservada) ...<Widget>[
                      const SizedBox(height: 12),
                      _construirNotaEstadoModal(
                        icono: Icons.lock_outline_rounded,
                        color: context.paleta.colorInformacion,
                        texto: 'Horario reservado por una cita activa. No se puede editar, bloquear ni eliminar.',
                      ),
                      if (widget.alIrASolicitudes != null) ...<Widget>[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          key: Key(
                            'botonIrASolicitudesDesdeHorarioReservado_${horarioActual.idDisponibilidad}',
                          ),
                          onPressed: () {
                            Navigator.of(contextoModal).pop();
                            widget.alIrASolicitudes?.call();
                          },
                          icon: const Icon(Icons.assignment_outlined, size: 18),
                          label: Text(
                            context.tr(
                              'Gestionar cita en Solicitudes',
                              'Manage appointment in Requests',
                            ),
                          ),
                        ),
                      ],
                    ] else if (horarioActual.tieneCitaVinculada) ...<Widget>[
                      const SizedBox(height: 12),
                      _construirNotaEstadoModal(
                        icono: Icons.lock_outline_rounded,
                        color: context.paleta.colorInformacion,
                        texto: horarioActual.esDisponible && puedeCambiarBloqueo
                            ? context.tr(
                                'Tiene historial de citas vinculadas (rechazadas o canceladas) y se conserva por trazabilidad. Puedes bloquearlo para retirarlo de la vista de pacientes.',
                                'This slot has linked appointment history (declined or cancelled) and is kept for traceability. You can block it to hide it from patients.',
                              )
                            : context.tr(
                                'Tiene historial de citas vinculado y se conserva por trazabilidad.',
                                'This slot has linked appointment history and is kept for traceability.',
                              ),
                      ),
                    ] else if (!esFuturo) ...<Widget>[
                      const SizedBox(height: 12),
                      _construirNotaEstadoModal(
                        icono: Icons.history_rounded,
                        color: context.paleta.colorTextoSecundario,
                        texto: horarioActual.puedeEliminar
                            ? context.tr(
                                'Horario pasado sin citas vinculadas. Puedes eliminarlo para mantener limpia tu agenda.',
                                'Past slot with no linked appointments. You can delete it to keep your schedule clean.',
                              )
                            : context.tr(
                                'Horario pasado (solo lectura).',
                                'Past slot (read-only).',
                              ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (puedeEditar) ...<Widget>[
                      ElevatedButton.icon(
                        key: Key(
                          'botonEditarHorario_${horarioActual.idDisponibilidad}',
                        ),
                        onPressed: deshabilitado
                            ? null
                            : () =>
                                  Navigator.of(contextoModal)
                                      .pop(_AccionDetalleHorario.editar),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: Text(context.tr('Editar horario', 'Edit slot')),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (puedeCambiarBloqueo) ...<Widget>[
                      OutlinedButton.icon(
                        key: Key(
                          'botonBloqueoHorario_${horarioActual.idDisponibilidad}',
                        ),
                        onPressed: deshabilitado
                            ? null
                            : () async {
                                final exito = await _controlador
                                    .alternarBloqueoHorario(horarioActual);
                                if (exito && contextoModal.mounted) {
                                  Navigator.of(contextoModal).pop();
                                }
                              },
                        icon: Icon(
                          horarioActual.esBloqueada
                              ? Icons.lock_open_outlined
                              : Icons.block_outlined,
                          size: 18,
                        ),
                        label: Text(
                          horarioActual.esBloqueada
                              ? context.tr(
                                  'Desbloquear horario',
                                  'Unblock slot',
                                )
                              : (horarioActual.tieneCitaVinculada
                                    ? context.tr(
                                        'Retirar de disponibles (bloquear)',
                                        'Remove from available (block)',
                                      )
                                    : context.tr(
                                        'Bloquear horario',
                                        'Block slot',
                                      )),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (horarioActual.puedeEliminar)
                      TextButton.icon(
                        key: Key(
                          'botonEliminarDetalleHorario_${horarioActual.idDisponibilidad}',
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: context.paleta.colorError,
                        ),
                        onPressed: deshabilitado
                            ? null
                            : () =>
                                  Navigator.of(contextoModal)
                                      .pop(_AccionDetalleHorario.eliminar),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                        ),
                        label: Text(
                          context.tr('Eliminar horario', 'Delete slot'),
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      );
    } finally {
      if (mounted) {
        if (accionPendiente == null && _controlador.mensajeError != null) {
          _controlador.limpiarMensajes();
        }
        setState(() {
          _hayModalAbierto = false;
        });
      }
    }

    if (!mounted || accionPendiente == null) {
      return;
    }
    if (accionPendiente == _AccionDetalleHorario.editar) {
      await _abrirModalFormularioHorario(
        horarioParaEditar: horarioSeleccionado,
      );
    } else if (accionPendiente == _AccionDetalleHorario.eliminar) {
      await _confirmarYEliminarHorario(horarioSeleccionado);
    }
  }

  Future<void> _abrirModalDiaNoLaborable(DateTime fechaDia) async {
    _controlador.limpiarMensajes();
    final fechaIso = HorarioDisponibilidad.formatearFechaIso(fechaDia);
    final yaEsNoLaborable = _controlador.esDiaNoLaborable(fechaDia);

    if (yaEsNoLaborable) {
      await _confirmarYRetirarDiaNoLaborable(fechaDia);
      return;
    }

    _controladorMotivoDiaNoLaborable.clear();
    final libresPorBloquear = _controlador.contarDisponiblesEnFecha(fechaDia);
    final reservadosAfectados = _controlador.contarReservadosEnFecha(fechaDia);

    setState(() => _hayModalAbierto = true);
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: context.paleta.colorSuperficie,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (contextoModal) {
          return AnimatedBuilder(
            animation: _controlador,
            builder: (_, _) {
              final rellenoTeclado = MediaQuery.viewInsetsOf(contextoModal)
                  .bottom;
              final deshabilitado = _controlador.estaProcesandoAccion;

              return Padding(
                key: Key('modalDiaNoLaborable_$fechaIso'),
                padding: EdgeInsets.fromLTRB(20, 14, 20, 24 + rellenoTeclado),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: context.paleta.colorBorde,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.event_busy_rounded,
                            color: context.paleta.colorPrincipal,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Marcar día no laborable',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: context.paleta.colorTexto,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: context.tr('Cerrar', 'Close'),
                            onPressed: deshabilitado
                                ? null
                                : () => Navigator.of(contextoModal).pop(),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        HorarioDisponibilidad.formatearFechaCompletaDia(
                          fechaDia,
                        ),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: context.paleta.colorPrincipalOscuro,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        key: Key('resumenImpactoDiaNoLaborable_$fechaIso'),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: context.paleta.colorFondo,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: context.paleta.colorBorde),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Icon(
                                  Icons.block_outlined,
                                  size: 17,
                                  color: context.paleta.colorAdvertencia,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Horarios libres por bloquear: $libresPorBloquear',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: context.paleta.colorTexto,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: <Widget>[
                                Icon(
                                  Icons.event_note_outlined,
                                  size: 17,
                                  color: context.paleta.colorInformacion,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Citas activas (pendientes o confirmadas): $reservadosAfectados',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: context.paleta.colorTexto,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Las citas activas se conservan para gestionarlas en Solicitudes. '
                              'No se permitirán nuevas reservas ni horarios.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: context.paleta.colorTextoSecundario,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Motivo (opcional)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: context.paleta.colorTexto,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        key: const Key('campoMotivoDiaNoLaborable'),
                        controller: _controladorMotivoDiaNoLaborable,
                        enabled: !deshabilitado,
                        decoration: InputDecoration(
                          hintText: context.tr(
                            'Ej. Congreso, feriado o descanso personal',
                            'E.g. Conference, holiday, or personal day off',
                          ),
                          prefixIcon: const Icon(Icons.notes_rounded),
                        ),
                      ),
                      if (_controlador.mensajeError != null) ...<Widget>[
                        const SizedBox(height: 12),
                        _construirBannerMensaje(
                          mensaje: _controlador.mensajeError!,
                          esError: true,
                        ),
                      ],
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        key: const Key('botonConfirmarDiaNoLaborable'),
                        onPressed: deshabilitado
                            ? null
                            : () async {
                                final exito = await _controlador
                                    .registrarDiaNoLaborable(
                                      fecha: fechaDia,
                                      motivo:
                                          _controladorMotivoDiaNoLaborable.text,
                                    );
                                if (exito && contextoModal.mounted) {
                                  Navigator.of(contextoModal).pop();
                                }
                              },
                        icon: const Icon(Icons.event_busy_rounded, size: 18),
                        label: Text(
                          context.tr(
                            'Confirmar día no laborable',
                            'Confirm non-working day',
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        key: const Key('botonCancelarDiaNoLaborable'),
                        onPressed: deshabilitado
                            ? null
                            : () => Navigator.of(contextoModal).pop(),
                        child: Text(context.tr('Cancelar', 'Cancel')),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    } finally {
      if (mounted) {
        if (_controlador.mensajeError != null) {
          _controlador.limpiarMensajes();
        }
        setState(() => _hayModalAbierto = false);
      }
    }
  }

  Future<void> _confirmarYRetirarDiaNoLaborable(DateTime fechaDia) async {
    if (_controlador.estaProcesandoAccion) {
      return;
    }

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) {
        return AlertDialog(
          key: const Key('dialogoConfirmarRetiroDiaNoLaborable'),
          backgroundColor: context.paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Row(
            children: <Widget>[
              Icon(
                Icons.event_available_rounded,
                color: context.paleta.colorPrincipal,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  contextoDialogo.tr(
                    'Retirar día no laborable',
                    'Remove non-working day',
                  ),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            contextoDialogo.tr(
              '¿Retirar día no laborable del '
                  '${HorarioDisponibilidad.formatearFechaCompletaDia(fechaDia)}?\n\n'
                  'Los horarios bloqueados seguirán bloqueados hasta que los habilites.',
              'Remove non-working day on '
                  '${HorarioDisponibilidad.formatearFechaCompletaDia(fechaDia)}?\n\n'
                  'Blocked slots will remain blocked until you re-enable them.',
            ),
            style: TextStyle(
              fontSize: 14,
              color: context.paleta.colorTexto,
              height: 1.35,
            ),
          ),
          actions: <Widget>[
            TextButton(
              key: const Key('botonCancelarRetiroDiaNoLaborable'),
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              child: Text(contextoDialogo.tr('Cancelar', 'Cancel')),
            ),
            ElevatedButton(
              key: const Key('botonConfirmarRetiroDiaNoLaborable'),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              child: Text(
                contextoDialogo.tr('Retirar excepción', 'Remove exception'),
              ),
            ),
          ],
        );
      },
    );

    if (confirmado == true && mounted) {
      await _controlador.retirarDiaNoLaborable(fechaDia);
    }
  }

  Future<void> _abrirModalRepetirEstaSemana() async {
    _controlador.limpiarMensajes();
    var semanasSeleccionadas = 1;
    var cargandoVistaPrevia = true;
    VistaPreviaRepeticionSemana? vistaPreviaActual;

    Future<void> cargarVistaPreviaEnModal(
      void Function(void Function()) actualizarModal,
    ) async {
      actualizarModal(() {
        cargandoVistaPrevia = true;
      });
      final resultado = await _controlador.previsualizarRepeticionSemana(
        lunesOrigen: _lunesSemanaVisible,
        semanasPosteriores: semanasSeleccionadas,
      );
      if (mounted) {
        actualizarModal(() {
          vistaPreviaActual = resultado;
          cargandoVistaPrevia = false;
        });
      }
    }

    var inicioCargaDisparado = false;

    setState(() => _hayModalAbierto = true);
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: context.paleta.colorSuperficie,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (contextoModal) {
          return StatefulBuilder(
            builder: (contextoEstado, actualizarModal) {
              if (!inicioCargaDisparado) {
                inicioCargaDisparado = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (contextoModal.mounted) {
                    cargarVistaPreviaEnModal(actualizarModal);
                  }
                });
              }

              return AnimatedBuilder(
                animation: _controlador,
                builder: (_, _) {
                  final deshabilitado =
                      _controlador.estaProcesandoAccion || cargandoVistaPrevia;
                  final puedeConfirmar =
                      !deshabilitado &&
                      vistaPreviaActual != null &&
                      vistaPreviaActual!.tieneIntervalosParaCrear;

                  return Padding(
                    key: const Key('modalRepetirEstaSemana'),
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Center(
                            child: Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: context.paleta.colorBorde,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: <Widget>[
                              Icon(
                                Icons.repeat_rounded,
                                color: context.paleta.colorPrincipal,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Repetir esta semana',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                    color: context.paleta.colorTexto,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: context.tr('Cerrar', 'Close'),
                                onPressed: _controlador.estaProcesandoAccion
                                    ? null
                                    : () => Navigator.of(contextoModal).pop(),
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Semana origen: ${HorarioDisponibilidad.formatearRangoSemana(_lunesSemanaVisible)}',
                            key: const Key('textoSemanaOrigenRepeticion'),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: context.paleta.colorPrincipalOscuro,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Repite tus horarios en las próximas semanas. No se copiarán las citas ni los horarios bloqueados.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: context.paleta.colorTextoSecundario,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            '¿Por cuántas semanas quieres repetir estos horarios?',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: context.paleta.colorTexto,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: List<Widget>.generate(4, (indice) {
                              final numeroSemanas = indice + 1;
                              final seleccionado =
                                  semanasSeleccionadas == numeroSemanas;
                              return ChoiceChip(
                                key: Key(
                                  'selectorSemanasRepeticion_$numeroSemanas',
                                ),
                                label: Text(
                                  numeroSemanas == 1
                                      ? '1 semana'
                                      : '$numeroSemanas semanas',
                                ),
                                selected: seleccionado,
                                onSelected: _controlador.estaProcesandoAccion
                                    ? null
                                    : (valor) {
                                        if (!valor ||
                                            semanasSeleccionadas ==
                                                numeroSemanas) {
                                          return;
                                        }
                                        semanasSeleccionadas = numeroSemanas;
                                        cargarVistaPreviaEnModal(
                                          actualizarModal,
                                        );
                                      },
                              );
                            }),
                          ),
                          const SizedBox(height: 14),
                          if (_controlador.mensajeError != null) ...<Widget>[
                            _construirBannerMensaje(
                              clave: const Key('bannerErrorModalRepeticion'),
                              mensaje: _controlador.mensajeError!,
                              esError: true,
                            ),
                            const SizedBox(height: 10),
                          ],
                          if (cargandoVistaPrevia)
                            Padding(
                              padding: EdgeInsets.symmetric(vertical: 20),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: context.paleta.colorPrincipal,
                                ),
                              ),
                            )
                          else if (vistaPreviaActual != null)
                            _construirResumenVistaPreviaRepeticion(
                              vistaPreviaActual!,
                            ),
                          const SizedBox(height: 14),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: OutlinedButton.icon(
                                  key: const Key(
                                    'botonActualizarVistaPreviaRepeticion',
                                  ),
                                  onPressed: _controlador.estaProcesandoAccion
                                      ? null
                                      : () => cargarVistaPreviaEnModal(
                                          actualizarModal,
                                        ),
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Actualizar vista previa'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ElevatedButton.icon(
                            key: const Key('botonConfirmarRepeticionSemana'),
                            onPressed: !puedeConfirmar
                                ? null
                                : () async {
                                    final exito = await _controlador
                                        .confirmarRepeticionSemana(
                                          lunesOrigen: _lunesSemanaVisible,
                                          semanasPosteriores:
                                              semanasSeleccionadas,
                                          huellaVistaPrevia: vistaPreviaActual!
                                              .huellaVistaPrevia,
                                        );
                                    if (exito && contextoModal.mounted) {
                                      Navigator.of(contextoModal).pop();
                                    } else {
                                      actualizarModal(() {});
                                    }
                                  },
                            icon: _controlador.estaProcesandoAccion
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: context.paleta.colorSobrePrincipal,
                                    ),
                                  )
                                : const Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: 18,
                                  ),
                            label: Text(
                              vistaPreviaActual != null &&
                                      vistaPreviaActual!
                                          .tieneIntervalosParaCrear
                                  ? 'Agregar ${vistaPreviaActual!.totalCrear} horarios'
                                  : 'Sin horarios para crear',
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      );
    } finally {
      if (mounted) {
        if (_controlador.mensajeError != null) {
          _controlador.limpiarMensajes();
        }
        setState(() => _hayModalAbierto = false);
      }
    }
  }

  Widget _construirResumenVistaPreviaRepeticion(
    VistaPreviaRepeticionSemana vistaPrevia,
  ) {
    if (vistaPrevia.items.isEmpty) {
      return Container(
        key: const Key('contenedorVistaPreviaRepeticionVacia'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.paleta.colorFondo,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.paleta.colorBorde),
        ),
        child: Text(
          'No hay horarios futuros disponibles para copiar en esta semana.',
          style: TextStyle(
            fontSize: 13,
            color: context.paleta.colorTextoSecundario,
          ),
        ),
      );
    }

    return Container(
      key: const Key('contenedorVistaPreviaRepeticion'),
      constraints: const BoxConstraints(maxHeight: 260),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.paleta.colorFondo,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Horarios que se agregarán (${vistaPrevia.totalCrear}):',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: context.paleta.colorExito,
              ),
            ),
            const SizedBox(height: 6),
            if (vistaPrevia.itemsACrear.isEmpty)
              Text(
                'Estos horarios ya están registrados. No hay horarios nuevos para agregar.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: context.paleta.colorTextoSecundario,
                ),
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: vistaPrevia.itemsACrear
                    .map((item) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: context.paleta.colorFondoExito,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${HorarioDisponibilidad.formatearDiaCortoConNumero(item.fechaDestino)}: ${item.rangoHorarioCompacto}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: context.paleta.colorExito,
                          ),
                        ),
                      );
                    })
                    .toList(growable: false),
              ),
            if (vistaPrevia.itemsOmitidos.isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                'Horarios que no se agregarán (${vistaPrevia.totalOmitidos}):',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.paleta.colorAdvertencia,
                ),
              ),
              const SizedBox(height: 6),
              ...vistaPrevia.itemsOmitidos.map((item) {
                final motivoLimpio = item.motivo.replaceFirst(
                  RegExp(r'^Omitido:\s*', caseSensitive: false),
                  '',
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        Icons.info_outline_rounded,
                        size: 15,
                        color: context.paleta.colorAdvertencia,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${HorarioDisponibilidad.formatearDiaCortoConNumero(item.fechaDestino)} (${item.rangoHorarioCompacto}): $motivoLimpio',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.paleta.colorTextoSecundario,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _construirNotaEstadoModal({
    required IconData icono,
    required Color color,
    required String texto,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icono, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 12.5,
                color: color,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cuerpo = AnimatedBuilder(
      animation: _controlador,
      builder: (context, _) {
        return ContenedorRecargaBloom(
          alRecargar: _recargarAgendaDesdeGesto,
          child: ListView(
            controller: _controladorScrollAgenda,
            physics: ContenedorRecargaBloom.fisicaDesplazamiento,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            children: <Widget>[
              if (widget.botonMenuIzquierdo != null ||
                  widget.botonNotificacionesDerecho != null) ...<Widget>[
                Row(
                  key: const Key('cabeceraIntegradaAgendaProfesional'),
                  children: <Widget>[
                    if (widget.botonMenuIzquierdo != null) ...<Widget>[
                      widget.botonMenuIzquierdo!,
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Text(
                        context.tr('Agenda', 'Schedule'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: TemaPsicobloom.paleta(context).colorTexto,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    if (widget.botonNotificacionesDerecho != null)
                      widget.botonNotificacionesDerecho!,
                  ],
                ),
                const SizedBox(height: 12),
              ],
              _construirPanelSuperiorAgenda(),
              if (widget.estaPendienteAprobacion) ...<Widget>[
                const SizedBox(height: 12),
                _construirAvisoProfesionalPendiente(),
              ],
              if (!_hayModalAbierto &&
                  _errorFormularioLocal != null) ...<Widget>[
                const SizedBox(height: 12),
                _construirBannerMensaje(
                  mensaje: _errorFormularioLocal!,
                  esError: true,
                ),
              ],
              if (!_hayModalAbierto &&
                  _controlador.mensajeError != null) ...<Widget>[
                const SizedBox(height: 12),
                _construirBannerMensaje(
                  clave: const Key('bannerErrorDisponibilidad'),
                  mensaje: _controlador.mensajeError!,
                  esError: true,
                ),
              ],
              const SizedBox(height: 14),
              _construirSeccionSemanalHorarios(),
              const SizedBox(height: 14),
              _construirPieAgendaYRepetirSemana(),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );

    if (widget.esVistaIntegrada) {
      return cuerpo;
    }

    return Scaffold(
      backgroundColor: context.paleta.colorFondo,
      appBar: AppBar(title: Text(context.tr('Mis horarios', 'My schedule'))),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        child: SafeArea(child: cuerpo),
      ),
    );
  }

  Widget _construirPanelSuperiorAgenda() {
    final deshabilitado =
        _controlador.estaProcesandoAccion || _controlador.estaCargando;
    final hoySoloDia = HorarioDisponibilidad.normalizarFechaSoloDia(
      _controlador.ahoraEnEcuador,
    );
    final primerDiaMesActual = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
      hoySoloDia,
    );
    final horariosMes = _controlador.horariosPorMes(_mesVisible);
    final disponiblesMes = horariosMes.where((h) => h.esDisponible).length;
    final reservadosMes = horariosMes.where((h) => h.esReservada).length;
    final diasNoLabMes = _controlador.diasNoLaborables
        .where(
          (d) =>
              d.fecha.year == _mesVisible.year &&
              d.fecha.month == _mesVisible.month,
        )
        .length;
    final bloqueadosMes =
        horariosMes.where((h) => h.esBloqueada).length + diasNoLabMes;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.paleta.colorBorde),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: context.paleta.colorPrincipal.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _construirEncabezadoAgenda(deshabilitado: deshabilitado),
          const SizedBox(height: 12),
          _construirResumenMetricasSemana(
            disponibles: disponiblesMes,
            reservados: reservadosMes,
            bloqueadosONoLab: bloqueadosMes,
          ),
          const SizedBox(height: 12),
          CalendarioMensualBloom(
            claveContenedor: const Key('calendarioMensualAgenda'),
            claveBarraNavegacion: const Key('barraNavegacionMesAgenda'),
            claveBotonMesAnterior: const Key('botonMesAnteriorAgenda'),
            claveBotonMesSiguiente: const Key('botonMesSiguienteAgenda'),
            claveBotonHoy: const Key('botonMesHoyAgenda'),
            claveTextoMes: const Key('textoMesVisibleAgenda'),
            prefijoClaveDia: 'celdaDiaAgenda',
            mesVisible: _mesVisible,
            fechaSeleccionada: _fechaSeleccionada,
            fechaHoy: hoySoloDia,
            puedeRetrocederMes: _mesVisible.isAfter(primerDiaMesActual),
            alSeleccionarFecha: _seleccionarDiaEnCalendario,
            alCambiarMes: _cambiarMesAgenda,
            alIrAHoy: _irAMesActual,
            constructorEstadoDia: (fechaDia) {
              final normalizada = HorarioDisponibilidad.normalizarFechaSoloDia(
                fechaDia,
              );
              final esNoLab = _controlador.esDiaNoLaborable(normalizada);
              final horariosDia = _controlador.horariosPorFecha(normalizada);
              final libres = horariosDia.where((h) => h.esDisponible).length;
              final reservados = horariosDia.where((h) => h.esReservada).length;
              final bloqueados = horariosDia.where((h) => h.esBloqueada).length;
              final indicadores = <IndicadorDiaCalendario>[
                if (libres > 0)
                  IndicadorDiaCalendario(
                    color: context.paleta.colorExito,
                    etiquetaSemantica: libres == 1
                        ? context.tr('1 horario disponible', '1 available slot')
                        : context.tr(
                            '$libres horarios disponibles',
                            '$libres available slots',
                          ),
                    cantidad: libres,
                  ),
                if (reservados > 0)
                  IndicadorDiaCalendario(
                    color: context.paleta.colorInformacion,
                    etiquetaSemantica: reservados == 1
                        ? context.tr('1 horario reservado', '1 booked slot')
                        : context.tr(
                            '$reservados horarios reservados',
                            '$reservados booked slots',
                          ),
                    cantidad: reservados,
                  ),
                if (bloqueados > 0 && !esNoLab)
                  IndicadorDiaCalendario(
                    color: context.paleta.colorAdvertencia,
                    etiquetaSemantica: bloqueados == 1
                        ? context.tr('1 horario bloqueado', '1 blocked slot')
                        : context.tr(
                            '$bloqueados horarios bloqueados',
                            '$bloqueados blocked slots',
                          ),
                    cantidad: bloqueados,
                  ),
              ];
              return EstadoCeldaCalendario(
                indicadores: indicadores,
                esNoLaborable: esNoLab,
                habilitado: true,
                destacado: libres > 0 && !esNoLab,
              );
            },
            itemsLeyenda: <ItemLeyendaCalendario>[
              ItemLeyendaCalendario(
                color: context.paleta.colorExito,
                etiqueta: context.tr('Disponible', 'Available'),
              ),
              ItemLeyendaCalendario(
                color: context.paleta.colorInformacion,
                etiqueta: context.tr('Reservado', 'Booked'),
              ),
              ItemLeyendaCalendario(
                color: context.paleta.colorAdvertencia,
                etiqueta: context.tr('Descanso / Pausado', 'Off / Paused'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _construirBarraHerramientasArchivosAgenda(
            deshabilitado: deshabilitado,
          ),
        ],
      ),
    );
  }

  Widget _construirBarraHerramientasArchivosAgenda({
    required bool deshabilitado,
  }) {
    return Container(
      key: const Key('barraAccionesArchivosAgenda'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.paleta.colorFondo,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: context.paleta.colorBorde.withValues(alpha: 0.8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.upload_file_rounded,
                size: 16,
                color: context.paleta.colorPrincipal,
              ),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.tr(
                    'Carga masiva y descarga de horarios',
                    'Bulk upload & download schedule',
                  ),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: context.paleta.colorPrincipalOscuro,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                key: const Key('botonImportarHorariosAgenda'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: deshabilitado
                    ? null
                    : _importarArchivosHorariosEnAgenda,
                icon: const Icon(Icons.file_upload_outlined, size: 17),
                label: Text(
                  context.tr('Importar CSV/Excel', 'Import CSV/Excel'),
                ),
              ),
              OutlinedButton.icon(
                key: const Key('botonDescargarPlantillaAgenda'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: deshabilitado
                    ? null
                    : _descargarPlantillaDesdeAgenda,
                icon: const Icon(Icons.file_present_outlined, size: 17),
                label: Text(context.tr('Plantilla', 'Template')),
              ),
              OutlinedButton.icon(
                key: const Key('botonExportarHorariosAgenda'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: deshabilitado ? null : _exportarHorariosDesdeAgenda,
                icon: const Icon(Icons.download_rounded, size: 17),
                label: Text(context.tr('Descargar', 'Download')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _construirEncabezadoAgenda({required bool deshabilitado}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Container(
          width: 46,
          height: 46,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: context.paleta.colorLavanda.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: context.paleta.colorBorde.withValues(alpha: 0.8),
            ),
          ),
          child: const IlustracionAdaptativaBloom(
            key: Key('ilustracionEncabezadoAgenda'),
            tipo: TipoIlustracionAdaptativa.agendaHorarios,
            alto: 36,
            ancho: 36,
            etiquetaSemantica: 'Ilustración de agenda de horarios',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                context.tr('Mis horarios', 'My schedule'),
                key: const Key('tituloMisHorariosAgenda'),
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                  color: context.paleta.colorPrincipalOscuro,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.public_rounded,
                    size: 13.5,
                    color: context.paleta.colorTextoSecundario,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'Ecuador (UTC-05:00)',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        ElevatedButton.icon(
          key: const Key('botonAbrirFormularioHorario'),
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(0, 40),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          onPressed: deshabilitado
              ? null
              : () {
                  _prepararNuevoHorario();
                  _abrirModalFormularioHorario();
                },
          icon: const Icon(Icons.add_rounded, size: 19),
          label: Text(context.tr('Nuevo horario', 'New slot')),
        ),
      ],
    );
  }

  Widget _construirResumenMetricasSemana({
    required int disponibles,
    required int reservados,
    required int bloqueadosONoLab,
  }) {
    return Container(
      key: const Key('resumenSemanalAgenda'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: context.paleta.colorFondo,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: context.paleta.colorBorde.withValues(alpha: 0.75),
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _construirItemMetricaSemanal(
              valor: disponibles,
              etiqueta: disponibles == 1
                  ? context.tr('Disponible', 'Available')
                  : context.tr('Disponibles', 'Available'),
              colorTexto: context.paleta.colorExito,
              colorPunto: context.paleta.colorExito,
            ),
          ),
          Container(width: 1, height: 22, color: context.paleta.colorBorde),
          Expanded(
            child: _construirItemMetricaSemanal(
              valor: reservados,
              etiqueta: reservados == 1
                  ? context.tr('Reservado', 'Booked')
                  : context.tr('Reservados', 'Booked'),
              colorTexto: context.paleta.colorInformacion,
              colorPunto: context.paleta.colorInformacion,
            ),
          ),
          Container(width: 1, height: 22, color: context.paleta.colorBorde),
          Expanded(
            child: _construirItemMetricaSemanal(
              valor: bloqueadosONoLab,
              etiqueta: context.tr('Pausados', 'Paused'),
              colorTexto: context.paleta.colorAdvertencia,
              colorPunto: context.paleta.colorAdvertencia,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirItemMetricaSemanal({
    required int valor,
    required String etiqueta,
    required Color colorTexto,
    required Color colorPunto,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: colorPunto,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  '$valor',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: colorTexto,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 1),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              etiqueta,
              maxLines: 1,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirAvisoProfesionalPendiente() {
    return Container(
      key: const Key('avisoDisponibilidadProfesionalPendiente'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.paleta.colorFondoAdvertencia,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: context.paleta.colorAdvertencia.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.info_outline,
            color: context.paleta.colorAdvertencia,
            size: 20,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              context.tr(
                'Tu perfil está pendiente de aprobación. Tus horarios serán visibles para pacientes cuando sea aprobado.',
                'Your profile is pending approval. Your time slots will become visible to patients once approved.',
              ),
              style: TextStyle(
                fontSize: 13,
                color: context.paleta.colorAdvertencia,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirContenidoFormularioModal({
    required BuildContext contextoModal,
    required VoidCallback alActualizarModal,
  }) {
    final estaEditando = _idHorarioEnEdicion != null;
    final deshabilitado =
        _controlador.estaProcesandoAccion || _controlador.estaCargando;
    final fechaParseadaActual = _parsearFechaTexto(_controladorFecha.text);
    final fechaSeleccionada =
        fechaParseadaActual ??
        _controlador.ahoraEnEcuador.add(const Duration(days: 1));
    final nombreDiaMinuscula =
        HorarioDisponibilidad.formatearNombreDiaMinuscula(fechaSeleccionada);

    final duracionMinutos = int.tryParse(
      _controladorDuracionMinutos.text.trim(),
    );
    final textoDescansoActual = _controladorDescansoMinutos.text.trim();
    final descansoMinutos = textoDescansoActual.isEmpty
        ? 0
        : int.tryParse(textoDescansoActual);

    final intervalosPrevisualizados =
        (!estaEditando &&
            !_usarIntervaloUnicoLibre &&
            duracionMinutos != null &&
            duracionMinutos > 0 &&
            descansoMinutos != null &&
            descansoMinutos >= 0)
        ? _controlador.previsualizarIntervalosJornada(
            fecha: fechaSeleccionada,
            horaInicio: _controladorHoraInicio.text,
            horaFin: _controladorHoraFin.text,
            duracionMinutos: duracionMinutos,
            descansoMinutos: descansoMinutos,
          )
        : const <IntervaloHorarioPropuesto>[];

    final intervalosVisibles = intervalosPrevisualizados
        .where(
          (item) => !_clavesIntervalosDescartados.contains(
            _claveIntervaloPropuesto(item),
          ),
        )
        .toList(growable: false);

    final inicioMinutosActual = HorarioDisponibilidad.convertirHoraAMinutos(
      _controladorHoraInicio.text.trim(),
    );
    final finMinutosActual = HorarioDisponibilidad.convertirHoraAMinutos(
      _controladorHoraFin.text.trim(),
    );
    final tieneConfiguracionValidaParaAgregar =
        fechaParseadaActual != null &&
        (_usarIntervaloUnicoLibre
            ? (inicioMinutosActual != null &&
                  finMinutosActual != null &&
                  finMinutosActual > inicioMinutosActual)
            : (duracionMinutos != null &&
                  duracionMinutos > 0 &&
                  descansoMinutos != null &&
                  descansoMinutos >= 0 &&
                  intervalosVisibles.isNotEmpty));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: context.paleta.colorBorde,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Icon(
              estaEditando
                  ? Icons.edit_calendar_outlined
                  : Icons.add_alarm_outlined,
              color: context.paleta.colorPrincipal,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                estaEditando
                    ? 'Editar horario'
                    : 'Agregar horarios al $nombreDiaMinuscula',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: context.paleta.colorPrincipalOscuro,
                ),
              ),
            ),
            IconButton(
              tooltip: context.tr('Cerrar', 'Close'),
              onPressed: deshabilitado
                  ? null
                  : () => Navigator.of(contextoModal).pop(),
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_errorFormularioLocal != null) ...<Widget>[
          _construirBannerMensaje(
            mensaje: _errorFormularioLocal!,
            esError: true,
          ),
          const SizedBox(height: 12),
        ],
        if (_controlador.mensajeError != null) ...<Widget>[
          _construirBannerMensaje(
            mensaje: _controlador.mensajeError!,
            esError: true,
          ),
          const SizedBox(height: 12),
        ],
        Text(
          'Fecha (AAAA-MM-DD)',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: context.paleta.colorTexto,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          key: const Key('campoFechaHorario'),
          controller: _controladorFecha,
          enabled: !deshabilitado,
          onChanged: (_) {
            _clavesIntervalosDescartados.clear();
            alActualizarModal();
          },
          decoration: InputDecoration(
            hintText: '2026-11-20',
            prefixIcon: const Icon(Icons.calendar_today_outlined),
            suffixIcon: IconButton(
              key: const Key('botonSeleccionarFechaHorario'),
              tooltip: 'Seleccionar fecha en calendario',
              onPressed: deshabilitado
                  ? null
                  : () => _seleccionarFechaConCalendario(
                      alActualizarModal: alActualizarModal,
                    ),
              icon: const Icon(Icons.date_range_outlined),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (!estaEditando) ...<Widget>[
          Text(
            'Bloques rápidos sugeridos',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: context.paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              _construirChipAtajoRango(
                clave: const Key('atajoJornada_manana'),
                etiqueta: 'Mañana · 08:00–12:00',
                inicio: '08:00',
                fin: '12:00',
                deshabilitado: deshabilitado,
                alActualizarModal: alActualizarModal,
              ),
              _construirChipAtajoRango(
                clave: const Key('atajoJornada_mediodia'),
                etiqueta: 'Media jornada · 09:00–13:00',
                inicio: '09:00',
                fin: '13:00',
                deshabilitado: deshabilitado,
                alActualizarModal: alActualizarModal,
              ),
              _construirChipAtajoRango(
                clave: const Key('atajoJornada_tarde'),
                etiqueta: 'Tarde · 14:00–18:00',
                inicio: '14:00',
                fin: '18:00',
                deshabilitado: deshabilitado,
                alActualizarModal: alActualizarModal,
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Desde:',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: context.paleta.colorTexto,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    key: const Key('campoHoraInicioHorario'),
                    controller: _controladorHoraInicio,
                    enabled: !deshabilitado,
                    onChanged: (_) {
                      _clavesIntervalosDescartados.clear();
                      alActualizarModal();
                    },
                    decoration: InputDecoration(
                      hintText: '00:00',
                      suffixIcon: IconButton(
                        key: const Key('botonSeleccionarHoraInicio'),
                        tooltip: 'Seleccionar hora de inicio',
                        onPressed: deshabilitado
                            ? null
                            : () => _seleccionarHoraConReloj(
                                esInicio: true,
                                alActualizarModal: alActualizarModal,
                              ),
                        icon: const Icon(Icons.keyboard_arrow_down_rounded),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Hasta:',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: context.paleta.colorTexto,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    key: const Key('campoHoraFinHorario'),
                    controller: _controladorHoraFin,
                    enabled: !deshabilitado,
                    onChanged: (_) {
                      _clavesIntervalosDescartados.clear();
                      alActualizarModal();
                    },
                    decoration: InputDecoration(
                      hintText: '00:00',
                      suffixIcon: IconButton(
                        key: const Key('botonSeleccionarHoraFin'),
                        tooltip: 'Seleccionar hora de fin',
                        onPressed: deshabilitado
                            ? null
                            : () => _seleccionarHoraConReloj(
                                esInicio: false,
                                alActualizarModal: alActualizarModal,
                              ),
                        icon: const Icon(Icons.keyboard_arrow_down_rounded),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (!estaEditando) ...<Widget>[
          const SizedBox(height: 12),
          if (!_usarIntervaloUnicoLibre)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Cada cita (min):',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: context.paleta.colorTexto,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        key: const Key('campoDuracionCitaMinutos'),
                        controller: _controladorDuracionMinutos,
                        enabled: !deshabilitado,
                        keyboardType: TextInputType.number,
                        onChanged: (_) {
                          _clavesIntervalosDescartados.clear();
                          alActualizarModal();
                        },
                        decoration:
                            PopupMenuButton<int>(
                              tooltip: 'Elegir duración',
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                              ),
                              onSelected: (valor) {
                                _controladorDuracionMinutos.text = valor
                                    .toString();
                                _clavesIntervalosDescartados.clear();
                                alActualizarModal();
                              },
                              itemBuilder: (_) => const <PopupMenuEntry<int>>[
                                PopupMenuItem<int>(
                                  value: 30,
                                  child: Text('30 min'),
                                ),
                                PopupMenuItem<int>(
                                  value: 45,
                                  child: Text('45 min'),
                                ),
                                PopupMenuItem<int>(
                                  value: 60,
                                  child: Text('60 min'),
                                ),
                                PopupMenuItem<int>(
                                  value: 90,
                                  child: Text('90 min'),
                                ),
                              ],
                            ).let(
                              (menu) => InputDecoration(
                                hintText: '0',
                                suffixIcon: menu,
                              ),
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Descanso (min):',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: context.paleta.colorTexto,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        key: const Key('campoDescansoCitaMinutos'),
                        controller: _controladorDescansoMinutos,
                        enabled: !deshabilitado,
                        keyboardType: TextInputType.number,
                        onChanged: (_) {
                          _clavesIntervalosDescartados.clear();
                          alActualizarModal();
                        },
                        decoration:
                            PopupMenuButton<int>(
                              tooltip: 'Elegir descanso',
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                              ),
                              onSelected: (valor) {
                                _controladorDescansoMinutos.text = valor
                                    .toString();
                                _clavesIntervalosDescartados.clear();
                                alActualizarModal();
                              },
                              itemBuilder: (_) => const <PopupMenuEntry<int>>[
                                PopupMenuItem<int>(
                                  value: 0,
                                  child: Text('0 min'),
                                ),
                                PopupMenuItem<int>(
                                  value: 10,
                                  child: Text('10 min'),
                                ),
                                PopupMenuItem<int>(
                                  value: 15,
                                  child: Text('15 min'),
                                ),
                                PopupMenuItem<int>(
                                  value: 30,
                                  child: Text('30 min'),
                                ),
                              ],
                            ).let(
                              (menu) => InputDecoration(
                                hintText: '0',
                                suffixIcon: menu,
                              ),
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          const SizedBox(height: 6),
          SwitchListTile.adaptive(
            key: const Key('switchIntervaloUnicoLibre'),
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(
              'Intervalo único (duración libre)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.paleta.colorTexto,
              ),
            ),
            subtitle: Text(
              'Un solo bloque con el rango Desde–Hasta.',
              style: TextStyle(
                fontSize: 11.5,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
            value: _usarIntervaloUnicoLibre,
            onChanged: deshabilitado
                ? null
                : (valor) {
                    setState(() {
                      _usarIntervaloUnicoLibre = valor;
                    });
                    alActualizarModal();
                  },
          ),
          if (!_usarIntervaloUnicoLibre) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              'Se crearán estos intervalos:',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: context.paleta.colorTexto,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              key: const Key('vistaPreviaIntervalosJornada'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: context.paleta.colorFondo,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.paleta.colorBorde),
              ),
              child: intervalosPrevisualizados.isEmpty
                  ? Text(
                      'Elige las horas y una duración mayor a 0 minutos para ver los horarios.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    )
                  : intervalosVisibles.isEmpty
                  ? Text(
                      'Quitaste todos los intervalos de la vista previa. Ajusta las horas o la duración para generar nuevos horarios.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    )
                  : Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: intervalosVisibles
                          .map((intervalo) {
                            final claveIntervalo = _claveIntervaloPropuesto(
                              intervalo,
                            );
                            final colorFondo = intervalo.enConflicto
                                ? context.paleta.colorFondoError
                                : context.paleta.colorLavanda.withValues(
                                    alpha: 0.55,
                                  );
                            final colorTexto = intervalo.enConflicto
                                ? context.paleta.colorError
                                : context.paleta.colorPrincipalOscuro;
                            return Container(
                              key: Key(
                                'chipIntervaloPrevio_${intervalo.horaInicio}_${intervalo.horaFin}',
                              ),
                              padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
                              decoration: BoxDecoration(
                                color: colorFondo,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  if (intervalo.enConflicto) ...<Widget>[
                                    Icon(
                                      Icons.warning_amber_rounded,
                                      size: 14,
                                      color: context.paleta.colorError,
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  Text(
                                    intervalo.rangoCompacto,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: colorTexto,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Semantics(
                                    button: true,
                                    label:
                                        'Quitar intervalo ${intervalo.rangoCompacto}',
                                    child: InkWell(
                                      key: Key(
                                        'botonQuitarIntervaloPrevio_${intervalo.horaInicio}_${intervalo.horaFin}',
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: deshabilitado
                                          ? null
                                          : () {
                                              _clavesIntervalosDescartados.add(
                                                claveIntervalo,
                                              );
                                              alActualizarModal();
                                            },
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: Icon(
                                          Icons.close_rounded,
                                          size: 15,
                                          color: colorTexto,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          })
                          .toList(growable: false),
                    ),
            ),
          ],
        ],
        const SizedBox(height: 16),
        if (!estaEditando &&
            _esFechaDeHoy(fechaSeleccionada) &&
            !_quedanHorasDisponiblesHoy()) ...<Widget>[
          _construirNotaEstadoModal(
            icono: Icons.schedule_rounded,
            color: context.paleta.colorAdvertencia,
            texto: _mensajeSinHorasHoy,
          ),
          const SizedBox(height: 12),
        ],
        ElevatedButton.icon(
          key: const Key('botonGuardarHorarioDisponibilidad'),
          onPressed:
              (deshabilitado ||
                  (!estaEditando &&
                      ((_esFechaDeHoy(fechaSeleccionada) &&
                              !_quedanHorasDisponiblesHoy()) ||
                          !tieneConfiguracionValidaParaAgregar)))
              ? null
              : () => _guardarHorarioDesdeFormulario(
                  contextoModal: contextoModal,
                  alActualizarModal: alActualizarModal,
                ),
          icon: _controlador.estaProcesandoAccion
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: context.paleta.colorSobrePrincipal,
                  ),
                )
              : Icon(estaEditando ? Icons.save_outlined : Icons.add_outlined),
          label: Text(
            estaEditando ? 'Guardar cambios' : 'Agregar al $nombreDiaMinuscula',
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: TextButton(
            key: Key(
              estaEditando
                  ? 'botonCancelarEdicionHorario'
                  : 'botonCancelarFormularioHorario',
            ),
            onPressed: deshabilitado
                ? null
                : () {
                    _controlador.limpiarMensajes();
                    setState(() {
                      _errorFormularioLocal = null;
                    });
                    if (estaEditando) {
                      _prepararNuevoHorario();
                    }
                    Navigator.of(contextoModal).pop();
                  },
            child: Text(estaEditando ? 'Cancelar edición' : 'Cancelar'),
          ),
        ),
        if (!estaEditando)
          Text(
            'Puedes añadir varios horarios de una vez',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: context.paleta.colorTextoSecundario,
            ),
          ),
      ],
    );
  }

  Widget _construirBannerMensaje({
    Key? clave,
    required String mensaje,
    required bool esError,
  }) {
    final colorFondo = esError
        ? context.paleta.colorFondoError
        : context.paleta.colorFondoExito;
    final colorTexto = esError
        ? context.paleta.colorError
        : context.paleta.colorExito;
    final icono = esError ? Icons.error_outline : Icons.check_circle_outline;

    return Container(
      key: clave,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorFondo,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorTexto.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icono, color: colorTexto, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              mensaje,
              style: TextStyle(
                color: colorTexto,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirSeccionSemanalHorarios() {
    if (_controlador.estaCargando && !_controlador.tieneHorarios) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(
          child: Column(
            children: <Widget>[
              CircularProgressIndicator(color: context.paleta.colorPrincipal),
              SizedBox(height: 12),
              Text(
                'Cargando tus horarios de disponibilidad...',
                style: TextStyle(color: context.paleta.colorTextoSecundario),
              ),
            ],
          ),
        ),
      );
    }

    if (_controlador.mensajeError != null && !_controlador.tieneHorarios) {
      return Container(
        key: const Key('estadoErrorCargaHorarios'),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: context.paleta.colorSuperficie,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.paleta.colorBorde),
        ),
        child: Column(
          children: <Widget>[
            Icon(
              Icons.cloud_off_outlined,
              size: 40,
              color: context.paleta.colorError,
            ),
            const SizedBox(height: 10),
            Text(
              _controlador.mensajeError!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: context.paleta.colorTexto),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              key: const Key('botonReintentarCargaHorarios'),
              onPressed: () => _controlador.cargarHorarios(),
              icon: const Icon(Icons.refresh),
              label: Text(context.tr('Reintentar', 'Retry')),
            ),
          ],
        ),
      );
    }

    final hoySoloDia = HorarioDisponibilidad.normalizarFechaSoloDia(
      _controlador.ahoraEnEcuador,
    );
    final hoyIso = HorarioDisponibilidad.formatearFechaIso(hoySoloDia);
    final ultimoDiaMes = CalendarioMensualBloom.obtenerUltimoDiaDelMes(
      _mesVisible,
    );

    final diasDelMes = List<DateTime>.generate(
      ultimoDiaMes.day,
      (indice) => DateTime(_mesVisible.year, _mesVisible.month, indice + 1),
      growable: false,
    );

    final horariosDelMes = _controlador.horariosPorMes(_mesVisible);
    final tieneHorariosEnMesVisible = horariosDelMes.isNotEmpty;

    final fechaSeleccionadaNormalizada =
        HorarioDisponibilidad.normalizarFechaSoloDia(_fechaSeleccionada);
    final fechaSeleccionadaIso = HorarioDisponibilidad.formatearFechaIso(
      fechaSeleccionadaNormalizada,
    );

    final otrosDiasDelMes = diasDelMes
        .where((fechaDia) {
          final iso = HorarioDisponibilidad.formatearFechaIso(fechaDia);
          if (iso == fechaSeleccionadaIso) return false;
          if (_mostrarTodosLosDiasDelMes) {
            return !fechaDia.isBefore(hoySoloDia) ||
                _controlador.horariosPorFecha(fechaDia).isNotEmpty;
          }
          return _controlador.horariosPorFecha(fechaDia).isNotEmpty ||
              _controlador.esDiaNoLaborable(fechaDia);
        })
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Tarjeta del día actualmente seleccionado en el calendario mensual
        KeyedSubtree(
          key: _obtenerClaveTarjetaDia(
            fechaSeleccionadaIso,
            esHoy: fechaSeleccionadaIso == hoyIso,
          ),
          child: _construirTarjetaDiaSemana(
            fechaDia: fechaSeleccionadaNormalizada,
            fechaIso: fechaSeleccionadaIso,
            esHoy: fechaSeleccionadaIso == hoyIso,
            esPasado: fechaSeleccionadaNormalizada.isBefore(hoySoloDia),
            horariosDelDia: _controlador.horariosPorFecha(
              fechaSeleccionadaNormalizada,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (!_controlador.tieneHorarios || !tieneHorariosEnMesVisible)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              key: !_controlador.tieneHorarios
                  ? const Key('estadoListaVaciaHorarios')
                  : const Key('bannerMesSinHorariosAgenda'),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                color: context.paleta.colorSuperficie,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.paleta.colorBorde),
              ),
              child: Column(
                children: <Widget>[
                  const IlustracionAdaptativaBloom(
                    key: Key('ilustracionEstadoAgendaHorarios'),
                    tipo: TipoIlustracionAdaptativa.agendaHorarios,
                    alto: 120,
                    etiquetaSemantica: 'Ilustración de planificación mensual',
                  ),
                  const SizedBox(height: 10),
                  Text(
                    !_controlador.tieneHorarios
                        ? 'Organiza tus primeros horarios'
                        : 'Aún no tienes turnos en ${CalendarioMensualBloom.formatearTituloMesAnio(_mesVisible)}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: context.paleta.colorPrincipalOscuro,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Toca cualquier fecha del calendario mensual, pulsa "+ Nuevo horario" o importa tus archivos CSV/Excel.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: context.paleta.colorTextoSecundario,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                _mostrarTodosLosDiasDelMes
                    ? 'Todos los días hábiles del mes'
                    : 'Otros días configurados en ${CalendarioMensualBloom.formatearTituloMesAnio(_mesVisible)}',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: context.paleta.colorPrincipalOscuro,
                ),
              ),
            ),
            TextButton(
              key: const Key('botonAlternarVistaDiasMesAgenda'),
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () {
                setState(() {
                  _mostrarTodosLosDiasDelMes = !_mostrarTodosLosDiasDelMes;
                });
              },
              child: Text(
                _mostrarTodosLosDiasDelMes ? 'Solo activos' : 'Ver todo el mes',
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...otrosDiasDelMes.map((fechaDia) {
          final fechaIso = HorarioDisponibilidad.formatearFechaIso(fechaDia);
          final esHoy = fechaIso == hoyIso;
          final esPasado = fechaDia.isBefore(hoySoloDia);
          final horariosDelDia = _controlador.horariosPorFecha(fechaDia);
          final claveTarjeta = _obtenerClaveTarjetaDia(fechaIso, esHoy: esHoy);
          final tarjeta = _construirTarjetaDiaSemana(
            fechaDia: fechaDia,
            fechaIso: fechaIso,
            esHoy: esHoy,
            esPasado: esPasado,
            horariosDelDia: horariosDelDia,
          );
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: KeyedSubtree(key: claveTarjeta, child: tarjeta),
          );
        }),
      ],
    );
  }

  Widget _construirChipAtajoRango({
    required Key clave,
    required String etiqueta,
    required String inicio,
    required String fin,
    required bool deshabilitado,
    required VoidCallback alActualizarModal,
  }) {
    final activo =
        _controladorHoraInicio.text.trim() == inicio &&
        _controladorHoraFin.text.trim() == fin;

    return ActionChip(
      key: clave,
      visualDensity: VisualDensity.compact,
      backgroundColor: activo
          ? context.paleta.colorLavanda
          : context.paleta.colorFondo,
      side: BorderSide(
        color: activo
            ? context.paleta.colorPrincipal
            : context.paleta.colorBorde,
      ),
      label: Text(
        etiqueta,
        style: TextStyle(
          fontSize: 12,
          fontWeight: activo ? FontWeight.w700 : FontWeight.w600,
          color: activo
              ? context.paleta.colorPrincipalOscuro
              : context.paleta.colorTexto,
        ),
      ),
      onPressed: deshabilitado
          ? null
          : () {
              setState(() {
                _controladorHoraInicio.text = inicio;
                _controladorHoraFin.text = fin;
                _clavesIntervalosDescartados.clear();
                _errorFormularioLocal = null;
              });
              alActualizarModal();
            },
    );
  }

  String _construirSubtituloResumenDia({
    required bool esNoLaborable,
    required List<HorarioDisponibilidad> horariosDelDia,
  }) {
    if (esNoLaborable) {
      return 'Día marcado sin atención de nuevas citas';
    }
    if (horariosDelDia.isEmpty) {
      return 'Sin disponibilidad configurada';
    }
    final disponibles = horariosDelDia.where((h) => h.esDisponible).length;
    final reservados = horariosDelDia.where((h) => h.esReservada).length;
    final bloqueados = horariosDelDia.where((h) => h.esBloqueada).length;

    final partes = <String>[];
    if (disponibles > 0) {
      partes.add(
        disponibles == 1 ? '1 disponible' : '$disponibles disponibles',
      );
    }
    if (reservados > 0) {
      partes.add(reservados == 1 ? '1 reservado' : '$reservados reservados');
    }
    if (bloqueados > 0) {
      partes.add(bloqueados == 1 ? '1 bloqueado' : '$bloqueados bloqueados');
    }
    return partes.join(' · ');
  }

  Widget _construirTarjetaDiaSemana({
    required DateTime fechaDia,
    required String fechaIso,
    required bool esHoy,
    bool esPasado = false,
    required List<HorarioDisponibilidad> horariosDelDia,
  }) {
    final tituloDiaCorto = HorarioDisponibilidad.formatearDiaCortoConNumero(
      fechaDia,
    );
    final diaNoLaborable = _controlador.obtenerDiaNoLaborable(fechaDia);
    final esNoLaborable = diaNoLaborable != null;
    final tieneCitasPorGestionarEnDia =
        esNoLaborable &&
        (diaNoLaborable.tieneCitasPorGestionar ||
            horariosDelDia.any((h) => h.esReservada));
    final deshabilitado =
        _controlador.estaProcesandoAccion || _controlador.estaCargando;

    final sinHorasDisponiblesHoy = esHoy && !_quedanHorasDisponiblesHoy();
    final bloquearBotonAgregar =
        deshabilitado || esPasado || esNoLaborable || sinHorasDisponiblesHoy;
    final horariosEliminables = horariosDelDia
        .where((h) => h.puedeEliminar)
        .toList(growable: false);
    final estaEnfocado = _fechaEnfocadaIso == fechaIso;

    return Container(
      key: Key('tarjetaDiaAgenda_$fechaIso'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: esNoLaborable
            ? context.paleta.colorFondoAdvertencia.withValues(alpha: 0.42)
            : context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: esHoy
              ? context.paleta.colorPrincipal
              : (esNoLaborable
                    ? context.paleta.colorAdvertencia.withValues(alpha: 0.5)
                    : (estaEnfocado
                          ? context.paleta.colorPrincipal.withValues(
                              alpha: 0.55,
                            )
                          : context.paleta.colorBorde)),
          width: esHoy ? 1.5 : (estaEnfocado ? 1.3 : 1.0),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: context.paleta.colorTexto.withValues(alpha: 0.025),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        key: Key('grupoFechaAgenda_$fechaIso'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: InkWell(
                  key: Key('encabezadoDiaAgenda_$fechaIso'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: deshabilitado
                      ? null
                      : () => _abrirModalDiaNoLaborable(fechaDia),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                tituloDiaCorto,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.bold,
                                  color: context.paleta.colorPrincipalOscuro,
                                ),
                              ),
                            ),
                            if (esHoy) ...<Widget>[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: context.paleta.colorPrincipal,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Hoy',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: context.paleta.colorSobrePrincipal,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _construirSubtituloResumenDia(
                            esNoLaborable: esNoLaborable,
                            horariosDelDia: horariosDelDia,
                          ),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: context.paleta.colorTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              if (!esPasado)
                Tooltip(
                  message: esNoLaborable
                      ? 'Retirar día no laborable'
                      : 'Marcar día de descanso / no laborable',
                  child: InkWell(
                    key: Key('botonGestionarDiaNoLaborable_$fechaIso'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: deshabilitado
                        ? null
                        : () => _abrirModalDiaNoLaborable(fechaDia),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: esNoLaborable
                            ? context.paleta.colorFondoAdvertencia
                            : context.paleta.colorFondo,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: esNoLaborable
                              ? context.paleta.colorAdvertencia.withValues(
                                  alpha: 0.45,
                                )
                              : context.paleta.colorBorde,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            esNoLaborable
                                ? Icons.event_busy_rounded
                                : Icons.free_breakfast_outlined,
                            size: 15,
                            color: esNoLaborable
                                ? context.paleta.colorAdvertencia
                                : context.paleta.colorTextoSecundario,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            esNoLaborable ? 'Habilitar' : 'Descanso',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: esNoLaborable
                                  ? context.paleta.colorAdvertencia
                                  : context.paleta.colorTextoSecundario,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 6),
              IconButton(
                key: Key('botonAgregarHorarioDia_$fechaIso'),
                tooltip: esNoLaborable
                    ? 'Día no laborable (retira la excepción para agregar horarios)'
                    : (sinHorasDisponiblesHoy
                          ? _mensajeSinHorasHoy
                          : 'Agregar horarios al día'),
                style: IconButton.styleFrom(
                  minimumSize: const Size(38, 38),
                  padding: EdgeInsets.zero,
                  backgroundColor: bloquearBotonAgregar
                      ? context.paleta.colorFondo
                      : context.paleta.colorLavanda.withValues(alpha: 0.65),
                  side: BorderSide(
                    color: (esNoLaborable || sinHorasDisponiblesHoy)
                        ? context.paleta.colorBorde
                        : context.paleta.colorPrincipal,
                    width: 1.2,
                  ),
                  shape: const CircleBorder(),
                ),
                onPressed: bloquearBotonAgregar
                    ? null
                    : () => _abrirModalFormularioHorario(
                        fechaPreseleccionada: fechaDia,
                      ),
                icon: Icon(
                  Icons.add_rounded,
                  size: 20,
                  color: (esNoLaborable || sinHorasDisponiblesHoy)
                      ? context.paleta.colorTextoSecundario
                      : context.paleta.colorPrincipalOscuro,
                ),
              ),
            ],
          ),
          if (sinHorasDisponiblesHoy && !esNoLaborable) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              _mensajeSinHorasHoy,
              style: TextStyle(
                fontSize: 12,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
          ],
          if (esNoLaborable) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              key: Key(
                tieneCitasPorGestionarEnDia
                    ? 'insigniaDiaNoLaborableCitas_$fechaIso'
                    : 'insigniaDiaNoLaborable_$fechaIso',
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: context.paleta.colorFondoAdvertencia,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: context.paleta.colorAdvertencia.withValues(alpha: 0.4),
                ),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: <Widget>[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.event_busy_rounded,
                        size: 15,
                        color: context.paleta.colorAdvertencia,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          tieneCitasPorGestionarEnDia
                              ? 'Día no laborable · Citas por gestionar'
                              : (diaNoLaborable.motivo.isNotEmpty
                                    ? 'Día no laborable · ${diaNoLaborable.motivo}'
                                    : 'Día no laborable'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: context.paleta.colorAdvertencia,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (tieneCitasPorGestionarEnDia &&
                          widget.alIrASolicitudes != null)
                        TextButton(
                          key: Key(
                            'botonIrASolicitudesDiaNoLaborable_$fechaIso',
                          ),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            minimumSize: const Size(0, 26),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: widget.alIrASolicitudes,
                          child: const Text(
                            'Ver Solicitudes',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      TextButton(
                        key: Key('botonRetirarDiaNoLaborable_$fechaIso'),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          minimumSize: const Size(0, 26),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: deshabilitado
                            ? null
                            : () => _confirmarYRetirarDiaNoLaborable(fechaDia),
                        child: const Text(
                          'Retirar',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (horariosDelDia.isEmpty)
            bloquearBotonAgregar
                ? Padding(
                    padding: EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      'Sin horarios',
                      style: TextStyle(
                        fontSize: 13,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                  )
                : Material(
                    color: context.paleta.colorFondo,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      key: Key('areaVaciaAgregarDia_$fechaIso'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _abrirModalFormularioHorario(
                        fechaPreseleccionada: fechaDia,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: context.paleta.colorBorde.withValues(
                              alpha: 0.85,
                            ),
                          ),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.more_time_rounded,
                              size: 16,
                              color: context.paleta.colorPrincipal,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Sin horarios',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context.paleta.colorTextoSecundario,
                                ),
                              ),
                            ),
                            Text(
                              'Configurar día',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: context.paleta.colorPrincipal,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
          else ...<Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: horariosDelDia
                  .map(_construirChipIntervaloCompacto)
                  .toList(growable: false),
            ),
            if (horariosEliminables.length >= 2) ...<Widget>[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: Key('botonLimpiarHorariosDia_$fechaIso'),
                  style: TextButton.styleFrom(
                    foregroundColor: context.paleta.colorError,
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: deshabilitado
                      ? null
                      : () => _confirmarYLimpiarHorariosDelDia(fechaDia),
                  icon: const Icon(Icons.delete_sweep_outlined, size: 17),
                  label: Text(
                    'Eliminar libres (${horariosEliminables.length})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _construirPieAgendaYRepetirSemana() {
    final deshabilitado =
        _controlador.estaProcesandoAccion || _controlador.estaCargando;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.repeat_rounded,
                size: 19,
                color: context.paleta.colorPrincipal,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '¿Mantienes una rutina semanal?',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Duplica los horarios disponibles de esta semana hacia las próximas semanas (elige entre 1 y 4 semanas al continuar).',
            style: TextStyle(
              fontSize: 12.5,
              color: context.paleta.colorTextoSecundario,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('botonRepetirEstaSemana'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              side: BorderSide(
                color: context.paleta.colorPrincipal,
                width: 1.4,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: deshabilitado ? null : _abrirModalRepetirEstaSemana,
            icon: const Icon(Icons.sync_rounded, size: 20),
            label: const Text(
              'Repetir esta semana',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  _EstiloVisualEstadoHorario _obtenerEstiloEstado(
    HorarioDisponibilidad horario,
  ) {
    if (horario.esReservada) {
      return _EstiloVisualEstadoHorario(
        colorFondo: context.paleta.colorFondoInformacion,
        colorTexto: context.paleta.colorInformacion,
        icono: Icons.lock_clock_outlined,
      );
    }
    if (horario.esBloqueada) {
      return _EstiloVisualEstadoHorario(
        colorFondo: context.paleta.colorFondoAdvertencia,
        colorTexto: context.paleta.colorAdvertencia,
        icono: Icons.block_outlined,
      );
    }
    return _EstiloVisualEstadoHorario(
      colorFondo: context.paleta.colorFondoExito,
      colorTexto: context.paleta.colorExito,
      icono: Icons.check_circle_outline_rounded,
    );
  }

  Widget _construirInsigniaEstado({
    required HorarioDisponibilidad horario,
    required _EstiloVisualEstadoHorario estilo,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: estilo.colorFondo,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(estilo.icono, size: 13, color: estilo.colorTexto),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              horario.etiquetaEstado,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: estilo.colorTexto,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirChipIntervaloCompacto(HorarioDisponibilidad horario) {
    final deshabilitado = _controlador.estaProcesandoAccion;
    final estiloEstado = _obtenerEstiloEstado(horario);
    final Color colorFondoChip = horario.esReservada
        ? context.paleta.colorFondoInformacion.withValues(alpha: 0.55)
        : (horario.esBloqueada
              ? context.paleta.colorFondoAdvertencia.withValues(alpha: 0.45)
              : context.paleta.colorFondo);

    return Container(
      decoration: BoxDecoration(
        color: colorFondoChip,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: estiloEstado.colorTexto.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Flexible(
            child: Material(
              color: Colors.transparent,
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(12),
              ),
              child: InkWell(
                key: Key('tarjetaHorario_${horario.idDisponibilidad}'),
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(12),
                ),
                onTap: () => _abrirModalDetalleHorario(horario),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        horario.rangoHorarioCompacto,
                        key: Key(
                          'textoRangoCompacto_${horario.idDisponibilidad}',
                        ),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: context.paleta.colorTexto,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: _construirInsigniaEstado(
                          horario: horario,
                          estilo: estiloEstado,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(width: 1, height: 22, color: context.paleta.colorBorde),
          if (horario.puedeEliminar)
            Semantics(
              button: true,
              label: 'Eliminar horario ${horario.rangoHorarioCompacto}',
              child: Material(
                color: Colors.transparent,
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(12),
                ),
                child: InkWell(
                  key: Key('botonEliminarHorario_${horario.idDisponibilidad}'),
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(12),
                  ),
                  onTap: (deshabilitado || _eliminacionEnCurso)
                      ? null
                      : () => _confirmarYEliminarHorario(horario),
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(
                      Icons.close_rounded,
                      size: 17,
                      color: context.paleta.colorError,
                    ),
                  ),
                ),
              ),
            )
          else
            Tooltip(
              message: 'Protegido por reserva o historial de citas vinculadas',
              child: SizedBox(
                width: 34,
                height: 34,
                child: Icon(
                  Icons.lock_outline_rounded,
                  key: Key('iconoCandadoHorario_${horario.idDisponibilidad}'),
                  size: 16,
                  color: context.paleta.colorInformacion,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EstiloVisualEstadoHorario {
  const _EstiloVisualEstadoHorario({
    required this.colorFondo,
    required this.colorTexto,
    required this.icono,
  });

  final Color colorFondo;
  final Color colorTexto;
  final IconData icono;
}

extension _ExtensionObjeto<T> on T {
  R let<R>(R Function(T valor) transformacion) => transformacion(this);
}
