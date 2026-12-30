import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/modulos/administrador/controladores/controlador_reportes_soporte_admin.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/controladores/controlador_soporte_usuario.dart';
import 'package:boom/nucleo/modelos/reporte_soporte.dart';
import 'package:boom/nucleo/servicios/servicio_soporte_reportes.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Bandeja administrativa de Reportes y soporte (Etapa 6.1).
class PantallaReportesSoporteAdmin extends StatefulWidget {
  const PantallaReportesSoporteAdmin({
    super.key,
    this.servicio = const ServicioSoporteReportes(),
    this.idReporteInicial,
  });

  final ServicioSoporteReportes servicio;
  final String? idReporteInicial;

  @override
  State<PantallaReportesSoporteAdmin> createState() =>
      _PantallaReportesSoporteAdminState();
}

class _PantallaReportesSoporteAdminState
    extends State<PantallaReportesSoporteAdmin> {
  late final ControladorReportesSoporteAdmin _controlador;

  @override
  void initState() {
    super.initState();
    _controlador = ControladorReportesSoporteAdmin(servicio: widget.servicio)
      ..addListener(_actualizar);
    unawaited(_inicializar());
  }

  Future<void> _inicializar() async {
    await _controlador.cargarReportes(reiniciar: true);
    await _controlador.refrescarContadorPendientes();
    final idInicial = widget.idReporteInicial?.trim() ?? '';
    if (idInicial.isNotEmpty && mounted) {
      final reporte = await _controlador.obtenerReportePorId(idInicial);
      if (reporte != null && mounted) {
        await _abrirDetalle(reporte);
      } else if (mounted) {
        AvisoTemporalBloom.mostrarError(
          context,
          clave: const Key('avisoReporteNoEncontradoAdmin'),
          mensaje: 'No se encontró el reporte solicitado.',
        );
      }
    }
  }

  void _actualizar() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controlador.removeListener(_actualizar);
    _controlador.dispose();
    super.dispose();
  }

  Future<void> _abrirDetalle(ReporteSoporte reporte) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _PantallaDetalleReporteAdmin(
          reporteInicial: reporte,
          controlador: _controlador,
        ),
      ),
    );
    if (!mounted) return;
    unawaited(_controlador.cargarReportes(reiniciar: true, silencioso: true));
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final pendientes = _controlador.pendientesTotal;

    return Scaffold(
      key: const Key('pantallaReportesSoporteAdmin'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        backgroundColor: paleta.colorSuperficie,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          key: const Key('botonRegresarReportesAdmin'),
          tooltip: 'Regresar',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: Icon(Icons.arrow_back_rounded, color: paleta.colorTexto),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                'Reportes y soporte',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 18.5,
                  fontWeight: FontWeight.w800,
                  color: paleta.colorTexto,
                ),
              ),
            ),
            if (pendientes > 0) ...[
              const SizedBox(width: 8),
              Container(
                key: const Key('contadorPendientesReportesAdmin'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: paleta.colorPrincipal,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  pendientes > 99 ? '99+' : '$pendientes',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: paleta.colorSobrePrincipal,
                  ),
                ),
              ),
            ],
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: paleta.colorBorde),
        ),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: paleta.colorSuperficie,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chipFiltro(
                    paleta,
                    const Key('filtroReportesAdmin_todos'),
                    FiltroEstadoSoporte.todos,
                    'Todos',
                  ),
                  const SizedBox(width: 8),
                  _chipFiltro(
                    paleta,
                    const Key('filtroReportesAdmin_pendientes'),
                    FiltroEstadoSoporte.pendientes,
                    pendientes > 0 ? 'Pendientes ($pendientes)' : 'Pendientes',
                  ),
                  const SizedBox(width: 8),
                  _chipFiltro(
                    paleta,
                    const Key('filtroReportesAdmin_resueltos'),
                    FiltroEstadoSoporte.resueltos,
                    'Resueltos',
                  ),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: paleta.colorBorde),
          Expanded(
            child: ContenedorRecargaBloom(
              alRecargar: () async {
                await _controlador.cargarReportes(reiniciar: true);
                await _controlador.refrescarContadorPendientes();
              },
              child: _construirLista(paleta),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chipFiltro(
    PaletaPsicobloom paleta,
    Key clave,
    FiltroEstadoSoporte filtro,
    String etiqueta,
  ) {
    final activo = _controlador.filtroActivo == filtro;
    return InkWell(
      key: clave,
      borderRadius: BorderRadius.circular(999),
      onTap: () => unawaited(_controlador.cambiarFiltro(filtro)),
      child: Container(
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
    );
  }

  Widget _construirLista(PaletaPsicobloom paleta) {
    if (_controlador.estaCargando && _controlador.reportes.isEmpty) {
      return Center(
        child: CircularProgressIndicator(color: paleta.colorPrincipal),
      );
    }
    if (_controlador.mensajeErrorCarga != null &&
        _controlador.reportes.isEmpty) {
      return ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 40),
          Text(
            _controlador.mensajeErrorCarga!,
            textAlign: TextAlign.center,
            style: TextStyle(color: paleta.colorTextoSecundario),
          ),
          const SizedBox(height: 12),
          Center(
            child: OutlinedButton.icon(
              onPressed: () =>
                  unawaited(_controlador.cargarReportes(reiniciar: true)),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Reintentar'),
            ),
          ),
        ],
      );
    }

    final lista = _controlador.reportes;
    if (lista.isEmpty) {
      return ListView(
        physics: ContenedorRecargaBloom.fisicaDesplazamiento,
        padding: const EdgeInsets.all(28),
        children: [
          const SizedBox(height: 52),
          Icon(Icons.inbox_outlined, size: 40, color: paleta.colorPrincipal),
          const SizedBox(height: 10),
          Text(
            'No hay reportes en esta sección',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: paleta.colorTexto,
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      key: const Key('listaReportesSoporteAdmin'),
      physics: ContenedorRecargaBloom.fisicaDesplazamiento,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: lista.length + (_controlador.hayMas ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, indice) {
        if (indice >= lista.length) {
          return Center(
            child: OutlinedButton.icon(
              key: const Key('botonCargarMasReportesAdmin'),
              onPressed: _controlador.cargandoMas
                  ? null
                  : () => unawaited(_controlador.cargarMas()),
              icon: const Icon(Icons.expand_more_rounded, size: 18),
              label: const Text('Cargar más'),
            ),
          );
        }
        return _construirTarjetaReporte(paleta, lista[indice]);
      },
    );
  }

  Widget _construirTarjetaReporte(
    PaletaPsicobloom paleta,
    ReporteSoporte item,
  ) {
    final resuelto = item.estaResuelto;
    final nombre = item.nombreUsuario?.trim().isNotEmpty == true
        ? item.nombreUsuario!.trim()
        : 'Usuario PsicoBloom';
    final fechaTexto = formatearFechaCortaSoporteEcuador(item.creadoEn);

    return Container(
      key: Key('tarjetaReporteAdmin_${item.idReporte}'),
      padding: const EdgeInsets.all(15),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: resuelto
                      ? paleta.colorFondoExito
                      : paleta.colorLavanda,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.inbox_outlined,
                  size: 19,
                  color: resuelto ? paleta.colorExito : paleta.colorPrincipal,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: resuelto
                      ? paleta.colorFondoExito
                      : paleta.colorFondoAdvertencia,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  item.etiquetaEstado,
                  style: TextStyle(
                    fontSize: 11.2,
                    fontWeight: FontWeight.w700,
                    color: resuelto
                        ? paleta.colorExito
                        : paleta.colorAdvertencia,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            item.asunto,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'De: $nombre • ${item.etiquetaRol}',
            style: TextStyle(
              fontSize: 12.6,
              fontWeight: FontWeight.w600,
              color: paleta.colorTextoSecundario,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            item.etiquetaTipo,
            style: TextStyle(
              fontSize: 12,
              color: paleta.colorPrincipalOscuro,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            item.descripcion,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.6,
              color: paleta.colorTextoSecundario,
              height: 1.32,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  fechaTexto,
                  style: TextStyle(
                    fontSize: 11.8,
                    color: paleta.colorTextoSecundario,
                  ),
                ),
              ),
              OutlinedButton(
                key: Key('botonVerReporteAdmin_${item.idReporte}'),
                onPressed: () => unawaited(_abrirDetalle(item)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: paleta.colorPrincipalOscuro,
                  side: BorderSide(color: paleta.colorPrincipal),
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: const StadiumBorder(),
                ),
                child: const Text(
                  'Ver reporte',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PantallaDetalleReporteAdmin extends StatefulWidget {
  const _PantallaDetalleReporteAdmin({
    required this.reporteInicial,
    required this.controlador,
  });

  final ReporteSoporte reporteInicial;
  final ControladorReportesSoporteAdmin controlador;

  @override
  State<_PantallaDetalleReporteAdmin> createState() =>
      _PantallaDetalleReporteAdminState();
}

class _PantallaDetalleReporteAdminState
    extends State<_PantallaDetalleReporteAdmin> {
  late ReporteSoporte _reporte;
  String? _urlEvidenciaTemporal;
  bool _cargandoEvidencia = false;
  bool _errorEvidencia = false;

  @override
  void initState() {
    super.initState();
    _reporte = widget.reporteInicial;
    if (_reporte.tieneEvidencia) {
      unawaited(_cargarUrlEvidencia());
    }
  }

  Future<void> _cargarUrlEvidencia() async {
    final ruta = _reporte.evidenciaRuta;
    if (ruta == null || ruta.isEmpty) return;
    setState(() {
      _cargandoEvidencia = true;
      _errorEvidencia = false;
    });
    try {
      final url = await widget.controlador.servicio.obtenerUrlTemporalEvidencia(
        ruta,
      );
      if (!mounted) return;
      setState(() {
        _urlEvidenciaTemporal = url;
        _errorEvidencia = url == null || url.trim().isEmpty;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorEvidencia = true);
    } finally {
      if (mounted) {
        setState(() => _cargandoEvidencia = false);
      }
    }
  }

  Future<void> _abrirDialogoResolver() async {
    final respuestaIngresada = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _DialogoRespuestaAdminReporte(),
    );

    if (respuestaIngresada == null || !mounted) return;

    final confirmado = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (contextoDialogo) {
        final paleta = contextoDialogo.paleta;
        return AlertDialog(
          key: const Key('dialogoConfirmarResolucionReporte'),
          backgroundColor: paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('¿Confirmar resolución?'),
          content: const Text(
            'Una vez resuelto, el reporte quedará en modo solo lectura y el usuario será notificado.',
          ),
          actions: [
            TextButton(
              key: const Key('botonCancelarResolucionReporte'),
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              key: const Key('botonConfirmarResolucionReporte'),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              child: const Text('Confirmar y resolver'),
            ),
          ],
        );
      },
    );

    if (confirmado != true || !mounted) return;

    final ok = await widget.controlador.resolverReporte(
      idReporte: _reporte.idReporte,
      respuestaAdmin: respuestaIngresada,
    );
    if (!mounted) return;

    if (ok) {
      final actualizado = await widget.controlador.obtenerReportePorId(
        _reporte.idReporte,
      );
      if (mounted) {
        setState(() {
          _reporte =
              actualizado ??
              _reporte.copiarCon(
                estado: 'resuelto',
                respuestaAdmin: respuestaIngresada,
                resueltoEn: DateTime.now().toUtc(),
              );
        });
        AvisoTemporalBloom.mostrarExito(
          context,
          clave: const Key('avisoReporteResueltoAdmin'),
          mensaje: 'Reporte resuelto correctamente.',
        );
      }
    } else {
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje:
            widget.controlador.mensajeErrorAccion ??
            'No se pudo resolver el reporte.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final r = _reporte;

    return Scaffold(
      key: const Key('pantallaDetalleReporteAdmin'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        backgroundColor: paleta.colorSuperficie,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text('Detalle del reporte'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: paleta.colorSuperficie,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: paleta.colorBorde),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        r.asunto,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: paleta.colorTexto,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: r.estaResuelto
                            ? paleta.colorFondoExito
                            : paleta.colorFondoAdvertencia,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        r.etiquetaEstado,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: r.estaResuelto
                              ? paleta.colorExito
                              : paleta.colorAdvertencia,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Usuario: ${r.nombreUsuario ?? 'Usuario PsicoBloom'} (${r.etiquetaRol})',
                  style: TextStyle(
                    fontSize: 13.2,
                    fontWeight: FontWeight.w700,
                    color: paleta.colorTexto,
                  ),
                ),
                if (r.correoUsuario?.trim().isNotEmpty ?? false) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Correo: ${r.correoUsuario!.trim()}',
                    key: const Key('textoCorreoUsuarioDetalleReporteAdmin'),
                    style: TextStyle(
                      fontSize: 12.8,
                      color: paleta.colorTextoSecundario,
                    ),
                  ),
                ],
                const SizedBox(height: 3),
                Text(
                  'Tipo: ${r.etiquetaTipo}',
                  style: TextStyle(
                    fontSize: 12.8,
                    color: paleta.colorPrincipalOscuro,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Creado: ${formatearFechaHoraSoporteEcuador(r.creadoEn)}',
                  style: TextStyle(
                    fontSize: 12.4,
                    color: paleta.colorTextoSecundario,
                  ),
                ),
                if (r.tieneCitaRelacionada) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Cita relacionada: ${r.idCita}',
                    key: const Key('textoCitaRelacionadaReporteAdmin'),
                    style: TextStyle(
                      fontSize: 12.4,
                      color: paleta.colorTextoSecundario,
                    ),
                  ),
                ],
                const Divider(height: 22),
                Text(
                  r.descripcion,
                  style: TextStyle(
                    fontSize: 13.8,
                    color: paleta.colorTexto,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          if (r.tieneEvidencia) ...[
            const SizedBox(height: 14),
            Container(
              key: const Key('tarjetaEvidenciaReporteAdmin'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: paleta.colorSuperficie,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: paleta.colorBorde),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Evidencia adjunta',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: paleta.colorTexto,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_cargandoEvidencia)
                    const Center(child: CircularProgressIndicator())
                  else if (_errorEvidencia || _urlEvidenciaTemporal == null)
                    TextButton.icon(
                      onPressed: () => unawaited(_cargarUrlEvidencia()),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Reintentar carga de evidencia'),
                    )
                  else
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        _urlEvidenciaTemporal!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) =>
                            const Text('No se pudo cargar la imagen firmada.'),
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (r.estaResuelto) ...[
            const SizedBox(height: 14),
            Container(
              key: const Key('tarjetaSoloLecturaReporteResueltoAdmin'),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: paleta.colorFondoExito,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: paleta.colorExito.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reporte resuelto (solo lectura)',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: paleta.colorExito,
                    ),
                  ),
                  if (r.resueltoEn != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Fecha de resolución: ${formatearFechaHoraSoporteEcuador(r.resueltoEn)}',
                      style: TextStyle(
                        fontSize: 11.8,
                        color: paleta.colorTextoSecundario,
                      ),
                    ),
                  ],
                  if (r.tieneRespuestaAdmin) ...[
                    const SizedBox(height: 8),
                    Text(
                      r.respuestaAdmin!,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: paleta.colorTexto,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 20),
            ElevatedButton.icon(
              key: const Key('botonResolverReporteAdmin'),
              onPressed: widget.controlador.resolviendo
                  ? null
                  : () => unawaited(_abrirDialogoResolver()),
              style: ElevatedButton.styleFrom(
                backgroundColor: paleta.colorPrincipal,
                foregroundColor: paleta.colorSobrePrincipal,
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.check_circle_outline_rounded, size: 19),
              label: const Text(
                'Resolver reporte',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DialogoRespuestaAdminReporte extends StatefulWidget {
  const _DialogoRespuestaAdminReporte();

  @override
  State<_DialogoRespuestaAdminReporte> createState() =>
      _DialogoRespuestaAdminReporteState();
}

class _DialogoRespuestaAdminReporteState
    extends State<_DialogoRespuestaAdminReporte> {
  final TextEditingController _controladorRespuesta = TextEditingController();
  String? _errorLocal;

  @override
  void dispose() {
    _controladorRespuesta.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return AlertDialog(
      key: const Key('dialogoIngresarRespuestaAdminReporte'),
      backgroundColor: paleta.colorSuperficie,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Resolver reporte'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Escribe la respuesta que verá el usuario en Mis reportes (5 a 2000 caracteres).',
              style: TextStyle(
                fontSize: 13,
                color: paleta.colorTextoSecundario,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('campoRespuestaAdminReporte'),
              controller: _controladorRespuesta,
              minLines: 3,
              maxLines: 6,
              maxLength: ReglasReporteSoporte.respuestaAdminMaxima,
              decoration: InputDecoration(
                hintText: 'Respuesta administrativa...',
                errorText: _errorLocal,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          key: const Key('botonContinuarResolverReporte'),
          onPressed: () {
            final limpio = _controladorRespuesta.text.trim();
            if (limpio.length < ReglasReporteSoporte.respuestaAdminMinima) {
              setState(() {
                _errorLocal =
                    'La respuesta debe tener entre 5 y 2000 caracteres.';
              });
              return;
            }
            Navigator.of(context).pop(limpio);
          },
          child: const Text('Continuar'),
        ),
      ],
    );
  }
}
