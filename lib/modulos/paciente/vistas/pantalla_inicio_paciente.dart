import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_estado_cuenta.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_opciones_acceso.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/calendario_mensual_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/hoja_exportacion_horarios_citas.dart';
import 'package:boom/nucleo/componentes/hoja_notificaciones_sistema.dart';
import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_exportacion_agenda_citas.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_ajustes_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apariencia_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apoyo_crisis.dart';
import 'package:boom/nucleo/vistas/pantalla_cambiar_clave.dart';
import 'package:boom/nucleo/vistas/pantalla_idioma_psicobloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/modulos/paciente/componentes/avatar_paciente.dart';
import 'package:boom/modulos/paciente/componentes/barra_navegacion_paciente.dart';
import 'package:boom/modulos/paciente/componentes/navegacion_lateral_paciente.dart';
import 'package:boom/modulos/paciente/componentes/panel_menu_desplegable_paciente.dart';
import 'package:boom/modulos/paciente/componentes/tarjeta_profesional.dart';
import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/datos/profesionales_simulados.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/paciente/controladores/controlador_citas_paciente.dart';
import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';
import 'package:boom/modulos/paciente/controladores/gestor_resultado_orientacion.dart';
import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_perfil_paciente.dart';
import 'package:boom/modulos/profesional/modelos/horario_disponibilidad.dart';
import 'package:boom/modulos/profesional/servicios/servicio_ubicacion_consultorio.dart';
import 'package:boom/nucleo/servicios/gestor_ubicacion_sesion_paciente.dart';
import 'package:boom/repositorios/repositorio_profesionales.dart';
import 'package:boom/repositorios/repositorio_profesionales_supabase.dart';

import 'pantalla_buscar_profesionales.dart';
import 'pantalla_cuestionario_completado.dart';
import 'pantalla_cuestionario_orientacion.dart';
import 'pantalla_mapa_profesionales.dart';
import 'pantalla_mis_citas_paciente.dart';
import 'pantalla_perfil_paciente.dart';
import 'pantalla_perfil_publico_profesional.dart';

/// Pantalla 5: Inicio del paciente.
/// Representa la interfaz principal a la que accede el paciente tras autenticarse.
/// Concentra las acciones clave: busqueda de profesionales, orientacion,
/// accesos rapidos y profesionales recomendados cercanos a Riobamba.
class PantallaInicioPaciente extends StatefulWidget {
  final String nombrePaciente;
  final PerfilUsuario? perfilInicial;
  final ServicioSesion servicioSesion;
  final RepositorioProfesionales? repositorio;
  final ServicioCitasPaciente? servicioCitas;
  final GuardadorArchivoExportacion guardadorArchivo;
  final DestinoNotificacionPush? destinoNotificacionInicial;
  final ServicioNotificacionesSistema servicioNotificaciones;
  final ServicioUbicacionConsultorio servicioUbicacion;
  final bool? solicitarUbicacionAlIniciar;

  const PantallaInicioPaciente({
    super.key,
    this.nombrePaciente = 'María',
    this.perfilInicial,
    this.servicioSesion = const ServicioSesion(),
    this.repositorio,
    this.servicioCitas,
    this.guardadorArchivo =
        ServicioExportacionAgendaCitas.guardarArchivoEnDispositivo,
    this.destinoNotificacionInicial,
    this.servicioNotificaciones = const ServicioNotificacionesSistema(),
    this.servicioUbicacion = const ServicioUbicacionConsultorio(),
    this.solicitarUbicacionAlIniciar,
  });

  @override
  State<PantallaInicioPaciente> createState() => _PantallaInicioPacienteState();
}

class _PantallaInicioPacienteState extends State<PantallaInicioPaciente> {
  final GlobalKey<ScaffoldState> _claveScaffold = GlobalKey<ScaffoldState>();
  final int _indicePestana = 0;
  bool _estaCerrandoSesion = false;
  PerfilUsuario? _perfilActual;
  List<Profesional> _profesionalesReales = const <Profesional>[];
  bool _estaCargandoProfesionales = false;
  String? _mensajeErrorProfesionales;
  ControladorCitasPaciente? _controladorCitas;
  late DateTime _mesVisibleCalendario;
  late DateTime _fechaSeleccionadaCalendario;
  bool _estaExportandoCitas = false;
  int _notificacionesNoLeidas = 0;

  bool get _usaDatosReales =>
      widget.repositorio != null || ConfiguracionSupabase.estaConfigurado;

  bool get _puedeConsultarCitas =>
      widget.servicioCitas != null || ConfiguracionSupabase.estaConfigurado;

  bool get _habilitaPerfilPublico =>
      _usaDatosReales || widget.perfilInicial != null;

  @override
  void initState() {
    super.initState();
    _perfilActual = widget.perfilInicial;
    final sincronizado = ServicioSesion.perfilPacienteSincronizado.value;
    if (sincronizado != null &&
        (_perfilActual == null || sincronizado.id == _perfilActual!.id)) {
      _perfilActual = sincronizado;
    }
    ServicioSesion.perfilPacienteSincronizado.addListener(
      _alCambiarPerfilSincronizado,
    );
    if (_puedeConsultarCitas) {
      _controladorCitas = ControladorCitasPaciente(
        servicio: widget.servicioCitas,
      )..addListener(_alCambiarCitasInicio);
      final hoyEcuador = HorarioDisponibilidad.normalizarFechaSoloDia(
        HorarioDisponibilidad.obtenerAhoraEnEcuador(
          referenciaUtc: _controladorCitas!.obtenerAhoraUtc(),
        ),
      );
      _fechaSeleccionadaCalendario = hoyEcuador;
      _mesVisibleCalendario = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
        hoyEcuador,
      );
      unawaited(_controladorCitas!.cargarCitasPropias());
    } else {
      final hoyEcuador = HorarioDisponibilidad.normalizarFechaSoloDia(
        HorarioDisponibilidad.obtenerAhoraEnEcuador(),
      );
      _fechaSeleccionadaCalendario = hoyEcuador;
      _mesVisibleCalendario = CalendarioMensualBloom.obtenerPrimerDiaDelMes(
        hoyEcuador,
      );
    }
    if (ConfiguracionSupabase.estaConfigurado &&
        (_perfilActual == null ||
            !(_perfilActual!.fotoUrl?.trim().isNotEmpty ?? false))) {
      unawaited(_sincronizarPerfilDesdeServidor());
    }
    if (_usaDatosReales) {
      RepositorioProfesionalesSupabase.versionResumenesCalificaciones
          .addListener(_alActualizarResumenesCalificaciones);
      _cargarProfesionalesReales();
    }
    unawaited(GestorFavoritos.instancia.cargarFavoritos());
    if (widget.servicioNotificaciones.estaDisponible) {
      unawaited(_cargarConteoNotificacionesPaciente());
    }
    if (widget.destinoNotificacionInicial != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(
            _navegarADestinoNotificacion(widget.destinoNotificacionInicial!),
          );
        }
      });
    } else if (_debePreguntarUbicacionSesion) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_solicitarPermisoUbicacionPorSesion());
        }
      });
    }
  }

  bool get _debePreguntarUbicacionSesion {
    final habilitado =
        widget.solicitarUbicacionAlIniciar ??
        ConfiguracionSupabase.estaConfigurado;
    return habilitado &&
        !GestorUbicacionSesionPaciente.instancia.yaSePreguntoEnSesion;
  }

  Future<void> _solicitarPermisoUbicacionPorSesion() async {
    if (!mounted ||
        GestorUbicacionSesionPaciente.instancia.yaSePreguntoEnSesion) {
      return;
    }
    final activar = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (contextoDialogo) {
        final paleta = contextoDialogo.paleta;
        return AlertDialog(
          key: const Key('dialogoPermisoUbicacionSesion'),
          backgroundColor: paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: paleta.colorLavanda,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.my_location_rounded,
                  color: paleta.colorPrincipal,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  contextoDialogo.tr('¿Activar ubicación?', 'Enable location?'),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            contextoDialogo.tr(
              'PsicoBloom puede usar tu ubicación durante esta sesión para mostrarte especialistas cercanos en el mapa. Si prefieres no activarla ahora, podrás habilitarla o desactivarla cuando quieras desde el Mapa o Ajustes.',
              'PsicoBloom can use your location during this session to show nearby specialists on the map. If you prefer not to enable it now, you can turn it on or off anytime from Map or Settings.',
            ),
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: paleta.colorTextoSecundario,
            ),
          ),
          actions: [
            TextButton(
              key: const Key('botonDenegarUbicacionSesion'),
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              child: Text(contextoDialogo.tr('Ahora no', 'Not now')),
            ),
            ElevatedButton.icon(
              key: const Key('botonActivarUbicacionSesion'),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              icon: const Icon(Icons.location_on_outlined, size: 18),
              label: Text(
                contextoDialogo.tr('Activar ubicación', 'Enable location'),
              ),
            ),
          ],
        );
      },
    );

    if (!mounted) return;
    if (activar != true) {
      GestorUbicacionSesionPaciente.instancia.marcarPreguntaRealizada(
        habilitada: false,
      );
      AvisoTemporalBloom.mostrarInformacion(
        context,
        mensaje: context.tr(
          'Ubicación desactivada para esta sesión. Puedes activarla cuando quieras desde el Mapa o Ajustes.',
          'Location is off for this session. You can enable it anytime from Map or Settings.',
        ),
      );
      return;
    }

    GestorUbicacionSesionPaciente.instancia.marcarPreguntaRealizada(
      habilitada: true,
    );
    final resultado = await widget.servicioUbicacion.obtenerUbicacionActual();
    if (!mounted) return;
    if (resultado.estado == EstadoUbicacionDispositivo.obtenida) {
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: context.tr(
          'Ubicación activada para esta sesión.',
          'Location enabled for this session.',
        ),
      );
    } else if (resultado.estado ==
        EstadoUbicacionDispositivo.servicioDesactivado) {
      GestorUbicacionSesionPaciente.instancia.establecerHabilitada(false);
      AvisoTemporalBloom.mostrar(
        context,
        tipo: TipoAvisoTemporal.advertencia,
        mensaje: context.tr(
          'El GPS del dispositivo está desactivado. Actívalo para buscar cerca de ti.',
          'Device GPS is turned off. Enable it to search near you.',
        ),
        etiquetaAccion: context.tr('Ajustes', 'Settings'),
        alPulsarAccion: () =>
            unawaited(widget.servicioUbicacion.abrirConfiguracionUbicacion()),
      );
    } else {
      GestorUbicacionSesionPaciente.instancia.establecerHabilitada(false);
      AvisoTemporalBloom.mostrar(
        context,
        tipo: TipoAvisoTemporal.informacion,
        mensaje: context.tr(
          'No se concedió el permiso de ubicación. Puedes habilitarlo desde el Mapa o Ajustes.',
          'Location permission was not granted. You can enable it anytime from Map or Settings.',
        ),
        etiquetaAccion:
            resultado.estado ==
                EstadoUbicacionDispositivo.permisoRechazadoPermanente
            ? context.tr('Ajustes', 'Settings')
            : null,
        alPulsarAccion:
            resultado.estado ==
                EstadoUbicacionDispositivo.permisoRechazadoPermanente
            ? () => unawaited(
                widget.servicioUbicacion.abrirConfiguracionAplicacion(),
              )
            : null,
      );
    }
  }

  void _alCambiarCitasInicio() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _sincronizarPerfilDesdeServidor() async {
    try {
      final perfilServidor = await const ServicioPerfilPaciente()
          .obtenerPerfilPropio();
      if (!mounted) return;
      if (_perfilActual != null && perfilServidor.id != _perfilActual!.id) {
        return;
      }
      setState(() {
        _perfilActual = perfilServidor;
      });
      ServicioSesion.notificarPerfilPacienteActualizado(perfilServidor);
    } catch (_) {
      // Mantiene el perfil inicial si no hay sesion remota o falla la red.
    }
  }

  void _alCambiarPerfilSincronizado() {
    if (!mounted) return;
    final actualizado = ServicioSesion.perfilPacienteSincronizado.value;
    if (actualizado == null) return;
    if (_perfilActual != null && actualizado.id != _perfilActual!.id) {
      return;
    }
    setState(() {
      _perfilActual = actualizado;
    });
  }

  @override
  void didUpdateWidget(covariant PantallaInicioPaciente oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.perfilInicial != oldWidget.perfilInicial &&
        widget.perfilInicial != null) {
      final nuevo = widget.perfilInicial!;
      final actualTieneFoto =
          _perfilActual != null &&
          _perfilActual!.id == nuevo.id &&
          (_perfilActual!.fotoUrl?.trim().isNotEmpty ?? false);
      final nuevoTieneFoto = nuevo.fotoUrl?.trim().isNotEmpty ?? false;
      if (!actualTieneFoto || nuevoTieneFoto) {
        _perfilActual = nuevo;
      }
    }
  }

  @override
  void dispose() {
    RepositorioProfesionalesSupabase.versionResumenesCalificaciones
        .removeListener(_alActualizarResumenesCalificaciones);
    ServicioSesion.perfilPacienteSincronizado.removeListener(
      _alCambiarPerfilSincronizado,
    );
    _controladorCitas?.removeListener(_alCambiarCitasInicio);
    _controladorCitas?.dispose();
    super.dispose();
  }

  void _alActualizarResumenesCalificaciones() {
    if (!mounted) return;
    final repositorio = widget.repositorio;
    if (repositorio is RepositorioProfesionalesSupabase) {
      repositorio.limpiarCache();
    }
    unawaited(_cargarProfesionalesReales());
  }

  Future<void> _cargarProfesionalesReales() async {
    setState(() {
      _estaCargandoProfesionales = true;
      _mensajeErrorProfesionales = null;
    });
    try {
      final repositorio =
          widget.repositorio ?? RepositorioProfesionalesSupabase();
      final resultados = await repositorio.obtenerProfesionales();
      if (mounted) {
        setState(() {
          _profesionalesReales = resultados;
          _estaCargandoProfesionales = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _estaCargandoProfesionales = false;
          _mensajeErrorProfesionales = context.tr(
            'No se pudo cargar el directorio de profesionales.',
            'Could not load the professionals directory.',
          );
        });
      }
    }
  }

  String get _nombreMostrado {
    final nombre = _perfilActual?.nombre.trim();
    if (nombre != null && nombre.isNotEmpty) {
      return nombre;
    }
    return widget.nombrePaciente;
  }

  String get _nombreCompletoMostrado {
    final completo = _perfilActual?.nombreCompleto.trim();
    if (completo != null && completo.isNotEmpty) {
      return completo;
    }
    return _nombreMostrado;
  }

  /// Resuelve la foto del paciente priorizando el perfil y, como respaldo,
  /// la imagen entregada por el proveedor de sesion (por ejemplo Google).
  String? get _fotoPacienteMostrada {
    final fotoPerfil = _perfilActual?.fotoUrl?.trim();
    if (fotoPerfil != null && fotoPerfil.isNotEmpty) {
      return fotoPerfil;
    }
    final fotoSesion = widget.servicioSesion.obtenerFotoUsuarioActual()?.trim();
    if (fotoSesion != null && fotoSesion.isNotEmpty) {
      return fotoSesion;
    }
    return null;
  }

  void _alternarFavorito(Profesional profesional) {
    unawaited(alternarFavoritoConAviso(context, profesional: profesional));
  }

  void _navegarABuscar() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            PantallaBuscarProfesionales(repositorio: widget.repositorio),
      ),
    );
  }

  void _mostrarMensajeInformativo(String mensaje) {
    if (!mounted) return;
    AvisoTemporalBloom.mostrarInformacion(context, mensaje: mensaje);
  }

  Future<void> _abrirMisCitas({
    SeccionMisCitas? seccionInicial,
    DateTime? fechaSeleccionada,
    String? idCitaCalificarInicial,
  }) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => PantallaMisCitasPaciente(
          servicioCitas: widget.servicioCitas,
          perfilInicial: _perfilActual,
          servicioSesion: widget.servicioSesion,
          repositorio: widget.repositorio,
          seccionInicial: seccionInicial,
          fechaInicialSeleccionada: fechaSeleccionada,
          idCitaCalificarInicial: idCitaCalificarInicial,
          guardadorArchivo: widget.guardadorArchivo,
        ),
      ),
    );
    if (mounted && _controladorCitas != null) {
      unawaited(_controladorCitas!.cargarCitasPropias());
    }
    if (mounted && widget.servicioNotificaciones.estaDisponible) {
      unawaited(_cargarConteoNotificacionesPaciente());
    }
  }

  Future<void> _cargarConteoNotificacionesPaciente() async {
    if (!widget.servicioNotificaciones.estaDisponible) return;
    try {
      final lista = await widget.servicioNotificaciones.listarNotificaciones();
      if (!mounted) return;
      final noLeidas = lista.where((n) => !n.leida).length;
      NavegacionLateralPaciente.contadorNoLeidas.value = noLeidas;
      if (noLeidas != _notificacionesNoLeidas) {
        setState(() => _notificacionesNoLeidas = noLeidas);
      }
    } catch (_) {
      // Mantiene el conteo actual si la consulta falla de forma transitoria.
    }
  }

  Future<void> _abrirCentroNotificacionesPaciente() async {
    NotificacionFlotanteBloom.cerrarActual(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => HojaNotificacionesSistema(
        servicio: widget.servicioNotificaciones,
        descripcionSinNotificaciones: context.tr(
          'Cuando un profesional confirme o actualice tus citas, o recibas un recordatorio, aparecerá aquí.',
          'When a professional confirms or updates your appointments, or you receive a reminder, it will appear here.',
        ),
        notificacionesIniciales: widget.servicioNotificaciones.estaDisponible
            ? null
            : const <NotificacionSistema>[],
        alCambiarNoLeidas: (total) {
          NavegacionLateralPaciente.contadorNoLeidas.value = total;
          if (mounted) {
            setState(() => _notificacionesNoLeidas = total);
          }
        },
        alSeleccionarNotificacion: (item) {
          unawaited(_navegarADestinoNotificacion(item.destino));
        },
      ),
    );
    if (mounted && widget.servicioNotificaciones.estaDisponible) {
      unawaited(_cargarConteoNotificacionesPaciente());
    }
  }

  Future<void> _navegarADestinoNotificacion(
    DestinoNotificacionPush destino,
  ) async {
    if (!mounted) return;
    if (destino.ruta == 'estado_cuenta') {
      final motivo = destino.motivo?.trim();
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => PantallaEstadoCuenta(
            perfil: _perfilActual,
            mensaje: (motivo != null && motivo.isNotEmpty)
                ? context.tr(
                    'Tu cuenta recibió una actualización administrativa. Motivo registrado: $motivo',
                    'Your account received an administrative update. Recorded reason: $motivo',
                  )
                : context.tr(
                    'Tu cuenta recibió una actualización administrativa.',
                    'Your account received an administrative update.',
                  ),
            servicioSesion: widget.servicioSesion,
          ),
        ),
      );
      return;
    }

    if (destino.ruta == 'calificar_atencion' ||
        destino.tipoEvento == 'cita_finalizada_calificar') {
      await _abrirMisCitas(
        seccionInicial: SeccionMisCitas.historial,
        idCitaCalificarInicial: destino.idCita,
      );
      return;
    }

    final seccion =
        destino.filtro == 'rechazadas' || destino.tipoEvento == 'cita_rechazada'
        ? SeccionMisCitas.historial
        : (destino.ruta == 'detalle_cita_paciente' ||
              destino.tipoEvento == 'cita_confirmada' ||
              destino.tipoEvento == 'recordatorio_cita_24h' ||
              destino.tipoEvento == 'recordatorio_cita_1h')
        ? SeccionMisCitas.proximas
        : SeccionMisCitas.pendientes;

    final fecha = (destino.fechaIso != null && destino.fechaIso!.isNotEmpty)
        ? DateTime.tryParse(destino.fechaIso!)
        : null;

    await _abrirMisCitas(seccionInicial: seccion, fechaSeleccionada: fecha);
  }

  Future<void> _exportarCitasDesdeInicioPaciente() async {
    final controlador = _controladorCitas;
    if (_estaExportandoCitas || controlador == null) return;
    final formato =
        await DialogosArchivosAgendaBloom.mostrarSelectorFormatoExportacion(
          context: context,
          titulo: context.tr('Descargar mis citas', 'Download my appointments'),
          subtitulo: context.tr(
            'Exporta tus citas agendadas actualizadas en Excel, CSV o PDF.',
            'Export your scheduled appointments as Excel, CSV, or PDF.',
          ),
          totalRegistros: controlador.citasPropias.length,
          prefijoClaveOpcion: 'opcionExportarInicioPaciente',
        );
    if (formato == null || !mounted) return;

    setState(() => _estaExportandoCitas = true);
    try {
      final archivo = ServicioExportacionAgendaCitas.generarReportePaciente(
        formato: formato,
        citas: controlador.citasPropias,
        nombrePaciente: _nombreCompletoMostrado,
        referenciaUtc: controlador.obtenerAhoraUtc(),
      );
      final ruta = await widget.guardadorArchivo(
        nombreArchivo: archivo.nombreArchivo,
        bytes: archivo.bytes,
        tipoMime: archivo.formato.tipoMime,
        tituloDialogo: context.tr(
          'Guardar mis citas agendadas',
          'Save my scheduled appointments',
        ),
      );
      if (mounted && ruta != null) {
        _mostrarMensajeInformativo(
          context.tr(
            'Citas descargadas en ${archivo.formato.nombreCorto} (${archivo.nombreArchivo}).',
            'Appointments downloaded as ${archivo.formato.nombreCorto} (${archivo.nombreArchivo}).',
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        _mostrarMensajeInformativo(
          context.tr(
            'No se pudo descargar el archivo de tus citas.',
            'Could not download your appointments file.',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _estaExportandoCitas = false);
      }
    }
  }

  void _gestionarCambioPestana(int nuevoIndice) {
    if (nuevoIndice == _indicePestana) return;

    switch (nuevoIndice) {
      case 1:
        _navegarABuscar();
        break;
      case 2:
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (context) => PantallaMapaProfesionales(
              repositorio: widget.repositorio,
              perfilInicial: _perfilActual,
              servicioSesion: widget.servicioSesion,
            ),
          ),
        );
        break;
      case 3:
        unawaited(_abrirMisCitas());
        break;
      case 4:
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (context) => PantallaPerfilPaciente(
              perfilInicial:
                  _perfilActual ??
                  PerfilUsuario(
                    id: 'paciente-sesion',
                    nombre: _nombreMostrado,
                    apellido: '',
                    rol: 'paciente',
                    aprobacion: 'no_aplica',
                    cuentaActiva: true,
                  ),
              servicioSesion: widget.servicioSesion,
              alActualizarPerfil: (nuevoPerfil) {
                if (mounted) {
                  setState(() {
                    _perfilActual = nuevoPerfil;
                  });
                }
              },
            ),
          ),
        );
        break;
      default:
        break;
    }
  }

  Future<void> _recargarInicioPaciente() async {
    final tareas = <Future<void>>[
      if (_usaDatosReales) _cargarProfesionalesReales(),
      if (_controladorCitas != null) _controladorCitas!.cargarCitasPropias(),
    ];
    if (tareas.isNotEmpty) {
      await Future.wait(tareas);
      return;
    }
    if (mounted) {
      setState(() {});
    }
  }

  void _abrirMenuPaciente() {
    NotificacionFlotanteBloom.cerrarActual(context);
    _claveScaffold.currentState?.openDrawer();
  }

  void _abrirMiCuentaPaciente() {
    _gestionarCambioPestana(4);
  }

  void _abrirFavoritosPaciente() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => PantallaBuscarProfesionales(
          repositorio: widget.repositorio,
          soloFavoritosInicial: true,
        ),
      ),
    );
  }

  Future<void> _abrirHistorialCitasPaciente() async {
    NotificacionFlotanteBloom.cerrarActual(context);
    await _abrirMisCitas(seccionInicial: SeccionMisCitas.historial);
  }

  void _abrirAparienciaPaciente() {
    NotificacionFlotanteBloom.cerrarActual(context);
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const PantallaAparienciaPsicobloom(),
      ),
    );
  }

  void _abrirIdiomaPaciente() {
    NotificacionFlotanteBloom.cerrarActual(context);
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const PantallaIdiomaPsicobloom()),
    );
  }

  void _abrirCambioClavePaciente() {
    NotificacionFlotanteBloom.cerrarActual(context);
    unawaited(PantallaCambiarClave.abrir(context));
  }

  void _abrirAjustesPaciente() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantallaAjustesPsicobloom(
          rol: 'paciente',
          perfil: _perfilActual,
          servicioNotificaciones: widget.servicioNotificaciones,
        ),
      ),
    );
  }

  Future<void> _confirmarYCerrarSesionPaciente() async {
    if (_estaCerrandoSesion) return;
    final paleta = TemaPsicobloom.paleta(context);
    final navegadorRaiz = Navigator.of(context, rootNavigator: true);
    final confirmar = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (contextoDialogo) => AlertDialog(
        backgroundColor: paleta.colorSuperficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(contextoDialogo.tr('Cerrar sesión', 'Sign out')),
        content: Text(
          contextoDialogo.tr(
            '¿Deseas cerrar tu sesión actual en PsicoBloom?',
            'Do you want to sign out of your current PsicoBloom session?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contextoDialogo, false),
            child: Text(contextoDialogo.tr('Cancelar', 'Cancel')),
          ),
          ElevatedButton(
            key: const Key('botonConfirmarCerrarSesionMenuPac'),
            style: ElevatedButton.styleFrom(
              backgroundColor: paleta.colorError,
              foregroundColor: Colors.white,
              minimumSize: const Size(120, 44),
            ),
            onPressed: () => Navigator.pop(contextoDialogo, true),
            child: Text(contextoDialogo.tr('Cerrar sesión', 'Sign out')),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    if (mounted) {
      setState(() => _estaCerrandoSesion = true);
    }
    try {
      await widget.servicioSesion.cerrarSesion();
      if (!navegadorRaiz.mounted) return;
      navegadorRaiz.pushAndRemoveUntil<void>(
        MaterialPageRoute<void>(builder: (_) => const PantallaOpcionesAcceso()),
        (_) => false,
      );
    } finally {
      if (mounted) {
        setState(() => _estaCerrandoSesion = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    return Scaffold(
      key: _claveScaffold,
      backgroundColor: paleta.colorFondo,
      drawer: PanelMenuDesplegablePaciente(
        nombreCompleto: _nombreCompletoMostrado,
        correo: _perfilActual?.correo ?? '',
        fotoUrl: _fotoPacienteMostrada,
        perfil: _perfilActual,
        notificacionesNoLeidas: _notificacionesNoLeidas,
        alAbrirMiCuenta: _abrirMiCuentaPaciente,
        alAbrirApariencia: _abrirAparienciaPaciente,
        alAbrirIdioma: _abrirIdiomaPaciente,
        alCambiarContrasena: _abrirCambioClavePaciente,
        alAbrirHistorialCitas: () => unawaited(_abrirHistorialCitasPaciente()),
        alAbrirFavoritos: _abrirFavoritosPaciente,
        alAbrirNotificaciones: () =>
            unawaited(_abrirCentroNotificacionesPaciente()),
        alAbrirApoyoCrisis: () => Navigator.of(context).push<void>(
          MaterialPageRoute<void>(builder: (_) => const PantallaApoyoCrisis()),
        ),
        alAbrirAjustes: _abrirAjustesPaciente,
        alSolicitarCierreSesion: () =>
            unawaited(_confirmarYCerrarSesionPaciente()),
        estaCerrandoSesion: _estaCerrandoSesion,
      ),
      bottomNavigationBar: BarraNavegacionPaciente(
        indiceSeleccionado: _indicePestana,
        alCambiarPestana: _gestionarCambioPestana,
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: ContenedorRecargaBloom(
            alRecargar: _recargarInicioPaciente,
            child: ListView(
              physics: ContenedorRecargaBloom.fisicaDesplazamiento,
              padding: const EdgeInsets.symmetric(
                horizontal: 20.0,
                vertical: 16.0,
              ),
              children: [
                _construirCabeceraSuperior(),
                const SizedBox(height: 16),
                _construirSeccionBienvenida(),
                const SizedBox(height: 18),
                _construirTarjetasAccionRapida(),
                if (_controladorCitas != null) ...[
                  const SizedBox(height: 20),
                  _construirSeccionCalendarioCitasPaciente(),
                ],
                const SizedBox(height: 22),
                _construirEncabezadoSeccionProfesionales(),
                const SizedBox(height: 12),
                if (!_usaDatosReales) ...[
                  _construirAvisoDemostracion(),
                  const SizedBox(height: 14),
                ],
                _construirListaProfesionales(),
                if (_controladorCitas == null) ...[
                  const SizedBox(height: 14),
                  _construirSeccionCalendarioCitasPaciente(),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Seccion integrada que conecta Inicio del paciente con Mis citas mediante
  /// un calendario mensual interactivo y acceso rapido a descarga (sin subida).
  Widget _construirSeccionCalendarioCitasPaciente() {
    final controlador = _controladorCitas;
    if (controlador == null) {
      return Material(
        key: const Key('seccionCalendarioCitasInicioPaciente'),
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          key: const Key('botonIrAMisCitasDesdeInicioPaciente'),
          borderRadius: BorderRadius.circular(18),
          onTap: () => unawaited(_abrirMisCitas()),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.paleta.colorBorde),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_month_rounded,
                  color: context.paleta.colorPrincipal,
                  size: 22,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(
                          'Mi calendario y citas',
                          'My calendar & appointments',
                        ),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: context.paleta.colorTexto,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.tr(
                          'Revisa tus próximas citas, solicitudes y descárgalas en Excel, CSV o PDF.',
                          'Check your upcoming appointments, requests, and download them in Excel, CSV, or PDF.',
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          color: context.paleta.colorTextoSecundario,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: context.paleta.colorPrincipalOscuro,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final referenciaUtc = controlador.obtenerAhoraUtc();
    final hoyEcuador = HorarioDisponibilidad.normalizarFechaSoloDia(
      HorarioDisponibilidad.obtenerAhoraEnEcuador(referenciaUtc: referenciaUtc),
    );
    final citasTodas = controlador.citasPropias;
    final fechaSelIso = HorarioDisponibilidad.formatearFechaIso(
      _fechaSeleccionadaCalendario,
    );
    final citasDelDia = citasTodas
        .where((c) => c.fechaIso == fechaSelIso)
        .toList(growable: false);
    final proximaCita = controlador.citasProximas.isNotEmpty
        ? controlador.citasProximas.first
        : (controlador.citasPendientes.isNotEmpty
              ? controlador.citasPendientes.first
              : null);

    return Container(
      key: const Key('seccionCalendarioCitasInicioPaciente'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.calendar_month_rounded,
                size: 20,
                color: context.paleta.colorPrincipal,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.tr(
                    'Mi calendario y citas',
                    'My calendar & appointments',
                  ),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorPrincipalOscuro,
                  ),
                ),
              ),
              IconButton(
                key: const Key('botonDescargarCitasDesdeInicioPaciente'),
                tooltip: context.tr(
                  'Descargar mis citas',
                  'Download my appointments',
                ),
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                onPressed: _estaExportandoCitas
                    ? null
                    : _exportarCitasDesdeInicioPaciente,
                icon: Icon(
                  Icons.download_rounded,
                  size: 20,
                  color: context.paleta.colorPrincipal,
                ),
              ),
              TextButton(
                key: const Key('botonIrAMisCitasDesdeInicioPaciente'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => unawaited(_abrirMisCitas()),
                child: Text(
                  context.tr('Mis citas', 'My appointments'),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          CalendarioMensualBloom(
            claveContenedor: const Key('calendarioMensualInicioPaciente'),
            claveBotonMesAnterior: const Key('botonMesAnteriorInicioPaciente'),
            claveBotonMesSiguiente: const Key(
              'botonMesSiguienteInicioPaciente',
            ),
            claveBotonHoy: const Key('botonHoyInicioPaciente'),
            claveTextoMes: const Key('textoMesVisibleInicioPaciente'),
            prefijoClaveDia: 'celdaDiaInicioPaciente',
            mesVisible: _mesVisibleCalendario,
            fechaSeleccionada: _fechaSeleccionadaCalendario,
            fechaHoy: hoyEcuador,
            compacto: true,
            alCambiarMes: (nuevoMes) {
              setState(() => _mesVisibleCalendario = nuevoMes);
            },
            alIrAHoy: () {
              setState(() {
                _fechaSeleccionadaCalendario = hoyEcuador;
                _mesVisibleCalendario =
                    CalendarioMensualBloom.obtenerPrimerDiaDelMes(hoyEcuador);
              });
            },
            alSeleccionarFecha: (fecha) {
              final normalizada = HorarioDisponibilidad.normalizarFechaSoloDia(
                fecha,
              );
              setState(() {
                _fechaSeleccionadaCalendario = normalizada;
                _mesVisibleCalendario =
                    CalendarioMensualBloom.obtenerPrimerDiaDelMes(normalizada);
              });
            },
            constructorEstadoDia: (fechaDia) {
              final iso = HorarioDisponibilidad.formatearFechaIso(fechaDia);
              final citasDia = citasTodas
                  .where((c) => c.fechaIso == iso)
                  .toList(growable: false);
              final proximas = citasDia
                  .where(
                    (c) =>
                        c.clasificarSeccion(referenciaUtc: referenciaUtc) ==
                        SeccionMisCitas.proximas,
                  )
                  .length;
              final pendientes = citasDia
                  .where(
                    (c) =>
                        c.clasificarSeccion(referenciaUtc: referenciaUtc) ==
                        SeccionMisCitas.pendientes,
                  )
                  .length;
              return EstadoCeldaCalendario(
                destacado: proximas > 0,
                indicadores: <IndicadorDiaCalendario>[
                  if (proximas > 0)
                    IndicadorDiaCalendario(
                      color: context.paleta.colorExito,
                      etiquetaSemantica: proximas == 1
                          ? context.tr(
                              '1 cita confirmada',
                              '1 confirmed appointment',
                            )
                          : context.tr(
                              '$proximas citas confirmadas',
                              '$proximas confirmed appointments',
                            ),
                      cantidad: proximas,
                    ),
                  if (pendientes > 0)
                    IndicadorDiaCalendario(
                      color: context.paleta.colorAdvertencia,
                      etiquetaSemantica: pendientes == 1
                          ? context.tr(
                              '1 solicitud pendiente',
                              '1 pending request',
                            )
                          : context.tr(
                              '$pendientes solicitudes pendientes',
                              '$pendientes pending requests',
                            ),
                      cantidad: pendientes,
                    ),
                ],
              );
            },
            itemsLeyenda: <ItemLeyendaCalendario>[
              ItemLeyendaCalendario(
                color: context.paleta.colorExito,
                etiqueta: context.tr('Confirmadas', 'Confirmed'),
              ),
              ItemLeyendaCalendario(
                color: context.paleta.colorAdvertencia,
                etiqueta: context.tr('Pendientes', 'Pending'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (controlador.estaCargandoCitasPropias && citasTodas.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: context.paleta.colorPrincipal,
                  ),
                ),
              ),
            )
          else if (citasDelDia.isNotEmpty)
            ...citasDelDia.take(2).map((cita) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _construirTarjetaResumenCitaInicio(
                  cita: cita,
                  referenciaUtc: referenciaUtc,
                ),
              );
            })
          else if (proximaCita != null)
            _construirTarjetaResumenCitaInicio(
              cita: proximaCita,
              referenciaUtc: referenciaUtc,
              etiquetaEncabezado: proximaCita.esConfirmada
                  ? context.tr(
                      'Próxima cita confirmada',
                      'Next confirmed appointment',
                    )
                  : context.tr(
                      'Próxima solicitud pendiente',
                      'Next pending request',
                    ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: context.paleta.colorFondo,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.paleta.colorBorde),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr(
                        'No tienes citas programadas para esta fecha.',
                        'You have no appointments scheduled for this date.',
                      ),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: _navegarABuscar,
                    child: Text(
                      context.tr('Agendar', 'Book'),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _construirTarjetaResumenCitaInicio({
    required CitaPaciente cita,
    required DateTime referenciaUtc,
    String? etiquetaEncabezado,
  }) {
    final seccion = cita.clasificarSeccion(referenciaUtc: referenciaUtc);
    final estadoVisible = cita.etiquetaEstadoEnEcuador(
      referenciaUtc: referenciaUtc,
    );

    return Material(
      color: context.paleta.colorLavanda.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        key: Key('tarjetaResumenCitaInicioPaciente_${cita.idCita}'),
        borderRadius: BorderRadius.circular(13),
        onTap: () => unawaited(
          _abrirMisCitas(
            seccionInicial: seccion,
            fechaSeleccionada: cita.fecha,
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: context.paleta.colorPrincipal.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (etiquetaEncabezado != null) ...[
                      Text(
                        etiquetaEncabezado,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: context.paleta.colorPrincipalOscuro,
                        ),
                      ),
                      const SizedBox(height: 2),
                    ],
                    Text(
                      '${cita.nombreProfesional} · ${cita.rangoHorarioTexto}',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${cita.fechaLegible} · $estadoVisible',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: context.paleta.colorPrincipalOscuro,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Barra superior con menu hamburguesa izquierdo, logo oficial de PsicoBloom
  /// y campana de notificaciones a la derecha.
  Widget _construirCabeceraSuperior() {
    return CabeceraMarcaPaciente(
      alAbrirMenu: _abrirMenuPaciente,
      alAbrirNotificaciones: () =>
          unawaited(_abrirCentroNotificacionesPaciente()),
      notificacionesNoLeidas: _notificacionesNoLeidas,
    );
  }

  String _obtenerSubtituloBienvenidaPaciente() {
    final controlador = _controladorCitas;
    if (controlador != null) {
      if (controlador.citasProximas.isNotEmpty) {
        final proxima = controlador.citasProximas.first;
        return context.tr(
          'Próxima cita: ${proxima.fechaLegible} · ${proxima.horaInicioNormalizada}',
          'Next appointment: ${proxima.fechaLegible} · ${proxima.horaInicioNormalizada}',
        );
      }
      if (controlador.citasPendientes.isNotEmpty) {
        final total = controlador.citasPendientes.length;
        return total == 1
            ? context.tr(
                'Tienes 1 solicitud pendiente de confirmación',
                'You have 1 request pending confirmation',
              )
            : context.tr(
                'Tienes $total solicitudes pendientes de confirmación',
                'You have $total requests pending confirmation',
              );
      }
    }
    return context.tr(
      'Tu espacio de bienestar y acompañamiento profesional',
      'Your space for well-being and professional support',
    );
  }

  String _obtenerEtiquetaFechaHoyEcuador() {
    final hoy = HorarioDisponibilidad.obtenerAhoraEnEcuador(
      referenciaUtc: _controladorCitas?.obtenerAhoraUtc(),
    );
    return TraduccionesPsicobloom.formatearDiaYFechaCorta(
      hoy,
      enIngles: context.esIngles,
    );
  }

  /// Saludo empatico y compacto inspirado en apps lideres de salud mental:
  /// alinea el saludo personalizado con el avatar tocable y agrega una franja
  /// contextual con el estado real de citas/bienestar y la fecha actual.
  Widget _construirSeccionBienvenida() {
    final paleta = TemaPsicobloom.paleta(context);
    final subtitulo = _obtenerSubtituloBienvenidaPaciente();
    final tieneCitasActivas =
        (_controladorCitas?.citasProximas.isNotEmpty ?? false) ||
        (_controladorCitas?.citasPendientes.isNotEmpty ?? false);

    return Container(
      key: const Key('tarjetaBienvenidaPaciente'),
      padding: const EdgeInsets.fromLTRB(16.0, 12.0, 14.0, 12.0),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: paleta.colorBorde.withValues(alpha: 0.8),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: paleta.colorPrincipal.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    context.tr(
                      'Hola, $_nombreMostrado 👋',
                      'Hi, $_nombreMostrado 👋',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: paleta.colorTexto,
                      letterSpacing: -0.35,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Semantics(
                button: true,
                label: context.tr('Abrir mi perfil', 'Open my profile'),
                child: Tooltip(
                  message: context.tr('Mi perfil', 'My profile'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: _abrirMiCuentaPaciente,
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: _construirAvatarPaciente(),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: paleta.colorLavanda.withValues(alpha: 0.52),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  tieneCitasActivas
                      ? Icons.event_available_rounded
                      : Icons.wb_sunny_outlined,
                  size: 16,
                  color: paleta.colorPrincipalOscuro,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    subtitulo,
                    key: const Key('subtituloBienvenidaPaciente'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.25,
                      fontWeight: tieneCitasActivas
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: tieneCitasActivas
                          ? paleta.colorPrincipalOscuro
                          : paleta.colorTextoSecundario,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: paleta.colorSuperficie,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: paleta.colorBorde.withValues(alpha: 0.9),
                    ),
                  ),
                  child: Text(
                    _obtenerEtiquetaFechaHoyEcuador(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: paleta.colorPrincipalOscuro,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Avatar circular compartido con Perfil: muestra foto de perfil/Google si existe
  /// o las iniciales del paciente.
  Widget _construirAvatarPaciente() {
    return AvatarPaciente(
      key: const Key('avatarPacienteInicio'),
      nombreCompleto: _nombreCompletoMostrado,
      fotoUrl: _fotoPacienteMostrada,
      diametro: 48,
    );
  }

  /// Tarjetas destacadas de accion rapida: Buscar profesional y Orientarme.
  Widget _construirTarjetasAccionRapida() {
    final paleta = TemaPsicobloom.paleta(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _construirTarjetaAccion(
              clave: const Key('tarjetaAccionBuscarProfesional'),
              titulo: context.tr('Buscar profesional', 'Find a specialist'),
              rutaImagen: 'assets/imagenes/mascota_buscar_profesional.png',
              colorFondo: paleta.colorLavanda.withValues(alpha: 0.72),
              colorBorde: paleta.colorPrincipal.withValues(alpha: 0.42),
              colorBrillo: paleta.colorPrincipal.withValues(alpha: 0.55),
              alPresionar: _navegarABuscar,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: _construirTarjetaAccion(
              clave: const Key('tarjetaAccionOrientarme'),
              titulo: context.tr('Orientarme', 'Get guidance'),
              rutaImagen: 'assets/imagenes/mascota_orientarme.png',
              colorFondo: paleta.colorMenta.withValues(alpha: 0.85),
              colorBorde: paleta.colorSecundario.withValues(alpha: 0.42),
              colorBrillo: paleta.colorSecundario.withValues(alpha: 0.5),
              alPresionar: () {
                if (GestorResultadoOrientacion.instancia.tieneResultado) {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (context) => PantallaCuestionarioCompletado(
                        repositorio: widget.repositorio,
                      ),
                    ),
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (context) => PantallaCuestionarioOrientacion(
                        repositorio: widget.repositorio,
                      ),
                    ),
                  );
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaAccion({
    required Key clave,
    required String titulo,
    required String rutaImagen,
    required Color colorFondo,
    required Color colorBorde,
    required Color colorBrillo,
    required VoidCallback alPresionar,
  }) {
    return Material(
      key: clave,
      color: colorFondo,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: alPresionar,
        borderRadius: BorderRadius.circular(20),
        splashColor: colorBorde.withValues(alpha: 0.25),
        highlightColor: colorBorde.withValues(alpha: 0.14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12.0, 10.0, 12.0, 12.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colorBorde, width: 1.4),
            boxShadow: [
              BoxShadow(
                color: colorBorde.withValues(alpha: 0.16),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                height: 104,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 104,
                      height: 104,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            colorBrillo.withValues(alpha: 0.44),
                            colorBrillo.withValues(alpha: 0.18),
                            colorBrillo.withValues(alpha: 0.0),
                          ],
                          stops: const [0.0, 0.58, 1.0],
                        ),
                      ),
                    ),
                    Image.asset(
                      rutaImagen,
                      height: 96,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                titulo,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: TemaPsicobloom.paleta(context).colorTexto,
                  letterSpacing: -0.2,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Encabezado de la seccion con enlace "Ver todos".
  Widget _construirEncabezadoSeccionProfesionales() {
    final paleta = TemaPsicobloom.paleta(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            context.tr('Profesionales cerca de ti', 'Professionals near you'),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: paleta.colorTexto,
              letterSpacing: -0.2,
            ),
          ),
        ),
        TextButton(
          onPressed: _navegarABuscar,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            visualDensity: VisualDensity.compact,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.tr('Ver todos', 'View all'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: paleta.colorPrincipal,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.arrow_forward_rounded,
                size: 14,
                color: paleta.colorPrincipal,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Mensaje para identificar datos simulados sin crear falsas expectativas de geolocalizacion.
  Widget _construirAvisoDemostracion() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.paleta.colorLavanda.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.paleta.colorBorde, width: 0.8),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: context.paleta.colorPrincipal,
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              context.tr(
                'Demostración con datos referenciales para Riobamba.',
                'Demo using sample data for Riobamba.',
              ),
              style: TextStyle(
                fontSize: 11.5,
                color: context.paleta.colorTextoSecundario,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Lista vertical de tarjetas de profesionales conectada a datos reales o demostracion.
  Widget _construirListaProfesionales() {
    if (_usaDatosReales && _estaCargandoProfesionales) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: CircularProgressIndicator(
            color: context.paleta.colorPrincipal,
          ),
        ),
      );
    }

    if (_usaDatosReales && _mensajeErrorProfesionales != null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.paleta.colorFondoError,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              _mensajeErrorProfesionales!,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.paleta.colorError, fontSize: 13),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _cargarProfesionalesReales,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(context.tr('Reintentar', 'Retry')),
            ),
          ],
        ),
      );
    }

    final List<Profesional> profesionalesMostrados = _usaDatosReales
        ? _profesionalesReales.take(3).toList()
        : profesionalesSimulados.take(3).toList();

    if (_usaDatosReales && profesionalesMostrados.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: context.paleta.colorSuperficie,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.paleta.colorBorde),
        ),
        child: Text(
          context.tr(
            'Aún no hay profesionales aprobados publicados en el directorio.',
            'There are no approved professionals published in the directory yet.',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            color: context.paleta.colorTextoSecundario,
          ),
        ),
      );
    }

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        GestorFavoritos.instancia.favoritos,
        GestorFavoritos.instancia.enProceso,
      ]),
      builder: (context, child) {
        return Column(
          children: profesionalesMostrados.map((profesional) {
            final bool esFavorito = GestorFavoritos.instancia
                .esFavoritoProfesional(profesional);
            final bool estaProcesando = GestorFavoritos.instancia
                .estaProcesando(
                  profesional.id,
                  idAlterno: profesional.idProfesionalEfectivo,
                );

            return Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: TarjetaProfesional(
                profesional: profesional,
                esFavorito: esFavorito,
                estaProcesandoFavorito: estaProcesando,
                mostrarEtiquetaDisponibilidad: false,
                mostrarDireccionConsultorio: true,
                disenoCompactoInicio: true,
                alAlternarFavorito: () => _alternarFavorito(profesional),
                alVerPerfil: () async {
                  if (_habilitaPerfilPublico) {
                    await Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => PantallaPerfilPublicoProfesional(
                          profesional: profesional,
                          servicioCitas: widget.servicioCitas,
                        ),
                      ),
                    );
                    if (mounted && _controladorCitas != null) {
                      unawaited(_controladorCitas!.cargarCitasPropias());
                    }
                    if (mounted && _usaDatosReales) {
                      unawaited(_cargarProfesionalesReales());
                    }
                  } else {
                    _mostrarMensajeInformativo(
                      context.tr(
                        'La visualización de perfil detallado se implementará en etapas posteriores.',
                        'Detailed profile view will be available in upcoming stages.',
                      ),
                    );
                  }
                },
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
