import 'package:flutter/material.dart';

import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Helpers para UI de auditoría (iconos y colores según acción)
IconData _iconoParaAccion(String accion) {
  final a = accion.toLowerCase();
  if (a.contains('cread')) return Icons.add_circle_outline_rounded;
  if (a.contains('edit') || a.contains('actualiz')) return Icons.edit_outlined;
  if (a.contains('aprob')) return Icons.check_circle_outline_rounded;
  if (a.contains('rechaz')) return Icons.cancel_outlined;
  if (a.contains('desactiv') || a.contains('inhabilit')) return Icons.block_outlined;
  if (a.contains('reactiv') || a.contains('habilit')) return Icons.check_circle_outline_rounded;
  if (a.contains('foto')) return Icons.image_outlined;
  if (a.contains('ubicacion') || a.contains('coordenad')) return Icons.location_on_outlined;
  if (a.contains('especialidad')) return Icons.menu_book_outlined;
  if (a.contains('correccion') || a.contains('correg')) return Icons.rule_outlined;
  return Icons.history_rounded;
}

Color _colorParaAccion(String accion) {
  final a = accion.toLowerCase();
  if (a.contains('rechaz') || a.contains('desactiv') || a.contains('inhabilit')) {
    return TemaPsicobloom.colorError;
  }
  if (a.contains('aprob') || a.contains('reactiv') || a.contains('habilit') || a.contains('cread')) {
    return TemaPsicobloom.colorExito;
  }
  if (a.contains('edit') || a.contains('actualiz') || a.contains('foto') || a.contains('ubicacion')) {
    return TemaPsicobloom.colorPrincipal;
  }
  return TemaPsicobloom.colorTextoSecundario;
}

/// Diálogo para mostrar el historial de auditoría de un profesional.
class DialogoHistorialAuditoria extends StatefulWidget {
  final ProfesionalAdministracion profesional;
  final ControladorAdministracion controlador;

  const DialogoHistorialAuditoria({
    super.key,
    required this.profesional,
    required this.controlador,
  });

  static Future<void> mostrar(
    BuildContext context, {
    required ProfesionalAdministracion profesional,
    required ControladorAdministracion controlador,
  }) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => DialogoHistorialAuditoria(
        profesional: profesional,
        controlador: controlador,
      ),
    );
  }

  @override
  State<DialogoHistorialAuditoria> createState() => _DialogoHistorialAuditoriaState();
}

class _DialogoHistorialAuditoriaState extends State<DialogoHistorialAuditoria> {
  List<EntradaAuditoriaProfesional> _historial = const [];
  bool _cargando = true;
  bool _cargandoMas = false;
  int _offset = 0;
  static const int _limite = 30;
  bool _hayMas = true;

  @override
  void initState() {
    super.initState();
    _cargarHistorial();
  }

  Future<void> _cargarHistorial({bool mas = false}) async {
    if (mas) {
      setState(() => _cargandoMas = true);
    } else {
      setState(() => _cargando = true);
    }

    try {
      final nuevo = await widget.controlador.obtenerHistorialAuditoriaProfesional(
        usuarioId: widget.profesional.idUsuario,
        limite: _limite,
        offset: mas ? _offset : 0,
      );

      if (!mounted) return;

      if (mas) {
        setState(() {
          _historial = [..._historial, ...nuevo];
          _offset += nuevo.length;
          _hayMas = nuevo.length >= _limite;
          _cargandoMas = false;
        });
      } else {
        setState(() {
          _historial = nuevo;
          _offset = nuevo.length;
          _hayMas = nuevo.length >= _limite;
          _cargando = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _cargandoMas = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: TemaPsicobloom.colorSuperficie,
      title: Text('Historial de auditoría: ${widget.profesional.nombreCompleto}'),
      content: SizedBox(
        width: 600,
        height: 500,
        child: Column(
          children: [
            // Contador
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Text(
                    '${_historial.length} registros',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: TemaPsicobloom.colorTextoSecundario,
                    ),
                  ),
                  const Spacer(),
                  if (_historial.isNotEmpty)
                    Text(
                      'Más recientes primero',
                      style: TextStyle(
                        fontSize: 11,
                        color: TemaPsicobloom.colorTextoSecundario,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                ],
              ),
            ),

            // Lista de historial
            Expanded(
              child: _cargando && _historial.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : _historial.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.history_rounded,
                                size: 48,
                                color: TemaPsicobloom.colorTextoSecundario.withValues(alpha: 0.5),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Sin historial de auditoría',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: TemaPsicobloom.colorTextoSecundario,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'No se han registrado cambios administrativos para este profesional.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: TemaPsicobloom.colorTextoSecundario,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          itemCount: _historial.length + (_hayMas ? 1 : 0),
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: TemaPsicobloom.colorBorde,
                          ),
                          itemBuilder: (context, index) {
                            if (index >= _historial.length) {
                              return _buildCargarMas();
                            }
                            return _buildItemHistorial(_historial[index]);
                          },
                        ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }

  Widget _buildItemHistorial(EntradaAuditoriaProfesional entrada) {
    final colorAccion = _colorParaAccion(entrada.accion);
    final iconoAccion = _iconoParaAccion(entrada.accion);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icono de acción
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colorAccion.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              iconoAccion,
              color: colorAccion,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),

          // Contenido
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Acción + administrador
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entrada.accion,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: TemaPsicobloom.colorTexto,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (entrada.nombreAdministrador.isNotEmpty)
                      Text(
                        'por ${entrada.nombreAdministrador}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: TemaPsicobloom.colorTextoSecundario,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),

                // Detalle
                if (entrada.detalle.isNotEmpty)
                  Text(
                    entrada.detalle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: TemaPsicobloom.colorTextoSecundario,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),

                // Fecha
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _formatearFechaCompleta(entrada.creadoEn),
                    style: TextStyle(
                      fontSize: 11,
                      color: TemaPsicobloom.colorTextoSecundario.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCargarMas() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: _cargandoMas
            ? const CircularProgressIndicator()
            : OutlinedButton.icon(
                onPressed: () => _cargarHistorial(mas: true),
                icon: const Icon(Icons.keyboard_arrow_down_rounded),
                label: const Text('Cargar más'),
              ),
      ),
    );
  }

  String _formatearFechaCompleta(DateTime fecha) {
    final local = fecha.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final y = local.year.toString();
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    final s = local.second.toString().padLeft(2, '0');
    return '$d/$m/$y $h:$min:$s';
  }
}