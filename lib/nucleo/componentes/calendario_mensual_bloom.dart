import 'package:flutter/material.dart';

import 'package:boom/modulos/profesional/modelos/horario_disponibilidad.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Punto o indicador semantico asociado a una fecha dentro del calendario mensual.
class IndicadorDiaCalendario {
  const IndicadorDiaCalendario({
    required this.color,
    required this.etiquetaSemantica,
    this.cantidad = 1,
  });

  final Color color;
  final String etiquetaSemantica;
  final int cantidad;
}

/// Estado visual y accesible de una celda diaria en [CalendarioMensualBloom].
class EstadoCeldaCalendario {
  const EstadoCeldaCalendario({
    this.indicadores = const <IndicadorDiaCalendario>[],
    this.contadorPrincipal,
    this.colorFondoContador,
    this.colorTextoContador,
    this.claveContador,
    this.contadorSecundario,
    this.colorFondoContadorSecundario,
    this.colorTextoContadorSecundario,
    this.claveContadorSecundario,
    this.esNoLaborable = false,
    this.habilitado = true,
    this.destacado = false,
  });

  static const EstadoCeldaCalendario vacio = EstadoCeldaCalendario();

  final List<IndicadorDiaCalendario> indicadores;
  final int? contadorPrincipal;
  final Color? colorFondoContador;
  final Color? colorTextoContador;
  final Key? claveContador;
  final int? contadorSecundario;
  final Color? colorFondoContadorSecundario;
  final Color? colorTextoContadorSecundario;
  final Key? claveContadorSecundario;
  final bool esNoLaborable;
  final bool habilitado;
  final bool destacado;
}

/// Elemento descriptivo para la leyenda inferior del calendario mensual.
class ItemLeyendaCalendario {
  const ItemLeyendaCalendario({
    required this.color,
    required this.etiqueta,
    this.esBorde = false,
  });

  final Color color;
  final String etiqueta;
  final bool esBorde;
}

/// Calendario mensual interactivo y accesible (WCAG 2.2 / W3C) para PsicoBloom.
/// Unifica la navegacion mensual de lunes a domingo tanto para profesionales
/// como para pacientes.
class CalendarioMensualBloom extends StatelessWidget {
  const CalendarioMensualBloom({
    super.key,
    required this.mesVisible,
    required this.fechaHoy,
    required this.alSeleccionarFecha,
    required this.alCambiarMes,
    this.fechaSeleccionada,
    this.alIrAHoy,
    this.puedeRetrocederMes = true,
    this.puedeAvanzarMes = true,
    this.constructorEstadoDia,
    this.itemsLeyenda = const <ItemLeyendaCalendario>[],
    this.prefijoClaveDia = 'celdaCalendarioMensual',
    this.claveContenedor,
    this.claveBarraNavegacion,
    this.claveBotonMesAnterior,
    this.claveBotonMesSiguiente,
    this.claveBotonHoy,
    this.claveTextoMes,
    this.compacto = false,
    this.mostrarDiasMesesAdyacentes = true,
  });

  final DateTime mesVisible;
  final DateTime? fechaSeleccionada;
  final DateTime fechaHoy;
  final ValueChanged<DateTime> alSeleccionarFecha;
  final ValueChanged<DateTime> alCambiarMes;
  final VoidCallback? alIrAHoy;
  final bool puedeRetrocederMes;
  final bool puedeAvanzarMes;
  final EstadoCeldaCalendario Function(DateTime fecha)? constructorEstadoDia;
  final List<ItemLeyendaCalendario> itemsLeyenda;
  final String prefijoClaveDia;
  final Key? claveContenedor;
  final Key? claveBarraNavegacion;
  final Key? claveBotonMesAnterior;
  final Key? claveBotonMesSiguiente;
  final Key? claveBotonHoy;
  final Key? claveTextoMes;
  final bool compacto;
  final bool mostrarDiasMesesAdyacentes;

  static const List<({String corta, String completa})> _encabezadosSemana =
      <({String corta, String completa})>[
        (corta: 'Lun', completa: 'Lunes'),
        (corta: 'Mar', completa: 'Martes'),
        (corta: 'Mié', completa: 'Miércoles'),
        (corta: 'Jue', completa: 'Jueves'),
        (corta: 'Vie', completa: 'Viernes'),
        (corta: 'Sáb', completa: 'Sábado'),
        (corta: 'Dom', completa: 'Domingo'),
      ];

  static const List<({String corta, String completa})> _encabezadosSemanaEn =
      <({String corta, String completa})>[
        (corta: 'Mon', completa: 'Monday'),
        (corta: 'Tue', completa: 'Tuesday'),
        (corta: 'Wed', completa: 'Wednesday'),
        (corta: 'Thu', completa: 'Thursday'),
        (corta: 'Fri', completa: 'Friday'),
        (corta: 'Sat', completa: 'Saturday'),
        (corta: 'Sun', completa: 'Sunday'),
      ];

  /// Normaliza una fecha al primer dia de su mes (`AAAA-MM-01`).
  static DateTime obtenerPrimerDiaDelMes(DateTime fecha) {
    return DateTime(fecha.year, fecha.month, 1);
  }

  /// Obtiene el ultimo dia del mes correspondiente a [fecha].
  static DateTime obtenerUltimoDiaDelMes(DateTime fecha) {
    return DateTime(fecha.year, fecha.month + 1, 0);
  }

  /// Desplaza [mesBase] la cantidad de [desplazamientoMeses] manteniendo el dia 1.
  static DateTime desplazarMes(DateTime mesBase, int desplazamientoMeses) {
    return DateTime(mesBase.year, mesBase.month + desplazamientoMeses, 1);
  }

  /// Formatea el encabezado mensual: ej. "Noviembre 2026" / "November 2026".
  static String formatearTituloMesAnio(DateTime fecha) {
    final nombreMes = TraduccionesPsicobloom.nombreMesLargo(fecha.month);
    return '$nombreMes ${fecha.year}';
  }

  /// Genera las semanas visibles de la cuadricula mensual (de lunes a domingo).
  static List<List<DateTime>> generarSemanasDelMes(DateTime mesReferencia) {
    final primerDiaMes = obtenerPrimerDiaDelMes(mesReferencia);
    final ultimoDiaMes = obtenerUltimoDiaDelMes(mesReferencia);
    final lunesInicial = HorarioDisponibilidad.obtenerLunesDeSemana(
      primerDiaMes,
    );
    final diasHastaDomingoFinal = DateTime.sunday - ultimoDiaMes.weekday;
    final domingoFinal = DateTime(
      ultimoDiaMes.year,
      ultimoDiaMes.month,
      ultimoDiaMes.day + diasHastaDomingoFinal,
    );

    final semanas = <List<DateTime>>[];
    var cursor = lunesInicial;
    while (!cursor.isAfter(domingoFinal)) {
      final semana = List<DateTime>.generate(
        7,
        (indice) => DateTime(cursor.year, cursor.month, cursor.day + indice),
        growable: false,
      );
      semanas.add(semana);
      cursor = DateTime(cursor.year, cursor.month, cursor.day + 7);
    }
    return semanas;
  }

  static bool _esMismoDia(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static bool _esMismoMes(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month;
  }

  void _retrocederMes() {
    if (!puedeRetrocederMes) return;
    alCambiarMes(desplazarMes(mesVisible, -1));
  }

  void _avanzarMes() {
    if (!puedeAvanzarMes) return;
    alCambiarMes(desplazarMes(mesVisible, 1));
  }

  @override
  Widget build(BuildContext context) {
    final primerDiaVisible = obtenerPrimerDiaDelMes(mesVisible);
    final hoyNormalizado = HorarioDisponibilidad.normalizarFechaSoloDia(
      fechaHoy,
    );
    final seleccionadaNormalizada = fechaSeleccionada != null
        ? HorarioDisponibilidad.normalizarFechaSoloDia(fechaSeleccionada!)
        : null;
    final semanas = generarSemanasDelMes(primerDiaVisible);
    final estaEnMesYDiaHoy =
        _esMismoMes(primerDiaVisible, hoyNormalizado) &&
        (seleccionadaNormalizada == null ||
            _esMismoDia(seleccionadaNormalizada, hoyNormalizado));

    return Semantics(
      container: true,
      label:
          'Calendario mensual de ${formatearTituloMesAnio(primerDiaVisible)}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragEnd: (detalles) {
          final velocidad = detalles.primaryVelocity ?? 0;
          if (velocidad < -240 && puedeAvanzarMes) {
            _avanzarMes();
          } else if (velocidad > 240 && puedeRetrocederMes) {
            _retrocederMes();
          }
        },
        child: Container(
          key: claveContenedor,
          padding: EdgeInsets.all(compacto ? 10 : 12),
          decoration: BoxDecoration(
            color: TemaPsicobloom.paleta(context).colorSuperficie,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: TemaPsicobloom.paleta(context).colorBorde
                  .withValues(alpha: 0.9),
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: TemaPsicobloom.paleta(context).colorPrincipal
                    .withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _construirBarraSuperiorMes(
                context,
                primerDiaVisible: primerDiaVisible,
                estaEnMesYDiaHoy: estaEnMesYDiaHoy,
              ),
              SizedBox(height: compacto ? 8 : 10),
              _construirFilaEncabezadosDias(context),
              SizedBox(height: compacto ? 4 : 6),
              ...List<Widget>.generate(semanas.length, (indiceSemana) {
                final semana = semanas[indiceSemana];
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: indiceSemana < semanas.length - 1
                        ? (compacto ? 4 : 5)
                        : 0,
                  ),
                  child: Row(
                    children: List<Widget>.generate(7, (indiceDia) {
                      final fechaCelda = semana[indiceDia];
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: indiceDia < 6 ? 4 : 0,
                          ),
                          child: _construirCeldaDia(
                            context,
                            fechaCelda: fechaCelda,
                            perteneceAlMes: _esMismoMes(
                              fechaCelda,
                              primerDiaVisible,
                            ),
                            esHoy: _esMismoDia(fechaCelda, hoyNormalizado),
                            esSeleccionado:
                                seleccionadaNormalizada != null &&
                                _esMismoDia(
                                  fechaCelda,
                                  seleccionadaNormalizada,
                                ),
                          ),
                        ),
                      );
                    }),
                  ),
                );
              }),
              if (itemsLeyenda.isNotEmpty) ...<Widget>[
                SizedBox(height: compacto ? 8 : 10),
                _construirLeyenda(context),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirBarraSuperiorMes(
    BuildContext context, {
    required DateTime primerDiaVisible,
    required bool estaEnMesYDiaHoy,
  }) {
    final tituloMes = formatearTituloMesAnio(primerDiaVisible);

    return Container(
      key: claveBarraNavegacion,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: context.paleta.colorLavanda.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: context.paleta.colorBorde.withValues(alpha: 0.8),
        ),
      ),
      child: Row(
        children: <Widget>[
          IconButton(
            key: claveBotonMesAnterior,
            tooltip: context.tr('Mes anterior', 'Previous month'),
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              minimumSize: const Size(34, 34),
            ),
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            padding: EdgeInsets.zero,
            onPressed: puedeRetrocederMes ? _retrocederMes : null,
            icon: Icon(
              Icons.chevron_left_rounded,
              size: 22,
              color: puedeRetrocederMes
                  ? context.paleta.colorPrincipalOscuro
                  : context.paleta.colorTextoSecundario.withValues(alpha: 0.4),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.calendar_month_rounded,
                      size: 16,
                      color: context.paleta.colorPrincipal,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      tituloMes,
                      key: claveTextoMes,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: context.paleta.colorPrincipalOscuro,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            key: claveBotonMesSiguiente,
            tooltip: context.tr('Mes siguiente', 'Next month'),
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              minimumSize: const Size(34, 34),
            ),
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            padding: EdgeInsets.zero,
            onPressed: puedeAvanzarMes ? _avanzarMes : null,
            icon: Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: puedeAvanzarMes
                  ? context.paleta.colorPrincipalOscuro
                  : context.paleta.colorTextoSecundario.withValues(alpha: 0.4),
            ),
          ),
          if (alIrAHoy != null) ...<Widget>[
            Container(
              width: 1,
              height: 20,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              color: context.paleta.colorBorde,
            ),
            Material(
              color: estaEnMesYDiaHoy
                  ? context.paleta.colorSuperficie.withValues(alpha: 0.65)
                  : context.paleta.colorFondoExito,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                key: claveBotonHoy,
                borderRadius: BorderRadius.circular(10),
                onTap: estaEnMesYDiaHoy ? null : alIrAHoy,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  child: Text(
                    context.tr('Hoy', 'Today'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: estaEnMesYDiaHoy
                          ? context.paleta.colorTextoSecundario.withValues(
                              alpha: 0.55,
                            )
                          : context.paleta.colorExito,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirFilaEncabezadosDias(BuildContext context) {
    final encabezados = context.esIngles
        ? _encabezadosSemanaEn
        : _encabezadosSemana;
    return Row(
      children: List<Widget>.generate(encabezados.length, (indice) {
        final item = encabezados[indice];
        final esFinDeSemana = indice >= 5;
        return Expanded(
          child: Semantics(
            label: item.completa,
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.corta,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: esFinDeSemana
                          ? context.paleta.colorPrincipalOscuro.withValues(
                              alpha: 0.85,
                            )
                          : context.paleta.colorTextoSecundario,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _construirCeldaDia(
    BuildContext context, {
    required DateTime fechaCelda,
    required bool perteneceAlMes,
    required bool esHoy,
    required bool esSeleccionado,
  }) {
    if (!perteneceAlMes && !mostrarDiasMesesAdyacentes) {
      return SizedBox(height: compacto ? 42 : 48);
    }

    final fechaIso = HorarioDisponibilidad.formatearFechaIso(fechaCelda);
    final estado =
        constructorEstadoDia?.call(fechaCelda) ?? EstadoCeldaCalendario.vacio;
    final habilitado = estado.habilitado;

    final partesSemanticas = <String>[
      HorarioDisponibilidad.formatearFechaCompletaDia(fechaCelda),
      if (esHoy) 'Hoy',
      if (esSeleccionado) 'Seleccionado',
      if (!perteneceAlMes) 'Mes adyacente',
      if (estado.esNoLaborable) 'Día no laborable',
      ...estado.indicadores
          .where((ind) => ind.etiquetaSemantica.trim().isNotEmpty)
          .map((ind) => ind.etiquetaSemantica),
    ];

    final Color colorFondo;
    final Color colorBorde;
    final double grosorBorde;

    if (esSeleccionado) {
      colorFondo = context.paleta.colorPrincipal;
      colorBorde = context.paleta.colorPrincipalOscuro;
      grosorBorde = 1.5;
    } else if (!perteneceAlMes) {
      colorFondo = context.paleta.colorFondo.withValues(alpha: 0.45);
      colorBorde = Colors.transparent;
      grosorBorde = 1.0;
    } else if (!habilitado) {
      colorFondo = context.paleta.colorFondo.withValues(alpha: 0.65);
      colorBorde = context.paleta.colorBorde.withValues(alpha: 0.35);
      grosorBorde = 1.0;
    } else if (estado.esNoLaborable) {
      colorFondo = context.paleta.colorFondoAdvertencia.withValues(alpha: 0.65);
      colorBorde = esHoy
          ? context.paleta.colorPrincipal
          : context.paleta.colorAdvertencia.withValues(alpha: 0.5);
      grosorBorde = esHoy ? 1.6 : 1.0;
    } else if (esHoy) {
      colorFondo = context.paleta.colorLavanda.withValues(alpha: 0.7);
      colorBorde = context.paleta.colorPrincipal;
      grosorBorde = 1.6;
    } else if (estado.destacado) {
      colorFondo = context.paleta.colorFondoExito.withValues(alpha: 0.65);
      colorBorde = context.paleta.colorExito.withValues(alpha: 0.45);
      grosorBorde = 1.1;
    } else {
      colorFondo = context.paleta.colorFondo;
      colorBorde = context.paleta.colorBorde.withValues(alpha: 0.7);
      grosorBorde = 1.0;
    }

    final Color colorNumero;
    if (esSeleccionado) {
      colorNumero = context.paleta.colorSobrePrincipal;
    } else if (!perteneceAlMes || !habilitado) {
      colorNumero = context.paleta.colorTextoSecundario.withValues(alpha: 0.42);
    } else if (esHoy) {
      colorNumero = context.paleta.colorPrincipalOscuro;
    } else {
      colorNumero = context.paleta.colorTexto;
    }

    return Semantics(
      button: habilitado,
      selected: esSeleccionado,
      enabled: habilitado,
      label: partesSemanticas.join(', '),
      excludeSemantics: true,
      child: Material(
        color: colorFondo,
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          key: Key('${prefijoClaveDia}_$fechaIso'),
          borderRadius: BorderRadius.circular(11),
          onTap: !habilitado
              ? null
              : () {
                  if (!perteneceAlMes) {
                    alCambiarMes(obtenerPrimerDiaDelMes(fechaCelda));
                  }
                  alSeleccionarFecha(
                    HorarioDisponibilidad.normalizarFechaSoloDia(fechaCelda),
                  );
                },
          child: Container(
            constraints: BoxConstraints(minHeight: compacto ? 44 : 50),
            padding: EdgeInsets.symmetric(
              horizontal: 2,
              vertical: compacto ? 4 : 5,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: colorBorde, width: grosorBorde),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${fechaCelda.day}',
                    style: TextStyle(
                      fontSize: compacto ? 12.5 : 13.5,
                      fontWeight: (esSeleccionado || esHoy || estado.destacado)
                          ? FontWeight.w800
                          : FontWeight.w600,
                      color: colorNumero,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                _construirIndicadorInferiorCelda(
                  context,
                  estado: estado,
                  esSeleccionado: esSeleccionado,
                  perteneceAlMes: perteneceAlMes,
                  habilitado: habilitado,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _construirIndicadorInferiorCelda(
    BuildContext context, {
    required EstadoCeldaCalendario estado,
    required bool esSeleccionado,
    required bool perteneceAlMes,
    required bool habilitado,
  }) {
    final tienePrincipal = estado.contadorPrincipal != null && perteneceAlMes;
    final tieneSecundario =
        estado.contadorSecundario != null &&
        estado.contadorSecundario! > 0 &&
        perteneceAlMes;

    if (tienePrincipal || tieneSecundario) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (tienePrincipal)
              Builder(
                builder: (_) {
                  final valor = estado.contadorPrincipal!;
                  final mostrarResaltado = valor > 0 || esSeleccionado;
                  final colorFondoBadge = esSeleccionado
                      ? Colors.white
                      : (valor > 0
                            ? (estado.colorFondoContador ??
                                  context.paleta.colorFondoExito)
                            : Colors.transparent);
                  final colorTextoBadge = esSeleccionado
                      ? context.paleta.colorPrincipalOscuro
                      : (valor > 0
                            ? (estado.colorTextoContador ??
                                  context.paleta.colorExito)
                            : context.paleta.colorTextoSecundario.withValues(
                                alpha: 0.45,
                              ));
                  return Container(
                    key: estado.claveContador,
                    padding: EdgeInsets.symmetric(
                      horizontal: mostrarResaltado ? 5.5 : 3,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: colorFondoBadge,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$valor',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: colorTextoBadge,
                      ),
                    ),
                  );
                },
              ),
            if (tienePrincipal && tieneSecundario) const SizedBox(width: 2.5),
            if (tieneSecundario)
              Container(
                key: estado.claveContadorSecundario,
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color:
                      estado.colorFondoContadorSecundario ??
                      context.paleta.colorFondoAdvertencia,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${estado.contadorSecundario}',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color:
                        estado.colorTextoContadorSecundario ??
                        context.paleta.colorAdvertencia,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    if (estado.esNoLaborable && perteneceAlMes) {
      return Container(
        width: 14,
        height: 4,
        decoration: BoxDecoration(
          color: esSeleccionado
              ? context.paleta.colorFondoAdvertencia
              : context.paleta.colorAdvertencia,
          borderRadius: BorderRadius.circular(4),
        ),
      );
    }

    if (estado.indicadores.isNotEmpty) {
      final opacidad = (perteneceAlMes && habilitado) ? 1.0 : 0.4;
      final puntosVisibles = estado.indicadores.take(3).toList(growable: false);
      return Opacity(
        opacity: opacidad,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: List<Widget>.generate(puntosVisibles.length, (indice) {
            final indicador = puntosVisibles[indice];
            return Padding(
              padding: EdgeInsets.only(
                right: indice < puntosVisibles.length - 1 ? 3 : 0,
              ),
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: esSeleccionado ? Colors.white : indicador.color,
                  shape: BoxShape.circle,
                ),
              ),
            );
          }),
        ),
      );
    }

    return const SizedBox(height: 6);
  }

  Widget _construirLeyenda(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: context.paleta.colorFondo,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: context.paleta.colorBorde.withValues(alpha: 0.65),
        ),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 4,
        alignment: WrapAlignment.center,
        children: itemsLeyenda
            .map((item) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: item.esBorde
                          ? item.color.withValues(alpha: 0.2)
                          : item.color,
                      shape: BoxShape.circle,
                      border: item.esBorde
                          ? Border.all(color: item.color, width: 1.4)
                          : null,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    item.etiqueta,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: context.paleta.colorTextoSecundario,
                    ),
                  ),
                ],
              );
            })
            .toList(growable: false),
      ),
    );
  }
}
