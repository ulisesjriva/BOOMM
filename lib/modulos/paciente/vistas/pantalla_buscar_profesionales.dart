import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/modulos/paciente/componentes/barra_navegacion_paciente.dart';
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

import 'pantalla_inicio_paciente.dart';
import 'pantalla_mapa_profesionales.dart';
import 'pantalla_mis_citas_paciente.dart';
import 'pantalla_perfil_paciente.dart';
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
  final bool soloFavoritosInicial;

  const PantallaBuscarProfesionales({
    super.key,
    this.repositorio,
    this.servicioUbicacion = const ServicioUbicacionConsultorio(),
    this.servicioRutas = const ServicioRutasConsultorio(),
    this.servicioFavoritos,
    this.soloFavoritosInicial = false,
  });

  @override
  State<PantallaBuscarProfesionales> createState() =>
      _PantallaBuscarProfesionalesState();
}

class _PantallaBuscarProfesionalesState
    extends State<PantallaBuscarProfesionales> {
  late final ControladorBuscarProfesionales _controlador;
  final TextEditingController _controladorBusqueda = TextEditingController();
  late bool _soloFavoritos = widget.soloFavoritosInicial;

  @override
  void initState() {
    super.initState();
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
  void dispose() {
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
      'Se restablecieron todos los filtros de búsqueda.',
    );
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
    if (nuevoIndice == 1) return; // Ya estamos en Buscar

    switch (nuevoIndice) {
      case 0:
        // Regresa a la pantalla de Inicio del paciente
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => const PantallaInicioPaciente(),
            ),
          );
        }
        break;
      case 2:
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (context) =>
                PantallaMapaProfesionales(repositorio: widget.repositorio),
          ),
        );
        break;
      case 3:
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (context) =>
                PantallaMisCitasPaciente(repositorio: widget.repositorio),
          ),
        );
        break;
      case 4:
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (context) => const PantallaPerfilPaciente(),
          ),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TemaPsicobloom.colorFondo,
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

  /// Barra superior con el logo institucional y campana de notificaciones.
  Widget _construirCabeceraSuperior() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: TemaPsicobloom.colorSuperficie,
                shape: BoxShape.circle,
                border: Border.all(
                  color: TemaPsicobloom.colorBorde,
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: TemaPsicobloom.colorPrincipal.withValues(
                      alpha: 0.08,
                    ),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/imagenes/icono_psicobloom.png',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.local_florist_rounded,
                    color: TemaPsicobloom.colorPrincipal,
                    size: 20,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'PsicoBloom',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: TemaPsicobloom.colorPrincipalOscuro,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        Stack(
          children: [
            IconButton(
              icon: const Icon(
                Icons.notifications_none_rounded,
                color: TemaPsicobloom.colorTexto,
                size: 24,
              ),
              tooltip: 'Notificaciones',
              onPressed: () {
                _mostrarMensajeInformativo('No tienes nuevas notificaciones.');
              },
            ),
            Positioned(
              top: 10,
              right: 12,
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: TemaPsicobloom.colorPrincipal,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Banner ilustrado con la mascota de PsicoBloom y mensaje de bienvenida.
  Widget _construirSeccionTitulo() {
    return Container(
      key: const Key('bannerBuscarProfesional'),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F1FC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: TemaPsicobloom.colorBorde.withValues(alpha: 0.8),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: TemaPsicobloom.colorPrincipal.withValues(alpha: 0.06),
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
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14.0, vertical: 9.0),
              child: Text(
                'Encuentra el apoyo que necesitas',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: TemaPsicobloom.colorPrincipalOscuro,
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
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TemaPsicobloom.colorBorde, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: TemaPsicobloom.colorTexto.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: TextField(
        controller: _controladorBusqueda,
        onChanged: _actualizarTextoBusqueda,
        decoration: InputDecoration(
          hintText: 'Nombre, especialidad o palabra clave',
          hintStyle: const TextStyle(
            color: TemaPsicobloom.colorTextoSecundario,
            fontSize: 14,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: TemaPsicobloom.colorPrincipal,
            size: 22,
          ),
          suffixIcon: _controladorBusqueda.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    color: TemaPsicobloom.colorTextoSecundario,
                    size: 20,
                  ),
                  tooltip: 'Borrar búsqueda',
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
      etiqueta: 'Especialidad',
      valorActual: _controlador.filtro.especialidad,
      icono: Icons.health_and_safety_outlined,
      colorIcono: TemaPsicobloom.colorPrincipal,
      opciones: _controlador.especialidades,
      alSeleccionar: _cambiarEspecialidad,
    );
    final filtroDisponibilidad = _construirBotonFiltro(
      etiqueta: 'Disponibilidad',
      valorActual: _controlador.filtro.disponibilidad,
      icono: Icons.calendar_today_outlined,
      colorIcono: TemaPsicobloom.colorSecundario,
      opciones: _controlador.disponibilidades,
      alSeleccionar: _cambiarDisponibilidad,
    );
    final filtroModalidad = _construirBotonFiltro(
      etiqueta: 'Modalidad',
      valorActual: _controlador.filtro.modalidad,
      icono: Icons.people_outline_rounded,
      colorIcono: TemaPsicobloom.colorInformacion,
      opciones: _controlador.modalidades,
      alSeleccionar: _cambiarModalidad,
    );
    final filtroCercania = _construirBotonFiltro(
      etiqueta: 'Cercanía',
      valorActual: _controlador.filtro.cercania,
      icono: Icons.near_me_outlined,
      colorIcono: TemaPsicobloom.colorPrincipalOscuro,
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
        color: TemaPsicobloom.colorFondoInformacion,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: TemaPsicobloom.colorInformacion.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.location_off_outlined,
              size: 18,
              color: TemaPsicobloom.colorInformacion,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              mensaje,
              style: const TextStyle(
                fontSize: 12.5,
                color: TemaPsicobloom.colorTexto,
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
          ? TemaPsicobloom.colorLavanda.withValues(alpha: 0.5)
          : TemaPsicobloom.colorSuperficie,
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
                  ? TemaPsicobloom.colorPrincipal
                  : TemaPsicobloom.colorBorde.withValues(alpha: 0.8),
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
                        ? TemaPsicobloom.colorPrincipal
                        : TemaPsicobloom.colorTextoSecundario,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                etiqueta,
                style: const TextStyle(
                  fontSize: 11,
                  color: TemaPsicobloom.colorTextoSecundario,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                valorActual,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: estaActivo
                      ? TemaPsicobloom.colorPrincipalOscuro
                      : TemaPsicobloom.colorTexto,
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
      backgroundColor: TemaPsicobloom.colorSuperficie,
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
                      color: TemaPsicobloom.colorBorde,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Filtrar por $titulo',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: TemaPsicobloom.colorTexto,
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
                          opcion,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: seleccionada
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: seleccionada
                                ? TemaPsicobloom.colorPrincipal
                                : TemaPsicobloom.colorTexto,
                          ),
                        ),
                        trailing: seleccionada
                            ? const Icon(
                                Icons.check_circle_rounded,
                                color: TemaPsicobloom.colorPrincipal,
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
        color: TemaPsicobloom.colorLavanda.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: TemaPsicobloom.colorBorde.withValues(alpha: 0.8),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _construirSegmentoModo(
              clave: const Key('selectorTodosProfesionales'),
              etiqueta: 'Todos',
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
              etiqueta: 'Favoritos',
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
      label: 'Mostrar $etiqueta',
      child: Material(
        color: seleccionado
            ? TemaPsicobloom.colorPrincipal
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
                      ? TemaPsicobloom.colorSobrePrincipal
                      : TemaPsicobloom.colorPrincipalOscuro,
                ),
                const SizedBox(width: 6),
                Text(
                  etiqueta,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: seleccionado
                        ? TemaPsicobloom.colorSobrePrincipal
                        : TemaPsicobloom.colorPrincipalOscuro,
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
        tituloResultados = 'Favoritos para $textoBuscado';
        subtituloResultados = cantidad == 1
            ? '1 coincidencia'
            : '$cantidad coincidencias';
      } else if (tieneFiltrosSeleccionados) {
        tituloResultados = 'Favoritos filtrados';
        subtituloResultados = cantidad == 1
            ? '1 favorito encontrado'
            : '$cantidad favoritos encontrados';
      } else {
        tituloResultados = 'Tus profesionales favoritos';
        subtituloResultados = cantidad == 1
            ? '1 profesional guardado'
            : '$cantidad profesionales guardados';
      }
    } else if (tieneBusqueda) {
      tituloResultados = 'Resultados para $textoBuscado';
      subtituloResultados = cantidad == 1
          ? '1 coincidencia'
          : '$cantidad coincidencias';
    } else if (tieneFiltrosSeleccionados) {
      tituloResultados = 'Resultados filtrados';
      subtituloResultados = cantidad == 1
          ? '1 profesional encontrado'
          : '$cantidad profesionales encontrados';
    } else {
      tituloResultados = 'Explora profesionales';
      subtituloResultados = cantidad == 1
          ? '1 profesional disponible'
          : '$cantidad profesionales disponibles';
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
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: TemaPsicobloom.colorTexto,
                  height: 1.2,
                ),
              ),
              if (!_controlador.estaCargando &&
                  _controlador.mensajeError == null) ...[
                const SizedBox(height: 2),
                Text(
                  subtituloResultados,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: TemaPsicobloom.colorTextoSecundario,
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
                  label: const Text(
                    'Limpiar filtros',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: TemaPsicobloom.colorPrincipal,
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
                tooltip: 'Ordenar resultados',
                onSelected: _cambiarOrdenamiento,
                color: TemaPsicobloom.colorSuperficie,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: TemaPsicobloom.colorBorde),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: TemaPsicobloom.colorSuperficie,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color:
                          filtro.ordenamiento !=
                              CriterioOrdenamiento.nombreAscendente
                          ? TemaPsicobloom.colorPrincipal
                          : TemaPsicobloom.colorBorde,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Ordenar',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color:
                              filtro.ordenamiento !=
                                  CriterioOrdenamiento.nombreAscendente
                              ? TemaPsicobloom.colorPrincipal
                              : TemaPsicobloom.colorTexto,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color:
                            filtro.ordenamiento !=
                                CriterioOrdenamiento.nombreAscendente
                            ? TemaPsicobloom.colorPrincipal
                            : TemaPsicobloom.colorTextoSecundario,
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
                                  ? const Icon(
                                      Icons.check_rounded,
                                      size: 16,
                                      color: TemaPsicobloom.colorPrincipal,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                criterio.etiqueta,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: estaSeleccionado
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                  color: estaSeleccionado
                                      ? TemaPsicobloom.colorPrincipal
                                      : TemaPsicobloom.colorTexto,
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
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40.0),
        child: Center(
          child: CircularProgressIndicator(
            color: TemaPsicobloom.colorPrincipal,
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
            child: const Text('Reintentar'),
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
            child: const Text('Reintentar'),
          ),
        ],
      );
    }

    if (profesionalesMostrados.isEmpty) {
      return _construirEstadoVacio();
    }

    final errorCalificaciones = _controlador.errorResumenCalificaciones;

    return Column(
      children: [
        if (errorCalificaciones != null)
          Container(
            key: const Key('avisoErrorResumenCalificaciones'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: TemaPsicobloom.colorFondoAdvertencia,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: TemaPsicobloom.colorAdvertencia.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: TemaPsicobloom.colorAdvertencia,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    errorCalificaciones,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: TemaPsicobloom.colorAdvertencia,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const Key('botonReintentarResumenCalificaciones'),
                  onPressed: () =>
                      unawaited(_controlador.reintentarResumenCalificaciones()),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Reintentar'),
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
              alVerPerfil: () {
                Navigator.push(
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
      titulo = 'Aún no tienes profesionales guardados en favoritos';
      descripcion = 'Toca el corazón en la tarjeta de un profesional para guardarlo aquí y consultar su disponibilidad cuando quieras.';
      etiquetaBoton = 'Explorar profesionales';
      claveBoton = const Key('botonExplorarDesdeFavoritosVacios');
      accionBoton = () => setState(() => _soloFavoritos = false);
    } else if (_soloFavoritos && tieneFiltrosActivos) {
      icono = Icons.search_off_rounded;
      titulo = 'Ninguno de tus favoritos coincide con tu búsqueda';
      descripcion = 'Prueba con otro término o limpia los filtros para volver a ver tus profesionales favoritos.';
      etiquetaBoton = 'Limpiar filtros';
      claveBoton = const Key('botonLimpiarFiltrosFavoritos');
      accionBoton = _limpiarFiltros;
    } else if (_soloFavoritos) {
      icono = Icons.favorite_border_rounded;
      titulo = 'Aún no tienes favoritos disponibles en el directorio';
      descripcion = 'Los profesionales guardados que ya no están disponibles no se muestran. Explora el directorio para encontrar atención disponible.';
      etiquetaBoton = 'Explorar profesionales';
      claveBoton = const Key('botonExplorarDesdeFavoritosNoDisponibles');
      accionBoton = () => setState(() => _soloFavoritos = false);
    } else {
      icono = Icons.search_off_rounded;
      titulo = 'No encontramos profesionales que coincidan con tu búsqueda';
      descripcion = 'Prueba con otro término o limpia los filtros para ver todos los profesionales disponibles.';
      etiquetaBoton = 'Mostrar todos los profesionales';
      claveBoton = const Key('botonMostrarTodosProfesionales');
      accionBoton = _limpiarFiltros;
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36.0, horizontal: 20.0),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: TemaPsicobloom.colorBorde.withValues(alpha: 0.8),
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
                    color: TemaPsicobloom.colorLavanda.withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icono,
                    color: TemaPsicobloom.colorPrincipal,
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
                  color: TemaPsicobloom.colorLavanda.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icono,
                  color: TemaPsicobloom.colorPrincipal,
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
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: TemaPsicobloom.colorTexto,
                height: 1.25,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            descripcion,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              color: TemaPsicobloom.colorTextoSecundario,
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
              backgroundColor: TemaPsicobloom.colorPrincipal,
              foregroundColor: TemaPsicobloom.colorSobrePrincipal,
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
