import 'package:flutter/material.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/vistas/componentes_administracion.dart';
import 'package:boom/nucleo/idioma/controlador_idioma_psicobloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/servicios/servicio_soporte_reportes.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Menu lateral izquierdo (Drawer) para el rol administrador en PsicoBloom.
///
/// Combina el diseno y la organizacion por secciones (Mi cuenta, Administracion,
/// Sistema y pie fijo con Ajustes y Cerrar sesion) con los accesos de Reportes
/// y soporte, Notificaciones y Mantenimiento del panel administrativo.
class PanelMenuDesplegableAdministrador extends StatelessWidget {
  const PanelMenuDesplegableAdministrador({
    super.key,
    required this.perfil,
    this.totalProfesionalesPendientes = 0,
    this.totalCitasPendientes = 0,
    this.notificacionesNoLeidas = 0,
    required this.alAbrirPerfilCuenta,
    this.alAbrirApariencia,
    this.alAbrirIdioma,
    this.alCambiarContrasena,
    required this.alAbrirReportesSoporte,
    this.alAbrirSolicitudesProfesionales,
    required this.alAbrirEspecialidades,
    required this.alAbrirGestionEstados,
    required this.alAbrirRegistrosPrueba,
    required this.alAbrirProfesionalesDeshabilitados,
    required this.alAbrirCorreccionesInformacion,
    this.alAbrirNotificaciones,
    required this.alAbrirPreferenciasNotificaciones,
    this.alAbrirMantenimiento,
    this.alAbrirApoyoCrisis,
    this.alAbrirAjustes,
    required this.alCerrarSesion,
    this.estaCerrandoSesion = false,
  });

  final PerfilUsuario perfil;
  final int totalProfesionalesPendientes;
  final int totalCitasPendientes;
  final int notificacionesNoLeidas;
  final VoidCallback alAbrirPerfilCuenta;
  final VoidCallback? alAbrirApariencia;
  final VoidCallback? alAbrirIdioma;
  final VoidCallback? alCambiarContrasena;
  final VoidCallback alAbrirReportesSoporte;
  final VoidCallback? alAbrirSolicitudesProfesionales;
  final VoidCallback alAbrirEspecialidades;
  final VoidCallback alAbrirGestionEstados;
  final VoidCallback alAbrirRegistrosPrueba;
  final VoidCallback alAbrirProfesionalesDeshabilitados;
  final VoidCallback alAbrirCorreccionesInformacion;
  final VoidCallback? alAbrirNotificaciones;
  final VoidCallback alAbrirPreferenciasNotificaciones;
  final VoidCallback? alAbrirMantenimiento;
  final VoidCallback? alAbrirApoyoCrisis;
  final VoidCallback? alAbrirAjustes;
  final VoidCallback alCerrarSesion;
  final bool estaCerrandoSesion;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final anchoPantalla = MediaQuery.sizeOf(context).width;
    final anchoPanel = (anchoPantalla * 0.84).clamp(288.0, 344.0);
    final nombreMostrar = perfil.nombreCompleto.trim().isNotEmpty
        ? perfil.nombreCompleto.trim()
        : context.tr('Administrador PsicoBloom', 'PsicoBloom Administrator');
    final correoMostrar = perfil.correo.trim();

    return Drawer(
      key: const Key('panelMenuDesplegableAdministrador'),
      width: anchoPanel,
      backgroundColor: paleta.colorSuperficie,
      surfaceTintColor: Colors.transparent,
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
              nombreMostrar: nombreMostrar,
              correoMostrar: correoMostrar,
            ),
            Divider(height: 1, color: paleta.colorBorde),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                children: [
                  _construirTituloGrupo(
                    paleta,
                    context.tr('Mi cuenta', 'My account'),
                  ),
                  _ElementoMenuAdministrador(
                    key: const Key('menuAdmin_perfilCuenta'),
                    paleta: paleta,
                    icono: Icons.person_outline_rounded,
                    titulo: context.tr('Mi perfil', 'My profile'),
                    subtitulo: context.tr(
                      'Consulta tu cuenta y seguridad de acceso',
                      'View your account and access security',
                    ),
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirPerfilCuenta();
                    },
                  ),
                  if (alAbrirApariencia != null)
                    ValueListenableBuilder<TemaAparienciaPsicobloom>(
                      valueListenable: ControladorTemaPsicobloom.instancia,
                      builder: (context, temaActivo, _) {
                        return _ElementoMenuAdministrador(
                          key: const Key('menuAdmin_apariencia'),
                          paleta: paleta,
                          icono: Icons.palette_outlined,
                          titulo: context.tr(
                            'Colores y tema',
                            'Colors & theme',
                          ),
                          subtitulo:
                              ControladorTemaPsicobloom.etiquetaApariencia(
                                temaActivo,
                              ),
                          alTocar: () {
                            Navigator.of(context).pop();
                            alAbrirApariencia!();
                          },
                        );
                      },
                    ),
                  if (alAbrirIdioma != null)
                    ValueListenableBuilder<IdiomaPsicobloom>(
                      valueListenable: ControladorIdiomaPsicobloom.instancia,
                      builder: (context, idiomaActivo, _) {
                        return _ElementoMenuAdministrador(
                          key: const Key('menuAdmin_idioma'),
                          paleta: paleta,
                          icono: Icons.translate_rounded,
                          titulo: context.tr('Idioma', 'Language'),
                          subtitulo:
                              ControladorIdiomaPsicobloom.obtenerEndonimo(
                                idiomaActivo,
                              ),
                          alTocar: () {
                            Navigator.of(context).pop();
                            alAbrirIdioma!();
                          },
                        );
                      },
                    ),
                  if (alCambiarContrasena != null)
                    _ElementoMenuAdministrador(
                      key: const Key('menuAdmin_cambiarClave'),
                      paleta: paleta,
                      icono: Icons.lock_reset_rounded,
                      titulo: context.tr(
                        'Cambiar contraseña',
                        'Change password',
                      ),
                      subtitulo: context.tr(
                        'Seguridad de tu cuenta',
                        'Account security',
                      ),
                      alTocar: () {
                        Navigator.of(context).pop();
                        alCambiarContrasena!();
                      },
                    ),
                  const SizedBox(height: 10),
                  _construirTituloGrupo(
                    paleta,
                    context.tr('Administración', 'Administration'),
                  ),
                  ValueListenableBuilder<int>(
                    valueListenable:
                        ServicioSoporteReportes.contadorPendientesAdmin,
                    builder: (_, pendientes, _) => Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: paleta.colorLavanda.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: paleta.colorPrincipal.withValues(alpha: 0.25),
                        ),
                      ),
                      child: _ElementoMenuAdministrador(
                        key: const Key('menuAdmin_reportesSoporte'),
                        paleta: paleta,
                        icono: Icons.support_agent_rounded,
                        titulo: context.tr(
                          'Reportes y soporte',
                          'Reports & support',
                        ),
                        subtitulo: pendientes > 0
                            ? '$pendientes reporte${pendientes == 1 ? '' : 's'} pendiente${pendientes == 1 ? '' : 's'}'
                            : context.tr(
                                'Revisar y resolver reportes enviados',
                                'Review and resolve submitted reports',
                              ),
                        insignia: pendientes > 0
                            ? (pendientes > 99 ? '99+' : '$pendientes')
                            : null,
                        claveInsignia: const Key('badgeReportesMenuAdmin'),
                        alTocar: () {
                          Navigator.of(context).pop();
                          alAbrirReportesSoporte();
                        },
                      ),
                    ),
                  ),
                  if (alAbrirSolicitudesProfesionales != null)
                    _ElementoMenuAdministrador(
                      key: const Key('menuAdmin_profPendientes'),
                      paleta: paleta,
                      icono: Icons.verified_user_outlined,
                      titulo: context.tr(
                        'Solicitudes de profesionales',
                        'Specialist applications',
                      ),
                      subtitulo: context.tr(
                        'Revisar postulaciones pendientes',
                        'Review pending applications',
                      ),
                      insignia: totalProfesionalesPendientes > 0
                          ? (totalProfesionalesPendientes > 99
                                ? '99+'
                                : '$totalProfesionalesPendientes')
                          : null,
                      alTocar: () {
                        Navigator.of(context).pop();
                        alAbrirSolicitudesProfesionales!();
                      },
                    ),
                  _ElementoMenuAdministrador(
                    key: const Key('menuAdmin_especialidades'),
                    paleta: paleta,
                    icono: Icons.menu_book_outlined,
                    titulo: context.tr(
                      'Gestión de especialidades',
                      'Specialties management',
                    ),
                    subtitulo: context.tr(
                      'Crear, editar, activar o desactivar',
                      'Create, edit, activate or deactivate',
                    ),
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirEspecialidades();
                    },
                  ),
                  _ElementoMenuAdministrador(
                    key: const Key('menuAdmin_profDeshabilitados'),
                    paleta: paleta,
                    icono: Icons.medical_services_outlined,
                    titulo: context.tr(
                      'Profesionales deshabilitados',
                      'Disabled specialists',
                    ),
                    subtitulo: context.tr(
                      'Revisar y reactivar cuentas deshabilitadas',
                      'Review and reactivate disabled accounts',
                    ),
                    colorIconoPersonalizado: paleta.colorError,
                    colorFondoIconoPersonalizado: paleta.colorFondoError,
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirProfesionalesDeshabilitados();
                    },
                  ),
                  _ElementoMenuAdministrador(
                    key: const Key('menuAdmin_correcciones'),
                    paleta: paleta,
                    icono: Icons.edit_note_rounded,
                    titulo: context.tr(
                      'Correcciones de información',
                      'Information corrections',
                    ),
                    subtitulo: context.tr(
                      'Ajustar nombre, apellido o registro',
                      'Adjust name, last name or license',
                    ),
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirCorreccionesInformacion();
                    },
                  ),
                  const SizedBox(height: 10),
                  _construirTituloGrupo(
                    paleta,
                    context.tr('Sistema', 'System'),
                  ),
                  if (alAbrirNotificaciones != null)
                    _ElementoMenuAdministrador(
                      key: const Key('menuAdmin_notificaciones'),
                      paleta: paleta,
                      icono: Icons.notifications_none_rounded,
                      titulo: context.tr(
                        'Notificaciones administrativas',
                        'Admin notifications',
                      ),
                      subtitulo: context.tr(
                        'Alertas y solicitudes recientes',
                        'Recent alerts and requests',
                      ),
                      insignia: notificacionesNoLeidas > 0
                          ? (notificacionesNoLeidas > 99
                                ? '99+'
                                : '$notificacionesNoLeidas')
                          : null,
                      alTocar: () {
                        Navigator.of(context).pop();
                        alAbrirNotificaciones!();
                      },
                    ),
                  _ElementoMenuAdministrador(
                    key: const Key('menuAdmin_preferenciasNotificaciones'),
                    paleta: paleta,
                    icono: Icons.notifications_active_outlined,
                    titulo: context.tr(
                      'Preferencias de notificaciones',
                      'Notification preferences',
                    ),
                    subtitulo: context.tr(
                      'Configurar alertas push del panel',
                      'Configure panel push alerts',
                    ),
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirPreferenciasNotificaciones();
                    },
                  ),
                  _ElementoMenuAdministrador(
                    key: const Key('menuAdmin_estados'),
                    paleta: paleta,
                    icono: Icons.flag_outlined,
                    titulo: context.tr(
                      'Gestión de estados',
                      'Status management',
                    ),
                    subtitulo: context.tr(
                      'Transiciones válidas de citas y cuentas',
                      'Valid appointment and account transitions',
                    ),
                    colorIconoPersonalizado: paleta.colorSecundario,
                    colorFondoIconoPersonalizado: paleta.colorMenta,
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirGestionEstados();
                    },
                  ),
                  _ElementoMenuAdministrador(
                    key: const Key('menuAdmin_registrosPrueba'),
                    paleta: paleta,
                    icono: Icons.science_outlined,
                    titulo: context.tr('Registros de prueba', 'Test records'),
                    subtitulo: context.tr(
                      'Criterio de integridad antes de depurar',
                      'Integrity criteria before cleanup',
                    ),
                    colorIconoPersonalizado: paleta.colorAdvertencia,
                    colorFondoIconoPersonalizado: paleta.colorFondoAdvertencia,
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirRegistrosPrueba();
                    },
                  ),
                  if (alAbrirMantenimiento != null)
                    _ElementoMenuAdministrador(
                      key: const Key('botonMantenimientoAdmin'),
                      paleta: paleta,
                      icono: Icons.policy_outlined,
                      titulo: context.tr(
                        'Mantenimiento de información',
                        'Information maintenance',
                      ),
                      subtitulo: context.tr(
                        'Ver todas las herramientas de configuración',
                        'View all configuration tools',
                      ),
                      alTocar: () {
                        Navigator.of(context).pop();
                        alAbrirMantenimiento!();
                      },
                    ),
                  if (alAbrirApoyoCrisis != null)
                    _ElementoMenuAdministrador(
                      key: const Key('menuAdmin_apoyoCrisis'),
                      paleta: paleta,
                      icono: Icons.health_and_safety_outlined,
                      titulo: context.tr(
                        'Líneas de ayuda y crisis',
                        'Crisis & emergency lines',
                      ),
                      subtitulo: context.tr(
                        'ECU 911, Ministerio de Salud y confidencialidad',
                        'ECU 911, Ministry of Health & confidentiality',
                      ),
                      alTocar: () {
                        Navigator.of(context).pop();
                        alAbrirApoyoCrisis!();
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
                  if (alAbrirAjustes != null) ...[
                    OutlinedButton.icon(
                      key: const Key('menuAdmin_ajustes'),
                      onPressed: () {
                        Navigator.of(context).pop();
                        alAbrirAjustes!();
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
                  ],
                  TextButton.icon(
                    key: const Key('menuAdmin_cerrarSesion'),
                    onPressed: estaCerrandoSesion
                        ? null
                        : () {
                            Navigator.of(context).pop();
                            alCerrarSesion();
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
    required String nombreMostrar,
    required String correoMostrar,
  }) {
    return Material(
      color: paleta.colorLavanda.withValues(alpha: 0.48),
      child: InkWell(
        onTap: () {
          Navigator.of(context).pop();
          alAbrirPerfilCuenta();
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AvatarInicialesOFotoAdmin(
                    nombre: nombreMostrar,
                    fotoUrl: perfil.fotoUrl,
                    diametro: 52,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nombreMostrar,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: paleta.colorTexto,
                          ),
                        ),
                        if (correoMostrar.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            correoMostrar,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.2,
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
                            color: paleta.colorFondoExito,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: paleta.colorExito.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.admin_panel_settings_rounded,
                                size: 13,
                                color: paleta.colorExito,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  context.tr(
                                    'Administrador activo',
                                    'Active administrator',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: paleta.colorExito,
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
                    key: const Key('botonCerrarMenuAdministrador'),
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
                  _MiniIndicadorMenuAdmin(
                    icono: Icons.pending_actions_rounded,
                    texto: totalProfesionalesPendientes == 1
                        ? context.tr(
                            '1 prof. pendiente',
                            '1 pending specialist',
                          )
                        : context.tr(
                            '$totalProfesionalesPendientes prof. pendientes',
                            '$totalProfesionalesPendientes pending specialists',
                          ),
                  ),
                  _MiniIndicadorMenuAdmin(
                    icono: Icons.event_note_rounded,
                    texto: totalCitasPendientes == 1
                        ? context.tr('1 cita pendiente', '1 pending appt')
                        : context.tr(
                            '$totalCitasPendientes citas pendientes',
                            '$totalCitasPendientes pending appts',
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

class _MiniIndicadorMenuAdmin extends StatelessWidget {
  const _MiniIndicadorMenuAdmin({required this.icono, required this.texto});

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
          Icon(icono, size: 14, color: paleta.colorPrincipalOscuro),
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

class _ElementoMenuAdministrador extends StatelessWidget {
  const _ElementoMenuAdministrador({
    super.key,
    required this.paleta,
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.alTocar,
    this.insignia,
    this.claveInsignia,
    this.colorIconoPersonalizado,
    this.colorFondoIconoPersonalizado,
  });

  final PaletaPsicobloom paleta;
  final IconData icono;
  final String titulo;
  final String subtitulo;
  final VoidCallback alTocar;
  final String? insignia;
  final Key? claveInsignia;
  final Color? colorIconoPersonalizado;
  final Color? colorFondoIconoPersonalizado;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        button: true,
        label: insignia != null ? '$titulo ($insignia)' : titulo,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: alTocar,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 54),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color:
                            colorFondoIconoPersonalizado ??
                            paleta.colorLavanda.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        icono,
                        size: 20,
                        color:
                            colorIconoPersonalizado ??
                            paleta.colorPrincipalOscuro,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.2,
                              fontWeight: FontWeight.w700,
                              color: paleta.colorTexto,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            subtitulo,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.8,
                              color: paleta.colorTextoSecundario,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (insignia != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        key: claveInsignia,
                        constraints: const BoxConstraints(
                          minWidth: 22,
                          minHeight: 22,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: paleta.colorPrincipal,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          insignia!,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: paleta.colorSobrePrincipal,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 19,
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
