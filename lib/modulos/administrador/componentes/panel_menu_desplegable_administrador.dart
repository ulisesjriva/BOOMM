import 'package:flutter/material.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/vistas/componentes_administracion.dart';
import 'package:boom/nucleo/idioma/controlador_idioma_psicobloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Menu lateral izquierdo (Drawer) del rol Administrador.
///
/// Arquitectura alineada con los roles Paciente y Profesional (WCAG 3.2.3) y sin
/// duplicados respecto a la barra inferior (Inicio, Usuarios, Profesionales,
/// Especialidades y Citas) ni respecto a Ajustes:
/// - Mi cuenta y preferencias: Colores y tema visual, Idioma, Cambiar contrasena.
/// - Gestion y control: Mantenimiento y reglas del sistema, Centro de notificaciones.
/// - Respaldo: Lineas de ayuda y crisis.
/// - Pie fijo: Ajustes (notificaciones y legales) y Cerrar sesion con confirmacion.
class PanelMenuDesplegableAdministrador extends StatelessWidget {
  const PanelMenuDesplegableAdministrador({
    super.key,
    required this.perfil,
    required this.totalProfesionalesPendientes,
    required this.totalCitasPendientes,
    this.totalCuentasBloqueadas = 0,
    required this.notificacionesNoLeidas,
    required this.alAbrirPerfilAdmin,
    required this.alAbrirApariencia,
    required this.alAbrirIdioma,
    required this.alCambiarContrasena,
    required this.alAbrirProfesionalesPendientes,
    required this.alAbrirCuentasBloqueadas,
    required this.alAbrirBitacoraActividad,
    this.alAbrirGestionRoles,
    this.alAbrirValidacionDemo,
    required this.alAbrirMantenimiento,
    required this.alAbrirNotificaciones,
    required this.alAbrirApoyoCrisis,
    required this.alAbrirAjustes,
    required this.alSolicitarCierreSesion,
    this.estaCerrandoSesion = false,
  });

  final PerfilUsuario perfil;
  final int totalProfesionalesPendientes;
  final int totalCitasPendientes;
  final int totalCuentasBloqueadas;
  final int notificacionesNoLeidas;
  final VoidCallback alAbrirPerfilAdmin;
  final VoidCallback alAbrirApariencia;
  final VoidCallback alAbrirIdioma;
  final VoidCallback alCambiarContrasena;
  final VoidCallback alAbrirProfesionalesPendientes;
  final VoidCallback alAbrirCuentasBloqueadas;
  final VoidCallback alAbrirBitacoraActividad;
  final VoidCallback? alAbrirGestionRoles;
  final VoidCallback? alAbrirValidacionDemo;
  final VoidCallback alAbrirMantenimiento;
  final VoidCallback alAbrirNotificaciones;
  final VoidCallback alAbrirApoyoCrisis;
  final VoidCallback alAbrirAjustes;
  final VoidCallback alSolicitarCierreSesion;
  final bool estaCerrandoSesion;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final ancho = (MediaQuery.sizeOf(context).width * 0.84).clamp(288.0, 344.0);
    final nombreMostrado = perfil.nombreCompleto.trim().isNotEmpty
        ? perfil.nombreCompleto.trim()
        : context.tr('Administrador', 'Administrator');
    final correoMostrado = perfil.correo.trim();

    return Drawer(
      key: const Key('panelMenuDesplegableAdministrador'),
      width: ancho,
      backgroundColor: paleta.colorSuperficie,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            _construirCabecera(
              context,
              paleta: paleta,
              nombreMostrado: nombreMostrado,
              correoMostrado: correoMostrado,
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
                    clave: const Key('menuAdmin_perfil'),
                    icono: Icons.person_outline_rounded,
                    titulo: context.tr('Mi perfil', 'My profile'),
                    subtitulo: context.tr(
                      'Nombre, apellido y fotografía',
                      'First name, last name, and photo',
                    ),
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirPerfilAdmin();
                    },
                  ),
                  ValueListenableBuilder<TemaAparienciaPsicobloom>(
                    valueListenable: ControladorTemaPsicobloom.instancia,
                    builder: (context, temaActivo, _) {
                      return _ElementoMenuAdministrador(
                        clave: const Key('menuAdmin_apariencia'),
                        icono: Icons.palette_outlined,
                        titulo: context.tr('Colores y tema', 'Colors & theme'),
                        subtitulo: ControladorTemaPsicobloom.etiquetaApariencia(
                          temaActivo,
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
                    builder: (context, idiomaActivo, _) {
                      return _ElementoMenuAdministrador(
                        clave: const Key('menuAdmin_idioma'),
                        icono: Icons.translate_rounded,
                        titulo: context.tr('Idioma', 'Language'),
                        subtitulo: ControladorIdiomaPsicobloom.obtenerEndonimo(
                          idiomaActivo,
                        ),
                        alTocar: () {
                          Navigator.of(context).pop();
                          alAbrirIdioma();
                        },
                      );
                    },
                  ),
                  _ElementoMenuAdministrador(
                    clave: const Key('menuAdmin_cambiarClave'),
                    icono: Icons.lock_reset_rounded,
                    titulo: context.tr('Cambiar contraseña', 'Change password'),
                    subtitulo: context.tr(
                      'Seguridad de tu cuenta',
                      'Account security',
                    ),
                    alTocar: () {
                      Navigator.of(context).pop();
                      alCambiarContrasena();
                    },
                  ),
                  const SizedBox(height: 10),
                  _construirTituloGrupo(
                    paleta,
                    context.tr('Administración', 'Administration'),
                  ),
                  _ElementoMenuAdministrador(
                    clave: const Key('menuAdmin_profPendientes'),
                    icono: Icons.verified_user_outlined,
                    titulo: context.tr(
                      'Solicitudes de profesionales',
                      'Specialist applications',
                    ),
                    subtitulo: context.tr(
                      'Revisar postulaciones pendientes',
                      'Review pending applications',
                    ),
                    contador: totalProfesionalesPendientes > 0
                        ? totalProfesionalesPendientes
                        : null,
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirProfesionalesPendientes();
                    },
                  ),
                  _ElementoMenuAdministrador(
                    clave: const Key('menuAdmin_cuentasBloqueadas'),
                    icono: Icons.person_off_outlined,
                    titulo: context.tr(
                      'Cuentas bloqueadas',
                      'Blocked accounts',
                    ),
                    subtitulo: context.tr(
                      'Pacientes y profesionales deshabilitados',
                      'Disabled patients and specialists',
                    ),
                    contador: totalCuentasBloqueadas > 0
                        ? totalCuentasBloqueadas
                        : null,
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirCuentasBloqueadas();
                    },
                  ),
                  _ElementoMenuAdministrador(
                    clave: const Key('menuAdmin_bitacoraActividad'),
                    icono: Icons.history_rounded,
                    titulo: context.tr(
                      'Historial de acciones administrativas',
                      'Admin action history',
                    ),
                    subtitulo: context.tr(
                      'Consulta y detalle de movimientos',
                      'View events and action details',
                    ),
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirBitacoraActividad();
                    },
                  ),
                  if (alAbrirGestionRoles != null)
                    _ElementoMenuAdministrador(
                      clave: const Key('menuAdmin_gestionRoles'),
                      icono: Icons.admin_panel_settings_outlined,
                      titulo: context.tr('Administradores', 'Administrators'),
                      subtitulo: context.tr(
                        'Consultar y asignar rol administrador',
                        'View and assign administrator role',
                      ),
                      alTocar: () {
                        Navigator.of(context).pop();
                        alAbrirGestionRoles!();
                      },
                    ),
                  if (alAbrirValidacionDemo != null)
                    _ElementoMenuAdministrador(
                      clave: const Key('menuAdmin_validacionDemo'),
                      icono: Icons.fact_check_outlined,
                      titulo: context.tr(
                        'Validación automática',
                        'Automated validation',
                      ),
                      subtitulo: context.tr(
                        'Demostración con solicitudes ficticias',
                        'Demo with fictitious applications',
                      ),
                      alTocar: () {
                        Navigator.of(context).pop();
                        alAbrirValidacionDemo!();
                      },
                    ),
                  const SizedBox(height: 10),
                  _construirTituloGrupo(
                    paleta,
                    context.tr('Sistema', 'System'),
                  ),
                  _ElementoMenuAdministrador(
                    clave: const Key('menuAdmin_notificaciones'),
                    icono: Icons.notifications_none_rounded,
                    titulo: context.tr(
                      'Notificaciones administrativas',
                      'Admin notifications',
                    ),
                    subtitulo: context.tr(
                      'Alertas y solicitudes recientes',
                      'Recent alerts and requests',
                    ),
                    contador: notificacionesNoLeidas > 0
                        ? notificacionesNoLeidas
                        : null,
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirNotificaciones();
                    },
                  ),
                  _ElementoMenuAdministrador(
                    clave: const Key('menuAdmin_mantenimiento'),
                    icono: Icons.policy_outlined,
                    titulo: context.tr(
                      'Estado y políticas',
                      'Status & policies',
                    ),
                    subtitulo: context.tr(
                      'Servicios, alertas, respaldo y reglas',
                      'Services, alerts, backups & rules',
                    ),
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirMantenimiento();
                    },
                  ),
                  _ElementoMenuAdministrador(
                    clave: const Key('menuAdmin_apoyoCrisis'),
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
                      alAbrirApoyoCrisis();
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
                  OutlinedButton.icon(
                    key: const Key('menuAdmin_ajustes'),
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
                    key: const Key('menuAdmin_cerrarSesion'),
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
  }) {
    return Container(
      color: paleta.colorLavanda.withValues(alpha: 0.48),
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarInicialesOFotoAdmin(
                nombre: nombreMostrado,
                fotoUrl: perfil.fotoUrl,
                diametro: 52,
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
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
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
                    ? context.tr('1 prof. pendiente', '1 pending specialist')
                    : context.tr(
                        '$totalProfesionalesPendientes prof. pendientes',
                        '$totalProfesionalesPendientes pending specialists',
                      ),
              ),
              _MiniIndicadorMenuAdmin(
                icono: Icons.calendar_today_rounded,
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
            letterSpacing: 0.7,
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
    required this.clave,
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.alTocar,
    this.contador,
  });

  final Key clave;
  final IconData icono;
  final String titulo;
  final String subtitulo;
  final VoidCallback alTocar;
  final int? contador;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: clave,
          onTap: alTocar,
          borderRadius: BorderRadius.circular(14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: paleta.colorLavanda.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      icono,
                      size: 20,
                      color: paleta.colorPrincipalOscuro,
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
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.8,
                            color: paleta.colorTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (contador != null && contador! > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: paleta.colorPrincipal,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        contador! > 99 ? '99+' : '$contador',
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
    );
  }
}
