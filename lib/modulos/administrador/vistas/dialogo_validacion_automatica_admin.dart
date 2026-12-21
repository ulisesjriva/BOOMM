import 'package:flutter/material.dart';

import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Modal sencillo para activar o desactivar la validacion automatica
/// de solicitudes, sin listar casos ni mostrar controles de prueba.
class DialogoValidacionAutomaticaAdmin extends StatefulWidget {
  const DialogoValidacionAutomaticaAdmin({
    super.key,
    required this.controlador,
    this.debeCargar = true,
  });

  final ControladorAdministracion controlador;
  final bool debeCargar;

  static Future<void> mostrar(
    BuildContext context, {
    required ControladorAdministracion controlador,
    bool debeCargar = true,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => DialogoValidacionAutomaticaAdmin(
        controlador: controlador,
        debeCargar: debeCargar,
      ),
    );
  }

  @override
  State<DialogoValidacionAutomaticaAdmin> createState() =>
      _DialogoValidacionAutomaticaAdminState();
}

class _DialogoValidacionAutomaticaAdminState
    extends State<DialogoValidacionAutomaticaAdmin> {
  @override
  void initState() {
    super.initState();
    widget.controlador.addListener(_alCambiar);
    if (widget.debeCargar && widget.controlador.estadoValidacionDemo == null) {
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

  Future<void> _cambiarEstado(bool valor) async {
    final ok = await widget.controlador.cambiarValidacionAutomaticaDemo(valor);
    if (!mounted) return;
    if (ok) {
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: valor
            ? context.tr(
                'Validación automática activada.',
                'Automatic validation enabled.',
              )
            : context.tr(
                'Validación automática desactivada.',
                'Automatic validation disabled.',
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
    final activa = estado?.autoAprobacionActiva ?? false;
    final procesando = widget.controlador.ocupado;
    final cargandoInicial = widget.controlador.estaCargando && estado == null;

    return AlertDialog(
      key: const Key('dialogoValidacionAutomaticaAdmin'),
      backgroundColor: paleta.colorSuperficie,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        context.tr('Validación automática', 'Automatic validation'),
        style: TextStyle(fontWeight: FontWeight.bold, color: paleta.colorTexto),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr(
              'Compara los datos de las solicitudes. Revisa los resultados en Gestión de Profesionales.',
              'Compares application details. Review the results in Professional Management.',
            ),
            style: TextStyle(
              fontSize: 13.5,
              color: paleta.colorTextoSecundario,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          if (cargandoInicial)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: CircularProgressIndicator(),
              ),
            )
          else
            Material(
              color: paleta.colorFondo,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: paleta.colorBorde),
              ),
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile(
                key: const Key('interruptorValidacionAutomaticaModal'),
                value: activa,
                onChanged: procesando ? null : _cambiarEstado,
                title: Text(
                  activa
                      ? context.tr('Estado: Activada', 'Status: Enabled')
                      : context.tr('Estado: Desactivada', 'Status: Disabled'),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: activa ? paleta.colorExito : paleta.colorTexto,
                  ),
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('botonCerrarValidacionAutomaticaModal'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.tr('Cerrar', 'Close')),
        ),
      ],
    );
  }
}
