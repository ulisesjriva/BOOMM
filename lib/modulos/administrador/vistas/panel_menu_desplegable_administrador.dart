import 'package:flutter/material.dart';

import 'package:boom/modulos/paciente/componentes/avatar_paciente.dart';
import 'package:boom/nucleo/idioma/controlador_idioma_psicobloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Menu lateral izquierdo (Drawer) para el rol administrador en PsicoBloom.
/// Reutiliza el estilo visual de paciente y profesional omitiendo opciones
/// exclusivas de citas, favoritos o eliminacion de cuenta.
class PanelMenuDesplegableAdministrador extends StatelessWidget {
  const PanelMenuDesplegableAdministrador({
    super.key,
    required this.nombreCompleto,
    required this.correo,
    this.fotoUrl,
    required this.notificacionesNoLeidas,
    required this.alAbrirMiPerfil,
    required this.alAbrirApariencia,
    required this.alAbrirIdioma,
    required this.alCambiarContrasena,
    required this.alAbrirSolicitudesProfesionales,
    required this.alAbrirGestionUsuarios,
    required this.alAbrirHistorialAcciones,
    required this.alAbrirAdministradores,
    required this.alAbrirValidacionDemo,
    required this.alAbrirNotificaciones,
    required this.alAbrirAjustes,
    required this.alSolicitarCierreSesion,
    this.estaCerrandoSesion = false,
  });

  final String nombreCompleto;
  final String correo;
  final String? fotoUrl;
  final int notificacionesNoLeidas;
  final VoidCallback alAbrirMiPerfil;
  final VoidCallback alAbrirApariencia;
  final VoidCallback alAbrirIdioma;
  final VoidCallback alCambiarContrasena;
  final VoidCallback alAbrirSolicitudesProfesionales;
  final VoidCallback alAbrirGestionUsuarios;
  final VoidCallback alAbrirHistorialAcciones;
  final VoidCallback alAbrirAdministradores;
  final VoidCallback alAbrirValidacionDemo;
  final VoidCallback alAbrirNotificaciones;
  final VoidCallback alAbrirAjustes;
  final VoidCallback alSolicitarCierreSesion;
  final bool estaCerrandoSesion;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final anchoPantalla = MediaQuery.sizeOf(context).width;
    final anchoPanel = (anchoPantalla * 0.86).clamp(288.0, 360.0);
    final nombreMostrar = nombreCompleto.trim().isNotEmpty
        ? nombreCompleto.trim()
        : context.tr('Administrador PsicoBloom', 'PsicoBloom Administrator');
    final correoMostrar = correo.trim();

    return Drawer(
      key: const Key('panelMenuDesplegableAdministrador'),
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
              nombreMostrar: nombreMostrar,
              correoMostrar: correoMostrar,
            ),
            Divider(height: 1, color: paleta.colorBorde),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
                children: [
                  _EtiquetaSeccionMenuAdmin(
                    texto: context.tr('Mi cuenta', 'My account'),
                    paleta: paleta,
                  ),
                  _ElementoMenuAdmin(
                    key: const Key('menuAdmin_miPerfil'),
                    icono: Icons.person_outline_rounded,
                    titulo: context.tr('Mi perfil', 'My profile'),
                    subtitulo: context.tr(
                      'Nombre, apellido y fotografía',
                      'First name, last name & photo',
                    ),
                    paleta: paleta,
                    alPresionar: () => _ejecutar(context, alAbrirMiPerfil),
                  ),
                  _ElementoMenuAdmin(
                    key: const Key('menuAdmin_apariencia'),
                    icono: Icons.palette_outlined,
                    titulo: context.tr(
                      'Colores y tema visual',
                      'Colors & visual theme',
                    ),
                    subtitulo: ControladorTemaPsicobloom.etiquetaApariencia(
                      ControladorTemaPsicobloom.instancia.value,
                    ),
                    paleta: paleta,
                    alPresionar: () => _ejecutar(context, alAbrirApariencia),
                  ),
                  _ElementoMenuAdmin(
                    key: const Key('menuAdmin_idioma'),
                    icono: Icons.translate_rounded,
                    titulo: context.tr('Idioma', 'Language'),
                    subtitulo:
                        ControladorIdiomaPsicobloom.instancia.endonimoActual,
                    paleta: paleta,
                    alPresionar: () => _ejecutar(context, alAbrirIdioma),
                  ),
                  _ElementoMenuAdmin(
                    key: const Key('menuAdmin_cambiarContrasena'),
                    icono: Icons.lock_reset_rounded,
                    titulo: context.tr('Cambiar contraseña', 'Change password'),
                    subtitulo: context.tr(
                      'Seguridad de tu cuenta',
                      'Account security',
                    ),
                    paleta: paleta,
                    alPresionar: () => _ejecutar(context, alCambiarContrasena),
                  ),
                  const SizedBox(height: 10),
                  _EtiquetaSeccionMenuAdmin(
                    texto: context.tr('Administración', 'Administration'),
                    paleta: paleta,
                  ),
                  _ElementoMenuAdmin(
                    key: const Key('menuAdmin_solicitudesProfesionales'),
                    icono: Icons.verified_user_outlined,
                    titulo: context.tr(
                      'Solicitudes de profesionales',
                      'Professional applications',
                    ),
                    paleta: paleta,
                    alPresionar: () =>
                        _ejecutar(context, alAbrirSolicitudesProfesionales),
                  ),
                  _ElementoMenuAdmin(
                    key: const Key('menuAdmin_gestionUsuarios'),
                    icono: Icons.group_outlined,
                    titulo: context.tr(
                      'Gestión de usuarios',
                      'User management',
                    ),
                    paleta: paleta,
                    alPresionar: () =>
                        _ejecutar(context, alAbrirGestionUsuarios),
                  ),
                  _ElementoMenuAdmin(
                    key: const Key('menuAdmin_historialAcciones'),
                    icono: Icons.history_rounded,
                    titulo: context.tr(
                      'Historial de acciones administrativas',
                      'Administrative action history',
                    ),
                    paleta: paleta,
                    alPresionar: () =>
                        _ejecutar(context, alAbrirHistorialAcciones),
                  ),
                  _ElementoMenuAdmin(
                    key: const Key('menuAdmin_administradores'),
                    icono: Icons.admin_panel_settings_outlined,
                    titulo: context.tr('Administradores', 'Administrators'),
                    subtitulo: context.tr(
                      'Consultar y asignar rol administrador',
                      'View and assign administrator role',
                    ),
                    paleta: paleta,
                    alPresionar: () =>
                        _ejecutar(context, alAbrirAdministradores),
                  ),
                  _ElementoMenuAdmin(
                    key: const Key('menuAdmin_validacionDemo'),
                    icono: Icons.fact_check_outlined,
                    titulo: context.tr(
                      'Validación automática — Demostración',
                      'Automatic validation — Demo',
                    ),
                    subtitulo: context.tr(
                      'Entorno ficticio aislado',
                      'Isolated fictional environment',
                    ),
                    paleta: paleta,
                    alPresionar: () =>
                        _ejecutar(context, alAbrirValidacionDemo),
                  ),
                  const SizedBox(height: 10),
                  _EtiquetaSeccionMenuAdmin(
                    texto: context.tr('Sistema', 'System'),
                    paleta: paleta,
                  ),
                  _ElementoMenuAdmin(
                    key: const Key('menuAdmin_notificaciones'),
                    icono: Icons.notifications_none_rounded,
                    titulo: context.tr(
                      'Notificaciones administrativas',
                      'Administrative notifications',
                    ),
                    paleta: paleta,
                    insignia: notificacionesNoLeidas > 0
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: paleta.colorPrincipal,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              notificacionesNoLeidas > 99
                                  ? '99+'
                                  : '$notificacionesNoLeidas',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: paleta.colorSobrePrincipal,
                              ),
                            ),
                          )
                        : null,
                    alPresionar: () =>
                        _ejecutar(context, alAbrirNotificaciones),
                  ),
                  _ElementoMenuAdmin(
                    key: const Key('menuAdmin_ajustes'),
                    icono: Icons.settings_outlined,
                    titulo: context.tr('Ajustes', 'Settings'),
                    subtitulo: context.tr(
                      'Preferencias, avisos legales y versión',
                      'Preferences, legal notices & version',
                    ),
                    paleta: paleta,
                    alPresionar: () => _ejecutar(context, alAbrirAjustes),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: paleta.colorBorde),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: ListTile(
                key: const Key('menuAdmin_cerrarSesion'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: estaCerrandoSesion
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: paleta.colorError,
                        ),
                      )
                    : Icon(Icons.logout_rounded, color: paleta.colorError),
                title: Text(
                  context.tr('Cerrar sesión', 'Sign out'),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: paleta.colorError,
                  ),
                ),
                onTap: estaCerrandoSesion
                    ? null
                    : () => _ejecutar(context, alSolicitarCierreSesion),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _ejecutar(BuildContext context, VoidCallback accion) {
    Navigator.of(context).pop();
    accion();
  }

  Widget _construirCabecera(
    BuildContext context, {
    required PaletaPsicobloom paleta,
    required String nombreMostrar,
    required String correoMostrar,
  }) {
    return Container(
      key: const Key('cabeceraMenuAdministrador'),
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
      decoration: BoxDecoration(
        color: paleta.colorLavanda.withValues(alpha: 0.45),
      ),
      child: Row(
        children: [
          AvatarPaciente(
            nombreCompleto: nombreMostrar,
            fotoUrl: fotoUrl,
            diametro: 54,
            colorBorde: paleta.colorPrincipal,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombreMostrar,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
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
                      fontSize: 12.5,
                      color: paleta.colorTextoSecundario,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: paleta.colorPrincipal.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    context.tr('Administrador', 'Administrator'),
                    style: TextStyle(
                      fontSize: 11,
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
}

class _EtiquetaSeccionMenuAdmin extends StatelessWidget {
  const _EtiquetaSeccionMenuAdmin({required this.texto, required this.paleta});

  final String texto;
  final PaletaPsicobloom paleta;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: Text(
        texto.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: paleta.colorTextoSecundario,
        ),
      ),
    );
  }
}

class _ElementoMenuAdmin extends StatelessWidget {
  const _ElementoMenuAdmin({
    super.key,
    required this.icono,
    required this.titulo,
    required this.paleta,
    required this.alPresionar,
    this.subtitulo,
    this.insignia,
  });

  final IconData icono;
  final String titulo;
  final String? subtitulo;
  final PaletaPsicobloom paleta;
  final Widget? insignia;
  final VoidCallback alPresionar;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      leading: Icon(icono, color: paleta.colorPrincipal, size: 22),
      title: Text(
        titulo,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: paleta.colorTexto,
        ),
      ),
      subtitle: subtitulo == null
          ? null
          : Text(
              subtitulo!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: paleta.colorTextoSecundario,
              ),
            ),
      trailing:
          insignia ??
          Icon(Icons.chevron_right_rounded, color: paleta.colorTextoSecundario),
      onTap: alPresionar,
    );
  }
}
