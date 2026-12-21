import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/modulos/paciente/componentes/barra_navegacion_paciente.dart';
import 'package:boom/modulos/paciente/componentes/navegacion_lateral_paciente.dart';
import 'package:boom/modulos/paciente/componentes/tarjeta_profesional.dart';
import 'package:boom/modelos/filtro_profesional.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';
import 'package:boom/modulos/paciente/servicios/servicio_favoritos_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_rutas_consultorio.dart';
import 'package:boom/modulos/profesional/servicios/servicio_ubicacion_consultorio.dart';
import 'package:boom/repositorios/repositorio_profesionales.dart';
import 'package:boom/repositorios/repositorio_profesionales_simulado.dart';
import 'package:boom/repositorios/repositorio_profesionales_supabase.dart';

import 'pantalla_perfil_publico_profesional.dart';
import '../controladores/controlador_buscar_profesionales.dart';

/// Pantalla 6: Buscar profesionales.
/// Directorio interactivo de atencion psicologica con busqueda textual,
/// filtros por especialidad, disponibilidad, modalidad y cercania, y ordenamiento.
class PantallaBuscarProfesionales extends StatefulWidget {
  final RepositorioProfesionales? repositorio;
  final ServicioUbicacionConsultorio servicioUbicacion;
  final ServicioRutasConsultorio servicioRutas;
  final ServicioFavoritosPaciente? servicioFavoritos;
  final ServicioNotificacionesSistema servicioNotificaciones;
  final bool soloFavoritosInicial;

  const PantallaBuscarProfesionales({
    super.key,
    this.repositorio,
    this.servicioUbicacion = const ServicioUbicacionConsultorio(),
    this.servicioRutas = const ServicioRutasConsultorio(),
    this.servicioFavoritos,
    this.servicioNotificaciones = const ServicioNotificacionesSistema(),
    this.soloFavoritosInicial = false,
  });

  @override
  State<PantallaBuscarProfesionales> createState() =>
      _PantallaBuscarProfesionalesState();
}

class _PantallaBuscarProfesionalesState
    extends State<PantallaBuscarProfesionales>
    with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _claveScaffold = GlobalKey<ScaffoldState>();
  late final ControladorBuscarProfesionales _controlador;
  final TextEditingController _controladorBusqueda = TextEditingController();
  late bool _soloFavoritos = widget.soloFavoritosInicial;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controlador = ControladorBuscarProfesionales(
      repositorio:
          widget.repositorio ??
          (ConfiguracionSupabase.estaConfigurado
              ? RepositorioProfesionalesSupabase()
              : RepositorioProfesionalesSimulado()),
      servicioUbicacion: widget.servicioUbicacion,
      servicioRutas: widget.servicioRutas,
    );
    _controlador.addListener(_actualizarVista);
    unawaited(_controlador.inicializar());
    unawaited(
      GestorFavoritos.instancia.cargarFavoritos(
        servicio: widget.servicioFavoritos,
      ),
    );
    unawaited(
      NavegacionLateralPaciente.refrescarConteoNotificaciones(
        widget.servicioNotificaciones,
      ),
    );
  }

  Future<void> _recargarDirectorioYFavoritos() async {
    await Future.wait(<Future<void>>[
      _controlador.inicializar(),
      GestorFavoritos.instancia.cargarFavoritos(
        servicio: widget.servicioFavoritos,
        forzar: true,
      ),
    ]);
  }

  void _actualizarVista() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(_controlador.refrescarDesdeServidor());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controlador.removeListener(_actualizarVista);
    _controlador.dispose();
    _controladorBusqueda.dispose();
    super.dispose();
  }

  void _actualizarTextoBusqueda(String nuevoTexto) {
    unawaited(_controlador.actualizarTexto(nuevoTexto));
  }

  void _limpiarFiltros() {
    _controladorBusqueda.clear();
    unawaited(_controlador.limpiarFiltros());
    _mostrarMensajeInformativo(
      context.tr(
        'Se restablecieron todos los filtros de búsqueda.',
        'All search filters have been reset.',
      ),
    );
  }

  String _etiquetaFiltroVisible(String valor) {
    if (valor == 'Esta semana') {
      return context.tr('Próximos 7 días', 'Next 7 days');
    }
    if (!context.esIngles) return valor;
    switch (valor) {
      case 'Todas':
      case 'Todos':
        return 'All';
      case 'Presencial':
        return 'In-person';
      case 'Virtual':
        return 'Online';
      case 'Híbrida':
        return 'Hybrid';
      case 'Con horarios disponibles':
        return 'With available slots';
      case 'Hoy':
      case 'Disponible hoy':
        return 'Available today';
      case 'Mañana':
        return 'Tomorrow';
      case 'Próximos 7 días':
        return 'Next 7 days';
      case 'Sin horarios disponibles':
      case 'Sin disponibilidad':
        return 'Unavailable';
      case 'Más cercanos':
        return 'Nearest';
      case 'Menos de 2 km':
        return 'Under 2 km';
      case 'Menos de 5 km':
        return 'Under 5 km';
      case 'Menos de 10 km':
        return 'Under 10 km';
      default:
        return context.t(valor);
    }
  }

  void _cambiarEspecialidad(String nuevaEspecialidad) {
    unawaited(_controlador.cambiarEspecialidad(nuevaEspecialidad));
  }

  void _cambiarModalidad(String nuevaModalidad) {
    unawaited(_controlador.cambiarModalidad(nuevaModalidad));
  }

  void _cambiarDisponibilidad(String nuevaDisponibilidad) {
    unawaited(_controlador.cambiarDisponibilidad(nuevaDisponibilidad));
  }

  void _cambiarCercania(String nuevaCercania) {
    unawaited(_controlador.cambiarCercania(nuevaCercania));
  }

  void _cambiarOrdenamiento(CriterioOrdenamiento nuevoOrden) {
    unawaited(_controlador.cambiarOrdenamiento(nuevoOrden));
  }

  void _alternarFavorito(Profesional profesional) {
    unawaited(
      alternarFavoritoConAviso(
        context,
        profesional: profesional,
        servicio: widget.servicioFavoritos,
      ),
    );
  }

  void _mostrarMensajeInformativo(String mensaje) {
    if (!mounted) return;
    AvisoTemporalBloom.mostrarInformacion(context, mensaje: mensaje);
  }

  void _gestionarCambioPestana(int nuevoIndice) {
    NavegacionLateralPaciente.navegarAPestana(
      context,
      indiceActual: 1,
      nuevoIndice: nuevoIndice,
      repositorio: widget.repositorio,
      servicioNotificaciones: widget.servicioNotificaciones,
    );
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    return Scaffold(
      key: _claveScaffold,
      backgroundColor: paleta.colorFondo,
      drawer: NavegacionLateralPaciente.construirDrawerEstandar(
        context,
        repositorio: widget.repositorio,
        servicioNotificaciones: widget.servicioNotificaciones,
        alAbrirFavoritos: () {
          if (mounted) {
            setState(() => _soloFavoritos = true);
          }
        },
      ),
      bottomNavigationBar: BarraNavegacionPaciente(
        indiceSeleccionado: 1,
        alCambiarPestana: _gestionarCambioPestana,
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ContenedorRecargaBloom(
                  alRecargar: _recargarDirectorioYFavoritos,
                  child: ListView(
                    physics: ContenedorRecargaBloom.fisicaDesplazamiento,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20.0,
                      vertical: 16.0,
                    ),
                    children: [
                      _construirCabeceraSuperior(),
                      const SizedBox(height: 18),
                      _construirSeccionTitulo(),
                      const SizedBox(height: 18),
                      _construirCampoBusqueda(),
                      const SizedBox(height: 16),
                      _construirFilaFiltros(),
                      const SizedBox(height: 14),
                      _construirSelectorTodosOFavoritos(),
                      if (_controlador.mensajeCercania != null) ...[
                        const SizedBox(height: 12),
                        _construirAvisoCercania(_controlador.mensajeCercania!),
                      ],
                      const SizedBox(height: 18),
                      ListenableBuilder(
                        listenable: Listenable.merge(<Listenable>[
                          GestorFavoritos.instancia.favoritos,
                          GestorFavoritos.instancia.enProceso,
                          GestorFavoritos.instancia.errorCarga,
                        ]),
                        builder: (context, _) {
                          final profesionalesMostrados = _soloFavoritos
                              ? _controlador.profesionales
                                    .where(
                                      GestorFavoritos
                                          .instancia
                                          .esFavoritoProfesional,
                                    )
                                    .toList(growable: false)
                              : _controlador.profesionales;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _construirBarraResultadosYOrden(
                                cantidad: profesionalesMostrados.length,
                              ),
                              const SizedBox(height: 12),
                              _construirCuerpoResultados(
                                profesionalesMostrados,
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Barra superior con menu hamburguesa izquierdo, logo institucional,
  /// PsicoBloom y campana de notificaciones real a la derecha.
  Widget _construirCabeceraSuperior() {
    return ValueListenableBuilder<int>(
      valueListenable: NavegacionLateralPaciente.contadorNoLeidas,
      builder: (context, noLeidas, _) {
        return CabeceraMarcaPaciente(
          alAbrirMenu: () => _claveScaffold.currentState?.openDrawer(),
          alAbrirNotificaciones: () => unawaited(
            NavegacionLateralPaciente.abrirCentroNotificaciones(
              context,
              servicioNotificaciones: widget.servicioNotificaciones,
              repositorio: widget.repositorio,
            ),
          ),
          notificacionesNoLeidas: noLeidas,
        );
      },
    );
  }

  /// Banner ilustrado con la mascota de PsicoBloom y mensaje de bienvenida.
  Widget _construirSeccionTitulo() {
    return Container(
      key: const Key('bannerBuscarProfesional'),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficieElevada,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: context.paleta.colorBorde.withValues(alpha: 0.8),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: context.paleta.colorPrincipal.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 165),
              child: AspectRatio(
                aspectRatio: 1024 / 411,
                child: Image.asset(
                  'assets/imagenes/banner_buscar_profesional.jpg',
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 14.0,
                vertical: 9.0,
              ),
              child: Text(
                context.tr(
                  'Encuentra el apoyo que necesitas',
                  'Find the support you need',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: context.paleta.colorPrincipalOscuro,
                  letterSpacing: -0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Campo de texto para busqueda interactiva en tiempo real.
  Widget _construirCampoBusqueda() {
    return Container(
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.paleta.colorBorde, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: context.paleta.colorTexto.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: TextField(
        controller: _controladorBusqueda,
        onChanged: _actualizarTextoBusqueda,
        decoration: InputDecoration(
          hintText: context.tr(
            'Nombre, especialidad o palabra clave',
            'Name, specialty, or keyword',
          ),
          hintStyle: TextStyle(
            color: context.paleta.colorTextoSecundario,
            fontSize: 14,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: context.paleta.colorPrincipal,
            size: 22,
          ),
          suffixIcon: _controladorBusqueda.text.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    color: context.paleta.colorTextoSecundario,
                    size: 20,
                  ),
                  tooltip: context.tr('Borrar búsqueda', 'Clear search'),
                  onPressed: () {
                    _controladorBusqueda.clear();
                    _actualizarTextoBusqueda('');
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  /// Zona de filtros rapidos (Especialidad, Disponibilidad, Modalidad y Cercania).
  Widget _construirFilaFiltros() {
    final filtroEspecialidad = _construirBotonFiltro(
      etiqueta: context.tr('Especialidad', 'Specialty'),
      valorActual: _controlador.filtro.especialidad,
      icono: Icons.health_and_safety_outlined,
      colorIcono: context.paleta.colorPrincipal,
      opciones: _controlador.especialidades,
      alSeleccionar: _cambiarEspecialidad,
    );
    final filtroDisponibilidad = _construirBotonFiltro(
      etiqueta: context.tr('Disponibilidad', 'Availability'),
      valorActual: _controlador.filtro.disponibilidad,
      icono: Icons.calendar_today_outlined,
      colorIcono: context.paleta.colorSecundario,
      opciones: _controlador.disponibilidades,
      alSeleccionar: _cambiarDisponibilidad,
    );
    final filtroModalidad = _construirBotonFiltro(
      etiqueta: context.tr('Modalidad', 'Format'),
      valorActual: _controlador.filtro.modalidad,
      icono: Icons.people_outline_rounded,
      colorIcono: context.paleta.colorInformacion,
      opciones: _controlador.modalidades,
      alSeleccionar: _cambiarModalidad,
    );
    final filtroCercania = _construirBotonFiltro(
      etiqueta: context.tr('Cercanía', 'Distance'),
      valorActual: _controlador.filtro.cercania,
      icono: Icons.near_me_outlined,
      colorIcono: context.paleta.colorPrincipalOscuro,
      opciones: _controlador.opcionesCercania,
      alSeleccionar: _cambiarCercania,
    );

    return LayoutBuilder(
      builder: (context, restricciones) {
        if (restricciones.maxWidth >= 560) {
          return Row(
            children: [
              Expanded(child: filtroEspecialidad),
              const SizedBox(width: 8),
              Expanded(child: filtroDisponibilidad),
              const SizedBox(width: 8),
              Expanded(child: filtroModalidad),
              const SizedBox(width: 8),
              Expanded(child: filtroCercania),
            ],
          );
        }

        return Column(
          children: [
            Row(
              children: [
                Expanded(child: filtroEspecialidad),
                const SizedBox(width: 8),
                Expanded(child: filtroDisponibilidad),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: filtroModalidad),
                const SizedBox(width: 8),
                Expanded(child: filtroCercania),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _construirAvisoCercania(String mensaje) {
    return Container(
      key: const Key('avisoCercaniaBusqueda'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: context.paleta.colorFondoInformacion,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: context.paleta.colorInformacion.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.location_off_outlined,
              size: 18,
              color: context.paleta.colorInformacion,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              mensaje,
              style: TextStyle(
                fontSize: 12.5,
                color: context.paleta.colorTexto,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirBotonFiltro({
    required String etiqueta,
    required String valorActual,
    required IconData icono,
    required Color colorIcono,
    required List<String> opciones,
    required ValueChanged<String> alSeleccionar,
  }) {
    final bool estaActivo =
        valorActual != 'Todas' &&
        valorActual != FiltroProfesional.opcionCercaniaTodos;

    return Material(
      color: estaActivo
          ? context.paleta.colorLavanda.withValues(alpha: 0.5)
          : context.paleta.colorSuperficie,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => _mostrarDialogoSeleccionFiltro(
          titulo: etiqueta,
          valorActual: valorActual,
          opciones: opciones,
          alSeleccionar: alSeleccionar,
        ),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 10.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: estaActivo
                  ? context.paleta.colorPrincipal
                  : context.paleta.colorBorde.withValues(alpha: 0.8),
              width: estaActivo ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icono, size: 18, color: colorIcono),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: estaActivo
                        ? context.paleta.colorPrincipal
                        : context.paleta.colorTextoSecundario,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                etiqueta,
                style: TextStyle(
                  fontSize: 11,
                  color: context.paleta.colorTextoSecundario,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _etiquetaFiltroVisible(valorActual),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: estaActivo
                      ? context.paleta.colorPrincipalOscuro
                      : context.paleta.colorTexto,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _mostrarDialogoSeleccionFiltro({
    required String titulo,
    required String valorActual,
    required List<String> opciones,
    required ValueChanged<String> alSeleccionar,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.paleta.colorSuperficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 16.0,
              horizontal: 20.0,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.paleta.colorBorde,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  context.tr('Filtrar por $titulo', 'Filter by $titulo'),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: context.paleta.colorTexto,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.builder(
                    key: const Key('listaOpcionesFiltro'),
                    shrinkWrap: true,
                    itemCount: opciones.length,
                    itemBuilder: (context, indice) {
                      final opcion = opciones[indice];
                      final bool seleccionada = opcion == valorActual;

                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          _etiquetaFiltroVisible(opcion),
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: seleccionada
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: seleccionada
                                ? context.paleta.colorPrincipal
                                : context.paleta.colorTexto,
                          ),
                        ),
                        trailing: seleccionada
                            ? Icon(
                                Icons.check_circle_rounded,
                                color: context.paleta.colorPrincipal,
                                size: 20,
                              )
                            : null,
                        onTap: () {
                          Navigator.pop(context);
                          alSeleccionar(opcion);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _construirSelectorTodosOFavoritos() {
    return Container(
      key: const Key('selectorTodosFavoritos'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.paleta.colorLavanda.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: context.paleta.colorBorde.withValues(alpha: 0.8),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _construirSegmentoModo(
              clave: const Key('selectorTodosProfesionales'),
              etiqueta: context.tr('Todos', 'All'),
              icono: Icons.people_outline_rounded,
              seleccionado: !_soloFavoritos,
              alPulsar: () {
                if (_soloFavoritos) {
                  setState(() => _soloFavoritos = false);
                }
              },
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _construirSegmentoModo(
              clave: const Key('selectorFavoritosProfesionales'),
              etiqueta: context.tr('Favoritos', 'Favorites'),
              icono: _soloFavoritos
                  ? Icons.favorite_rounded
                  : Icons.favorite_outline_rounded,
              seleccionado: _soloFavoritos,
              alPulsar: () {
                if (!_soloFavoritos) {
                  setState(() => _soloFavoritos = true);
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirSegmentoModo({
    required Key clave,
    required String etiqueta,
    required IconData icono,
    required bool seleccionado,
    required VoidCallback alPulsar,
  }) {
    return Semantics(
      button: true,
      selected: seleccionado,
      label: context.tr('Mostrar $etiqueta', 'Show $etiqueta'),
      child: Material(
        color: seleccionado
            ? context.paleta.colorPrincipal
            : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: clave,
          borderRadius: BorderRadius.circular(10),
          onTap: alPulsar,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icono,
                  size: 16,
                  color: seleccionado
                      ? context.paleta.colorSobrePrincipal
                      : context.paleta.colorPrincipalOscuro,
                ),
                const SizedBox(width: 6),
                Text(
                  etiqueta,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: seleccionado
                        ? context.paleta.colorSobrePrincipal
                        : context.paleta.colorPrincipalOscuro,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Encabezado contextual de resultados y opciones de ordenamiento / limpiar filtros.
  Widget _construirBarraResultadosYOrden({required int cantidad}) {
    final filtro = _controlador.filtro;
    final textoBuscado = filtro.textoBusqueda.trim();
    final tieneBusqueda = textoBuscado.isNotEmpty;
    final tieneFiltrosSeleccionados =
        filtro.especialidad != 'Todas' ||
        filtro.disponibilidad != 'Todas' ||
        filtro.modalidad != 'Todas' ||
        filtro.cercania != FiltroProfesional.opcionCercaniaTodos;
    final hayResultados = cantidad > 0;

    final String tituloResultados;
    final String subtituloResultados;
    if (_soloFavoritos) {
      if (tieneBusqueda) {
        tituloResultados = context.tr(
          'Favoritos para $textoBuscado',
          'Favorites for $textoBuscado',
        );
        subtituloResultados = cantidad == 1
            ? context.tr('1 coincidencia', '1 match')
            : context.tr('$cantidad coincidencias', '$cantidad matches');
      } else if (tieneFiltrosSeleccionados) {
        tituloResultados = context.tr(
          'Favoritos filtrados',
          'Filtered favorites',
        );
        subtituloResultados = cantidad == 1
            ? context.tr('1 favorito encontrado', '1 favorite found')
            : context.tr(
                '$cantidad favoritos encontrados',
                '$cantidad favorites found',
              );
      } else {
        tituloResultados = context.tr(
          'Tus profesionales favoritos',
          'Your favorite professionals',
        );
        subtituloResultados = cantidad == 1
            ? context.tr('1 profesional guardado', '1 saved professional')
            : context.tr(
                '$cantidad profesionales guardados',
                '$cantidad saved professionals',
              );
      }
    } else if (tieneBusqueda) {
      tituloResultados = context.tr(
        'Resultados para $textoBuscado',
        'Results for $textoBuscado',
      );
      subtituloResultados = cantidad == 1
          ? context.tr('1 coincidencia', '1 match')
          : context.tr('$cantidad coincidencias', '$cantidad matches');
    } else if (tieneFiltrosSeleccionados) {
      tituloResultados = context.tr('Resultados filtrados', 'Filtered results');
      subtituloResultados = cantidad == 1
          ? context.tr('1 profesional encontrado', '1 professional found')
          : context.tr(
              '$cantidad profesionales encontrados',
              '$cantidad professionals found',
            );
    } else {
      tituloResultados = context.tr(
        'Explora profesionales',
        'Explore professionals',
      );
      subtituloResultados = cantidad == 1
          ? context.tr('1 profesional disponible', '1 professional available')
          : context.tr(
              '$cantidad profesionales disponibles',
              '$cantidad professionals available',
            );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tituloResultados,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: context.paleta.colorTexto,
                  height: 1.2,
                ),
              ),
              if (!_controlador.estaCargando &&
                  _controlador.mensajeError == null) ...[
                const SizedBox(height: 2),
                Text(
                  subtituloResultados,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: context.paleta.colorTextoSecundario,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (hayResultados) ...[
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (filtro.tieneFiltrosActivos) ...[
                TextButton.icon(
                  onPressed: _limpiarFiltros,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(
                    context.tr('Limpiar filtros', 'Clear filters'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: context.paleta.colorPrincipal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                const SizedBox(width: 4),
              ],
              PopupMenuButton<CriterioOrdenamiento>(
                key: const Key('botonOrdenarResultados'),
                initialValue: filtro.ordenamiento,
                tooltip: context.tr('Ordenar resultados', 'Sort results'),
                onSelected: _cambiarOrdenamiento,
                color: context.paleta.colorSuperficie,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: context.paleta.colorBorde),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: context.paleta.colorSuperficie,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color:
                          filtro.ordenamiento !=
                              CriterioOrdenamiento.nombreAscendente
                          ? context.paleta.colorPrincipal
                          : context.paleta.colorBorde,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.tr('Ordenar', 'Sort'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color:
                              filtro.ordenamiento !=
                                  CriterioOrdenamiento.nombreAscendente
                              ? context.paleta.colorPrincipal
                              : context.paleta.colorTexto,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color:
                            filtro.ordenamiento !=
                                CriterioOrdenamiento.nombreAscendente
                            ? context.paleta.colorPrincipal
                            : context.paleta.colorTextoSecundario,
                      ),
                    ],
                  ),
                ),
                itemBuilder: (context) {
                  const criteriosVisibles = <CriterioOrdenamiento>[
                    CriterioOrdenamiento.nombreAscendente,
                    CriterioOrdenamiento.calificacionDescendente,
                    CriterioOrdenamiento.especialidadAscendente,
                  ];
                  return criteriosVisibles.map((criterio) {
                    final estaSeleccionado = criterio == filtro.ordenamiento;
                    final etiquetaOrden = switch (criterio) {
                      CriterioOrdenamiento.nombreAscendente => context.tr(
                        'Nombre (A-Z)',
                        'Name (A-Z)',
                      ),
                      CriterioOrdenamiento.calificacionDescendente =>
                        context.tr('Mayor calificación', 'Highest rating'),
                      CriterioOrdenamiento.especialidadAscendente => context.tr(
                        'Especialidad (A-Z)',
                        'Specialty (A-Z)',
                      ),
                    };
                    return PopupMenuItem<CriterioOrdenamiento>(
                      value: criterio,
                      child: Semantics(
                        selected: estaSeleccionado,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 18,
                              child: estaSeleccionado
                                  ? Icon(
                                      Icons.check_rounded,
                                      size: 16,
                                      color: context.paleta.colorPrincipal,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                etiquetaOrden,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: estaSeleccionado
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                  color: estaSeleccionado
                                      ? context.paleta.colorPrincipal
                                      : context.paleta.colorTexto,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList();
                },
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Listado de resultados o estado vacio cuando no hay coincidencias.
  Widget _construirCuerpoResultados(List<Profesional> profesionalesMostrados) {
    if (_controlador.estaCargando) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: 40.0),
        child: Center(
          child: CircularProgressIndicator(
            color: context.paleta.colorPrincipal,
          ),
        ),
      );
    }

    final mensajeError = _controlador.mensajeError;
    if (mensajeError != null) {
      return Column(
        children: [
          Text(mensajeError, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => unawaited(_recargarDirectorioYFavoritos()),
            child: Text(context.tr('Reintentar', 'Retry')),
          ),
        ],
      );
    }

    final errorFavoritos = GestorFavoritos.instancia.errorCarga.value;
    if (_soloFavoritos &&
        errorFavoritos != null &&
        GestorFavoritos.instancia.favoritos.value.isEmpty) {
      return Column(
        children: [
          Text(errorFavoritos, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => unawaited(
              GestorFavoritos.instancia.cargarFavoritos(
                servicio: widget.servicioFavoritos,
                forzar: true,
              ),
            ),
            child: Text(context.tr('Reintentar', 'Retry')),
          ),
        ],
      );
    }

    final errorDisponibilidad = _controlador.errorResumenDisponibilidad;

    if (profesionalesMostrados.isEmpty) {
      if (errorDisponibilidad != null &&
          _controlador.filtro.disponibilidad != 'Todas') {
        return Container(
          key: const Key('estadoErrorDisponibilidadDirectorio'),
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
          decoration: BoxDecoration(
            color: context.paleta.colorFondoAdvertencia,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: context.paleta.colorAdvertencia.withValues(alpha: 0.4),
            ),
          ),
          child: Column(
            children: [
              Icon(
                Icons.wifi_off_rounded,
                size: 32,
                color: context.paleta.colorAdvertencia,
              ),
              const SizedBox(height: 10),
              Text(
                errorDisponibilidad,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: context.paleta.colorTexto,
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                key: const Key('botonReintentarDisponibilidadDirectorio'),
                onPressed: () =>
                    unawaited(_controlador.reintentarResumenDisponibilidad()),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(context.tr('Reintentar', 'Retry')),
              ),
            ],
          ),
        );
      }
      return _construirEstadoVacio();
    }

    final errorCalificaciones = _controlador.errorResumenCalificaciones;

    return Column(
      children: [
        if (errorDisponibilidad != null)
          Container(
            key: const Key('avisoErrorResumenDisponibilidad'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: context.paleta.colorFondoAdvertencia,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: context.paleta.colorAdvertencia.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.wifi_off_rounded,
                  size: 18,
                  color: context.paleta.colorAdvertencia,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    errorDisponibilidad,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: context.paleta.colorAdvertencia,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const Key('botonReintentarResumenDisponibilidad'),
                  onPressed: () =>
                      unawaited(_controlador.reintentarResumenDisponibilidad()),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(context.tr('Reintentar', 'Retry')),
                ),
              ],
            ),
          ),
        if (errorCalificaciones != null)
          Container(
            key: const Key('avisoErrorResumenCalificaciones'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: context.paleta.colorFondoAdvertencia,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: context.paleta.colorAdvertencia.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: context.paleta.colorAdvertencia,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    errorCalificaciones,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: context.paleta.colorAdvertencia,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const Key('botonReintentarResumenCalificaciones'),
                  onPressed: () =>
                      unawaited(_controlador.reintentarResumenCalificaciones()),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(context.tr('Reintentar', 'Retry')),
                ),
              ],
            ),
          ),
        ...profesionalesMostrados.map((profesional) {
          final bool esFavorito = GestorFavoritos.instancia
              .esFavoritoProfesional(profesional);
          final bool estaProcesando = GestorFavoritos.instancia.estaProcesando(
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
              disenoCompactoInicio: false,
              errorCargaCalificaciones:
                  _controlador.errorResumenCalificaciones != null,
              textoUbicacionPersonalizado: _controlador.obtenerResumenCercania(
                profesional.id,
              ),
              alAlternarFavorito: () => _alternarFavorito(profesional),
              alVerPerfil: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PantallaPerfilPublicoProfesional(
                      profesional: profesional,
                      mostrarMapaInteractivo:
                          ConfiguracionSupabase.estaConfigurado,
                      servicioUbicacion: widget.servicioUbicacion,
                      servicioRutas: widget.servicioRutas,
                    ),
                  ),
                );
                if (mounted) {
                  unawaited(_controlador.refrescarDesdeServidor());
                }
              },
            ),
          );
        }),
      ],
    );
  }

  /// Mensaje visual claro cuando ningun profesional coincide con los filtros o favoritos.
  Widget _construirEstadoVacio() {
    final tieneFavoritosGuardados =
        GestorFavoritos.instancia.favoritos.value.isNotEmpty;
    final tieneFiltrosActivos = _controlador.filtro.tieneFiltrosActivos;

    final IconData icono;
    final String titulo;
    final String descripcion;
    final String etiquetaBoton;
    final Key claveBoton;
    final VoidCallback accionBoton;

    if (_soloFavoritos && !tieneFavoritosGuardados) {
      icono = Icons.favorite_outline_rounded;
      titulo = context.tr(
        'Aún no tienes profesionales guardados en favoritos',
        'You have no saved favorite professionals yet',
      );
      descripcion = context.tr(
        'Toca el corazón en la tarjeta de un profesional para guardarlo aquí y consultar su disponibilidad cuando quieras.',
        'Tap the heart on a professional card to save them here and check their availability anytime.',
      );
      etiquetaBoton = context.tr(
        'Explorar profesionales',
        'Explore professionals',
      );
      claveBoton = const Key('botonExplorarDesdeFavoritosVacios');
      accionBoton = () => setState(() => _soloFavoritos = false);
    } else if (_soloFavoritos && tieneFiltrosActivos) {
      icono = Icons.search_off_rounded;
      titulo = context.tr(
        'Ninguno de tus favoritos coincide con tu búsqueda',
        'None of your favorites match your search',
      );
      descripcion = context.tr(
        'Prueba con otro término o limpia los filtros para volver a ver tus profesionales favoritos.',
        'Try another term or clear filters to view your favorite professionals again.',
      );
      etiquetaBoton = context.tr('Limpiar filtros', 'Clear filters');
      claveBoton = const Key('botonLimpiarFiltrosFavoritos');
      accionBoton = _limpiarFiltros;
    } else if (_soloFavoritos) {
      icono = Icons.favorite_border_rounded;
      titulo = context.tr(
        'Aún no tienes favoritos disponibles en el directorio',
        'None of your favorites are currently available in the directory',
      );
      descripcion = context.tr(
        'Los profesionales guardados que ya no están disponibles no se muestran. Explora el directorio para encontrar atención disponible.',
        'Saved professionals who are no longer available are hidden. Explore the directory to find available care.',
      );
      etiquetaBoton = context.tr(
        'Explorar profesionales',
        'Explore professionals',
      );
      claveBoton = const Key('botonExplorarDesdeFavoritosNoDisponibles');
      accionBoton = () => setState(() => _soloFavoritos = false);
    } else {
      icono = Icons.search_off_rounded;
      titulo = context.tr(
        'No encontramos profesionales que coincidan con tu búsqueda',
        'No professionals match your search',
      );
      descripcion = context.tr(
        'Prueba con otro término o limpia los filtros para ver todos los profesionales disponibles.',
        'Try another search term or clear filters to view all available professionals.',
      );
      etiquetaBoton = context.tr(
        'Mostrar todos los profesionales',
        'Show all professionals',
      );
      claveBoton = const Key('botonMostrarTodosProfesionales');
      accionBoton = _limpiarFiltros;
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36.0, horizontal: 20.0),
      decoration: BoxDecoration(
        color: context.paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: context.paleta.colorBorde.withValues(alpha: 0.8),
          width: 1.0,
        ),
      ),
      child: Column(
        children: [
          if (!_soloFavoritos || tieneFiltrosActivos) ...[
            ExcludeSemantics(
              child: Image.asset(
                'assets/imagenes/mascota_buscar_profesional.png',
                key: const Key('ilustracionBuscarProfesionalesVacio'),
                height: 132,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: context.paleta.colorLavanda.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icono,
                    color: context.paleta.colorPrincipal,
                    size: 36,
                  ),
                ),
              ),
            ),
          ] else ...[
            ExcludeSemantics(
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: context.paleta.colorLavanda.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icono,
                  color: context.paleta.colorPrincipal,
                  size: 36,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Semantics(
            header: true,
            child: Text(
              titulo,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: context.paleta.colorTexto,
                height: 1.25,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            descripcion,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              color: context.paleta.colorTextoSecundario,
              height: 1.38,
            ),
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            key: claveBoton,
            onPressed: accionBoton,
            icon: Icon(
              _soloFavoritos && !tieneFiltrosActivos
                  ? Icons.explore_outlined
                  : Icons.filter_alt_off_rounded,
              size: 18,
            ),
            label: Text(etiquetaBoton, textAlign: TextAlign.center),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.paleta.colorPrincipal,
              foregroundColor: context.paleta.colorSobrePrincipal,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
