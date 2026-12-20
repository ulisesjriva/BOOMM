import 'package:flutter/material.dart';

import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla de Documentos legales y Acerca de PsicoBloom.
/// Presenta version oficial, lema institucional, terminos de uso, politica de
/// privacidad y aviso explicito sobre el alcance de la orientacion con IA.
class PantallaDocumentosLegales extends StatelessWidget {
  const PantallaDocumentosLegales({super.key});

  static const String versionAplicacion = '1.0.0';
  static const String lemaOficial =
      'Tu camino hacia el bienestar comienza con una conexión.';

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);

    return Scaffold(
      key: const Key('pantallaDocumentosLegales'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        title: Text(
          context.tr(
            'Documentos legales y Acerca de',
            'Legal documents & About',
          ),
        ),
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              _construirTarjetaMarca(context, paleta),
              const SizedBox(height: 18),
              _construirAvisoOrientacionIa(context, paleta),
              const SizedBox(height: 14),
              _construirSeccionLegal(
                paleta: paleta,
                clave: const Key('seccionLegal_terminos'),
                icono: Icons.description_outlined,
                titulo: context.tr(
                  'Términos y condiciones de uso',
                  'Terms & conditions of use',
                ),
                resumen: context.tr(
                  'Uso responsable de la plataforma por rol',
                  'Responsible use of the platform by role',
                ),
                contenido: context.tr(
                  'PsicoBloom es una plataforma digital que conecta a pacientes con profesionales de la psicología registrados y revisados administrativamente.\n\n'
                      '• Cada usuario es responsable de la veracidad de los datos registrados y del resguardo de sus credenciales.\n'
                      '• Las citas solicitadas quedan sujetas a disponibilidad publicada, verificación del profesional y cumplimiento de los plazos informados.\n'
                      '• El uso indebido, suplantación de identidad o incumplimiento reiterado puede motivar la suspensión de la cuenta.',
                  'PsicoBloom is a digital platform that connects patients with registered, administratively reviewed psychology professionals.\n\n'
                      '• Each user is responsible for the accuracy of their registered information and safeguarding their credentials.\n'
                      '• Requested appointments depend on published availability, professional verification, and compliance with stated timelines.\n'
                      '• Misuse, impersonation, or repeated non-compliance may result in account suspension.',
                ),
              ),
              const SizedBox(height: 12),
              _construirSeccionLegal(
                paleta: paleta,
                clave: const Key('seccionLegal_privacidad'),
                icono: Icons.privacy_tip_outlined,
                titulo: context.tr(
                  'Política de privacidad y datos',
                  'Privacy & data policy',
                ),
                resumen: context.tr(
                  'Resguardo de información personal y sesiones',
                  'Protection of personal information and sessions',
                ),
                contenido: context.tr(
                  'Tratamos tus datos únicamente para gestionar tu cuenta, conectar tus citas y enviarte avisos operativos autorizados.\n\n'
                      '• El acceso a información de citas, perfiles y comprobantes se controla mediante políticas de seguridad por rol en el servidor.\n'
                      '• No vendemos ni compartimos tus datos personales con terceros con fines publicitarios.\n'
                      '• Puedes actualizar tus datos, ajustar notificaciones push o solicitar la eliminación de tu cuenta desde Ajustes siempre que no mantengas citas ni gestiones económicas activas.',
                  'We process your data solely to manage your account, coordinate appointments, and send authorized operational alerts.\n\n'
                      '• Access to appointment details, profiles, and receipts is enforced by role-based security policies on the server.\n'
                      '• We never sell or share your personal data with third parties for advertising.\n'
                      '• You can update your profile, adjust push alerts, or request account deletion from Settings whenever you have no active appointments or pending payments.',
                ),
              ),
              const SizedBox(height: 12),
              _construirSeccionLegal(
                paleta: paleta,
                clave: const Key('seccionLegal_citas'),
                icono: Icons.event_note_outlined,
                titulo: context.tr(
                  'Política de citas, adelantos y cancelaciones',
                  'Appointments, deposits & cancellation policy',
                ),
                resumen: context.tr(
                  'Transparencia antes de reservar una consulta',
                  'Transparency before booking a session',
                ),
                contenido: context.tr(
                  'Cuando un profesional solicita adelanto para confirmar una cita, las condiciones, tarifa y monto del adelanto se muestran antes de enviar la solicitud.\n\n'
                      '• Las cancelaciones realizadas con anticipación o por iniciativa del profesional siguen las reglas de devolución registradas en la plataforma.\n'
                      '• Los comprobantes de pago y devolución se almacenan en espacios privados visibles solo para las partes autorizadas.',
                  'When a professional requests a deposit to confirm an appointment, the conditions, consultation fee, and deposit amount are displayed before you submit the request.\n\n'
                      '• Cancellations made in advance or initiated by the professional follow the refund rules registered on the platform.\n'
                      '• Payment and refund receipts are stored in private buckets visible only to authorized parties.',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirTarjetaMarca(BuildContext context, PaletaPsicobloom paleta) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: paleta.colorLavanda,
              shape: BoxShape.circle,
              border: Border.all(
                color: paleta.colorPrincipal.withValues(alpha: 0.35),
                width: 2,
              ),
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/imagenes/icono_psicobloom_definitivo.png',
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Icon(
                  Icons.local_florist_rounded,
                  color: paleta.colorPrincipal,
                  size: 36,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'PsicoBloom',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: paleta.colorPrincipalOscuro,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            context.tr(
              lemaOficial,
              'Your path to well-being begins with a connection.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontStyle: FontStyle.italic,
              height: 1.4,
              color: paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: paleta.colorLavanda.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              context.tr(
                'Versión $versionAplicacion',
                'Version $versionAplicacion',
              ),
              key: const Key('etiquetaVersionPsicoBloom'),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: paleta.colorPrincipalOscuro,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirAvisoOrientacionIa(
    BuildContext context,
    PaletaPsicobloom paleta,
  ) {
    return Container(
      key: const Key('avisoOrientacionIaLegal'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: paleta.colorFondoAdvertencia,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: paleta.colorAdvertencia.withValues(alpha: 0.38),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.psychology_alt_outlined,
            color: paleta.colorAdvertencia,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(
                    'Aviso sobre la orientación inteligente (IA)',
                    'AI Guidance Notice',
                  ),
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: paleta.colorAdvertencia,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  context.tr(
                    'El cuestionario de orientación asistido por inteligencia artificial tiene un fin exclusivamente informativo para sugerir áreas de especialidad. No sustituye un diagnóstico clínico, evaluación psicológica profesional ni atención médica de emergencia.',
                    'The AI-assisted guidance questionnaire is strictly informational to suggest psychology specialties. It does not replace a clinical diagnosis, professional psychological evaluation, or emergency medical care.',
                  ),
                  style: TextStyle(
                    fontSize: 13.2,
                    height: 1.42,
                    color: paleta.colorTexto,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirSeccionLegal({
    required PaletaPsicobloom paleta,
    required Key clave,
    required IconData icono,
    required String titulo,
    required String resumen,
    required String contenido,
  }) {
    return Material(
      key: clave,
      color: paleta.colorSuperficie,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: paleta.colorBorde),
      ),
      child: Theme(
        data: ThemeData(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          iconColor: paleta.colorPrincipal,
          collapsedIconColor: paleta.colorTextoSecundario,
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: paleta.colorLavanda.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icono, color: paleta.colorPrincipalOscuro, size: 20),
          ),
          title: Text(
            titulo,
            style: TextStyle(
              fontSize: 14.8,
              fontWeight: FontWeight.w700,
              color: paleta.colorTexto,
            ),
          ),
          subtitle: Text(
            resumen,
            style: TextStyle(
              fontSize: 12.2,
              color: paleta.colorTextoSecundario,
            ),
          ),
          children: [
            Divider(height: 1, color: paleta.colorBorde),
            const SizedBox(height: 12),
            Text(
              contenido,
              style: TextStyle(
                fontSize: 13.4,
                height: 1.48,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
