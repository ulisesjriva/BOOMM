import 'package:flutter/material.dart';

import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/utilidades/traductor_errores_supabase.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_verificar_correo.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_registro.dart';
import 'package:boom/modulos/autenticacion/controladores/controlador_registro.dart';

/// Enum que define los dos unicos tipos de usuario disponibles en el registro publico.
enum TipoUsuario { paciente, profesional }

/// Segundo paso del registro publico para definir contrasena, rol y terminos.
class PantallaRegistroPasoDos extends StatefulWidget {
  final String nombre;
  final String apellido;
  final String correo;
  final ServicioRegistro servicio;

  const PantallaRegistroPasoDos({
    super.key,
    required this.nombre,
    required this.apellido,
    required this.correo,
    this.servicio = const ServicioRegistro(),
  });

  @override
  State<PantallaRegistroPasoDos> createState() =>
      _PantallaRegistroPasoDosState();
}

class _PantallaRegistroPasoDosState extends State<PantallaRegistroPasoDos> {
  final _claveFormulario = GlobalKey<FormState>();
  final _controladorClave = TextEditingController();
  final _controladorConfirmarClave = TextEditingController();

  TipoUsuario _tipoUsuario = TipoUsuario.paciente;
  bool _mostrarClave = false;
  bool _mostrarConfirmarClave = false;
  bool _aceptaTerminos = false;
  late final ControladorRegistro _controlador;

  bool get _estaRegistrando => _controlador.estaRegistrando;

  @override
  void initState() {
    super.initState();
    _controlador = ControladorRegistro(servicio: widget.servicio);
    _controlador.addListener(_actualizarVista);
  }

  void _actualizarVista() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controlador.removeListener(_actualizarVista);
    _controlador.dispose();
    _controladorClave.dispose();
    _controladorConfirmarClave.dispose();
    super.dispose();
  }

  Future<void> _finalizarRegistro() async {
    if (_estaRegistrando || _controlador.registroAceptado) {
      return;
    }
    if (!(_claveFormulario.currentState?.validate() ?? false)) {
      return;
    }

    final esProfesional = _tipoUsuario == TipoUsuario.profesional;
    final aceptado = await _controlador.registrar(
      nombre: widget.nombre,
      apellido: widget.apellido,
      correo: widget.correo,
      clave: _controladorClave.text,
      esProfesional: esProfesional,
      aceptaTerminos: _aceptaTerminos,
    );
    if (!mounted) return;

    if (!aceptado) {
      final mensaje = _controlador.mensajeError;
      if (mensaje == null) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: !_aceptaTerminos
              ? context.paleta.colorAdvertencia
              : context.paleta.colorPrincipalOscuro,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Text(
            mensaje,
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
          duration: const Duration(seconds: 6),
        ),
      );
      return;
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (context) => PantallaVerificarCorreo(
          correo: widget.correo,
          esProfesional: esProfesional,
          servicio: widget.servicio,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FondoDecorativoBloom(
        mostrarHojas: true,
        mostrarCorazones: true,
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 8.0, top: 4.0),
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    color: context.paleta.colorTexto,
                    onPressed: _estaRegistrando
                        ? null
                        : () => Navigator.pop(context),
                    tooltip: context.tr('Regresar', 'Back'),
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24.0,
                    vertical: 8.0,
                  ),
                  child: Form(
                    key: _claveFormulario,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 8),

                        // Indicador de paso 2 de 2 completado
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: context.paleta.colorLavanda,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                context.tr('Paso 2 de 2', 'Step 2 of 2'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: context.paleta.colorPrincipalOscuro,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: 1.0,
                                  backgroundColor: context.paleta.colorBorde,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    context.paleta.colorPrincipal,
                                  ),
                                  minHeight: 6,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        Text(
                          context.tr(
                            'Protege tu cuenta',
                            'Protect your account',
                          ),
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          context.tr(
                            'Hola ${widget.nombre}, crea tu contraseña y elige tu rol.',
                            'Hi ${widget.nombre}, create your password and choose your role.',
                          ),
                          style: TextStyle(
                            fontSize: 15,
                            color: context.paleta.colorTextoSecundario,
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Campo Contrasena
                        Text(
                          context.tr('Contraseña', 'Password'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _controladorClave,
                          enabled: !_estaRegistrando,
                          obscureText: !_mostrarClave,
                          decoration: InputDecoration(
                            hintText: context.tr(
                              'Mínimo 11 caracteres',
                              'Minimum 11 characters',
                            ),
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _mostrarClave
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                              onPressed: () {
                                setState(() {
                                  _mostrarClave = !_mostrarClave;
                                });
                              },
                              tooltip: _mostrarClave
                                  ? context.tr(
                                      'Ocultar contraseña',
                                      'Hide password',
                                    )
                                  : context.tr(
                                      'Mostrar contraseña',
                                      'Show password',
                                    ),
                            ),
                          ),
                          validator:
                              TraductorErroresSupabase.validarClaveRegistro,
                        ),
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.only(left: 4.0),
                          child: Text(
                            context.tr(
                              'Mínimo 11 caracteres: mayúscula, minúscula, número y símbolo',
                              'At least 11 characters: uppercase, lowercase, number, and symbol',
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color: context.paleta.colorTextoSecundario,
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Campo Confirmar contrasena
                        Text(
                          context.tr(
                            'Confirmar contraseña',
                            'Confirm password',
                          ),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _controladorConfirmarClave,
                          enabled: !_estaRegistrando,
                          obscureText: !_mostrarConfirmarClave,
                          decoration: InputDecoration(
                            hintText: context.tr(
                              'Repite tu contraseña',
                              'Repeat your password',
                            ),
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _mostrarConfirmarClave
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                              onPressed: () {
                                setState(() {
                                  _mostrarConfirmarClave =
                                      !_mostrarConfirmarClave;
                                });
                              },
                              tooltip: _mostrarConfirmarClave
                                  ? context.tr(
                                      'Ocultar contraseña',
                                      'Hide password',
                                    )
                                  : context.tr(
                                      'Mostrar contraseña',
                                      'Show password',
                                    ),
                            ),
                          ),
                          validator: (valor) =>
                              TraductorErroresSupabase.validarConfirmacionClave(
                                valor,
                                _controladorClave.text,
                              ),
                        ),
                        const SizedBox(height: 24),

                        // Seleccion de tipo de usuario
                        Text(
                          context.tr('Tipo de usuario', 'Account type'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _tarjetaOpcionRol(
                                titulo: context.tr('Paciente', 'Patient'),
                                descripcion: context.tr(
                                  'Busco atención',
                                  'Seeking care',
                                ),
                                icono: Icons.person_rounded,
                                esSeleccionado:
                                    _tipoUsuario == TipoUsuario.paciente,
                                alSeleccionar: () {
                                  setState(() {
                                    _tipoUsuario = TipoUsuario.paciente;
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _tarjetaOpcionRol(
                                titulo: context.tr(
                                  'Profesional',
                                  'Professional',
                                ),
                                descripcion: context.tr(
                                  'Brindo atención',
                                  'Providing care',
                                ),
                                icono: Icons.medical_services_outlined,
                                esSeleccionado:
                                    _tipoUsuario == TipoUsuario.profesional,
                                alSeleccionar: () {
                                  setState(() {
                                    _tipoUsuario = TipoUsuario.profesional;
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Aviso de seguridad y verificacion cuando se elige rol Profesional
                        if (_tipoUsuario == TipoUsuario.profesional) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: context.paleta.colorFondoInformacion,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: context.paleta.colorInformacion
                                    .withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.verified_user_outlined,
                                  color: context.paleta.colorInformacion,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    context.tr(
                                      'Por seguridad de los pacientes, el perfil profesional quedará en revisión. Un administrador aprobará tu cuenta antes de su publicación en el directorio.',
                                      'For patient safety, professional profiles undergo review. An administrator will approve your account before it appears in the directory.',
                                    ),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: context.paleta.colorTexto,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Casilla de terminos y condiciones
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Checkbox(
                              value: _aceptaTerminos,
                              activeColor: context.paleta.colorPrincipal,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4),
                              ),
                              onChanged: _estaRegistrando
                                  ? null
                                  : (valor) {
                                      setState(() {
                                        _aceptaTerminos = valor ?? false;
                                      });
                                    },
                            ),
                            Expanded(
                              child: Text(
                                context.tr(
                                  'Acepto los términos de servicio y la política de privacidad de PsicoBloom.',
                                  'I accept PsicoBloom\'s terms of service and privacy policy.',
                                ),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context.paleta.colorTexto,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // Boton Crear cuenta
                        ElevatedButton(
                          onPressed: _estaRegistrando
                              ? null
                              : _finalizarRegistro,
                          child: _estaRegistrando
                              ? const SizedBox(
                                  height: 22,
                                  width: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  context.tr('Crear cuenta', 'Create account'),
                                ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tarjetaOpcionRol({
    required String titulo,
    required String descripcion,
    required IconData icono,
    required bool esSeleccionado,
    required VoidCallback alSeleccionar,
  }) {
    return InkWell(
      onTap: _estaRegistrando ? null : alSeleccionar,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: esSeleccionado
              ? context.paleta.colorLavanda
              : context.paleta.colorSuperficie,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: esSeleccionado
                ? context.paleta.colorPrincipal
                : context.paleta.colorBorde,
            width: esSeleccionado ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icono,
              size: 32,
              color: esSeleccionado
                  ? context.paleta.colorPrincipal
                  : context.paleta.colorTextoSecundario,
            ),
            const SizedBox(height: 8),
            Text(
              titulo,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: esSeleccionado
                    ? context.paleta.colorPrincipalOscuro
                    : context.paleta.colorTexto,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              descripcion,
              style: TextStyle(
                fontSize: 12,
                color: esSeleccionado
                    ? context.paleta.colorPrincipalOscuro
                    : context.paleta.colorTextoSecundario,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
