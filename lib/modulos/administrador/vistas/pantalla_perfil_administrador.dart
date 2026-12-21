import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/vistas/componentes_administracion.dart';
import 'package:boom/modulos/paciente/servicios/servicio_perfil_paciente.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla dedicada de perfil administrativo bajo estandares UX/WCAG/OWASP/LOPDP.
///
/// Alcance intencionalmente enfocado en el rol Administrador:
/// - Permite editar nombre y apellido institucional (con trazabilidad auditada).
/// - Muestra correo, rol y privilegios en modo solo lectura para preservar la
///   identidad de auditoria.
/// - Ofrece acceso directo a Cambiar contrasena.
/// - Excluye datos clinicos de paciente, consultorio publico y auto-eliminacion.
class PantallaPerfilAdministrador extends StatefulWidget {
  const PantallaPerfilAdministrador({
    super.key,
    required this.perfil,
    required this.alGuardarNombre,
    required this.alCambiarContrasena,
    this.servicioFoto = const ServicioPerfilPaciente(),
    this.alActualizarFoto,
  });

  final PerfilUsuario perfil;

  /// Persiste el nombre y apellido del administrador; devuelve mensaje de error
  /// si falla o `null` si se guardo correctamente.
  final Future<String?> Function({
    required String nombre,
    required String apellido,
  })
  alGuardarNombre;

  /// Abre el flujo completo y seguro de cambio de contrasena.
  final VoidCallback alCambiarContrasena;

  /// Servicio seguro de gestion de fotografia (Edge Function gestionar-foto-paciente).
  final ServicioPerfilPaciente servicioFoto;

  /// Notifica al contenedor padre cuando se sube o elimina la foto del administrador.
  final ValueChanged<String?>? alActualizarFoto;

  @override
  State<PantallaPerfilAdministrador> createState() =>
      _PantallaPerfilAdministradorState();
}

class _PantallaPerfilAdministradorState
    extends State<PantallaPerfilAdministrador> {
  final _llaveFormulario = GlobalKey<FormState>();
  late final TextEditingController _controladorNombre;
  late final TextEditingController _controladorApellido;
  bool _guardando = false;
  bool _procesandoFoto = false;
  late String _nombreBase;
  late String _apellidoBase;
  String? _fotoUrlActual;

  @override
  void initState() {
    super.initState();
    _nombreBase = widget.perfil.nombre.trim();
    _apellidoBase = widget.perfil.apellido.trim();
    final fotoInicial = widget.perfil.fotoUrl?.trim();
    _fotoUrlActual = (fotoInicial == null || fotoInicial.isEmpty)
        ? null
        : fotoInicial;
    _controladorNombre = TextEditingController(text: _nombreBase);
    _controladorApellido = TextEditingController(text: _apellidoBase);
    _controladorNombre.addListener(_actualizarEstadoBoton);
    _controladorApellido.addListener(_actualizarEstadoBoton);
  }

  @override
  void dispose() {
    _controladorNombre.dispose();
    _controladorApellido.dispose();
    super.dispose();
  }

  void _actualizarEstadoBoton() {
    if (mounted) setState(() {});
  }

  bool get _hayCambiosPendientes {
    return _controladorNombre.text.trim() != _nombreBase ||
        _controladorApellido.text.trim() != _apellidoBase;
  }

  Future<void> _guardarPerfil() async {
    if (_guardando) return;
    if (!(_llaveFormulario.currentState?.validate() ?? false)) return;

    final nuevoNombre = _controladorNombre.text.trim();
    final nuevoApellido = _controladorApellido.text.trim();

    setState(() => _guardando = true);
    final error = await widget.alGuardarNombre(
      nombre: nuevoNombre,
      apellido: nuevoApellido,
    );
    if (!mounted) return;
    setState(() => _guardando = false);

    if (error != null && error.trim().isNotEmpty) {
      AvisoTemporalBloom.mostrarError(context, mensaje: error);
      return;
    }

    setState(() {
      _nombreBase = nuevoNombre;
      _apellidoBase = nuevoApellido;
    });

    AvisoTemporalBloom.mostrarExito(
      context,
      mensaje: context.tr(
        'Perfil administrativo actualizado correctamente.',
        'Administrator profile updated successfully.',
      ),
    );
  }

  Future<void> _seleccionarYSubirFoto() async {
    if (_procesandoFoto) return;
    setState(() => _procesandoFoto = true);
    try {
      final archivo = await widget.servicioFoto.seleccionarFotografia(
        origen: ImageSource.gallery,
      );
      if (archivo == null || !mounted) return;
      final nuevaUrl = (await widget.servicioFoto.subirFotografiaAdministrador(
        archivo,
      )).trim();
      if (!mounted) return;
      setState(() {
        _fotoUrlActual = nuevaUrl.isEmpty ? null : nuevaUrl;
      });
      widget.alActualizarFoto?.call(_fotoUrlActual);
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: context.tr(
          'Fotografía administrativa actualizada correctamente.',
          'Administrator photo updated successfully.',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: error is ErrorPerfilPaciente
            ? error.mensaje
            : context.tr(
                'No se pudo actualizar la fotografía en este momento.',
                'Could not update the photo right now.',
              ),
      );
    } finally {
      if (mounted) setState(() => _procesandoFoto = false);
    }
  }

  Future<void> _eliminarFoto() async {
    if (_procesandoFoto || _fotoUrlActual == null) return;
    setState(() => _procesandoFoto = true);
    try {
      await widget.servicioFoto.eliminarFotografiaAdministrador();
      if (!mounted) return;
      setState(() => _fotoUrlActual = null);
      widget.alActualizarFoto?.call(null);
      AvisoTemporalBloom.mostrarInformacion(
        context,
        mensaje: context.tr(
          'Fotografía administrativa eliminada.',
          'Administrator photo removed.',
        ),
      );
    } catch (error) {
      if (!mounted) return;
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: error is ErrorPerfilPaciente
            ? error.mensaje
            : context.tr(
                'No se pudo eliminar la fotografía en este momento.',
                'Could not remove the photo right now.',
              ),
      );
    } finally {
      if (mounted) setState(() => _procesandoFoto = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final nombreMostrado = '$_nombreBase $_apellidoBase'.trim().isNotEmpty
        ? '$_nombreBase $_apellidoBase'.trim()
        : context.tr('Administrador', 'Administrator');

    return Scaffold(
      key: const Key('pantallaPerfilAdministrador'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        title: Text(
          context.tr('Mi perfil administrativo', 'My admin profile'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TextButton.icon(
              key: const Key('botonGuardarPerfilAdminSuperior'),
              onPressed: (_guardando || !_hayCambiosPendientes)
                  ? null
                  : _guardarPerfil,
              icon: _guardando
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined, size: 19),
              label: Text(context.tr('Guardar', 'Save')),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // Cabecera de identidad administrativa con gestion de foto
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: paleta.colorSuperficie,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: paleta.colorBorde),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AvatarInicialesOFotoAdmin(
                        nombre: nombreMostrado,
                        fotoUrl: _fotoUrlActual,
                        diametro: 62,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              nombreMostrado,
                              style: TextStyle(
                                fontSize: 17.5,
                                fontWeight: FontWeight.bold,
                                color: paleta.colorTexto,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              widget.perfil.correo,
                              style: TextStyle(
                                fontSize: 13,
                                color: paleta.colorTextoSecundario,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                EtiquetaEstadoAdministracion(
                                  texto: context.tr(
                                    'Administrador activo',
                                    'Active administrator',
                                  ),
                                  colorTexto: paleta.colorExito,
                                  colorFondo: paleta.colorFondoExito,
                                ),
                                EtiquetaEstadoAdministracion(
                                  texto: context.tr(
                                    'Solo supervisión',
                                    'Oversight only',
                                  ),
                                  colorTexto: paleta.colorPrincipalOscuro,
                                  colorFondo: paleta.colorLavanda,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        key: const Key('botonSubirFotoPerfilAdmin'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        onPressed: _procesandoFoto
                            ? null
                            : _seleccionarYSubirFoto,
                        icon: _procesandoFoto
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.photo_camera_outlined, size: 18),
                        label: Text(
                          _fotoUrlActual != null
                              ? context.tr('Cambiar foto', 'Change photo')
                              : context.tr('Subir foto', 'Upload photo'),
                        ),
                      ),
                      if (_fotoUrlActual != null)
                        TextButton.icon(
                          key: const Key('botonEliminarFotoPerfilAdmin'),
                          onPressed: _procesandoFoto ? null : _eliminarFoto,
                          style: TextButton.styleFrom(
                            foregroundColor: paleta.colorError,
                          ),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                          ),
                          label: Text(
                            context.tr('Quitar foto', 'Remove photo'),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Formulario de nombre y apellido
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: paleta.colorSuperficie,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: paleta.colorBorde),
              ),
              child: Form(
                key: _llaveFormulario,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.badge_outlined,
                          color: paleta.colorPrincipal,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            context.tr(
                              'Identidad del administrador',
                              'Administrator identity',
                            ),
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: paleta.colorTexto,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.tr(
                        'Este nombre se muestra en el panel y queda registrado en las acciones de auditoría.',
                        'This name is shown in the panel and recorded in audit trail entries.',
                      ),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: paleta.colorTextoSecundario,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      key: const Key('campoNombrePerfilAdmin'),
                      controller: _controladorNombre,
                      enabled: !_guardando,
                      textCapitalization: TextCapitalization.words,
                      maxLength: 80,
                      decoration: InputDecoration(
                        labelText: context.tr('Nombres', 'First name'),
                        prefixIcon: const Icon(Icons.person_outline_rounded),
                        counterText: '',
                      ),
                      validator: (valor) {
                        final limpio = (valor ?? '').trim();
                        if (limpio.length < 2) {
                          return context.tr(
                            'Ingresa al menos 2 caracteres para el nombre.',
                            'Enter at least 2 characters for the first name.',
                          );
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('campoApellidoPerfilAdmin'),
                      controller: _controladorApellido,
                      enabled: !_guardando,
                      textCapitalization: TextCapitalization.words,
                      maxLength: 80,
                      decoration: InputDecoration(
                        labelText: context.tr('Apellidos', 'Last name'),
                        prefixIcon: const Icon(Icons.person_outline_rounded),
                        counterText: '',
                      ),
                      validator: (valor) {
                        final limpio = (valor ?? '').trim();
                        if (limpio.length < 2) {
                          return context.tr(
                            'Ingresa al menos 2 caracteres para el apellido.',
                            'Enter at least 2 characters for the last name.',
                          );
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        key: const Key('botonGuardarPerfilAdmin'),
                        onPressed: (_guardando || !_hayCambiosPendientes)
                            ? null
                            : _guardarPerfil,
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48),
                        ),
                        icon: _guardando
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.check_rounded, size: 20),
                        label: Text(
                          _guardando
                              ? context.tr('Guardando...', 'Saving...')
                              : context.tr('Guardar cambios', 'Save changes'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Credenciales y seguridad (NIST / OWASP)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: paleta.colorSuperficie,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: paleta.colorBorde),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.security_rounded,
                        color: paleta.colorPrincipal,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.tr(
                            'Credenciales y seguridad',
                            'Credentials & security',
                          ),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: paleta.colorTexto,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _FilaDatoSoloLectura(
                    icono: Icons.email_outlined,
                    etiqueta: context.tr(
                      'Correo institucional (solo lectura)',
                      'Institutional email (read-only)',
                    ),
                    valor: widget.perfil.correo,
                    ayuda: context.tr(
                      'El correo de acceso administrativo está bloqueado desde la app para preservar la trazabilidad de auditoría.',
                      'The admin sign-in email is locked in-app to preserve audit traceability.',
                    ),
                  ),
                  const Divider(height: 22),
                  _FilaDatoSoloLectura(
                    icono: Icons.admin_panel_settings_outlined,
                    etiqueta: context.tr(
                      'Rol y alcance operativo',
                      'Role & operational scope',
                    ),
                    valor: context.tr(
                      'Administrador del sistema · Sin acceso a notas clínicas',
                      'System Administrator · No access to clinical notes',
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      key: const Key('botonCambiarClaveDesdePerfilAdmin'),
                      onPressed: widget.alCambiarContrasena,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                      ),
                      icon: const Icon(Icons.lock_reset_rounded, size: 20),
                      label: Text(
                        context.tr('Cambiar contraseña', 'Change password'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Nota de cumplimiento OWASP / LOPDP
            Container(
              key: const Key('tarjetaCumplimientoPerfilAdmin'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: paleta.colorLavanda.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: paleta.colorPrincipal.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    color: paleta.colorPrincipalOscuro,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.tr(
                        'Por estándares de seguridad (NIST / OWASP) y la LOPDP, la cuenta de administrador no incluye datos clínicos de paciente, consultorio público ni auto-eliminación accidental de privilegios.',
                        'Following security standards (NIST / OWASP) and data protection rules, administrator accounts do not include patient clinical fields, public practice listings, or accidental self-deletion.',
                      ),
                      style: TextStyle(
                        fontSize: 12.2,
                        height: 1.4,
                        color: paleta.colorTexto,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilaDatoSoloLectura extends StatelessWidget {
  const _FilaDatoSoloLectura({
    required this.icono,
    required this.etiqueta,
    required this.valor,
    this.ayuda,
  });

  final IconData icono;
  final String etiqueta;
  final String valor;
  final String? ayuda;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icono, size: 19, color: paleta.colorTextoSecundario),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                etiqueta,
                style: TextStyle(
                  fontSize: 11.8,
                  fontWeight: FontWeight.w600,
                  color: paleta.colorTextoSecundario,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                valor,
                style: TextStyle(
                  fontSize: 13.8,
                  fontWeight: FontWeight.w700,
                  color: paleta.colorTexto,
                ),
              ),
              if (ayuda != null) ...[
                const SizedBox(height: 3),
                Text(
                  ayuda!,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: paleta.colorTextoSecundario,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
