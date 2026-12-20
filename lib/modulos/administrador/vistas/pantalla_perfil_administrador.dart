import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/paciente/componentes/avatar_paciente.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla de perfil propio del administrador.
/// Reutiliza las RPCs y servicios existentes de nombre/apellido y fotografia.
class PantallaPerfilAdministrador extends StatefulWidget {
  const PantallaPerfilAdministrador({
    super.key,
    required this.controlador,
    required this.perfilInicial,
    this.debeCargar = true,
  });

  final ControladorAdministracion controlador;
  final PerfilUsuario perfilInicial;
  final bool debeCargar;

  @override
  State<PantallaPerfilAdministrador> createState() =>
      _PantallaPerfilAdministradorState();
}

class _PantallaPerfilAdministradorState
    extends State<PantallaPerfilAdministrador> {
  final _llaveFormulario = GlobalKey<FormState>();
  final _controladorNombre = TextEditingController();
  final _controladorApellido = TextEditingController();
  final ImagePicker _selectorImagen = ImagePicker();

  bool _camposInicializados = false;

  @override
  void initState() {
    super.initState();
    _sincronizarCampos();
    widget.controlador.addListener(_alCambiarControlador);
    if (widget.debeCargar) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.controlador.cargarPerfilPropio();
      });
    }
  }

  void _alCambiarControlador() {
    if (!mounted) return;
    _sincronizarCampos();
    setState(() {});
  }

  void _sincronizarCampos() {
    final perfil = widget.controlador.perfilPropio;
    if (perfil != null &&
        (!_camposInicializados || _controladorNombre.text.isEmpty)) {
      _controladorNombre.text = perfil.nombre;
      _controladorApellido.text = perfil.apellido;
      _camposInicializados = true;
      return;
    }
    if (!_camposInicializados) {
      _controladorNombre.text = widget.perfilInicial.nombre;
      _controladorApellido.text = widget.perfilInicial.apellido;
      _camposInicializados = true;
    }
  }

  @override
  void dispose() {
    widget.controlador.removeListener(_alCambiarControlador);
    _controladorNombre.dispose();
    _controladorApellido.dispose();
    super.dispose();
  }

  Future<void> _guardarNombreApellido() async {
    if (!(_llaveFormulario.currentState?.validate() ?? false)) return;
    final ok = await widget.controlador.actualizarNombreApellidoPropio(
      nombre: _controladorNombre.text,
      apellido: _controladorApellido.text,
    );
    if (!mounted) return;
    if (ok) {
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: context.tr(
          'Perfil actualizado correctamente.',
          'Profile updated successfully.',
        ),
      );
    } else if (widget.controlador.mensajeError != null) {
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: widget.controlador.mensajeError!,
      );
    }
  }

  Future<void> _seleccionarFoto(ImageSource origen) async {
    try {
      final archivo = await _selectorImagen.pickImage(
        source: origen,
        imageQuality: 85,
        maxWidth: 1200,
      );
      if (archivo == null || !mounted) return;
      final Uint8List bytes = await archivo.readAsBytes();
      if (bytes.isEmpty || !mounted) return;

      final ok = await widget.controlador.subirFotoAdministrador(bytes);
      if (!mounted) return;
      if (ok) {
        AvisoTemporalBloom.mostrarExito(
          context,
          mensaje: context.tr(
            'Fotografía actualizada correctamente.',
            'Photo updated successfully.',
          ),
        );
      } else if (widget.controlador.mensajeError != null) {
        AvisoTemporalBloom.mostrarError(
          context,
          mensaje: widget.controlador.mensajeError!,
        );
      }
    } catch (_) {
      if (!mounted) return;
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: context.tr(
          'No se pudo seleccionar la fotografía.',
          'Could not select the photo.',
        ),
      );
    }
  }

  Future<void> _eliminarFoto() async {
    final ok = await widget.controlador.eliminarFotoAdministrador();
    if (!mounted) return;
    if (ok) {
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: context.tr(
          'Fotografía eliminada correctamente.',
          'Photo removed successfully.',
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
    final perfil = widget.controlador.perfilPropio;
    final nombreMostrar = perfil?.nombreCompleto.isNotEmpty == true
        ? perfil!.nombreCompleto
        : widget.perfilInicial.nombreCompleto;
    final correoMostrar = perfil?.correo.isNotEmpty == true
        ? perfil!.correo
        : widget.perfilInicial.correo;
    final fotoUrl = perfil?.fotoUrl ?? widget.perfilInicial.fotoUrl;
    final tieneFoto = fotoUrl != null && fotoUrl.trim().isNotEmpty;
    final ocupado = widget.controlador.ocupado;

    return Scaffold(
      key: const Key('pantallaPerfilAdministrador'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(title: Text(context.tr('Mi perfil', 'My profile'))),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: paleta.colorSuperficie,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: paleta.colorBorde),
                ),
                child: Column(
                  children: [
                    AvatarPaciente(
                      nombreCompleto: nombreMostrar,
                      fotoUrl: fotoUrl,
                      diametro: 90,
                      estaCargando: ocupado,
                      colorBorde: paleta.colorPrincipal,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      nombreMostrar,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: paleta.colorTexto,
                      ),
                    ),
                    if (correoMostrar.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        correoMostrar,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: paleta.colorTextoSecundario,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          key: const Key('botonFotoGaleriaAdmin'),
                          onPressed: ocupado
                              ? null
                              : () => _seleccionarFoto(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: Text(
                            context.tr('Elegir foto', 'Choose photo'),
                          ),
                        ),
                        OutlinedButton.icon(
                          key: const Key('botonFotoCamaraAdmin'),
                          onPressed: ocupado
                              ? null
                              : () => _seleccionarFoto(ImageSource.camera),
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: Text(context.tr('Tomar foto', 'Take photo')),
                        ),
                        if (tieneFoto)
                          TextButton.icon(
                            key: const Key('botonEliminarFotoAdmin'),
                            onPressed: ocupado ? null : _eliminarFoto,
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: paleta.colorError,
                            ),
                            label: Text(
                              context.tr('Quitar foto', 'Remove photo'),
                              style: TextStyle(color: paleta.colorError),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: paleta.colorSuperficie,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: paleta.colorBorde),
                ),
                child: Form(
                  key: _llaveFormulario,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        context.tr('Datos personales', 'Personal information'),
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: paleta.colorTexto,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        key: const Key('campoNombrePerfilAdmin'),
                        controller: _controladorNombre,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: context.tr('Nombre', 'First name'),
                        ),
                        validator: (valor) {
                          if ((valor ?? '').trim().isEmpty) {
                            return context.tr(
                              'Ingresa tu nombre.',
                              'Enter your first name.',
                            );
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        key: const Key('campoApellidoPerfilAdmin'),
                        controller: _controladorApellido,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: context.tr('Apellido', 'Last name'),
                        ),
                        validator: (valor) {
                          if ((valor ?? '').trim().isEmpty) {
                            return context.tr(
                              'Ingresa tu apellido.',
                              'Enter your last name.',
                            );
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        key: const Key('botonGuardarPerfilAdmin'),
                        onPressed: ocupado ? null : _guardarNombreApellido,
                        icon: ocupado
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: paleta.colorSobrePrincipal,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(
                          context.tr('Guardar cambios', 'Save changes'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
