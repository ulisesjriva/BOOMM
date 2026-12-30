import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Filtro por categoria disponible en la pantalla completa de historial.
enum FiltroCategoriaHistorialNotificacion {
  todas,
  citas,
  adelantos,
  canceladas,
  calificar,
  mensajes,
}

enum _AccionTarjetaHistorial {
  ninguna,
  irACita,
  calificar,
  abrirMensaje,
  verReporte,
}

/// Estilo visual compartido para una categoria de notificacion.
class EstiloCategoriaNotificacion {
  const EstiloCategoriaNotificacion({
    required this.icono,
    required this.colorAcento,
    required this.colorFondo,
  });

  final IconData icono;
  final Color colorAcento;
  final Color colorFondo;

  /// Resuelve icono y colores segun la categoria recibida desde Supabase v2.
  /// Ante categorias desconocidas, devuelve un estilo generico sin fallar.
  static EstiloCategoriaNotificacion resolver(
    BuildContext context,
    String categoria, {
    String? tipoEvento,
  }) {
    final paleta = context.paleta;
    final cat = categoria.trim().toLowerCase();
    final tipo = (tipoEvento ?? '').trim().toLowerCase();

    if (cat == 'calificar' || tipo == 'cita_finalizada_calificar') {
      return const EstiloCategoriaNotificacion(
        icono: Icons.star_rounded,
        colorAcento: Color(0xFFEAB308),
        colorFondo: Color(0xFFFEF9C3),
      );
    }
    if (cat.contains('mensaje') ||
        cat.contains('chat') ||
        tipo.contains('mensaje') ||
        tipo.contains('chat')) {
      return EstiloCategoriaNotificacion(
        icono: Icons.chat_bubble_outline_rounded,
        colorAcento: paleta.colorInformacion,
        colorFondo: paleta.colorFondoInformacion,
      );
    }
    if (cat == 'adelanto' || tipo.startsWith('adelanto_')) {
      return EstiloCategoriaNotificacion(
        icono: Icons.credit_card_rounded,
        colorAcento: paleta.colorExito,
        colorFondo: paleta.colorFondoExito,
      );
    }
    if (cat == 'confirmada' || tipo == 'cita_confirmada') {
      return EstiloCategoriaNotificacion(
        icono: Icons.calendar_today_outlined,
        colorAcento: paleta.colorPrincipal,
        colorFondo: paleta.colorLavanda,
      );
    }
    if (cat == 'recordatorio' || tipo.contains('recordatorio')) {
      return EstiloCategoriaNotificacion(
        icono: Icons.schedule_rounded,
        colorAcento: paleta.colorAdvertencia,
        colorFondo: paleta.colorFondoAdvertencia,
      );
    }
    if (cat == 'cancelada' ||
        tipo.contains('cancel') ||
        tipo == 'cita_rechazada') {
      return EstiloCategoriaNotificacion(
        icono: Icons.event_busy_rounded,
        colorAcento: paleta.colorError,
        colorFondo: paleta.colorFondoError,
      );
    }
    if (cat == 'soporte' || tipo.contains('soporte')) {
      return EstiloCategoriaNotificacion(
        icono: Icons.support_agent_rounded,
        colorAcento: paleta.colorInformacion,
        colorFondo: paleta.colorFondoInformacion,
      );
    }
    if (tipo == 'resultado_revision_profesional') {
      return EstiloCategoriaNotificacion(
        icono: Icons.verified_user_rounded,
        colorAcento: paleta.colorExito,
        colorFondo: paleta.colorFondoExito,
      );
    }
    if (tipo == 'cambio_estado_cuenta') {
      return EstiloCategoriaNotificacion(
        icono: Icons.manage_accounts_rounded,
        colorAcento: paleta.colorError,
        colorFondo: paleta.colorFondoError,
      );
    }
    if (tipo == 'alerta_moderacion') {
      return EstiloCategoriaNotificacion(
        icono: Icons.gpp_maybe_rounded,
        colorAcento: paleta.colorError,
        colorFondo: paleta.colorFondoError,
      );
    }
    if (tipo == 'auditoria_estado_cuenta') {
      return EstiloCategoriaNotificacion(
        icono: Icons.fact_check_rounded,
        colorAcento: paleta.colorPrincipal,
        colorFondo: paleta.colorFondoInformacion,
      );
    }
    if (tipo == 'nuevo_profesional_pendiente') {
      return EstiloCategoriaNotificacion(
        icono: Icons.person_add_alt_1_rounded,
        colorAcento: paleta.colorAdvertencia,
        colorFondo: paleta.colorFondoAdvertencia,
      );
    }
    if (tipo == 'resumen_diario_admin') {
      return EstiloCategoriaNotificacion(
        icono: Icons.insights_rounded,
        colorAcento: paleta.colorPrincipal,
        colorFondo: paleta.colorFondoInformacion,
      );
    }
    return EstiloCategoriaNotificacion(
      icono: Icons.notifications_outlined,
      colorAcento: paleta.colorPrincipal,
      colorFondo: paleta.colorLavanda,
    );
  }
}

/// Convierte un instante a hora pared de Ecuador continental (America/Guayaquil, UTC-5)
/// y lo formatea como `dd/MM · HH:mm` (o `dd/MM/yyyy · HH:mm` si `incluirAnio`).
String formatearFechaHoraNotificacionEcuador(
  DateTime? fecha, {
  bool incluirAnio = false,
  String textoRespaldo = 'Reciente',
}) {
  if (fecha == null) {
    return textoRespaldo;
  }
  final ecuador = fecha.toUtc().subtract(const Duration(hours: 5));
  final dia = ecuador.day.toString().padLeft(2, '0');
  final mes = ecuador.month.toString().padLeft(2, '0');
  final hora = ecuador.hour.toString().padLeft(2, '0');
  final minuto = ecuador.minute.toString().padLeft(2, '0');
  if (incluirAnio) {
    final anio = ecuador.year.toString();
    return '$dia/$mes/$anio · $hora:$minuto';
  }
  return '$dia/$mes · $hora:$minuto';
}

/// Calcula el encabezado cronologico de agrupacion en hora de Ecuador (`America/Guayaquil`):
/// `HOY`, `AYER` o fecha legible en mayusculas (ej. `27 DIC 2026`).
String formatearEncabezadoFechaHistorialEcuador(
  DateTime? fecha, {
  DateTime? referenciaActual,
  bool enIngles = false,
}) {
  if (fecha == null) {
    return enIngles ? 'RECENT' : 'RECIENTE';
  }
  const mesesEs = <String>[
    'ENE',
    'FEB',
    'MAR',
    'ABR',
    'MAY',
    'JUN',
    'JUL',
    'AGO',
    'SEP',
    'OCT',
    'NOV',
    'DIC',
  ];
  const mesesEn = <String>[
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];

  final ahoraEcuador = (referenciaActual ?? DateTime.now()).toUtc().subtract(
    const Duration(hours: 5),
  );
  final hoyEcuador = DateTime.utc(
    ahoraEcuador.year,
    ahoraEcuador.month,
    ahoraEcuador.day,
  );
  final ayerEcuador = hoyEcuador.subtract(const Duration(days: 1));

  final fechaEcuador = fecha.toUtc().subtract(const Duration(hours: 5));
  final diaEvento = DateTime.utc(
    fechaEcuador.year,
    fechaEcuador.month,
    fechaEcuador.day,
  );

  if (diaEvento == hoyEcuador) {
    return enIngles ? 'TODAY' : 'HOY';
  }
  if (diaEvento == ayerEcuador) {
    return enIngles ? 'YESTERDAY' : 'AYER';
  }

  final dia = fechaEcuador.day.toString().padLeft(2, '0');
  final listaMeses = enIngles ? mesesEn : mesesEs;
  final mes = listaMeses[fechaEcuador.month - 1];
  return '$dia $mes ${fechaEcuador.year}';
}

/// Pantalla completa que muestra el historial de notificaciones (incluyendo ocultas),
/// con buscador en tiempo real, filtros por categoria, agrupacion por fecha en
/// hora de Ecuador y paginacion desde Supabase v2.
class HojaHistorialNotificaciones extends StatefulWidget {
  const HojaHistorialNotificaciones({
    super.key,
    required this.servicio,
    this.alSeleccionarNotificacion,
    this.relojAhora,
  });

  static const int tamanoPagina = 30;

  final ServicioNotificacionesSistema servicio;
  final ValueChanged<NotificacionSistema>? alSeleccionarNotificacion;
  final DateTime Function()? relojAhora;

  /// Abre el historial de notificaciones como pantalla completa (`Scaffold`).
  static Future<void> mostrar(
    BuildContext context, {
    required ServicioNotificacionesSistema servicio,
    ValueChanged<NotificacionSistema>? alSeleccionarNotificacion,
    DateTime Function()? relojAhora,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => HojaHistorialNotificaciones(
          servicio: servicio,
          alSeleccionarNotificacion: alSeleccionarNotificacion,
          relojAhora: relojAhora,
        ),
      ),
    );
  }

  @override
  State<HojaHistorialNotificaciones> createState() =>
      _HojaHistorialNotificacionesState();
}

class _HojaHistorialNotificacionesState
    extends State<HojaHistorialNotificaciones> {
  final List<NotificacionSistema> _elementos = <NotificacionSistema>[];
  final TextEditingController _controladorBusqueda = TextEditingController();
  FiltroCategoriaHistorialNotificacion _categoriaActiva =
      FiltroCategoriaHistorialNotificacion.todas;
  String _textoBusqueda = '';
  bool _estaCargando = true;
  bool _cargandoMas = false;
  bool _hayMas = false;
  String? _mensajeError;
  int _offset = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_cargarPagina(reiniciar: true));
  }

  @override
  void dispose() {
    _controladorBusqueda.dispose();
    super.dispose();
  }

  Future<void> _cargarPagina({required bool reiniciar}) async {
    if (reiniciar) {
      setState(() {
        _estaCargando = true;
        _cargandoMas = false;
        _mensajeError = null;
        _offset = 0;
      });
    } else {
      if (_cargandoMas || !_hayMas) return;
      setState(() {
        _cargandoMas = true;
        _mensajeError = null;
      });
    }

    final offsetConsulta = reiniciar ? 0 : _offset;
    try {
      final lote = await widget.servicio.listarNotificacionesV2(
        limite: HojaHistorialNotificaciones.tamanoPagina,
        incluirOcultas: true,
        offset: offsetConsulta,
      );
      if (!mounted) return;
      setState(() {
        if (reiniciar) {
          _elementos.clear();
        }
        final idsExistentes = _elementos.map((e) => e.idEvento).toSet();
        for (final item in lote) {
          if (item.idEvento.isEmpty || idsExistentes.add(item.idEvento)) {
            _elementos.add(item);
          }
        }
        _offset = offsetConsulta + lote.length;
        _hayMas = lote.length == HojaHistorialNotificaciones.tamanoPagina;
        _mensajeError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _mensajeError = context.tr(
          'No se pudo cargar el historial de notificaciones.',
          'Could not load notification history.',
        );
      });
    } finally {
      if (mounted) {
        setState(() {
          _estaCargando = false;
          _cargandoMas = false;
        });
      }
    }
  }

  static String _normalizarTextoBusqueda(String valor) {
    final minusculas = valor.toLowerCase().trim();
    if (minusculas.isEmpty) return '';
    return minusculas
        .replaceAll('á', 'a')
        .replaceAll('à', 'a')
        .replaceAll('ä', 'a')
        .replaceAll('â', 'a')
        .replaceAll('é', 'e')
        .replaceAll('è', 'e')
        .replaceAll('ë', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ì', 'i')
        .replaceAll('ï', 'i')
        .replaceAll('î', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ò', 'o')
        .replaceAll('ö', 'o')
        .replaceAll('ô', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ù', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('û', 'u')
        .replaceAll('ñ', 'n');
  }

  bool _esNotificacionMensaje(NotificacionSistema item) {
    final cat = item.categoria.toLowerCase().trim();
    final tipo = item.tipoEvento.toLowerCase().trim();
    final ruta = (item.datos['ruta']?.toString() ?? item.destino.ruta)
        .toLowerCase()
        .trim();
    return cat.contains('mensaje') ||
        cat.contains('chat') ||
        tipo.contains('mensaje') ||
        tipo.contains('chat') ||
        ruta.contains('mensaje') ||
        ruta.contains('chat');
  }

  bool _coincideConCategoria(
    NotificacionSistema item,
    FiltroCategoriaHistorialNotificacion filtro,
  ) {
    if (filtro == FiltroCategoriaHistorialNotificacion.todas) {
      return true;
    }
    final cat = item.categoria.toLowerCase().trim();
    final tipo = item.tipoEvento.toLowerCase().trim();

    switch (filtro) {
      case FiltroCategoriaHistorialNotificacion.todas:
        return true;
      case FiltroCategoriaHistorialNotificacion.citas:
        return cat == 'confirmada' ||
            cat == 'recordatorio' ||
            tipo == 'cita_confirmada' ||
            tipo.startsWith('recordatorio_');
      case FiltroCategoriaHistorialNotificacion.adelantos:
        return cat == 'adelanto' || tipo.startsWith('adelanto_');
      case FiltroCategoriaHistorialNotificacion.canceladas:
        return cat == 'cancelada' ||
            tipo.contains('cancel') ||
            tipo == 'cita_rechazada';
      case FiltroCategoriaHistorialNotificacion.calificar:
        return cat == 'calificar' || tipo == 'cita_finalizada_calificar';
      case FiltroCategoriaHistorialNotificacion.mensajes:
        return _esNotificacionMensaje(item);
    }
  }

  bool _coincideConBusqueda(
    NotificacionSistema item,
    String consultaNormalizada,
  ) {
    if (consultaNormalizada.isEmpty) return true;
    final acumulado = _normalizarTextoBusqueda(
      '${item.tituloCorto} ${item.titulo} ${item.detalleCompleto} ${item.cuerpo}',
    );
    return acumulado.contains(consultaNormalizada);
  }

  List<NotificacionSistema> get _elementosFiltrados {
    final consulta = _normalizarTextoBusqueda(_textoBusqueda);
    return _elementos
        .where(
          (item) =>
              _coincideConCategoria(item, _categoriaActiva) &&
              _coincideConBusqueda(item, consulta),
        )
        .toList(growable: false);
  }

  _AccionTarjetaHistorial _resolverAccionHistorial(NotificacionSistema item) {
    final cat = item.categoria.toLowerCase().trim();
    final tipo = item.tipoEvento.toLowerCase().trim();
    final ruta = (item.datos['ruta']?.toString() ?? item.destino.ruta)
        .toLowerCase()
        .trim();

    if (cat == 'calificar' || tipo == 'cita_finalizada_calificar') {
      return _AccionTarjetaHistorial.calificar;
    }
    if (cat == 'soporte' ||
        tipo.startsWith('soporte_') ||
        ruta == 'reportes_admin' ||
        ruta == 'soporte_usuario') {
      return _AccionTarjetaHistorial.verReporte;
    }
    if (_esNotificacionMensaje(item)) {
      return _AccionTarjetaHistorial.abrirMensaje;
    }
    if ((item.citaId?.trim().isNotEmpty ?? false) ||
        const {
          'confirmada',
          'adelanto',
          'recordatorio',
          'cancelada',
        }.contains(cat) ||
        tipo.startsWith('cita_') ||
        tipo.startsWith('adelanto_') ||
        tipo.startsWith('recordatorio_') ||
        ruta.contains('cita') ||
        ruta == 'calificar_atencion') {
      return _AccionTarjetaHistorial.irACita;
    }
    return _AccionTarjetaHistorial.ninguna;
  }

  void _ejecutarAccionTarjeta(NotificacionSistema item) {
    final navegador = Navigator.of(context);
    if (navegador.canPop()) {
      navegador.pop();
    }
    widget.alSeleccionarNotificacion?.call(item);
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final mostrarChipMensajes =
        _elementos.any(_esNotificacionMensaje) ||
        _categoriaActiva == FiltroCategoriaHistorialNotificacion.mensajes;

    return Scaffold(
      key: const Key('hojaHistorialNotificaciones'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        backgroundColor: paleta.colorSuperficie,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          key: const Key('botonRegresarHistorialNotificaciones'),
          tooltip: context.tr('Regresar', 'Back'),
          onPressed: () => Navigator.of(context).maybePop(),
          icon: Icon(Icons.arrow_back_rounded, color: paleta.colorTexto),
        ),
        title: Text(
          context.tr('Historial de notificaciones', 'Notification history'),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: paleta.colorTexto,
          ),
        ),
        actions: const <Widget>[],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: paleta.colorBorde),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: paleta.colorSuperficie,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _construirBarraBusqueda(paleta),
                const SizedBox(height: 10),
                _construirChipsCategorias(
                  paleta,
                  incluirMensajes: mostrarChipMensajes,
                ),
              ],
            ),
          ),
          Divider(height: 1, color: paleta.colorBorde),
          Expanded(child: _construirContenido(paleta)),
        ],
      ),
    );
  }

  Widget _construirBarraBusqueda(PaletaPsicobloom paleta) {
    return TextField(
      key: const Key('campoBuscarHistorialNotificaciones'),
      controller: _controladorBusqueda,
      onChanged: (valor) => setState(() => _textoBusqueda = valor),
      textInputAction: TextInputAction.search,
      style: TextStyle(fontSize: 13.5, color: paleta.colorTexto),
      decoration: InputDecoration(
        hintText: context.tr(
          'Buscar notificación...',
          'Search notification...',
        ),
        hintStyle: TextStyle(
          fontSize: 13.5,
          color: paleta.colorTextoSecundario,
        ),
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 20,
          color: paleta.colorTextoSecundario,
        ),
        suffixIcon: _textoBusqueda.isNotEmpty
            ? IconButton(
                key: const Key('botonLimpiarBusquedaHistorialNotificaciones'),
                tooltip: context.tr('Limpiar búsqueda', 'Clear search'),
                onPressed: () {
                  _controladorBusqueda.clear();
                  setState(() => _textoBusqueda = '');
                },
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: paleta.colorTextoSecundario,
                ),
              )
            : null,
        filled: true,
        fillColor: paleta.colorFondo,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: paleta.colorBorde),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: paleta.colorBorde),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: paleta.colorPrincipal, width: 1.4),
        ),
      ),
    );
  }

  Widget _construirChipsCategorias(
    PaletaPsicobloom paleta, {
    required bool incluirMensajes,
  }) {
    final opciones = <(Key, FiltroCategoriaHistorialNotificacion, String)>[
      (
        const Key('chipCategoriaHistorial_todas'),
        FiltroCategoriaHistorialNotificacion.todas,
        context.tr('Todas', 'All'),
      ),
      (
        const Key('chipCategoriaHistorial_citas'),
        FiltroCategoriaHistorialNotificacion.citas,
        context.tr('Citas', 'Appointments'),
      ),
      (
        const Key('chipCategoriaHistorial_adelantos'),
        FiltroCategoriaHistorialNotificacion.adelantos,
        context.tr('Adelantos', 'Deposits'),
      ),
      (
        const Key('chipCategoriaHistorial_canceladas'),
        FiltroCategoriaHistorialNotificacion.canceladas,
        context.tr('Canceladas', 'Cancelled'),
      ),
      (
        const Key('chipCategoriaHistorial_calificar'),
        FiltroCategoriaHistorialNotificacion.calificar,
        context.tr('Calificar', 'Rate'),
      ),
      if (incluirMensajes)
        (
          const Key('chipCategoriaHistorial_mensajes'),
          FiltroCategoriaHistorialNotificacion.mensajes,
          context.tr('Mensajes', 'Messages'),
        ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < opciones.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            _construirChipCategoria(
              paleta: paleta,
              clave: opciones[i].$1,
              filtro: opciones[i].$2,
              etiqueta: opciones[i].$3,
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirChipCategoria({
    required PaletaPsicobloom paleta,
    required Key clave,
    required FiltroCategoriaHistorialNotificacion filtro,
    required String etiqueta,
  }) {
    final activo = _categoriaActiva == filtro;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: clave,
        borderRadius: BorderRadius.circular(999),
        onTap: () => setState(() => _categoriaActiva = filtro),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: activo ? paleta.colorPrincipal : paleta.colorFondo,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: activo ? paleta.colorPrincipal : paleta.colorBorde,
            ),
          ),
          child: Text(
            etiqueta,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: activo ? paleta.colorSobrePrincipal : paleta.colorTexto,
            ),
          ),
        ),
      ),
    );
  }

  Widget _construirContenido(PaletaPsicobloom paleta) {
    if (_estaCargando && _elementos.isEmpty) {
      return Center(
        child: CircularProgressIndicator(color: paleta.colorPrincipal),
      );
    }

    if (_mensajeError != null && _elementos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _mensajeError!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: paleta.colorTextoSecundario,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('botonReintentarHistorialNotificaciones'),
                onPressed: () => unawaited(_cargarPagina(reiniciar: true)),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(context.tr('Reintentar', 'Retry')),
              ),
            ],
          ),
        ),
      );
    }

    if (_elementos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.history_rounded,
                size: 38,
                color: paleta.colorPrincipal,
              ),
              const SizedBox(height: 10),
              Text(
                context.tr(
                  'Aún no tienes notificaciones en tu historial',
                  'You have no notifications in your history yet',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: paleta.colorTexto,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final filtrados = _elementosFiltrados;
    if (filtrados.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 36,
                color: paleta.colorPrincipal,
              ),
              const SizedBox(height: 10),
              Text(
                context.tr(
                  'No encontramos notificaciones con ese filtro',
                  'No notifications match this filter',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: paleta.colorTexto,
                ),
              ),
              if (_hayMas) ...[
                const SizedBox(height: 16),
                _construirBotonCargarMas(paleta),
              ],
            ],
          ),
        ),
      );
    }

    final referenciaAhora = (widget.relojAhora ?? DateTime.now)();
    final enIngles = context.esIngles;
    final entradas = <_EntradaListaHistorial>[];
    String? ultimoEncabezado;

    for (final item in filtrados) {
      final encabezado = formatearEncabezadoFechaHistorialEcuador(
        item.creadoEn,
        referenciaActual: referenciaAhora,
        enIngles: enIngles,
      );
      if (encabezado != ultimoEncabezado) {
        entradas.add(_EntradaListaHistorial.encabezado(encabezado));
        ultimoEncabezado = encabezado;
      }
      entradas.add(_EntradaListaHistorial.notificacion(item));
    }

    return ListView.builder(
      key: const Key('listaHistorialNotificaciones'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: entradas.length + (_hayMas ? 1 : 0),
      itemBuilder: (context, indice) {
        if (indice >= entradas.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Center(child: _construirBotonCargarMas(paleta)),
          );
        }

        final entrada = entradas[indice];
        if (entrada.encabezado != null) {
          return Padding(
            padding: EdgeInsets.only(
              top: indice == 0 ? 2 : 12,
              bottom: 8,
              left: 2,
            ),
            child: Text(
              entrada.encabezado!,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: paleta.colorTextoSecundario,
              ),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _construirTarjetaHistorial(paleta, entrada.item!),
        );
      },
    );
  }

  Widget _construirBotonCargarMas(PaletaPsicobloom paleta) {
    return OutlinedButton.icon(
      key: const Key('botonCargarMasHistorialNotificaciones'),
      onPressed: _cargandoMas
          ? null
          : () => unawaited(_cargarPagina(reiniciar: false)),
      style: OutlinedButton.styleFrom(
        backgroundColor: paleta.colorSuperficie,
        minimumSize: const Size(190, 42),
        shape: const StadiumBorder(),
        side: BorderSide(color: paleta.colorBorde),
      ),
      icon: _cargandoMas
          ? SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: paleta.colorPrincipal,
              ),
            )
          : const Icon(Icons.expand_more_rounded, size: 18),
      label: Text(
        context.tr('Cargar más anteriores', 'Load older'),
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _construirTarjetaHistorial(
    PaletaPsicobloom paleta,
    NotificacionSistema item,
  ) {
    final estilo = EstiloCategoriaNotificacion.resolver(
      context,
      item.categoria,
      tipoEvento: item.tipoEvento,
    );
    final textoVisible = item.detalleCompleto.trim().isNotEmpty
        ? item.detalleCompleto.trim()
        : item.cuerpo.trim();
    final fechaTexto = formatearFechaHoraNotificacionEcuador(
      item.creadoEn,
      incluirAnio: true,
      textoRespaldo: context.tr('Reciente', 'Recent'),
    );
    final eliminadaDeBandeja = item.estaOculta;
    final accion = _resolverAccionHistorial(item);

    return Container(
      key: Key('itemHistorialNotificacion_${item.idEvento}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: paleta.colorBorde),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: estilo.colorFondo,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(estilo.icono, color: estilo.colorAcento, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.tituloCorto,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: paleta.colorTexto,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  textoVisible,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 12.8,
                    color: paleta.colorTextoSecundario,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            fechaTexto,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: paleta.colorTextoSecundario,
                            ),
                          ),
                          Container(
                            key: Key('estadoBandejaHistorial_${item.idEvento}'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: eliminadaDeBandeja
                                  ? paleta.colorFondo
                                  : paleta.colorFondoExito,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: eliminadaDeBandeja
                                    ? paleta.colorBorde
                                    : paleta.colorExito.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              eliminadaDeBandeja
                                  ? context.tr(
                                      'Eliminada de bandeja',
                                      'Removed from tray',
                                    )
                                  : context.tr('En bandeja', 'In tray'),
                              style: TextStyle(
                                fontSize: 10.8,
                                fontWeight: FontWeight.w700,
                                color: eliminadaDeBandeja
                                    ? paleta.colorTextoSecundario
                                    : paleta.colorExito,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (accion != _AccionTarjetaHistorial.ninguna) ...[
                      const SizedBox(width: 8),
                      _construirBotonAccionDirecta(paleta, item, accion),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirBotonAccionDirecta(
    PaletaPsicobloom paleta,
    NotificacionSistema item,
    _AccionTarjetaHistorial accion,
  ) {
    final clave = Key('accionHistorialNotificacion_${item.idEvento}');

    if (accion == _AccionTarjetaHistorial.calificar) {
      return InkWell(
        key: clave,
        borderRadius: BorderRadius.circular(999),
        onTap: () => _ejecutarAccionTarjeta(item),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF9C3),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0xFFFACC15)),
          ),
          child: Text(
            context.tr('★ Calificar →', '★ Rate →'),
            style: const TextStyle(
              fontSize: 11.8,
              fontWeight: FontWeight.w700,
              color: Color(0xFF854D0E),
            ),
          ),
        ),
      );
    }

    final textoAccion = switch (accion) {
      _AccionTarjetaHistorial.abrirMensaje => context.tr(
        'Abrir mensaje →',
        'Open message →',
      ),
      _AccionTarjetaHistorial.verReporte => context.tr(
        'Ver reporte →',
        'View report →',
      ),
      _ => context.tr('Ir a la cita →', 'Go to appointment →'),
    };

    return InkWell(
      key: clave,
      borderRadius: BorderRadius.circular(8),
      onTap: () => _ejecutarAccionTarjeta(item),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: Text(
          textoAccion,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: paleta.colorPrincipal,
          ),
        ),
      ),
    );
  }
}

class _EntradaListaHistorial {
  const _EntradaListaHistorial.encabezado(this.encabezado) : item = null;
  const _EntradaListaHistorial.notificacion(this.item) : encabezado = null;

  final String? encabezado;
  final NotificacionSistema? item;
}
