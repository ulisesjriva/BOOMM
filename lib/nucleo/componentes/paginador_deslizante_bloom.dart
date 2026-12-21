import 'package:flutter/material.dart';

import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Paginador reutilizable con transicion horizontal deslizante accesible.
///
/// Cumple con estandares internacionales de accesibilidad y usabilidad:
/// - WCAG 2.5.1 (Pointer Gestures): soporta gesto deslizante horizontal y
///   controles equivalentes de un solo toque (Anterior, numeros, Siguiente).
/// - WCAG 2.5.8 (Target Size): botones tactiles de al menos 44x44 px.
/// - WCAG 2.3.3 (`prefers-reduced-motion`): desactiva la traslacion cuando el
///   sistema operativo solicita animaciones reducidas.
/// - W3C ARIA (`liveRegion`): anuncia el rango y la pagina visible al cambiar.
class PaginadorDeslizanteBloom<T> extends StatefulWidget {
  const PaginadorDeslizanteBloom({
    super.key,
    required this.elementosPagina,
    required this.paginaActual,
    required this.totalElementos,
    required this.elementosPorPagina,
    required this.alCambiarPagina,
    required this.constructorElemento,
    required this.claveBase,
    this.etiquetaSemantica = 'Listado paginado',
    this.estaCargando = false,
    this.mostrarIndicadorDeslizamiento = true,
  });

  /// Elementos ya recortados para la pagina actual (hasta [elementosPorPagina]).
  final List<T> elementosPagina;

  /// Indice base cero de la pagina visible.
  final int paginaActual;

  /// Total de elementos disponibles en todo el conjunto filtrado.
  final int totalElementos;

  /// Cantidad maxima de elementos por pagina (ej. 5).
  final int elementosPorPagina;

  /// Callback disparado al avanzar, retroceder o elegir una pagina especifica.
  final ValueChanged<int> alCambiarPagina;

  /// Construye la tarjeta visual de cada elemento.
  final Widget Function(BuildContext context, T elemento, int indiceGlobal)
  constructorElemento;

  /// Prefijo determinista para claves de prueba y accesibilidad.
  final String claveBase;

  /// Descripcion de la seccion para lectores de pantalla.
  final String etiquetaSemantica;

  /// Indica si se estan cargando elementos adicionales de la pagina solicitada.
  final bool estaCargando;

  /// Muestra una pista visual sutil indicando que se puede deslizar o pulsar.
  final bool mostrarIndicadorDeslizamiento;

  @override
  State<PaginadorDeslizanteBloom<T>> createState() =>
      _PaginadorDeslizanteBloomState<T>();
}

class _PaginadorDeslizanteBloomState<T>
    extends State<PaginadorDeslizanteBloom<T>> {
  // 1: avanzando (entra desde la derecha), -1: retrocediendo (entra desde la izquierda).
  int _direccion = 1;

  int get _totalPaginas {
    if (widget.totalElementos <= 0 || widget.elementosPorPagina <= 0) {
      return 1;
    }
    return ((widget.totalElementos - 1) ~/ widget.elementosPorPagina) + 1;
  }

  int get _paginaSegura =>
      widget.paginaActual.clamp(0, (_totalPaginas - 1).clamp(0, 999999));

  @override
  void didUpdateWidget(covariant PaginadorDeslizanteBloom<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.paginaActual != oldWidget.paginaActual) {
      _direccion = widget.paginaActual >= oldWidget.paginaActual ? 1 : -1;
    }
  }

  void _irAPagina(int destino) {
    final destinoSeguro = destino.clamp(0, _totalPaginas - 1);
    if (destinoSeguro == _paginaSegura) return;
    setState(() {
      _direccion = destinoSeguro > _paginaSegura ? 1 : -1;
    });
    widget.alCambiarPagina(destinoSeguro);
  }

  void _manejarFinDeslizamientoHorizontal(DragEndDetails detalles) {
    if (_totalPaginas <= 1 || widget.estaCargando) return;
    final velocidad = detalles.primaryVelocity ?? 0;
    // Deslizar hacia la izquierda avanza a la pagina siguiente; hacia la derecha retrocede.
    if (velocidad < -220 && _paginaSegura < _totalPaginas - 1) {
      _irAPagina(_paginaSegura + 1);
    } else if (velocidad > 220 && _paginaSegura > 0) {
      _irAPagina(_paginaSegura - 1);
    }
  }

  List<int?> _calcularPaginasVisibles() {
    final total = _totalPaginas;
    if (total <= 5) {
      return List<int>.generate(total, (i) => i);
    }
    final actual = _paginaSegura;
    final salida = <int?>[0];
    if (actual > 2) salida.add(null);

    final inicioVentana = (actual - 1).clamp(1, total - 2);
    final finVentana = (actual + 1).clamp(1, total - 2);
    for (var i = inicioVentana; i <= finVentana; i++) {
      salida.add(i);
    }

    if (actual < total - 3) salida.add(null);
    salida.add(total - 1);
    return salida;
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final reducirMovimiento = MediaQuery.disableAnimationsOf(context);
    final totalPaginas = _totalPaginas;
    final pagina = _paginaSegura;
    final inicioRango = widget.totalElementos == 0
        ? 0
        : (pagina * widget.elementosPorPagina) + 1;
    final finRango = widget.totalElementos == 0
        ? 0
        : (inicioRango + widget.elementosPagina.length - 1).clamp(
            inicioRango,
            widget.totalElementos,
          );

    final resumenRango = widget.totalElementos == 0
        ? context.tr('Sin registros para mostrar', 'No records to display')
        : context.tr(
            'Mostrando $inicioRango–$finRango de ${widget.totalElementos}',
            'Showing $inicioRango–$finRango of ${widget.totalElementos}',
          );

    return Column(
      key: Key('${widget.claveBase}_contenedor'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: _manejarFinDeslizamientoHorizontal,
          child: ClipRect(
            child: AnimatedSwitcher(
              duration: reducirMovimiento
                  ? Duration.zero
                  : const Duration(milliseconds: 280),
              reverseDuration: reducirMovimiento
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (hijoActual, hijosPrevios) {
                return Stack(
                  alignment: Alignment.topCenter,
                  children: [...hijosPrevios, ?hijoActual],
                );
              },
              transitionBuilder: (hijo, animacion) {
                if (reducirMovimiento) {
                  return FadeTransition(opacity: animacion, child: hijo);
                }
                final esEntrante =
                    hijo.key ==
                    ValueKey<String>('${widget.claveBase}_p$pagina');
                final offsetInicial = esEntrante
                    ? Offset(_direccion * 0.22, 0)
                    : Offset(-_direccion * 0.14, 0);
                final posicion = Tween<Offset>(
                  begin: offsetInicial,
                  end: Offset.zero,
                ).animate(animacion);
                return FadeTransition(
                  opacity: animacion,
                  child: SlideTransition(position: posicion, child: hijo),
                );
              },
              child: KeyedSubtree(
                key: ValueKey<String>('${widget.claveBase}_p$pagina'),
                child: widget.estaCargando && widget.elementosPagina.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (
                            var i = 0;
                            i < widget.elementosPagina.length;
                            i++
                          )
                            widget.constructorElemento(
                              context,
                              widget.elementosPagina[i],
                              (pagina * widget.elementosPorPagina) + i,
                            ),
                        ],
                      ),
              ),
            ),
          ),
        ),
        if (widget.totalElementos > 0) ...[
          const SizedBox(height: 6),
          Semantics(
            liveRegion: true,
            label:
                '${widget.etiquetaSemantica}. $resumenRango. ${context.tr('Página ${pagina + 1} de $totalPaginas', 'Page ${pagina + 1} of $totalPaginas')}',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: paleta.colorSuperficie,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: paleta.colorBorde),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          resumenRango,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: paleta.colorTextoSecundario,
                          ),
                        ),
                      ),
                      if (totalPaginas > 1 &&
                          widget.mostrarIndicadorDeslizamiento)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.swipe_rounded,
                              size: 14,
                              color: paleta.colorPrincipal,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              context.tr(
                                'Pág. ${pagina + 1}/$totalPaginas',
                                'Page ${pagina + 1}/$totalPaginas',
                              ),
                              style: TextStyle(
                                fontSize: 11.8,
                                fontWeight: FontWeight.w700,
                                color: paleta.colorPrincipalOscuro,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  if (totalPaginas > 1) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _BotonFlechaPaginacion(
                          clave: Key('${widget.claveBase}_anterior'),
                          icono: Icons.chevron_left_rounded,
                          tooltip: context.tr(
                            'Página anterior',
                            'Previous page',
                          ),
                          habilitado: pagina > 0 && !widget.estaCargando,
                          alTocar: () => _irAPagina(pagina - 1),
                        ),
                        for (final numPag in _calcularPaginasVisibles())
                          if (numPag == null)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: Text(
                                '…',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: paleta.colorTextoSecundario,
                                ),
                              ),
                            )
                          else
                            _BotonNumeroPaginacion(
                              clave: Key(
                                '${widget.claveBase}_pagina_${numPag + 1}',
                              ),
                              numero: numPag + 1,
                              seleccionada: numPag == pagina,
                              habilitado: !widget.estaCargando,
                              alTocar: () => _irAPagina(numPag),
                            ),
                        _BotonFlechaPaginacion(
                          clave: Key('${widget.claveBase}_siguiente'),
                          icono: Icons.chevron_right_rounded,
                          tooltip: context.tr('Página siguiente', 'Next page'),
                          habilitado:
                              pagina < totalPaginas - 1 && !widget.estaCargando,
                          alTocar: () => _irAPagina(pagina + 1),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _BotonFlechaPaginacion extends StatelessWidget {
  const _BotonFlechaPaginacion({
    required this.clave,
    required this.icono,
    required this.tooltip,
    required this.habilitado,
    required this.alTocar,
  });

  final Key clave;
  final IconData icono;
  final String tooltip;
  final bool habilitado;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: habilitado
            ? paleta.colorFondo
            : paleta.colorFondo.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: clave,
          onTap: habilitado ? alTocar : null,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: habilitado
                    ? paleta.colorBorde
                    : paleta.colorBorde.withValues(alpha: 0.5),
              ),
            ),
            child: Icon(
              icono,
              size: 22,
              color: habilitado
                  ? paleta.colorPrincipalOscuro
                  : paleta.colorTextoSecundario.withValues(alpha: 0.45),
            ),
          ),
        ),
      ),
    );
  }
}

class _BotonNumeroPaginacion extends StatelessWidget {
  const _BotonNumeroPaginacion({
    required this.clave,
    required this.numero,
    required this.seleccionada,
    required this.habilitado,
    required this.alTocar,
  });

  final Key clave;
  final int numero;
  final bool seleccionada;
  final bool habilitado;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Semantics(
      button: true,
      selected: seleccionada,
      label: context.tr('Página $numero', 'Page $numero'),
      child: Material(
        color: seleccionada ? paleta.colorPrincipal : paleta.colorFondo,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: clave,
          onTap: habilitado && !seleccionada ? alTocar : null,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: seleccionada ? paleta.colorPrincipal : paleta.colorBorde,
              ),
            ),
            child: Text(
              '$numero',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
                color: seleccionada ? Colors.white : paleta.colorTexto,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
