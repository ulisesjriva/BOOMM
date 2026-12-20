import 'package:flutter/material.dart';

import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Seccion aislada "Validacion automatica — Demostracion" para comparar
/// solicitudes ficticias contra un catalogo interno de prueba.
class PantallaValidacionDemoAdmin extends StatefulWidget {
  const PantallaValidacionDemoAdmin({
    super.key,
    required this.controlador,
    this.debeCargar = true,
  });

  final ControladorAdministracion controlador;
  final bool debeCargar;

  @override
  State<PantallaValidacionDemoAdmin> createState() =>
      _PantallaValidacionDemoAdminState();
}

class _PantallaValidacionDemoAdminState
    extends State<PantallaValidacionDemoAdmin> {
  @override
  void initState() {
    super.initState();
    widget.controlador.addListener(_alCambiar);
    if (widget.debeCargar) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.controlador.cargarValidacionDemo();
      });
    }
  }

  void _alCambiar() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    widget.controlador.removeListener(_alCambiar);
    super.dispose();
  }

  Future<void> _cambiarInterruptor(bool valor) async {
    final ok = await widget.controlador.cambiarValidacionAutomaticaDemo(valor);
    if (!mounted) return;
    if (ok) {
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: valor
            ? context.tr(
                'Validación automática de demostración activada.',
                'Demo automatic validation enabled.',
              )
            : context.tr(
                'Validación automática de demostración desactivada.',
                'Demo automatic validation disabled.',
              ),
      );
    } else if (widget.controlador.mensajeError != null) {
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: widget.controlador.mensajeError!,
      );
    }
  }

  Future<void> _mostrarDialogoNuevaSolicitud() async {
    final ctrlId = TextEditingController();
    final ctrlNombre = TextEditingController();
    final ctrlRegistro = TextEditingController();
    final ctrlTitulo = TextEditingController();
    final llaveForm = GlobalKey<FormState>();

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        title: Text(
          context.tr('Nueva solicitud ficticia', 'New fictional request'),
        ),
        content: SingleChildScrollView(
          child: Form(
            key: llaveForm,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  key: const Key('campoDemoIdentificacion'),
                  controller: ctrlId,
                  decoration: InputDecoration(
                    labelText: context.tr(
                      'Número de identificación',
                      'ID number',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  key: const Key('campoDemoNombre'),
                  controller: ctrlNombre,
                  decoration: InputDecoration(
                    labelText: context.tr('Nombre completo', 'Full name'),
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  key: const Key('campoDemoRegistro'),
                  controller: ctrlRegistro,
                  decoration: InputDecoration(
                    labelText: context.tr(
                      'Número de registro',
                      'Registration number',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  key: const Key('campoDemoTitulo'),
                  controller: ctrlTitulo,
                  decoration: InputDecoration(
                    labelText: context.tr('Título', 'Degree title'),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contextoDialogo).pop(false),
            child: Text(context.tr('Cancelar', 'Cancel')),
          ),
          ElevatedButton(
            key: const Key('botonGuardarSolicitudDemo'),
            onPressed: () => Navigator.of(contextoDialogo).pop(true),
            child: Text(context.tr('Registrar', 'Register')),
          ),
        ],
      ),
    );

    final id = ctrlId.text;
    final nombre = ctrlNombre.text;
    final registro = ctrlRegistro.text;
    final titulo = ctrlTitulo.text;
    ctrlId.dispose();
    ctrlNombre.dispose();
    ctrlRegistro.dispose();
    ctrlTitulo.dispose();

    if (confirmar != true || !mounted) return;
    final ok = await widget.controlador.crearSolicitudDemoValidacion(
      numeroIdentificacion: id,
      nombreCompleto: nombre,
      numeroRegistro: registro,
      titulo: titulo,
    );
    if (!mounted) return;
    if (ok) {
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: context.tr(
          'Solicitud ficticia registrada.',
          'Fictional request registered.',
        ),
      );
    } else if (widget.controlador.mensajeError != null) {
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: widget.controlador.mensajeError!,
      );
    }
  }

  Future<void> _reiniciarCasos() async {
    final ok = await widget.controlador.reiniciarCasosDemoValidacion();
    if (!mounted) return;
    if (ok) {
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: context.tr(
          'Casos de demostración restablecidos.',
          'Demo cases reset.',
        ),
      );
    } else if (widget.controlador.mensajeError != null) {
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: widget.controlador.mensajeError!,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final estado = widget.controlador.estadoValidacionDemo;
    final procesando = widget.controlador.ocupado;
    final autoActiva = estado?.autoAprobacionActiva ?? false;
    final solicitudes =
        estado?.solicitudes ?? const <SolicitudValidacionDemo>[];

    return Scaffold(
      key: const Key('pantallaValidacionDemoAdmin'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        title: Text(
          context.tr(
            'Validación automática — Demostración',
            'Automatic validation — Demo',
          ),
        ),
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: [
              Container(
                key: const Key('bannerAdvertenciaDemoSenescyt'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: paleta.colorAdvertencia.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: paleta.colorAdvertencia.withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: paleta.colorAdvertencia,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        context.tr(
                          'Datos ficticios. No consulta SENESCYT ni acredita la identidad del solicitante',
                          'Fictional data. It does not query SENESCYT or verify the applicant’s identity',
                        ),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: paleta.colorTexto,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Material(
                color: paleta.colorSuperficie,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: paleta.colorBorde),
                ),
                clipBehavior: Clip.antiAlias,
                child: SwitchListTile(
                  key: const Key('interruptorValidacionDemo'),
                  value: autoActiva,
                  onChanged: procesando ? null : _cambiarInterruptor,
                  title: Text(
                    context.tr(
                      'Comparación y aprobación automática en demostración',
                      'Automatic demo comparison & approval',
                    ),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: paleta.colorTexto,
                    ),
                  ),
                  subtitle: Text(
                    context.tr(
                      'Evalúa solicitudes ficticias comparando identificación, nombre, número de registro y título.',
                      'Evaluates fictional requests comparing ID, name, registration number, and degree title.',
                    ),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: paleta.colorTextoSecundario,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    key: const Key('botonNuevaSolicitudDemo'),
                    onPressed: procesando
                        ? null
                        : _mostrarDialogoNuevaSolicitud,
                    icon: const Icon(Icons.add_rounded),
                    label: Text(
                      context.tr(
                        'Agregar solicitud ficticia',
                        'Add fictional request',
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const Key('botonReiniciarCasosDemo'),
                    onPressed: procesando ? null : _reiniciarCasos,
                    icon: const Icon(Icons.restart_alt_rounded),
                    label: Text(
                      context.tr('Restablecer casos', 'Reset demo cases'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (widget.controlador.estaCargando && estado == null)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (solicitudes.isEmpty)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: paleta.colorSuperficie,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: paleta.colorBorde),
                  ),
                  child: Text(
                    context.tr(
                      'No hay solicitudes de demostración disponibles.',
                      'No demo requests available.',
                    ),
                    style: TextStyle(color: paleta.colorTextoSecundario),
                  ),
                )
              else
                ...solicitudes.map(
                  (s) => _TarjetaSolicitudDemo(solicitud: s, paleta: paleta),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TarjetaSolicitudDemo extends StatelessWidget {
  const _TarjetaSolicitudDemo({required this.solicitud, required this.paleta});

  final SolicitudValidacionDemo solicitud;
  final PaletaPsicobloom paleta;

  Color _colorEstado() {
    switch (solicitud.estado) {
      case 'Aprobada en demostración':
        return paleta.colorExito;
      case 'Rechazada en demostración':
        return paleta.colorError;
      default:
        return paleta.colorAdvertencia;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorEstado = _colorEstado();
    return Container(
      key: Key('tarjetaSolicitudDemo_${solicitud.id}'),
      margin: const EdgeInsets.only(bottom: 12),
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
            children: [
              Expanded(
                child: Text(
                  solicitud.nombreCompleto.isNotEmpty
                      ? solicitud.nombreCompleto
                      : context.tr('Sin nombre', 'No name'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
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
                  color: colorEstado.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  solicitud.estado,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: colorEstado,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${context.tr('Identificación', 'ID')}: ${solicitud.numeroIdentificacion.isEmpty ? '—' : solicitud.numeroIdentificacion}  ·  '
            '${context.tr('Registro', 'Reg.')}: ${solicitud.numeroRegistro.isEmpty ? '—' : solicitud.numeroRegistro}',
            style: TextStyle(
              fontSize: 12.5,
              color: paleta.colorTextoSecundario,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${context.tr('Título', 'Title')}: ${solicitud.titulo.isEmpty ? '—' : solicitud.titulo}',
            style: TextStyle(
              fontSize: 12.5,
              color: paleta.colorTextoSecundario,
            ),
          ),
          if (solicitud.esAutomatica) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _InsigniaCoincidencia(
                  etiqueta: context.tr('Identificación', 'ID'),
                  coincide: solicitud.coincideIdentificacion,
                  paleta: paleta,
                ),
                _InsigniaCoincidencia(
                  etiqueta: context.tr('Nombre', 'Name'),
                  coincide: solicitud.coincideNombre,
                  paleta: paleta,
                ),
                _InsigniaCoincidencia(
                  etiqueta: context.tr('Registro', 'Registration'),
                  coincide: solicitud.coincideRegistro,
                  paleta: paleta,
                ),
                _InsigniaCoincidencia(
                  etiqueta: context.tr('Título', 'Title'),
                  coincide: solicitud.coincideTitulo,
                  paleta: paleta,
                ),
              ],
            ),
          ],
          if (solicitud.motivoResultado != null) ...[
            const SizedBox(height: 8),
            Text(
              solicitud.motivoResultado!,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: colorEstado,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InsigniaCoincidencia extends StatelessWidget {
  const _InsigniaCoincidencia({
    required this.etiqueta,
    required this.coincide,
    required this.paleta,
  });

  final String etiqueta;
  final bool? coincide;
  final PaletaPsicobloom paleta;

  @override
  Widget build(BuildContext context) {
    final ok = coincide == true;
    final color = ok ? paleta.colorExito : paleta.colorError;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            ok ? Icons.check_rounded : Icons.close_rounded,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            etiqueta,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
