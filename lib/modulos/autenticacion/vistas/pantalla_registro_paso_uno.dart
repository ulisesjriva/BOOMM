import 'package:flutter/material.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/utilidades/traductor_errores_supabase.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_iniciar_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_registro_paso_dos.dart';

/// Primer paso del registro publico para ingresar datos personales basicos.
class PantallaRegistroPasoUno extends StatefulWidget {
  const PantallaRegistroPasoUno({super.key});

  @override
  State<PantallaRegistroPasoUno> createState() =>
      _PantallaRegistroPasoUnoState();
}

class _PantallaRegistroPasoUnoState extends State<PantallaRegistroPasoUno> {
  final _claveFormulario = GlobalKey<FormState>();
  final _controladorNombre = TextEditingController();
  final _controladorApellido = TextEditingController();
  final _controladorCorreo = TextEditingController();

  @override
  void dispose() {
    _controladorNombre.dispose();
    _controladorApellido.dispose();
    _controladorCorreo.dispose();
    super.dispose();
  }

  void _avanzarAlSegundoPaso() {
    if (!_claveFormulario.currentState!.validate()) {
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PantallaRegistroPasoDos(
          nombre: _controladorNombre.text.trim(),
          apellido: _controladorApellido.text.trim(),
          correo: _controladorCorreo.text.trim(),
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
                    onPressed: () => Navigator.pop(context),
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

                        // Indicador de paso en el proceso de registro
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
                                context.tr('Paso 1 de 2', 'Step 1 of 2'),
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
                                  value: 0.5,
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
                          context.tr('Crear cuenta', 'Create account'),
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          context.tr(
                            'Comencemos con tus datos personales.',
                            'Let\'s start with your personal details.',
                          ),
                          style: TextStyle(
                            fontSize: 15,
                            color: context.paleta.colorTextoSecundario,
                          ),
                        ),
                        const SizedBox(height: 28),

                        // Campo Nombre
                        Text(
                          context.tr('Nombre', 'First name'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _controladorNombre,
                          keyboardType: TextInputType.name,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            hintText: context.tr(
                              'Tu nombre',
                              'Your first name',
                            ),
                            prefixIcon: const Icon(
                              Icons.person_outline_rounded,
                            ),
                          ),
                          validator: (valor) {
                            if (valor == null || valor.trim().isEmpty) {
                              return context.tr(
                                'Ingresa tu nombre para continuar.',
                                'Enter your first name to continue.',
                              );
                            }
                            if (valor.trim().length < 2) {
                              return context.tr(
                                'El nombre debe tener al menos 2 caracteres.',
                                'First name must be at least 2 characters.',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),

                        // Campo Apellido
                        Text(
                          context.tr('Apellido', 'Last name'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _controladorApellido,
                          keyboardType: TextInputType.name,
                          textCapitalization: TextCapitalization.words,
                          decoration: InputDecoration(
                            hintText: context.tr(
                              'Tu apellido',
                              'Your last name',
                            ),
                            prefixIcon: const Icon(
                              Icons.person_outline_rounded,
                            ),
                          ),
                          validator: (valor) {
                            if (valor == null || valor.trim().isEmpty) {
                              return context.tr(
                                'Ingresa tu apellido para continuar.',
                                'Enter your last name to continue.',
                              );
                            }
                            if (valor.trim().length < 2) {
                              return context.tr(
                                'El apellido debe tener al menos 2 caracteres.',
                                'Last name must be at least 2 characters.',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),

                        // Campo Correo electronico
                        Text(
                          context.tr('Correo electrónico', 'Email address'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _controladorCorreo,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          decoration: InputDecoration(
                            hintText: context.tr(
                              'tu@correo.com',
                              'you@email.com',
                            ),
                            prefixIcon: const Icon(Icons.mail_outline_rounded),
                          ),
                          validator: TraductorErroresSupabase.validarCorreo,
                        ),
                        const SizedBox(height: 32),

                        // Boton Continuar
                        ElevatedButton(
                          onPressed: _avanzarAlSegundoPaso,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(context.tr('Continuar', 'Continue')),
                              const SizedBox(width: 8),
                              const Icon(Icons.arrow_forward_rounded, size: 20),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Enlace a inicio de sesion
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              context.tr(
                                '¿Ya tienes una cuenta? ',
                                'Already have an account? ',
                              ),
                              style: TextStyle(
                                color: context.paleta.colorTextoSecundario,
                                fontSize: 14,
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const PantallaIniciarSesion(),
                                  ),
                                );
                              },
                              child: Text(
                                context.tr('Inicia sesión', 'Log in'),
                                style: TextStyle(
                                  color: context.paleta.colorPrincipal,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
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
}
