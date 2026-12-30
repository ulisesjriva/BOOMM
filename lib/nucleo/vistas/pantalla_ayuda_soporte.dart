import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/controladores/controlador_soporte_usuario.dart';
import 'package:boom/nucleo/modelos/reporte_soporte.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_soporte_reportes.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla compartida de Ayuda y soporte para Paciente y Profesional.
/// Incluye formulario para registrar reportes con evidencia opcional, lista de
/// Mis reportes con filtros y correo institucional de contacto desde Supabase.
class PantallaAyudaSoporte extends StatefulWidget {
  const PantallaAyudaSoporte({
    super.key,
    this.servicio = const ServicioSoporteReportes(),
    this.citasOpcionales = const <CitaOpcionalSoporte>[],
    this.correoUsuario,
    this.pestanaInicial = 0,
    this.idReporteInicial,
  });

  final ServicioSoporteReportes servicio;
  final List<CitaOpcionalSoporte> citasOpcionales;
  final String? correoUsuario;
  final int pestanaInicial;
  final String? idReporteInicial;

  @override
  State<PantallaAyudaSoporte> createState() => _PantallaAyudaSoporteState();
}

class _PantallaAyudaSoporteState extends State<PantallaAyudaSoporte> {
  late final ControladorSoporteUsuario _controlador;
  final TextEditingController _controladorAsunto = TextEditingController();
  final TextEditingController _controladorDescripcion = TextEditingController();
  late int _indiceSeccion;

  TipoInconvenienteSoporte _tipoSeleccionado = TipoInconvenienteSoporte.cita;
  String? _idCitaSeleccionada;
  ArchivoComprobanteSeleccionado? _evidenciaSeleccionada;
  String? _errorFormulario;

  @override
  void initState() {
    super.initState();
    _indiceSeccion = widget.idReporteInicial != null
        ? 1
        : widget.pestanaInicial.clamp(0, 1);
    _controlador = ControladorSoporteUsuario(servicio: widget.servicio)
      ..addListener(_actualizar);
    unawaited(_inicializar());
  }

  Future<void> _inicializar() async {
    await _controlador.cargarInicial();
    final idInicial = widget.idReporteInicial?.trim() ?? '';
    if (idInicial.isNotEmpty && mounted) {
      final reporte = await _controlador.obtenerReportePorId(idInicial);
      if (reporte != null && mounted) {
        await _abrirDetalleReporte(reporte);
      } else if (mounted) {
        AvisoTemporalBloom.mostrarError(
          context,
          clave: const Key('avisoReporteNoEncontradoUsuario'),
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
    _controladorAsunto.dispose();
    _controladorDescripcion.dispose();
    super.dispose();
  }

  Future<void> _seleccionarEvidencia({bool paraReintento = false}) async {
    if (_controlador.enviando) return;
    setState(() => _errorFormulario = null);
    try {
      final archivo = await widget.servicio.seleccionarImagenEvidencia();
      if (archivo == null || !mounted) return;
      setState(() => _evidenciaSeleccionada = archivo);
      if (paraReintento) {
        final idPendiente = _controlador.idReportePendienteEvidencia;
        if (idPendiente != null) {
          await _reintentarEvidenciaPendiente(idPendiente);
        }
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorFormulario = ServicioSoporteReportes.explicarError(error);
      });
    }
  }

  Future<bool> _confirmarEnvioReporte() async {
    final confirmado = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (contextoDialogo) {
        final paleta = contextoDialogo.paleta;
        return AlertDialog(
          key: const Key('dialogoConfirmarEnvioReporte'),
          backgroundColor: paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: paleta.colorLavanda,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.support_agent_rounded,
                  size: 19,
                  color: paleta.colorPrincipal,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '¿Enviar reporte a soporte?',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'El reporte quedará registrado en PsicoBloom y se notificará al administrador para su revisión.',
            style: TextStyle(
              fontSize: 13.6,
              color: paleta.colorTextoSecundario,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              key: const Key('botonCancelarEnvioReporte'),
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              key: const Key('botonConfirmarEnvioReporte'),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: paleta.colorPrincipal,
                foregroundColor: paleta.colorSobrePrincipal,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Confirmar y enviar'),
            ),
          ],
        );
      },
    );
    return confirmado == true;
  }

  Future<void> _enviarReporte() async {
    if (_controlador.enviando) return;
    final asunto = _controladorAsunto.text.trim();
    final descripcion = _controladorDescripcion.text.trim();

    if (asunto.length < ReglasReporteSoporte.asuntoMinimo ||
        asunto.length > ReglasReporteSoporte.asuntoMaximo) {
      setState(() {
        _errorFormulario = 'El asunto debe tener entre 5 y 140 caracteres.';
      });
      return;
    }
    if (descripcion.length < ReglasReporteSoporte.descripcionMinima ||
        descripcion.length > ReglasReporteSoporte.descripcionMaxima) {
      setState(() {
        _errorFormulario =
            'La descripción debe tener entre 10 y 3000 caracteres.';
      });
      return;
    }
    setState(() => _errorFormulario = null);

    final confirmado = await _confirmarEnvioReporte();
    if (!confirmado || !mounted) return;

    final resultado = await _controlador.enviarReporte(
      asunto: asunto,
      tipoInconveniente: _tipoSeleccionado.valor,
      descripcion: descripcion,
      idCita: _idCitaSeleccionada,
      evidencia: _evidenciaSeleccionada,
    );
    if (!mounted) return;

    if (resultado.exitosoCompleto) {
      _controladorAsunto.clear();
      _controladorDescripcion.clear();
      setState(() {
        _idCitaSeleccionada = null;
        _evidenciaSeleccionada = null;
        _errorFormulario = null;
        _indiceSeccion = 1;
      });
      AvisoTemporalBloom.mostrarExito(
        context,
        clave: const Key('avisoReporteEnviadoExito'),
        mensaje: 'Tu reporte fue enviado correctamente. Podrás consultar la respuesta en Mis reportes',
      );
    } else if (resultado.reporteCreado && resultado.evidenciaPendiente) {
      setState(() {
        _errorFormulario = resultado.mensajeError ?? 'Tu reporte ya fue creado, pero la evidencia no pudo adjuntarse. Puedes reintentar solo la evidencia sin duplicar el reporte.';
      });
    } else {
      setState(() {
        _errorFormulario =
            resultado.mensajeError ??
            'No se pudo enviar tu reporte. Inténtalo nuevamente.';
      });
    }
  }

  Future<void> _reintentarEvidenciaPendiente(String idReporte) async {
    if (_controlador.enviando) return;
    setState(() => _errorFormulario = null);
    final ok = await _controlador.reintentarAdjuntarEvidencia(
      idReporte: idReporte,
      archivo: _evidenciaSeleccionada,
    );
    if (!mounted) return;
    if (ok) {
      _controladorAsunto.clear();
      _controladorDescripcion.clear();
      setState(() {
        _idCitaSeleccionada = null;
        _evidenciaSeleccionada = null;
        _errorFormulario = null;
        _indiceSeccion = 1;
      });
      AvisoTemporalBloom.mostrarExito(
        context,
        clave: const Key('avisoReporteEnviadoExito'),
        mensaje: 'Tu reporte fue enviado correctamente. Podrás consultar la respuesta en Mis reportes',
      );
    } else {
      setState(() {
        _errorFormulario =
            _controlador.mensajeErrorOperacion ??
            'No se pudo adjuntar la evidencia. Inténtalo nuevamente.';
      });
    }
  }

  Future<void> _abrirDetalleReporte(ReporteSoporte reporte) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _PantallaDetalleReporteUsuario(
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

    return Scaffold(
      key: const Key('pantallaAyudaSoporte'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        backgroundColor: paleta.colorSuperficie,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          key: const Key('botonRegresarAyudaSoporte'),
          tooltip: 'Regresar',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: Icon(Icons.arrow_back_rounded, color: paleta.colorTexto),
        ),
        title: Text(
          'Ayuda y soporte',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: paleta.colorTexto,
          ),
        ),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Icon(Icons.support_agent_rounded),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: paleta.colorBorde),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: paleta.colorSuperficie,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: _construirSelectorSeccion(paleta),
          ),
          Divider(height: 1, color: paleta.colorBorde),
          Expanded(
            child: _indiceSeccion == 0
                ? _construirFormularioReporte(paleta)
                : _construirSeccionMisReportes(paleta),
          ),
        ],
      ),
    );
  }

  Widget _construirSelectorSeccion(PaletaPsicobloom paleta) {
    Widget tab(Key clave, int indice, String etiqueta) {
      final activa = _indiceSeccion == indice;
      return Expanded(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: clave,
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _indiceSeccion = indice),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: activa ? paleta.colorPrincipal : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: Text(
                etiqueta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.8,
                  fontWeight: FontWeight.w700,
                  color: activa
                      ? paleta.colorSobrePrincipal
                      : paleta.colorTexto,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: paleta.colorLavanda.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          tab(const Key('tabSoporteReportar'), 0, 'Reportar inconveniente'),
          tab(const Key('tabSoporteMisReportes'), 1, 'Mis reportes'),
        ],
      ),
    );
  }

  Widget _construirFormularioReporte(PaletaPsicobloom paleta) {
    final correoContacto = _controlador.correoContacto;
    final idPendiente = _controlador.idReportePendienteEvidencia;
    final tieneEvidenciaPendiente =
        idPendiente != null && idPendiente.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      children: [
        Container(
          key: const Key('bannerContactoSoporte'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: paleta.colorLavanda.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: paleta.colorPrincipal.withValues(alpha: 0.22),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.support_agent_rounded,
                size: 21,
                color: paleta.colorPrincipalOscuro,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tu reporte se registra directamente en PsicoBloom y notifica al administrador para su revisión.',
                      style: TextStyle(
                        fontSize: 12.6,
                        color: paleta.colorTexto,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Correo de contacto: $correoContacto',
                      key: const Key('textoCorreoContactoSoporte'),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: paleta.colorPrincipalOscuro,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (_errorFormulario != null) ...[
          const SizedBox(height: 12),
          Container(
            key: const Key('bannerErrorFormularioSoporte'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: paleta.colorFondoError,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: paleta.colorError.withValues(alpha: 0.3),
              ),
            ),
            child: Text(
              _errorFormulario!,
              style: TextStyle(
                fontSize: 12.6,
                fontWeight: FontWeight.w600,
                color: paleta.colorError,
              ),
            ),
          ),
        ],
        if (tieneEvidenciaPendiente) ...[
          const SizedBox(height: 12),
          Container(
            key: const Key('bannerReintentoEvidenciaSoporte'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: paleta.colorFondoAdvertencia,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: paleta.colorAdvertencia.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'El reporte ya fue registrado en el sistema. Reintenta únicamente la evidencia para no duplicarlo.',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: paleta.colorTexto,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ElevatedButton.icon(
                      key: const Key('botonReintentarEvidenciaSoporte'),
                      onPressed: _controlador.enviando
                          ? null
                          : () => unawaited(
                              _reintentarEvidenciaPendiente(idPendiente),
                            ),
                      icon: const Icon(Icons.upload_rounded, size: 17),
                      label: const Text('Reintentar evidencia'),
                    ),
                    TextButton(
                      onPressed: _controlador.enviando
                          ? null
                          : () {
                              _controlador.reiniciarBorradorEnvio();
                              _controladorAsunto.clear();
                              _controladorDescripcion.clear();
                              setState(() {
                                _evidenciaSeleccionada = null;
                                _errorFormulario = null;
                                _indiceSeccion = 1;
                              });
                            },
                      child: const Text('Ir a Mis reportes'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        if ((widget.correoUsuario?.trim().isNotEmpty ?? false)) ...[
          const SizedBox(height: 14),
          _construirEtiquetaCampo(paleta, 'De (Tu correo)'),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: paleta.colorSuperficieElevada,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: paleta.colorBorde),
            ),
            child: Text(
              widget.correoUsuario!.trim(),
              style: TextStyle(
                fontSize: 13.5,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        _construirEtiquetaCampo(paleta, 'Asunto del reporte'),
        TextField(
          key: const Key('campoAsuntoSoporte'),
          controller: _controladorAsunto,
          enabled: !_controlador.enviando && !tieneEvidenciaPendiente,
          maxLength: ReglasReporteSoporte.asuntoMaximo,
          decoration: InputDecoration(
            hintText: 'Ej. Problema con comprobante de adelanto',
            filled: true,
            fillColor: paleta.colorSuperficie,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: paleta.colorBorde),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: paleta.colorBorde),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _construirEtiquetaCampo(paleta, 'Tipo de inconveniente'),
        DropdownButtonFormField<TipoInconvenienteSoporte>(
          key: const Key('selectorTipoInconvenienteSoporte'),
          initialValue: _tipoSeleccionado,
          isExpanded: true,
          decoration: InputDecoration(
            filled: true,
            fillColor: paleta.colorSuperficie,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: paleta.colorBorde),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: paleta.colorBorde),
            ),
          ),
          items: TipoInconvenienteSoporte.opciones
              .map(
                (tipo) => DropdownMenuItem<TipoInconvenienteSoporte>(
                  value: tipo,
                  child: Text(tipo.etiqueta, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(growable: false),
          onChanged: (_controlador.enviando || tieneEvidenciaPendiente)
              ? null
              : (valor) {
                  if (valor != null) {
                    setState(() => _tipoSeleccionado = valor);
                  }
                },
        ),
        if (widget.citasOpcionales.isNotEmpty) ...[
          const SizedBox(height: 14),
          _construirEtiquetaCampo(paleta, 'Cita relacionada (opcional)'),
          DropdownButtonFormField<String?>(
            key: const Key('selectorCitaRelacionadaSoporte'),
            initialValue: _idCitaSeleccionada,
            isExpanded: true,
            decoration: InputDecoration(
              filled: true,
              fillColor: paleta.colorSuperficie,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: paleta.colorBorde),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: paleta.colorBorde),
              ),
            ),
            items: <DropdownMenuItem<String?>>[
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('Sin cita específica'),
              ),
              ...widget.citasOpcionales.map(
                (cita) => DropdownMenuItem<String?>(
                  value: cita.idCita,
                  child: Text(cita.etiqueta, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
            onChanged: (_controlador.enviando || tieneEvidenciaPendiente)
                ? null
                : (valor) => setState(() => _idCitaSeleccionada = valor),
          ),
        ],
        const SizedBox(height: 14),
        _construirEtiquetaCampo(paleta, 'Describe brevemente tu inconveniente'),
        TextField(
          key: const Key('campoDescripcionSoporte'),
          controller: _controladorDescripcion,
          enabled: !_controlador.enviando && !tieneEvidenciaPendiente,
          minLines: 4,
          maxLines: 6,
          maxLength: ReglasReporteSoporte.descripcionMaxima,
          decoration: InputDecoration(
            hintText: 'Cuéntanos qué ocurrió para poder ayudarte (mínimo 10 caracteres)...',
            filled: true,
            fillColor: paleta.colorSuperficie,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: paleta.colorBorde),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: paleta.colorBorde),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _construirEtiquetaCampo(paleta, 'Adjuntar evidencia (opcional)'),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: paleta.colorSuperficie,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _evidenciaSeleccionada != null
                  ? paleta.colorPrincipal
                  : paleta.colorBorde,
            ),
          ),
          child: Row(
            children: [
              Icon(
                _evidenciaSeleccionada != null
                    ? Icons.image_outlined
                    : Icons.attach_file_rounded,
                color: paleta.colorPrincipal,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _evidenciaSeleccionada != null
                          ? 'Imagen seleccionada (.${_evidenciaSeleccionada!.extensionArchivo})'
                          : 'Adjuntar captura de pantalla o comprobante (Opcional)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: paleta.colorTexto,
                      ),
                    ),
                    Text(
                      'PNG o JPEG (máx. 5 MiB)',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: paleta.colorTextoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              if (_evidenciaSeleccionada != null)
                IconButton(
                  tooltip: 'Quitar imagen',
                  onPressed: _controlador.enviando
                      ? null
                      : () => setState(() => _evidenciaSeleccionada = null),
                  icon: Icon(Icons.close_rounded, color: paleta.colorError),
                )
              else
                TextButton(
                  key: const Key('botonSeleccionarEvidenciaSoporte'),
                  onPressed: _controlador.enviando
                      ? null
                      : () => unawaited(_seleccionarEvidencia()),
                  child: const Text('Elegir'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          key: const Key('botonEnviarReporteSoporte'),
          onPressed: (_controlador.enviando || tieneEvidenciaPendiente)
              ? null
              : () => unawaited(_enviarReporte()),
          style: ElevatedButton.styleFrom(
            backgroundColor: paleta.colorPrincipal,
            foregroundColor: paleta.colorSobrePrincipal,
            minimumSize: const Size(double.infinity, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: _controlador.enviando
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: paleta.colorSobrePrincipal,
                  ),
                )
              : const Icon(Icons.send_rounded, size: 19),
          label: Text(
            _controlador.enviando ? 'Enviando reporte...' : 'Enviar reporte',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _construirEtiquetaCampo(PaletaPsicobloom paleta, String texto) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: paleta.colorTexto,
        ),
      ),
    );
  }

  Widget _construirSeccionMisReportes(PaletaPsicobloom paleta) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              _chipFiltro(
                paleta,
                const Key('filtroMisReportes_todos'),
                FiltroEstadoSoporte.todos,
                'Todos',
              ),
              const SizedBox(width: 8),
              _chipFiltro(
                paleta,
                const Key('filtroMisReportes_pendientes'),
                FiltroEstadoSoporte.pendientes,
                'Pendientes',
              ),
              const SizedBox(width: 8),
              _chipFiltro(
                paleta,
                const Key('filtroMisReportes_resueltos'),
                FiltroEstadoSoporte.resueltos,
                'Resueltos',
              ),
            ],
          ),
        ),
        Expanded(
          child: ContenedorRecargaBloom(
            alRecargar: () => _controlador.cargarReportes(reiniciar: true),
            child: _construirListaMisReportes(paleta),
          ),
        ),
      ],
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
          color: activo ? paleta.colorPrincipal : paleta.colorSuperficie,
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

  Widget _construirListaMisReportes(PaletaPsicobloom paleta) {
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
          const SizedBox(height: 36),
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
          const SizedBox(height: 48),
          Icon(Icons.inbox_outlined, size: 40, color: paleta.colorPrincipal),
          const SizedBox(height: 10),
          Text(
            'No tienes reportes en esta sección',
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
      key: const Key('listaMisReportesSoporte'),
      physics: ContenedorRecargaBloom.fisicaDesplazamiento,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: lista.length + (_controlador.hayMas ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, indice) {
        if (indice >= lista.length) {
          return Center(
            child: OutlinedButton.icon(
              key: const Key('botonCargarMasMisReportes'),
              onPressed: _controlador.cargandoMas
                  ? null
                  : () => unawaited(_controlador.cargarMas()),
              icon: const Icon(Icons.expand_more_rounded, size: 18),
              label: const Text('Cargar más'),
            ),
          );
        }
        final item = lista[indice];
        final fechaTexto = formatearFechaCortaSoporteEcuador(item.creadoEn);
        final resuelto = item.estaResuelto;

        return Container(
          key: Key('tarjetaMiReporte_${item.idReporte}'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: paleta.colorSuperficie,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: paleta.colorBorde),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: resuelto
                          ? paleta.colorFondoExito
                          : paleta.colorLavanda,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.inbox_outlined,
                      size: 19,
                      color: resuelto
                          ? paleta.colorExito
                          : paleta.colorPrincipal,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.asunto,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.etiquetaTipo,
                          style: TextStyle(
                            fontSize: 12.2,
                            color: paleta.colorTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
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
                        fontSize: 11,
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
                    key: Key('botonVerReporteUsuario_${item.idReporte}'),
                    onPressed: () => unawaited(_abrirDetalleReporte(item)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: paleta.colorPrincipalOscuro,
                      side: BorderSide(color: paleta.colorPrincipal),
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text(
                      'Ver reporte',
                      style: TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PantallaDetalleReporteUsuario extends StatefulWidget {
  const _PantallaDetalleReporteUsuario({
    required this.reporteInicial,
    required this.controlador,
  });

  final ReporteSoporte reporteInicial;
  final ControladorSoporteUsuario controlador;

  @override
  State<_PantallaDetalleReporteUsuario> createState() =>
      _PantallaDetalleReporteUsuarioState();
}

class _PantallaDetalleReporteUsuarioState
    extends State<_PantallaDetalleReporteUsuario> {
  late ReporteSoporte _reporte;
  String? _urlEvidenciaTemporal;
  bool _cargandoEvidencia = false;
  bool _errorUrlEvidencia = false;
  bool _adjuntando = false;
  String? _errorAdjunto;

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
      _errorUrlEvidencia = false;
    });
    try {
      final url = await widget.controlador.servicio.obtenerUrlTemporalEvidencia(
        ruta,
      );
      if (!mounted) return;
      setState(() {
        _urlEvidenciaTemporal = url;
        _errorUrlEvidencia = url == null || url.trim().isEmpty;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorUrlEvidencia = true);
    } finally {
      if (mounted) {
        setState(() => _cargandoEvidencia = false);
      }
    }
  }

  Future<void> _adjuntarEvidenciaTardia() async {
    if (_adjuntando || _reporte.estaResuelto) return;
    setState(() {
      _adjuntando = true;
      _errorAdjunto = null;
    });
    try {
      ArchivoComprobanteSeleccionado? archivo;
      if (!widget.controlador.tieneRutaPendienteRegistro(_reporte.idReporte)) {
        archivo = await widget.controlador.servicio
            .seleccionarImagenEvidencia();
        if (archivo == null || !mounted) {
          setState(() => _adjuntando = false);
          return;
        }
      }
      final ok = await widget.controlador.reintentarAdjuntarEvidencia(
        idReporte: _reporte.idReporte,
        archivo: archivo,
        estaResuelto: _reporte.estaResuelto,
      );
      if (!mounted) return;
      if (ok) {
        final actualizado = await widget.controlador.obtenerReportePorId(
          _reporte.idReporte,
        );
        if (actualizado != null && mounted) {
          setState(() => _reporte = actualizado);
          if (_reporte.tieneEvidencia) {
            unawaited(_cargarUrlEvidencia());
          }
        }
        if (mounted) {
          AvisoTemporalBloom.mostrarExito(
            context,
            mensaje: 'Evidencia adjuntada correctamente.',
          );
        }
      } else {
        setState(() {
          _errorAdjunto =
              widget.controlador.mensajeErrorOperacion ??
              'No se pudo adjuntar la evidencia.';
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorAdjunto = ServicioSoporteReportes.explicarError(error);
      });
    } finally {
      if (mounted) {
        setState(() => _adjuntando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final r = _reporte;

    return Scaffold(
      key: const Key('pantallaDetalleReporteUsuario'),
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
                const SizedBox(height: 8),
                Text(
                  'Tipo: ${r.etiquetaTipo}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: paleta.colorTextoSecundario,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Enviado: ${formatearFechaHoraSoporteEcuador(r.creadoEn)}',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: paleta.colorTextoSecundario,
                  ),
                ),
                if (r.tieneCitaRelacionada) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Cita vinculada: ${r.idCita}',
                    style: TextStyle(
                      fontSize: 12.2,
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
          const SizedBox(height: 14),
          if (r.tieneEvidencia)
            _construirTarjetaEvidencia(paleta)
          else if (r.esPendiente) ...[
            if (_errorAdjunto != null) ...[
              Text(
                _errorAdjunto!,
                style: TextStyle(fontSize: 12.5, color: paleta.colorError),
              ),
              const SizedBox(height: 8),
            ],
            OutlinedButton.icon(
              key: const Key('botonAdjuntarEvidenciaDetalleReporte'),
              onPressed: _adjuntando
                  ? null
                  : () => unawaited(_adjuntarEvidenciaTardia()),
              icon: const Icon(Icons.attach_file_rounded, size: 18),
              label: Text(
                widget.controlador.tieneRutaPendienteRegistro(r.idReporte)
                    ? 'Reintentar registro de evidencia'
                    : 'Adjuntar evidencia',
              ),
            ),
          ],
          if (r.estaResuelto && r.tieneRespuestaAdmin) ...[
            const SizedBox(height: 14),
            Container(
              key: const Key('tarjetaRespuestaAdminUsuario'),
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
                    'Respuesta de administración',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: paleta.colorExito,
                    ),
                  ),
                  if (r.resueltoEn != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Resuelto el ${formatearFechaHoraSoporteEcuador(r.resueltoEn)}',
                      style: TextStyle(
                        fontSize: 11.8,
                        color: paleta.colorTextoSecundario,
                      ),
                    ),
                  ],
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
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _construirTarjetaEvidencia(PaletaPsicobloom paleta) {
    return Container(
      key: const Key('tarjetaEvidenciaDetalleReporte'),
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
          else if (_errorUrlEvidencia || _urlEvidenciaTemporal == null)
            TextButton.icon(
              onPressed: () => unawaited(_cargarUrlEvidencia()),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Reintentar carga de imagen'),
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                _urlEvidenciaTemporal!,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) =>
                    const Text('No se pudo mostrar la imagen temporal.'),
              ),
            ),
        ],
      ),
    );
  }
}
