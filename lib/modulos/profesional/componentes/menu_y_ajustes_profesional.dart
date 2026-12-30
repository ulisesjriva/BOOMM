import 'package:flutter/material.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_seguridad_cuenta.dart';
import 'package:boom/modulos/paciente/componentes/avatar_paciente.dart';
import 'package:boom/modulos/profesional/modelos/perfil_profesional.dart';
import 'package:boom/nucleo/idioma/controlador_idioma_psicobloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_ajustes_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apoyo_crisis.dart';
import 'package:boom/nucleo/vistas/pantalla_idioma_psicobloom.dart';

/// Secciones navegables dentro de la pantalla de Perfil del profesional.
enum SeccionPerfilProfesional {
  fotografia,
  datosProfesionales,
  notificaciones,
  telegram,
  especialidadesServicios,
  modalidadConsultorio,
  archivosHorarios,
  cobroAdelanto,
  cerrarSesion,
}

/// Menu lateral izquierdo (Drawer hamburguesa) para el rol profesional.
/// Reune accesos de cuenta personal, apariencia, cambio de contraseña,
/// actividad secundaria, lineas de ayuda en crisis, ajustes y cierre de sesion
/// sin duplicar la barra inferior ni las configuraciones de Ajustes.
class PanelMenuDesplegableProfesional extends StatelessWidget {
  const PanelMenuDesplegableProfesional({
    super.key,
    required this.perfil,
    this.perfilDetallado,
    required this.indicePestanaActual,
    required this.totalSolicitudesPendientes,
    required this.totalHorariosActivos,
    required this.notificacionesNoLeidas,
    required this.alIrASeccionPerfil,
    required this.alAbrirApariencia,
    this.alAbrirIdioma,
    required this.alCambiarContrasena,
    required this.alAbrirAjustes,
    required this.alAbrirNotificaciones,
    required this.alPrevisualizarPerfil,
    required this.alSolicitarCierreSesion,
    this.alAbrirHistorialCitas,
    this.alAbrirApoyoCrisis,
    this.alAbrirAyudaSoporte,
    this.estaCerrandoSesion = false,
  });

  final PerfilUsuario perfil;
  final PerfilProfesional? perfilDetallado;
  final int indicePestanaActual;
  final int totalSolicitudesPendientes;
  final int totalHorariosActivos;
  final int notificacionesNoLeidas;
  final ValueChanged<SeccionPerfilProfesional> alIrASeccionPerfil;
  final VoidCallback alAbrirApariencia;
  final VoidCallback? alAbrirIdioma;
  final VoidCallback alCambiarContrasena;
  final VoidCallback alAbrirAjustes;
  final VoidCallback alAbrirNotificaciones;
  final VoidCallback alPrevisualizarPerfil;
  final VoidCallback alSolicitarCierreSesion;
  final VoidCallback? alAbrirHistorialCitas;
  final VoidCallback? alAbrirApoyoCrisis;
  final VoidCallback? alAbrirAyudaSoporte;
  final bool estaCerrandoSesion;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final anchoPantalla = MediaQuery.sizeOf(context).width;
    final anchoPanel = (anchoPantalla * 0.86).clamp(288.0, 360.0);
    final nombreMostrado =
        perfilDetallado?.nombreCompleto.trim().isNotEmpty == true
        ? perfilDetallado!.nombreCompleto.trim()
        : perfil.nombreCompleto.trim().isNotEmpty
        ? perfil.nombreCompleto.trim()
        : 'Profesional PsicoBloom';
    final correoMostrado = perfil.correo.trim();
    final aprobacion = perfil.aprobacion.trim().toLowerCase();

    return Drawer(
      key: const Key('panelMenuDesplegableProfesional'),
      width: anchoPanel,
      backgroundColor: paleta.colorSuperficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _construirCabecera(
              context,
              paleta: paleta,
              nombreMostrado: nombreMostrado,
              correoMostrado: correoMostrado,
              aprobacion: aprobacion,
            ),
            Divider(height: 1, color: paleta.colorBorde),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                children: [
                  _construirTituloGrupo(
                    paleta,
                    context.tr('Mi perfil y cuenta', 'My profile & account'),
                  ),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_datos'),
                    icono: Icons.badge_outlined,
                    titulo: context.tr('Datos de mi perfil', 'My profile info'),
                    subtitulo: context.tr(
                      'Edita tu nombre, foto, registro y enfoque',
                      'Edit your name, photo, license, and approach',
                    ),
                    seleccionado: indicePestanaActual == 3,
                    alTocar: () {
                      Navigator.of(context).pop();
                      alIrASeccionPerfil(
                        SeccionPerfilProfesional.datosProfesionales,
                      );
                    },
                  ),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_vistaPrevia'),
                    icono: Icons.visibility_outlined,
                    titulo: context.tr(
                      'Ver cómo me ven los pacientes',
                      'View public profile',
                    ),
                    subtitulo: context.tr(
                      'Vista previa de tu ficha en el directorio',
                      'Preview how patients see your listing',
                    ),
                    alTocar: () {
                      Navigator.of(context).pop();
                      alPrevisualizarPerfil();
                    },
                  ),
                  ValueListenableBuilder<TemaAparienciaPsicobloom>(
                    valueListenable: ControladorTemaPsicobloom.instancia,
                    builder: (_, apariencia, _) {
                      final etiquetaTema =
                          ControladorTemaPsicobloom.etiquetaApariencia(
                            apariencia,
                          );
                      return _ElementoMenuProfesional(
                        key: const Key('menuProf_apariencia'),
                        icono: Icons.palette_outlined,
                        titulo: context.tr(
                          'Colores y tema visual',
                          'Colors & visual theme',
                        ),
                        subtitulo: context.tr(
                          'Tema actual: $etiquetaTema',
                          'Current theme: $etiquetaTema',
                        ),
                        alTocar: () {
                          Navigator.of(context).pop();
                          alAbrirApariencia();
                        },
                      );
                    },
                  ),
                  ValueListenableBuilder<IdiomaPsicobloom>(
                    valueListenable: ControladorIdiomaPsicobloom.instancia,
                    builder: (_, idioma, _) {
                      return _ElementoMenuProfesional(
                        key: const Key('menuProf_idioma'),
                        icono: Icons.language_rounded,
                        titulo: context.tr('Idioma', 'Language'),
                        subtitulo: ControladorIdiomaPsicobloom.obtenerEndonimo(
                          idioma,
                        ),
                        alTocar: () {
                          Navigator.of(context).pop();
                          if (alAbrirIdioma != null) {
                            alAbrirIdioma!();
                          } else {
                            Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    const PantallaIdiomaPsicobloom(),
                              ),
                            );
                          }
                        },
                      );
                    },
                  ),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_cambiarClave'),
                    icono: Icons.lock_reset_rounded,
                    titulo: context.tr('Cambiar contraseña', 'Change password'),
                    subtitulo: context.tr(
                      'Actualiza tu clave de acceso de forma segura',
                      'Update your password securely',
                    ),
                    alTocar: () {
                      Navigator.of(context).pop();
                      alCambiarContrasena();
                    },
                  ),
                  const SizedBox(height: 12),
                  _construirTituloGrupo(
                    paleta,
                    context.tr('Mi actividad', 'My activity'),
                  ),
                  if (alAbrirHistorialCitas != null)
                    _ElementoMenuProfesional(
                      key: const Key('menuProf_historialCitas'),
                      icono: Icons.history_rounded,
                      titulo: context.tr(
                        'Historial de citas',
                        'Appointment history',
                      ),
                      subtitulo: context.tr(
                        'Revisa sesiones pasadas, canceladas y adelantos',
                        'Review past sessions, cancellations, and deposits',
                      ),
                      alTocar: () {
                        Navigator.of(context).pop();
                        alAbrirHistorialCitas!();
                      },
                    ),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_notificaciones'),
                    icono: Icons.notifications_none_rounded,
                    titulo: context.tr('Notificaciones', 'Notifications'),
                    subtitulo: context.tr(
                      'Avisos recientes de solicitudes y agenda',
                      'Recent alerts for requests and schedule',
                    ),
                    insignia: notificacionesNoLeidas > 0
                        ? (notificacionesNoLeidas > 9
                              ? '9+'
                              : '$notificacionesNoLeidas')
                        : null,
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirNotificaciones();
                    },
                  ),
                  const SizedBox(height: 12),
                  _construirTituloGrupo(
                    paleta,
                    context.tr('Ayuda y emergencias', 'Help & emergencies'),
                  ),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_apoyoCrisis'),
                    icono: Icons.health_and_safety_outlined,
                    titulo: context.tr(
                      'Líneas de ayuda y crisis',
                      'Crisis & emergency support',
                    ),
                    subtitulo: context.tr(
                      'ECU 911, soporte emocional y confidencialidad',
                      'ECU 911, emotional support, and confidentiality',
                    ),
                    colorIconoPersonalizado: paleta.colorSecundario,
                    colorFondoIconoPersonalizado: paleta.colorMenta,
                    alTocar: () {
                      Navigator.of(context).pop();
                      if (alAbrirApoyoCrisis != null) {
                        alAbrirApoyoCrisis!();
                      } else {
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const PantallaApoyoCrisis(),
                          ),
                        );
                      }
                    },
                  ),
                  if (alAbrirAyudaSoporte != null) ...[
                    const SizedBox(height: 6),
                    Container(
                      decoration: BoxDecoration(
                        color: paleta.colorLavanda.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: paleta.colorPrincipal.withValues(alpha: 0.25),
                        ),
                      ),
                      child: _ElementoMenuProfesional(
                        key: const Key('menuProf_ayudaSoporte'),
                        icono: Icons.support_agent_rounded,
                        titulo: context.tr('Ayuda y soporte', 'Help & support'),
                        subtitulo: 'adminpsicobloom@gmail.com',
                        alTocar: () {
                          Navigator.of(context).pop();
                          alAbrirAyudaSoporte!();
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Divider(height: 1, color: paleta.colorBorde),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    key: const Key('menuProf_ajustes'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      alAbrirAjustes();
                    },
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 48),
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    icon: const Icon(Icons.settings_outlined, size: 20),
                    label: Text(
                      context.tr('Ajustes', 'Settings'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    key: const Key('menuProf_cerrarSesion'),
                    onPressed: estaCerrandoSesion
                        ? null
                        : () {
                            Navigator.of(context).pop();
                            alSolicitarCierreSesion();
                          },
                    style: TextButton.styleFrom(
                      foregroundColor: paleta.colorError,
                      minimumSize: const Size(double.infinity, 48),
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 20),
                    label: Text(
                      estaCerrandoSesion
                          ? context.tr('Cerrando sesión...', 'Logging out...')
                          : context.tr('Cerrar sesión', 'Log out'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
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

  Widget _construirCabecera(
    BuildContext context, {
    required PaletaPsicobloom paleta,
    required String nombreMostrado,
    required String correoMostrado,
    required String aprobacion,
  }) {
    final bool esAprobado = aprobacion == 'aprobado';
    final bool esRechazado = aprobacion == 'rechazado';
    final Color colorFondoEstado = esAprobado
        ? paleta.colorFondoExito
        : esRechazado
        ? paleta.colorFondoError
        : paleta.colorFondoAdvertencia;
    final Color colorTextoEstado = esAprobado
        ? paleta.colorExito
        : esRechazado
        ? paleta.colorError
        : paleta.colorAdvertencia;
    final IconData iconoEstado = esAprobado
        ? Icons.verified_rounded
        : esRechazado
        ? Icons.error_outline_rounded
        : Icons.hourglass_top_rounded;
    final String etiquetaEstado = esAprobado
        ? context.tr('Perfil aprobado', 'Approved profile')
        : esRechazado
        ? context.tr('Requiere ajustes', 'Needs updates')
        : context.tr('En revisión', 'Under review');

    return Material(
      color: paleta.colorLavanda.withValues(alpha: 0.48),
      child: InkWell(
        onTap: () {
          Navigator.of(context).pop();
          alIrASeccionPerfil(SeccionPerfilProfesional.datosProfesionales);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AvatarPaciente(
                    nombreCompleto: nombreMostrado,
                    fotoUrl: perfilDetallado?.fotoUrl,
                    diametro: 52,
                    anchoBorde: 2,
                    colorBorde: paleta.colorPrincipal.withValues(alpha: 0.35),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nombreMostrado,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: paleta.colorTexto,
                          ),
                        ),
                        if (correoMostrado.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            correoMostrado,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: paleta.colorTextoSecundario,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colorFondoEstado,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: colorTextoEstado.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                iconoEstado,
                                size: 13,
                                color: colorTextoEstado,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  etiquetaEstado,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: colorTextoEstado,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('botonCerrarMenuProfesional'),
                    tooltip: context.tr('Cerrar menú', 'Close menu'),
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: paleta.colorTexto),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _MiniIndicadorMenu(
                    icono: Icons.pending_actions_rounded,
                    texto: totalSolicitudesPendientes == 1
                        ? context.tr('1 pendiente', '1 pending')
                        : context.tr(
                            '$totalSolicitudesPendientes pendientes',
                            '$totalSolicitudesPendientes pending',
                          ),
                  ),
                  _MiniIndicadorMenu(
                    icono: Icons.event_available_rounded,
                    texto: totalHorariosActivos == 1
                        ? context.tr('1 horario', '1 slot')
                        : context.tr(
                            '$totalHorariosActivos horarios',
                            '$totalHorariosActivos slots',
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirTituloGrupo(PaletaPsicobloom paleta, String titulo) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      child: Semantics(
        header: true,
        child: Text(
          titulo.toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: paleta.colorTextoSecundario,
          ),
        ),
      ),
    );
  }
}

class _MiniIndicadorMenu extends StatelessWidget {
  const _MiniIndicadorMenu({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 14, color: paleta.colorPrincipal),
          const SizedBox(width: 5),
          Text(
            texto,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: paleta.colorTexto,
            ),
          ),
        ],
      ),
    );
  }
}

class _ElementoMenuProfesional extends StatelessWidget {
  const _ElementoMenuProfesional({
    super.key,
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.alTocar,
    this.seleccionado = false,
    this.insignia,
    this.colorIconoPersonalizado,
    this.colorFondoIconoPersonalizado,
  });

  final IconData icono;
  final String titulo;
  final String subtitulo;
  final VoidCallback alTocar;
  final bool seleccionado;
  final String? insignia;
  final Color? colorIconoPersonalizado;
  final Color? colorFondoIconoPersonalizado;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        button: true,
        selected: seleccionado,
        label: insignia != null ? '$titulo ($insignia)' : titulo,
        child: Material(
          color: seleccionado
              ? paleta.colorLavanda.withValues(alpha: 0.72)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: alTocar,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: seleccionado
                            ? paleta.colorPrincipal
                            : (colorFondoIconoPersonalizado ??
                                  paleta.colorLavanda.withValues(alpha: 0.65)),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        icono,
                        size: 20,
                        color: seleccionado
                            ? paleta.colorSobrePrincipal
                            : (colorIconoPersonalizado ??
                                  paleta.colorPrincipalOscuro),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titulo,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: seleccionado
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: paleta.colorTexto,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            subtitulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: paleta.colorTextoSecundario,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (insignia != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        constraints: const BoxConstraints(
                          minWidth: 22,
                          minHeight: 22,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          color: paleta.colorPrincipal,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          insignia!,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: paleta.colorSobrePrincipal,
                          ),
                        ),
                      ),
                    ] else
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: paleta.colorTextoSecundario,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pantalla completa de Ajustes del rol profesional sin duplicados con el
/// menu hamburguesa:
/// - Resumen de verificacion y zona horaria oficial
/// - Configuracion de tu consulta (especialidades, consultorio, cobro, horarios)
/// - Alertas y notificaciones (push, recordatorios y Avisos por Telegram)
/// - Informacion legal y version de la aplicacion
/// - Zona de cuenta (eliminacion definitiva con validacion de citas/adelantos)
class HojaAjustesProfesional extends StatelessWidget {
  const HojaAjustesProfesional({
    super.key,
    required this.perfil,
    this.perfilDetallado,
    required this.servicioNotificaciones,
    this.servicioSeguridad = const ServicioSeguridadCuenta(),
    required this.alIrASeccionPerfil,
  });

  final PerfilUsuario perfil;
  final PerfilProfesional? perfilDetallado;
  final ServicioNotificacionesSistema servicioNotificaciones;
  final ServicioSeguridadCuenta servicioSeguridad;
  final ValueChanged<SeccionPerfilProfesional> alIrASeccionPerfil;

  /// Abre Ajustes del profesional en pantalla completa (igual que Paciente).
  static Future<void> mostrar({
    required BuildContext context,
    required PerfilUsuario perfil,
    PerfilProfesional? perfilDetallado,
    required ServicioNotificacionesSistema servicioNotificaciones,
    ServicioSeguridadCuenta servicioSeguridad = const ServicioSeguridadCuenta(),
    required ValueChanged<SeccionPerfilProfesional> alIrASeccionPerfil,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => HojaAjustesProfesional(
          key: const Key('hojaAjustesProfesional'),
          perfil: perfil,
          perfilDetallado: perfilDetallado,
          servicioNotificaciones: servicioNotificaciones,
          servicioSeguridad: servicioSeguridad,
          alIrASeccionPerfil: alIrASeccionPerfil,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final aprobacion = perfil.aprobacion.trim().toLowerCase();
    final esAprobado = aprobacion == 'aprobado';
    final modalidadActual = perfilDetallado?.modalidad.trim().isNotEmpty == true
        ? TraduccionesPsicobloom.etiquetaModalidad(
            perfilDetallado!.modalidad.trim(),
          )
        : context.tr('Configurar en perfil', 'Set up in profile');

    return PantallaAjustesPsicobloom(
      rol: 'profesional',
      titulo: context.tr('Ajustes del profesional', 'Professional settings'),
      perfil: perfil,
      servicioNotificaciones: servicioNotificaciones,
      servicioSeguridad: servicioSeguridad,
      seccionSuperiorRol: _construirResumenEntorno(
        context,
        paleta,
        esAprobado: esAprobado,
      ),
      seccionAdicionalRol: _construirTarjetaAccesosConfiguracion(
        context,
        paleta,
        modalidadActual: modalidadActual,
      ),
      pieNotificacionesRol: _construirTarjetaCanalTelegram(context, paleta),
    );
  }

  Widget _construirResumenEntorno(
    BuildContext context,
    PaletaPsicobloom paleta, {
    required bool esAprobado,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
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
                esAprobado
                    ? Icons.verified_user_outlined
                    : Icons.hourglass_top_rounded,
                size: 18,
                color: esAprobado ? paleta.colorExito : paleta.colorAdvertencia,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  esAprobado
                      ? context.tr(
                          'Cuenta profesional verificada y visible en el directorio',
                          'Verified professional account visible in the directory',
                        )
                      : context.tr(
                          'Cuenta profesional pendiente de aprobación administrativa',
                          'Professional account pending administrative approval',
                        ),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: paleta.colorTexto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: paleta.colorLavanda.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: paleta.colorPrincipal.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.public_rounded,
                  size: 15,
                  color: paleta.colorPrincipalOscuro,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    context.tr(
                      'Zona horaria oficial: Ecuador (América/Guayaquil)',
                      'Official time zone: Ecuador (America/Guayaquil)',
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: paleta.colorPrincipalOscuro,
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

  Widget _construirTarjetaAccesosConfiguracion(
    BuildContext context,
    PaletaPsicobloom paleta, {
    required String modalidadActual,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Semantics(
              header: true,
              child: Text(
                context.tr(
                  'Configuración de tu consulta',
                  'Practice configuration',
                ),
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: paleta.colorPrincipalOscuro,
                ),
              ),
            ),
          ),
          _ElementoMenuProfesional(
            key: const Key('ajusteProf_especialidades'),
            icono: Icons.psychology_outlined,
            titulo: context.tr(
              'Especialidades y servicios',
              'Specialties & services',
            ),
            subtitulo: context.tr(
              'Define tus áreas de atención y servicios ofrecidos',
              'Set your areas of focus and services offered',
            ),
            alTocar: () {
              Navigator.of(context).pop();
              alIrASeccionPerfil(
                SeccionPerfilProfesional.especialidadesServicios,
              );
            },
          ),
          _ElementoMenuProfesional(
            key: const Key('ajusteProf_consultorio'),
            icono: Icons.location_on_outlined,
            titulo: context.tr(
              'Modalidad y consultorio',
              'Modality & office location',
            ),
            subtitulo: context.tr(
              'Modalidad actual: $modalidadActual',
              'Current modality: $modalidadActual',
            ),
            alTocar: () {
              Navigator.of(context).pop();
              alIrASeccionPerfil(SeccionPerfilProfesional.modalidadConsultorio);
            },
          ),
          _ElementoMenuProfesional(
            key: const Key('ajusteProf_cobro'),
            icono: Icons.qr_code_2_rounded,
            titulo: context.tr(
              'Tarifas, adelanto y QR bancario',
              'Fees, deposit & bank QR',
            ),
            subtitulo: context.tr(
              'Configura tarifa USD, adelanto opcional y cuenta',
              'Configure USD fee, optional deposit, and account',
            ),
            alTocar: () {
              Navigator.of(context).pop();
              alIrASeccionPerfil(SeccionPerfilProfesional.cobroAdelanto);
            },
          ),
          _ElementoMenuProfesional(
            key: const Key('ajusteProf_horarios'),
            icono: Icons.upload_file_rounded,
            titulo: context.tr(
              'Importar y exportar horarios',
              'Import & export schedule',
            ),
            subtitulo: context.tr(
              'Gestiona archivos CSV, Excel (.xlsx) y reportes PDF',
              'Manage CSV, Excel (.xlsx), and PDF schedule reports',
            ),
            alTocar: () {
              Navigator.of(context).pop();
              alIrASeccionPerfil(SeccionPerfilProfesional.archivosHorarios);
            },
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaCanalTelegram(
    BuildContext context,
    PaletaPsicobloom paleta,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: _ElementoMenuProfesional(
        key: const Key('ajusteProf_telegram'),
        icono: Icons.send_outlined,
        titulo: context.tr('Avisos por Telegram', 'Telegram alerts'),
        subtitulo: context.tr(
          'Conecta o comprueba tu bot de alertas inmediatas',
          'Connect or verify your instant-alert bot',
        ),
        alTocar: () {
          Navigator.of(context).pop();
          alIrASeccionPerfil(SeccionPerfilProfesional.telegram);
        },
      ),
    );
  }
}
