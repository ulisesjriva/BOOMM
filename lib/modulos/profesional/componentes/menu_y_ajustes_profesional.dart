import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_seguridad_cuenta.dart';
import 'package:boom/modulos/paciente/componentes/avatar_paciente.dart';
import 'package:boom/modulos/profesional/modelos/perfil_profesional.dart';
import 'package:boom/nucleo/componentes/dialogo_cambiar_clave.dart';
import 'package:boom/nucleo/componentes/dialogo_eliminar_cuenta.dart';
import 'package:boom/nucleo/componentes/tarjeta_preferencias_notificaciones.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_ajustes_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apoyo_crisis.dart';
import 'package:boom/nucleo/vistas/pantalla_documentos_legales.dart';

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
/// Reune los accesos de configuracion profesional, historial de citas,
/// notificaciones, apoyo en crisis, documentos legales, ajustes y cierre de sesion
/// con objetivos tactiles WCAG 2.2 (>= 48 px) y soporte completo para Noche PsicoBloom.
class PanelMenuDesplegableProfesional extends StatelessWidget {
  const PanelMenuDesplegableProfesional({
    super.key,
    required this.perfil,
    this.perfilDetallado,
    required this.indicePestanaActual,
    required this.totalSolicitudesPendientes,
    required this.totalHorariosActivos,
    required this.notificacionesNoLeidas,
    required this.alSeleccionarPestana,
    required this.alIrASeccionPerfil,
    required this.alAbrirAjustes,
    required this.alAbrirNotificaciones,
    required this.alPrevisualizarPerfil,
    required this.alSolicitarCierreSesion,
    this.alAbrirHistorialCitas,
    this.alAbrirApoyoCrisis,
    this.alAbrirDocumentosLegales,
    this.estaCerrandoSesion = false,
  });

  final PerfilUsuario perfil;
  final PerfilProfesional? perfilDetallado;
  final int indicePestanaActual;
  final int totalSolicitudesPendientes;
  final int totalHorariosActivos;
  final int notificacionesNoLeidas;
  final ValueChanged<int> alSeleccionarPestana;
  final ValueChanged<SeccionPerfilProfesional> alIrASeccionPerfil;
  final VoidCallback alAbrirAjustes;
  final VoidCallback alAbrirNotificaciones;
  final VoidCallback alPrevisualizarPerfil;
  final VoidCallback alSolicitarCierreSesion;
  final VoidCallback? alAbrirHistorialCitas;
  final VoidCallback? alAbrirApoyoCrisis;
  final VoidCallback? alAbrirDocumentosLegales;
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
                  _construirTituloGrupo(paleta, 'Mi perfil y configuración'),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_datos'),
                    icono: Icons.badge_outlined,
                    titulo: 'Mi cuenta y datos personales',
                    subtitulo: 'Nombre, foto, registro, experiencia y enfoque',
                    seleccionado: indicePestanaActual == 3,
                    alTocar: () {
                      Navigator.of(context).pop();
                      alIrASeccionPerfil(
                        SeccionPerfilProfesional.datosProfesionales,
                      );
                    },
                  ),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_especialidades'),
                    icono: Icons.psychology_outlined,
                    titulo: 'Especialidades y servicios',
                    subtitulo: 'Áreas de atención y servicios ofrecidos',
                    alTocar: () {
                      Navigator.of(context).pop();
                      alIrASeccionPerfil(
                        SeccionPerfilProfesional.especialidadesServicios,
                      );
                    },
                  ),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_consultorio'),
                    icono: Icons.location_on_outlined,
                    titulo: 'Modalidad y consultorio',
                    subtitulo: 'Presencial, virtual, híbrida y ubicación',
                    alTocar: () {
                      Navigator.of(context).pop();
                      alIrASeccionPerfil(
                        SeccionPerfilProfesional.modalidadConsultorio,
                      );
                    },
                  ),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_cobro'),
                    icono: Icons.qr_code_2_rounded,
                    titulo: 'Cobro y adelanto (USD)',
                    subtitulo: 'Tarifa, adelanto y código QR bancario',
                    alTocar: () {
                      Navigator.of(context).pop();
                      alIrASeccionPerfil(
                        SeccionPerfilProfesional.cobroAdelanto,
                      );
                    },
                  ),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_horarios'),
                    icono: Icons.upload_file_rounded,
                    titulo: 'Importar y exportar horarios',
                    subtitulo: 'Archivos CSV, Excel (.xlsx) y PDF',
                    alTocar: () {
                      Navigator.of(context).pop();
                      alIrASeccionPerfil(
                        SeccionPerfilProfesional.archivosHorarios,
                      );
                    },
                  ),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_telegram'),
                    icono: Icons.send_outlined,
                    titulo: 'Avisos por Telegram',
                    subtitulo:
                        'Vincula tu bot para recibir alertas al instante',
                    alTocar: () {
                      Navigator.of(context).pop();
                      alIrASeccionPerfil(SeccionPerfilProfesional.telegram);
                    },
                  ),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_vistaPrevia'),
                    icono: Icons.visibility_outlined,
                    titulo: 'Vista previa pública',
                    subtitulo: 'Mira cómo ven tu ficha los pacientes',
                    alTocar: () {
                      Navigator.of(context).pop();
                      alPrevisualizarPerfil();
                    },
                  ),
                  const SizedBox(height: 12),
                  _construirTituloGrupo(paleta, 'Actividad y consulta'),
                  if (alAbrirHistorialCitas != null)
                    _ElementoMenuProfesional(
                      key: const Key('menuProf_historialCitas'),
                      icono: Icons.history_rounded,
                      titulo: 'Historial de citas',
                      subtitulo: 'Sesiones realizadas, canceladas y adelantos',
                      alTocar: () {
                        Navigator.of(context).pop();
                        alAbrirHistorialCitas!();
                      },
                    ),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_solicitudes'),
                    icono: Icons.assignment_turned_in_outlined,
                    titulo: 'Solicitudes de citas',
                    subtitulo:
                        'Pendientes, confirmadas, rechazadas y canceladas',
                    seleccionado: indicePestanaActual == 1,
                    insignia: totalSolicitudesPendientes > 0
                        ? '$totalSolicitudesPendientes'
                        : null,
                    alTocar: () {
                      Navigator.of(context).pop();
                      alSeleccionarPestana(1);
                    },
                  ),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_agenda'),
                    icono: Icons.calendar_month_outlined,
                    titulo: 'Agenda y disponibilidad',
                    subtitulo: '$totalHorariosActivos horario(s) publicado(s)',
                    seleccionado: indicePestanaActual == 2,
                    alTocar: () {
                      Navigator.of(context).pop();
                      alSeleccionarPestana(2);
                    },
                  ),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_notificaciones'),
                    icono: Icons.notifications_none_rounded,
                    titulo: 'Centro de notificaciones',
                    subtitulo: 'Avisos operativos de tu agenda',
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
                  _construirTituloGrupo(paleta, 'Seguridad y respaldo'),
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_apoyoCrisis'),
                    icono: Icons.health_and_safety_outlined,
                    titulo: 'Apoyo en crisis y seguridad',
                    subtitulo: 'Líneas de emergencia y confidencialidad',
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
                  _ElementoMenuProfesional(
                    key: const Key('menuProf_documentosLegales'),
                    icono: Icons.description_outlined,
                    titulo: 'Documentos legales y Acerca de',
                    subtitulo: 'Privacidad, aviso IA y versión 1.0.0',
                    alTocar: () {
                      Navigator.of(context).pop();
                      if (alAbrirDocumentosLegales != null) {
                        alAbrirDocumentosLegales!();
                      } else {
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const PantallaDocumentosLegales(),
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: paleta.colorBorde),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: ControladorTemaPsicobloom.instancia,
                    builder: (context, modoTema, _) {
                      return OutlinedButton.icon(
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
                          'Ajustes (${ControladorTemaPsicobloom.etiquetaModo(modoTema)})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    },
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
                          ? 'Cerrando sesión...'
                          : 'Cerrar sesión',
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
        ? 'Perfil aprobado'
        : esRechazado
        ? 'Requiere ajustes'
        : 'En revisión';

    return Material(
      color: paleta.colorLavanda.withValues(
        alpha: paleta.esOscuro ? 0.55 : 0.42,
      ),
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
                              Text(
                                etiquetaEstado,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: colorTextoEstado,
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
                    tooltip: 'Cerrar menú',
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
                        ? '1 pendiente'
                        : '$totalSolicitudesPendientes pendientes',
                  ),
                  _MiniIndicadorMenu(
                    icono: Icons.event_available_rounded,
                    texto: totalHorariosActivos == 1
                        ? '1 horario'
                        : '$totalHorariosActivos horarios',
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
  });

  final IconData icono;
  final String titulo;
  final String subtitulo;
  final VoidCallback alTocar;
  final bool seleccionado;
  final String? insignia;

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
                            : paleta.colorLavanda.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        icono,
                        size: 20,
                        color: seleccionado
                            ? paleta.colorSobrePrincipal
                            : paleta.colorPrincipalOscuro,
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

/// Panel responsivo de Ajustes y configuracion del rol profesional.
/// En moviles se abre como hoja modal inferior; en tablet o web ancho como
/// dialogo centrado. Integra Apariencia (Noche PsicoBloom), Notificaciones,
/// configuracion de consulta, Cambiar contraseña, Crisis, Legal y Eliminar cuenta.
class HojaAjustesProfesional extends StatelessWidget {
  const HojaAjustesProfesional({
    super.key,
    required this.perfil,
    this.perfilDetallado,
    required this.servicioNotificaciones,
    this.servicioSeguridad = const ServicioSeguridadCuenta(),
    required this.alIrASeccionPerfil,
    required this.alIrAAgenda,
    required this.alPrevisualizarPerfil,
    required this.alSolicitarCierreSesion,
    this.estaCerrandoSesion = false,
  });

  final PerfilUsuario perfil;
  final PerfilProfesional? perfilDetallado;
  final ServicioNotificacionesSistema servicioNotificaciones;
  final ServicioSeguridadCuenta servicioSeguridad;
  final ValueChanged<SeccionPerfilProfesional> alIrASeccionPerfil;
  final VoidCallback alIrAAgenda;
  final VoidCallback alPrevisualizarPerfil;
  final VoidCallback alSolicitarCierreSesion;
  final bool estaCerrandoSesion;

  static Future<void> mostrar({
    required BuildContext context,
    required PerfilUsuario perfil,
    PerfilProfesional? perfilDetallado,
    required ServicioNotificacionesSistema servicioNotificaciones,
    ServicioSeguridadCuenta servicioSeguridad = const ServicioSeguridadCuenta(),
    required ValueChanged<SeccionPerfilProfesional> alIrASeccionPerfil,
    required VoidCallback alIrAAgenda,
    required VoidCallback alPrevisualizarPerfil,
    required VoidCallback alSolicitarCierreSesion,
    bool estaCerrandoSesion = false,
  }) {
    final paleta = TemaPsicobloom.paleta(context);
    final esPantallaAncha = MediaQuery.sizeOf(context).width >= 720;
    final contenido = HojaAjustesProfesional(
      perfil: perfil,
      perfilDetallado: perfilDetallado,
      servicioNotificaciones: servicioNotificaciones,
      servicioSeguridad: servicioSeguridad,
      alIrASeccionPerfil: alIrASeccionPerfil,
      alIrAAgenda: alIrAAgenda,
      alPrevisualizarPerfil: alPrevisualizarPerfil,
      alSolicitarCierreSesion: alSolicitarCierreSesion,
      estaCerrandoSesion: estaCerrandoSesion,
    );

    if (esPantallaAncha) {
      return showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: paleta.colorFondo,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 28,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 560,
              maxHeight: MediaQuery.sizeOf(context).height * 0.88,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: contenido,
            ),
          ),
        ),
      );
    }

    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: paleta.colorFondo,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: contenido,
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
        ? perfilDetallado!.modalidad.trim()
        : 'Configurar en perfil';

    return SafeArea(
      key: const Key('hojaAjustesProfesional'),
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 10, 10),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: paleta.colorBorde,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: paleta.colorLavanda,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        Icons.settings_outlined,
                        color: paleta.colorPrincipalOscuro,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ajustes del profesional',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: paleta.colorTexto,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Apariencia, alertas y seguridad de tu consulta',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: paleta.colorTextoSecundario,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const Key('botonCerrarHojaAjustesProfesional'),
                      tooltip: 'Cerrar ajustes',
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close_rounded, color: paleta.colorTexto),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(height: 1, color: paleta.colorBorde),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _construirResumenEntorno(paleta, esAprobado: esAprobado),
                  const SizedBox(height: 14),
                  const TarjetaSelectorAparienciaBloom(
                    key: Key('tarjetaAparienciaAjustesProfesional'),
                  ),
                  const SizedBox(height: 14),
                  TarjetaPreferenciasNotificaciones(
                    key: const Key('tarjetaPreferenciasAjustesProfesional'),
                    rol: 'profesional',
                    servicio: servicioNotificaciones,
                  ),
                  const SizedBox(height: 14),
                  _construirTarjetaAccesosConfiguracion(
                    context,
                    paleta,
                    modalidadActual: modalidadActual,
                  ),
                  const SizedBox(height: 14),
                  _construirTarjetaCuentaYSeguridad(context, paleta),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirResumenEntorno(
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
                      ? 'Cuenta profesional verificada y visible en el directorio'
                      : 'Cuenta profesional pendiente de aprobación administrativa',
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
              color: paleta.colorLavanda.withValues(alpha: 0.45),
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
                    'Zona horaria oficial: Ecuador (América/Guayaquil)',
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
            child: Text(
              'Configuración de tu consulta',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: paleta.colorTexto,
              ),
            ),
          ),
          _ElementoMenuProfesional(
            key: const Key('ajusteProf_telegram'),
            icono: Icons.send_outlined,
            titulo: 'Avisos por Telegram',
            subtitulo: 'Conecta o comprueba tu bot de avisos inmediatos',
            alTocar: () {
              Navigator.of(context).pop();
              alIrASeccionPerfil(SeccionPerfilProfesional.telegram);
            },
          ),
          _ElementoMenuProfesional(
            key: const Key('ajusteProf_cobro'),
            icono: Icons.qr_code_2_rounded,
            titulo: 'Cobro, tarifas y QR bancario',
            subtitulo: 'Configura tarifa USD, adelanto opcional y cuenta',
            alTocar: () {
              Navigator.of(context).pop();
              alIrASeccionPerfil(SeccionPerfilProfesional.cobroAdelanto);
            },
          ),
          _ElementoMenuProfesional(
            key: const Key('ajusteProf_consultorio'),
            icono: Icons.location_on_outlined,
            titulo: 'Modalidad y ubicación',
            subtitulo: 'Modalidad actual: $modalidadActual',
            alTocar: () {
              Navigator.of(context).pop();
              alIrASeccionPerfil(SeccionPerfilProfesional.modalidadConsultorio);
            },
          ),
          _ElementoMenuProfesional(
            key: const Key('ajusteProf_horarios'),
            icono: Icons.calendar_month_rounded,
            titulo: 'Importar o exportar horarios',
            subtitulo: 'Gestiona archivos CSV, Excel (.xlsx) y reportes PDF',
            alTocar: () {
              Navigator.of(context).pop();
              alIrASeccionPerfil(SeccionPerfilProfesional.archivosHorarios);
            },
          ),
          _ElementoMenuProfesional(
            key: const Key('ajusteProf_agenda'),
            icono: Icons.event_note_outlined,
            titulo: 'Administrar agenda mensual',
            subtitulo: 'Publica horarios o marca días no laborables',
            alTocar: () {
              Navigator.of(context).pop();
              alIrAAgenda();
            },
          ),
          _ElementoMenuProfesional(
            key: const Key('ajusteProf_vistaPrevia'),
            icono: Icons.visibility_outlined,
            titulo: 'Previsualizar perfil público',
            subtitulo: 'Verifica tu ficha antes de recibir pacientes',
            alTocar: () {
              Navigator.of(context).pop();
              alPrevisualizarPerfil();
            },
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaCuentaYSeguridad(
    BuildContext context,
    PaletaPsicobloom paleta,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Cuenta, seguridad e información',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: paleta.colorTexto,
            ),
          ),
          if (perfil.correo.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Sesión iniciada como ${perfil.correo.trim()}',
              style: TextStyle(
                fontSize: 12.5,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ],
          const SizedBox(height: 8),
          _ElementoMenuProfesional(
            key: const Key('ajusteProf_cambiarClave'),
            icono: Icons.lock_reset_rounded,
            titulo: 'Cambiar contraseña',
            subtitulo: 'Actualiza tu clave de acceso de forma segura',
            alTocar: () => unawaited(
              DialogoCambiarClave.mostrar(context, servicio: servicioSeguridad),
            ),
          ),
          _ElementoMenuProfesional(
            key: const Key('ajusteProf_apoyoCrisis'),
            icono: Icons.health_and_safety_outlined,
            titulo: 'Apoyo en crisis y seguridad',
            subtitulo: 'Líneas de ayuda en Ecuador y confidencialidad',
            alTocar: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const PantallaApoyoCrisis(),
              ),
            ),
          ),
          _ElementoMenuProfesional(
            key: const Key('ajusteProf_documentosLegales'),
            icono: Icons.description_outlined,
            titulo: 'Documentos legales y Acerca de',
            subtitulo:
                'PsicoBloom ${PantallaDocumentosLegales.versionAplicacion} · Privacidad y aviso IA',
            alTocar: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const PantallaDocumentosLegales(),
              ),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('ajusteProf_cerrarSesion'),
            onPressed: estaCerrandoSesion
                ? null
                : () {
                    Navigator.of(context).pop();
                    alSolicitarCierreSesion();
                  },
            style: OutlinedButton.styleFrom(
              foregroundColor: paleta.colorPrincipalOscuro,
              minimumSize: const Size(double.infinity, 48),
              side: BorderSide(color: paleta.colorBorde, width: 1.2),
            ),
            icon: const Icon(Icons.logout_rounded, size: 20),
            label: Text(
              estaCerrandoSesion ? 'Cerrando sesión...' : 'Cerrar sesión',
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            key: const Key('ajusteProf_eliminarCuenta'),
            onPressed: () => unawaited(
              DialogoEliminarCuenta.mostrar(
                context,
                servicio: servicioSeguridad,
              ),
            ),
            style: TextButton.styleFrom(
              foregroundColor: paleta.colorError,
              minimumSize: const Size(double.infinity, 46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: paleta.colorError.withValues(alpha: 0.35),
                ),
              ),
            ),
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            label: const Text(
              'Eliminar mi cuenta',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
