import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'controlador_idioma_psicobloom.dart';
import 'diccionario_ingles.dart';

/// Servicio de localizacion oficial de PsicoBloom registrado en `MaterialApp`.
///
/// Cumple WCAG 2.2 SC 3.1.1 (Language of Page) a traves de `MaterialApp.locale`
/// y ofrece traduccion determinista (0 ms, offline) tanto en widgets mediante
/// `context.tr(es, en)` como en servicios/modelos sin `BuildContext`.
class TraduccionesPsicobloom {
  const TraduccionesPsicobloom(this.locale);

  final Locale locale;

  bool get esIngles => locale.languageCode.toLowerCase() == 'en';

  static TraduccionesPsicobloom? de(BuildContext context) {
    return Localizations.of<TraduccionesPsicobloom>(
      context,
      TraduccionesPsicobloom,
    );
  }

  /// Indica si el idioma activo global es ingles (util en servicios y modelos).
  static bool get esInglesActivo =>
      ControladorIdiomaPsicobloom.instancia.esIngles;

  /// Retorna [es] o [en] segun el idioma activo global.
  static String tr(String es, String en) => esInglesActivo ? en : es;

  /// Traduce una cadena en espanol usando el diccionario centralizado.
  /// Si el idioma activo es espanol, retorna [textoEs] sin alteraciones.
  static String traducir(String textoEs) {
    if (!esInglesActivo) return textoEs;
    return diccionarioEspanolInglesPsicobloom[textoEs] ?? textoEs;
  }

  /// Traduce el nombre de una modalidad almacenada en base de datos para su
  /// visualizacion en interfaz (sin alterar el valor canonico de la BD).
  static String etiquetaModalidad(String modalidadCruda) {
    if (!esInglesActivo) return modalidadCruda;
    switch (modalidadCruda.trim().toLowerCase()) {
      case 'presencial':
        return 'In-person';
      case 'virtual':
        return 'Online';
      case 'híbrida':
      case 'hibrida':
        return 'Hybrid';
      case 'presencial y virtual':
        return 'In-person & Online';
      case 'todas':
        return 'All';
      default:
        return diccionarioEspanolInglesPsicobloom[modalidadCruda] ??
            modalidadCruda;
    }
  }

  /// Traduce la etiqueta visible de un estado de cita.
  static String etiquetaEstadoCita(String estadoCrudo) {
    if (!esInglesActivo) return estadoCrudo;
    switch (estadoCrudo.trim().toLowerCase()) {
      case 'pendiente':
        return 'Pending';
      case 'confirmada':
        return 'Confirmed';
      case 'rechazada':
        return 'Declined';
      case 'cancelada':
        return 'Cancelled';
      case 'realizada':
      case 'completada':
      case 'finalizada':
        return 'Completed';
      case 'vencida':
        return 'Expired';
      default:
        return diccionarioEspanolInglesPsicobloom[estadoCrudo] ?? estadoCrudo;
    }
  }

  static const List<String> _mesesLargosEs = <String>[
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];

  static const List<String> _mesesLargosEn = <String>[
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> _mesesCortosEs = <String>[
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  static const List<String> _mesesCortosEn = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<String> _diasCortosEs = <String>[
    'Lu',
    'Ma',
    'Mi',
    'Ju',
    'Vi',
    'Sá',
    'Do',
  ];

  static const List<String> _diasCortosEn = <String>[
    'Mo',
    'Tu',
    'We',
    'Th',
    'Fr',
    'Sa',
    'Su',
  ];

  static const List<String> _diasLargosEs = <String>[
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];

  static const List<String> _diasLargosEn = <String>[
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static String nombreMesLargo(int mes, {bool? enIngles}) {
    final indice = (mes - 1).clamp(0, 11);
    final usarIngles = enIngles ?? esInglesActivo;
    return usarIngles ? _mesesLargosEn[indice] : _mesesLargosEs[indice];
  }

  static String nombreMesCorto(int mes, {bool? enIngles}) {
    final indice = (mes - 1).clamp(0, 11);
    final usarIngles = enIngles ?? esInglesActivo;
    return usarIngles ? _mesesCortosEn[indice] : _mesesCortosEs[indice];
  }

  static List<String> etiquetasDiasSemanaCortos({bool? enIngles}) {
    final usarIngles = enIngles ?? esInglesActivo;
    return usarIngles ? _diasCortosEn : _diasCortosEs;
  }

  static String nombreDiaSemanaLargo(int weekday, {bool? enIngles}) {
    final indice = (weekday - 1).clamp(0, 6);
    final usarIngles = enIngles ?? esInglesActivo;
    return usarIngles ? _diasLargosEn[indice] : _diasLargosEs[indice];
  }

  /// Formatea "Viernes, 18 dic" / "Friday, Dec 18".
  static String formatearDiaYFechaCorta(DateTime fecha, {bool? enIngles}) {
    final usarIngles = enIngles ?? esInglesActivo;
    final diaSemana = nombreDiaSemanaLargo(fecha.weekday, enIngles: usarIngles);
    final mes = nombreMesCorto(fecha.month, enIngles: usarIngles);
    return usarIngles
        ? '$diaSemana, $mes ${fecha.day}'
        : '$diaSemana, ${fecha.day} $mes';
  }

  /// Formatea "18 dic 2026" / "Dec 18, 2026".
  static String formatearFechaCortaConAnio(DateTime fecha, {bool? enIngles}) {
    final usarIngles = enIngles ?? esInglesActivo;
    final mes = nombreMesCorto(fecha.month, enIngles: usarIngles);
    return usarIngles
        ? '$mes ${fecha.day}, ${fecha.year}'
        : '${fecha.day} $mes ${fecha.year}';
  }
}

/// Delegado oficial de Flutter para [TraduccionesPsicobloom].
class DelegadoTraduccionesPsicobloom
    extends LocalizationsDelegate<TraduccionesPsicobloom> {
  const DelegadoTraduccionesPsicobloom._();

  static const DelegadoTraduccionesPsicobloom instancia =
      DelegadoTraduccionesPsicobloom._();

  @override
  bool isSupported(Locale locale) {
    final codigo = locale.languageCode.toLowerCase();
    return codigo == 'es' || codigo == 'en';
  }

  @override
  Future<TraduccionesPsicobloom> load(Locale locale) {
    return SynchronousFuture<TraduccionesPsicobloom>(
      TraduccionesPsicobloom(locale),
    );
  }

  @override
  bool shouldReload(DelegadoTraduccionesPsicobloom old) => false;
}

/// Extension ergonomica para traducir textos directamente desde cualquier widget.
extension ContextoIdiomaPsicobloom on BuildContext {
  /// Indica si el idioma activo es ingles, suscribiendo el widget al cambio
  /// de `Locale` de `MaterialApp` para reconstrucciones automaticas.
  bool get esIngles {
    final traducciones = TraduccionesPsicobloom.de(this);
    if (traducciones != null) {
      return traducciones.esIngles;
    }
    return ControladorIdiomaPsicobloom.instancia.esIngles;
  }

  /// Retorna [en] si el idioma activo es ingles, o [es] en caso contrario.
  String tr(String es, String en) => esIngles ? en : es;

  /// Busca la traduccion inglesa de [textoEs] en el diccionario centralizado.
  String t(String textoEs) {
    if (!esIngles) return textoEs;
    return diccionarioEspanolInglesPsicobloom[textoEs] ?? textoEs;
  }
}
