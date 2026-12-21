import 'package:flutter/material.dart';

import 'package:boom/nucleo/componentes/tarjeta_preferencias_notificaciones.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla de Mantenimiento de informacion del modulo Administrador.
/// Agrupa accesos a Especialidades, Profesionales deshabilitados, referencia de
/// estados validos, aviso sobre registros de prueba y correcciones autorizadas.
class PantallaMantenimientoAdministracion extends StatelessWidget {
  final VoidCallback alAbrirEspecialidades;
  final VoidCallback alAbrirProfesionalesDeshabilitados;
  final VoidCallback alAbrirUsuariosParaCorreccion;
  final ServicioNotificacionesSistema servicioNotificaciones;

  const PantallaMantenimientoAdministracion({
    super.key,
    required this.alAbrirEspecialidades,
    required this.alAbrirProfesionalesDeshabilitados,
    required this.alAbrirUsuariosParaCorreccion,
    this.servicioNotificaciones = const ServicioNotificacionesSistema(),
  });

  void _mostrarGestionEstados(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        backgroundColor: context.paleta.colorSuperficie,
        title: Text(
          contextoDialogo.tr(
            'Estados válidos del sistema',
            'Valid system states',
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                contextoDialogo.tr('Flujo de citas:', 'Appointment flow:'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                contextoDialogo.tr(
                  '• pendiente → confirmada / rechazada / cancelada\n'
                      '• confirmada → cancelada / finalizada\n'
                      '• rechazada, cancelada y finalizada son estados finales.',
                  '• pending → confirmed / declined / cancelled\n'
                      '• confirmed → cancelled / completed\n'
                      '• declined, cancelled, and completed are final states.',
                ),
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 12),
              Text(
                contextoDialogo.tr(
                  'Aprobación profesional (separada de activación):',
                  'Specialist approval (separate from activation):',
                ),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                contextoDialogo.tr(
                  '• pendiente → aprobado / rechazado (con motivo).\n'
                      '• Reactivar una cuenta deshabilitada no aprueba automáticamente su perfil.',
                  '• pending → approved / declined (with reason).\n'
                      '• Reactivating a disabled account does not automatically approve their profile.',
                ),
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 12),
              Text(
                contextoDialogo.tr('Control de cuentas:', 'Account control:'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                contextoDialogo.tr(
                  '• El modelo actual distingue únicamente cuenta activa o inactiva (cuenta_activa), conservando historiales y protegiendo al último administrador.',
                  '• The current model distinguishes active or inactive accounts (cuenta_activa), preserving histories and protecting the last active administrator.',
                ),
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(contextoDialogo),
            child: Text(contextoDialogo.tr('Entendido', 'Got it')),
          ),
        ],
      ),
    );
  }

  void _mostrarRegistrosDePrueba(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        backgroundColor: context.paleta.colorSuperficie,
        title: Text(contextoDialogo.tr('Registros de prueba', 'Test records')),
        content: SingleChildScrollView(
          child: Text(
            contextoDialogo.tr(
              'El esquema actual de PsicoBloom no incluye una marca explícita '
                  'y fiable (como un campo booleano dedicado en base de datos) para '
                  'distinguir registros de prueba de cuentas reales.\n\n'
                  'Por seguridad e integridad, no se deducen registros por nombre, '
                  'correo o fecha ni se habilita una eliminación masiva sin esa '
                  'identificación explícita en el servidor.',
              'PsicoBloom\'s current schema does not include an explicit, reliable '
                  'flag (such as a dedicated boolean column in the database) to '
                  'distinguish test records from real accounts.\n\n'
                  'For safety and integrity, records are not guessed by name, email, '
                  'or date, and bulk deletion is disabled without explicit server marking.',
            ),
            style: const TextStyle(fontSize: 13.5, height: 1.4),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(contextoDialogo),
            child: Text(contextoDialogo.tr('Cerrar', 'Close')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.paleta.colorFondo,
      appBar: AppBar(
        title: Text(
          context.tr('Mantenimiento de información', 'System maintenance'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            context.tr(
              'Administra la información general de la aplicación.',
              'Manage general platform settings and reference rules.',
            ),
            style: TextStyle(
              fontSize: 13.5,
              color: context.paleta.colorTextoSecundario,
            ),
          ),
          const SizedBox(height: 16),
          _TarjetaMantenimiento(
            key: const Key('mantenimiento_especialidades'),
            icono: Icons.menu_book_outlined,
            colorIcono: context.paleta.colorPrincipal,
            colorFondo: context.paleta.colorLavanda.withValues(alpha: 0.65),
            titulo: context.tr(
              'Gestión de especialidades',
              'Specialty management',
            ),
            subtitulo: context.tr(
              'Crear, editar, activar o desactivar especialidades.',
              'Create, edit, activate, or deactivate specialties.',
            ),
            alPresionar: () {
              Navigator.pop(context);
              alAbrirEspecialidades();
            },
          ),
          const SizedBox(height: 12),
          _TarjetaMantenimiento(
            key: const Key('mantenimiento_estados'),
            icono: Icons.flag_outlined,
            colorIcono: context.paleta.colorSecundario,
            colorFondo: context.paleta.colorMenta.withValues(alpha: 0.75),
            titulo: context.tr('Gestión de estados', 'State transitions'),
            subtitulo: context.tr(
              'Consultar las transiciones válidas de citas y cuentas.',
              'View valid appointment and account state transitions.',
            ),
            alPresionar: () => _mostrarGestionEstados(context),
          ),
          const SizedBox(height: 12),
          _TarjetaMantenimiento(
            key: const Key('mantenimiento_registrosPrueba'),
            icono: Icons.science_outlined,
            colorIcono: context.paleta.colorAdvertencia,
            colorFondo: context.paleta.colorFondoAdvertencia,
            titulo: context.tr('Registros de prueba', 'Test records'),
            subtitulo: context.tr(
              'Requiere marca explícita en servidor antes de depurar.',
              'Requires an explicit server flag before cleanup.',
            ),
            alPresionar: () => _mostrarRegistrosDePrueba(context),
          ),
          const SizedBox(height: 12),
          _TarjetaMantenimiento(
            key: const Key('mantenimiento_profDeshabilitados'),
            icono: Icons.medical_services_outlined,
            colorIcono: context.paleta.colorError,
            colorFondo: context.paleta.colorFondoError.withValues(alpha: 0.8),
            titulo: context.tr(
              'Profesionales deshabilitados',
              'Disabled specialists',
            ),
            subtitulo: context.tr(
              'Revisar y reactivar cuentas deshabilitadas.',
              'Review and reactivate disabled specialist accounts.',
            ),
            alPresionar: () {
              Navigator.pop(context);
              alAbrirProfesionalesDeshabilitados();
            },
          ),
          const SizedBox(height: 12),
          _TarjetaMantenimiento(
            key: const Key('mantenimiento_correcciones'),
            icono: Icons.edit_note_rounded,
            colorIcono: context.paleta.colorPrincipalOscuro,
            colorFondo: context.paleta.colorLavanda.withValues(alpha: 0.5),
            titulo: context.tr(
              'Correcciones de información',
              'Account data fixes',
            ),
            subtitulo: context.tr(
              'Ajustar nombre, apellido o registro desde Usuarios.',
              'Update name, surname, or license number from Users.',
            ),
            alPresionar: () {
              Navigator.pop(context);
              alAbrirUsuariosParaCorreccion();
            },
          ),
          const SizedBox(height: 16),
          TarjetaPreferenciasNotificaciones(
            key: const Key('tarjetaPreferenciasNotificacionesAdmin'),
            rol: 'administrador',
            servicio: servicioNotificaciones,
          ),
        ],
      ),
    );
  }
}

class _TarjetaMantenimiento extends StatelessWidget {
  final IconData icono;
  final Color colorIcono;
  final Color colorFondo;
  final String titulo;
  final String subtitulo;
  final VoidCallback alPresionar;

  const _TarjetaMantenimiento({
    super.key,
    required this.icono,
    required this.colorIcono,
    required this.colorFondo,
    required this.titulo,
    required this.subtitulo,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: colorFondo,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: alPresionar,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: context.paleta.colorBorde.withValues(alpha: 0.7),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: context.paleta.colorSuperficie,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icono, color: colorIcono, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: context.paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitulo,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.paleta.colorTextoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: context.paleta.colorTextoSecundario,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
