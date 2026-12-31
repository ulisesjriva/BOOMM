import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/componentes/tarjeta_profesional.dart';
import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';
import 'package:boom/modulos/paciente/modelos/area_mapa_profesionales.dart';
import 'package:boom/modulos/paciente/modelos/ruta_consultorio.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Panel de perfiles de profesionales agrupados en el Mapa del paciente.
/// Ordena el grupo completo (calificacion real -> distancia -> nombre),
/// pagina en bloques de hasta 5 tarjetas y reutiliza el diseno de Buscar.
class PanelProfesionalesAreaMapa extends StatefulWidget {
  static const int tarjetasPorPagina = 5;

  final AreaMapaProfesionales area;
  final CoordenadaMapa? puntoReferenciaDistancia;
  final String? idProfesionalSeleccionado;
  final ValueChanged<Profesional> alVerPerfil;
  final ValueChanged<Profesional> alComoLlegar;
  final ValueChanged<Profesional>? alSeleccionarProfesional;
  final VoidCallback? alCerrar;
  final int? paginaActual;
  final ValueChanged<int>? alCambiarPagina;
  final bool compacto;
  final bool flotante;
  final bool errorCargaCalificaciones;

  const PanelProfesionalesAreaMapa({
    super.key,
    required this.area,
    this.puntoReferenciaDistancia,
    this.idProfesionalSeleccionado,
    required this.alVerPerfil,
    required this.alComoLlegar,
    this.alSeleccionarProfesional,
    this.alCerrar,
    this.paginaActual,
    this.alCambiarPagina,
    this.compacto = false,
    this.flotante = false,
    this.errorCargaCalificaciones = false,
  });

  @override
  State<PanelProfesionalesAreaMapa> createState() =>
      _PanelProfesionalesAreaMapaState();
}

class _PanelProfesionalesAreaMapaState
    extends State<PanelProfesionalesAreaMapa> {
  final ScrollController _controladorScroll = ScrollController();
  int _paginaInterna = 0;

  int get _paginaActiva => widget.paginaActual ?? _paginaInterna;

  @override
  void dispose() {
    _controladorScroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant PanelProfesionalesAreaMapa oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.area.id != widget.area.id) {
      if (widget.paginaActual == null) {
        _paginaInterna = 0;
      }
      _volverAlInicioLista();
    } else if (oldWidget.paginaActual != widget.paginaActual) {
      _volverAlInicioLista();
    }
  }

  void _volverAlInicioLista() {
    if (_controladorScroll.hasClients) {
      _controladorScroll.jumpTo(0);
    }
  }

  void _irAPagina(int nuevaPagina) {
    if (widget.alCambiarPagina != null) {
      widget.alCambiarPagina!(nuevaPagina);
    } else {
      setState(() {
        _paginaInterna = nuevaPagina;
      });
    }
    _volverAlInicioLista();
  }

  void _cerrarPanel() {
    if (widget.alCerrar != null) {
      widget.alCerrar!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final ordenados = AgrupadorMapaProfesionales.ordenarProfesionalesGrupoMapa(
      widget.area.profesionales,
      puntoReferencia: widget.puntoReferenciaDistancia,
    );
    final total = ordenados.length;
    final totalPaginas = total == 0
        ? 1
        : (total / PanelProfesionalesAreaMapa.tarjetasPorPagina).ceil();
    final paginaSegura = _paginaActiva.clamp(0, totalPaginas - 1);
    final inicioIndice =
        paginaSegura * PanelProfesionalesAreaMapa.tarjetasPorPagina;
    final finIndice = math.min(
      inicioIndice + PanelProfesionalesAreaMapa.tarjetasPorPagina,
      total,
    );
    final paginaProfesionales = total == 0
        ? const <Profesional>[]
        : ordenados.sublist(inicioIndice, finIndice);
    final mostrarPaginacion =
        total > PanelProfesionalesAreaMapa.tarjetasPorPagina;

    final textoTotal = total == 1
        ? context.tr('1 profesional', '1 specialist')
        : context.tr('$total profesionales', '$total specialists');

    Widget construirListaTarjetas() {
      return ListenableBuilder(
        listenable: Listenable.merge(<Listenable>[
          GestorFavoritos.instancia.favoritos,
          GestorFavoritos.instancia.enProceso,
        ]),
        builder: (context, _) {
          return Column(
            key: const Key('listaProfesionalesAreaMapa'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < paginaProfesionales.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _construirTarjetaIntegrante(context, paginaProfesionales[i]),
              ],
            ],
          );
        },
      );
    }

    Widget construirBarraPaginacion() {
      final textoRango = context.tr(
        '${inicioIndice + 1}–$finIndice de $total',
        '${inicioIndice + 1}–$finIndice of $total',
      );
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Wrap(
          key: const Key('barraPaginacionPanelGrupoMapa'),
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              textoRango,
              key: const Key('rangoPaginacionPanelGrupoMapa'),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: paleta.colorTextoSecundario,
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  key: const Key('botonPaginaAnteriorGrupoMapa'),
                  onPressed: paginaSegura > 0
                      ? () => _irAPagina(paginaSegura - 1)
                      : null,
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.chevron_left_rounded, size: 17),
                  label: Text(
                    context.tr('Anterior', 'Previous'),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
                OutlinedButton(
                  key: const Key('botonPaginaSiguienteGrupoMapa'),
                  onPressed: paginaSegura < totalPaginas - 1
                      ? () => _irAPagina(paginaSegura + 1)
                      : null,
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.tr('Siguiente', 'Next'),
                        style: const TextStyle(fontSize: 12.5),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded, size: 17),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final encabezado = Row(
      children: [
        Container(
          width: widget.flotante ? 30 : 34,
          height: widget.flotante ? 30 : 34,
          decoration: BoxDecoration(
            color: paleta.colorLavanda,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(
            Icons.groups_rounded,
            color: paleta.colorPrincipal,
            size: widget.flotante ? 17 : 19,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            textoTotal,
            key: const Key('totalGrupoPanelAreaMapa'),
            style: TextStyle(
              fontSize: widget.flotante ? 14.5 : 15.5,
              fontWeight: FontWeight.w700,
              color: paleta.colorTexto,
            ),
          ),
        ),
        Semantics(
          button: true,
          label: context.tr('Cerrar lista de profesionales', 'Close list'),
          excludeSemantics: true,
          child: IconButton(
            key: const Key('botonCerrarPanelAreaMapa'),
            tooltip: context.tr('Cerrar', 'Close'),
            visualDensity: widget.flotante ? VisualDensity.compact : null,
            padding: widget.flotante
                ? const EdgeInsets.all(6)
                : const EdgeInsets.all(8),
            constraints: BoxConstraints(
              minWidth: widget.flotante ? 38 : 44,
              minHeight: widget.flotante ? 38 : 44,
            ),
            onPressed: _cerrarPanel,
            icon: Icon(
              Icons.close_rounded,
              color: paleta.colorTextoSecundario,
              size: 20,
            ),
          ),
        ),
      ],
    );

    final BoxDecoration? decoracionPanel = widget.flotante
        ? null
        : BoxDecoration(
            color: widget.compacto ? paleta.colorSuperficie : paleta.colorFondo,
            borderRadius: widget.compacto ? null : BorderRadius.circular(16),
            border: widget.compacto
                ? Border(top: BorderSide(color: paleta.colorBorde))
                : Border.all(color: paleta.colorBorde, width: 1.0),
          );

    return LayoutBuilder(
      builder: (context, constraints) {
        final tieneAltoAcotado = constraints.hasBoundedHeight;
        final paginacionFijaInferior =
            mostrarPaginacion &&
            tieneAltoAcotado &&
            constraints.maxHeight >= 250;

        if (tieneAltoAcotado) {
          // Encabezado fijo en la parte superior y lista desplazable dentro del
          // dialogo, manteniendo el cierre y la paginacion siempre accesibles.
          return Container(
            key: const Key('panelProfesionalesAreaMapa'),
            padding: EdgeInsets.fromLTRB(
              14,
              widget.flotante ? 10 : (widget.compacto ? 8 : 10),
              14,
              widget.flotante ? 12 : 12,
            ),
            decoration: decoracionPanel,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                encabezado,
                const SizedBox(height: 8),
                Divider(height: 1, color: paleta.colorBorde),
                Flexible(
                  child: SingleChildScrollView(
                    controller: _controladorScroll,
                    padding: const EdgeInsets.only(top: 10, bottom: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        construirListaTarjetas(),
                        if (mostrarPaginacion && !paginacionFijaInferior)
                          construirBarraPaginacion(),
                      ],
                    ),
                  ),
                ),
                if (paginacionFijaInferior) ...[
                  Divider(height: 1, color: paleta.colorBorde),
                  construirBarraPaginacion(),
                ],
              ],
            ),
          );
        }

        final cuerpo = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            encabezado,
            const SizedBox(height: 8),
            Divider(height: 1, color: paleta.colorBorde),
            const SizedBox(height: 10),
            construirListaTarjetas(),
            if (mostrarPaginacion) construirBarraPaginacion(),
          ],
        );

        return Container(
          key: const Key('panelProfesionalesAreaMapa'),
          padding: EdgeInsets.fromLTRB(
            12,
            widget.compacto ? 8 : 10,
            12,
            widget.compacto ? 12 : 12,
          ),
          decoration: decoracionPanel,
          child: cuerpo,
        );
      },
    );
  }

  Widget _construirTarjetaIntegrante(
    BuildContext context,
    Profesional profesional,
  ) {
    final paleta = TemaPsicobloom.paleta(context);
    final esSeleccionado = profesional.id == widget.idProfesionalSeleccionado;
    final esFavorito = GestorFavoritos.instancia.esFavoritoProfesional(
      profesional,
    );
    final estaProcesandoFavorito = GestorFavoritos.instancia.estaProcesando(
      profesional.id,
      idAlterno: profesional.idProfesionalEfectivo,
    );
    final distanciaMetros =
        AgrupadorMapaProfesionales.calcularDistanciaDesdeReferencia(
          profesional: profesional,
          puntoReferencia: widget.puntoReferenciaDistancia,
        );
    final textoDistancia =
        AgrupadorMapaProfesionales.formatearDistanciaTarjetaMapa(
          profesional: profesional,
          puntoReferencia: widget.puntoReferenciaDistancia,
        );
    final textoUbicacion =
        AgrupadorMapaProfesionales.formatearDireccionBreveMapa(profesional);

    return TarjetaProfesionalMapa(
      claveTarjeta: Key('itemProfesionalArea_${profesional.id}'),
      claveBotonFavorito: Key('botonFavoritoArea_${profesional.id}'),
      claveBotonVerPerfil: Key('botonVerPerfilArea_${profesional.id}'),
      claveBotonComoLlegar: Key('botonComoLlegarArea_${profesional.id}'),
      profesional: profesional,
      textoUbicacion: textoUbicacion,
      textoDistancia: textoDistancia,
      distanciaDisponible: distanciaMetros != null,
      seleccionado: esSeleccionado,
      esFavorito: esFavorito,
      estaProcesandoFavorito: estaProcesandoFavorito,
      errorCargaCalificaciones: widget.errorCargaCalificaciones,
      compacta: false,
      colorFondoPersonalizado: widget.flotante
          ? paleta.colorSuperficie.withValues(alpha: 0.95)
          : null,
      relleno: widget.flotante ? const EdgeInsets.all(13.0) : null,
      alAlternarFavorito: () => unawaited(
        alternarFavoritoConAviso(context, profesional: profesional),
      ),
      alTocarTarjeta: widget.alSeleccionarProfesional == null
          ? null
          : () => widget.alSeleccionarProfesional!(profesional),
      alVerPerfil: () => widget.alVerPerfil(profesional),
      alComoLlegar: () => widget.alComoLlegar(profesional),
    );
  }
}
