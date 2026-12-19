import 'package:flutter/material.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/paciente/componentes/avatar_paciente.dart';
import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Menu lateral izquierdo (Drawer) para el rol paciente en PsicoBloom.
/// Concentra cuenta personal, apariencia, cambio de contraseña, actividad
/// secundaria y ayuda en crisis sin duplicar la barra inferior ni Ajustes.
class PanelMenuDesplegablePaciente extends StatelessWidget {
  const PanelMenuDesplegablePaciente({
    super.key,
    required this.nombreCompleto,
    this.correo = '',
    this.fotoUrl,
    this.perfil,
    required this.notificacionesNoLeidas,
    required this.alAbrirMiCuenta,
    required this.alAbrirApariencia,
    required this.alCambiarContrasena,
    required this.alAbrirHistorialCitas,
    required this.alAbrirFavoritos,
    required this.alAbrirNotificaciones,
    required this.alAbrirApoyoCrisis,
    required this.alAbrirAjustes,
    required this.alSolicitarCierreSesion,
    this.estaCerrandoSesion = false,
  });

  final String nombreCompleto;
  final String correo;
  final String? fotoUrl;
  final PerfilUsuario? perfil;
  final int notificacionesNoLeidas;
  final VoidCallback alAbrirMiCuenta;
  final VoidCallback alAbrirApariencia;
  final VoidCallback alCambiarContrasena;
  final VoidCallback alAbrirHistorialCitas;
  final VoidCallback alAbrirFavoritos;
  final VoidCallback alAbrirNotificaciones;
  final VoidCallback alAbrirApoyoCrisis;
  final VoidCallback alAbrirAjustes;
  final VoidCallback alSolicitarCierreSesion;
  final bool estaCerrandoSesion;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final anchoPantalla = MediaQuery.sizeOf(context).width;
    final anchoPanel = (anchoPantalla * 0.84).clamp(284.0, 356.0);
    final nombreMostrar = nombreCompleto.trim().isNotEmpty
        ? nombreCompleto.trim()
        : 'Paciente PsicoBloom';
    final correoMostrar = correo.trim();

    return Drawer(
      key: const Key('panelMenuDesplegablePaciente'),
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
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                children: [
                  _construirTituloGrupo(paleta, 'Mi perfil y cuenta'),
                  _ElementoMenuPaciente(
                    key: const Key('menuPac_miCuenta'),
                    paleta: paleta,
                    icono: Icons.person_outline_rounded,
                    titulo: 'Datos de mi perfil',
                    subtitulo: 'Edita tu nombre, apellido y foto',
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirMiCuenta();
                    },
                  ),
                  ValueListenableBuilder<TemaAparienciaPsicobloom>(
                    valueListenable: ControladorTemaPsicobloom.instancia,
                    builder: (_, apariencia, _) {
                      return _ElementoMenuPaciente(
                        key: const Key('menuPac_apariencia'),
                        paleta: paleta,
                        icono: Icons.palette_outlined,
                        titulo: 'Colores y tema visual',
                        subtitulo:
                            'Tema actual: ${ControladorTemaPsicobloom.etiquetaApariencia(apariencia)}',
                        alTocar: () {
                          Navigator.of(context).pop();
                          alAbrirApariencia();
                        },
                      );
                    },
                  ),
                  _ElementoMenuPaciente(
                    key: const Key('menuPac_cambiarClave'),
                    paleta: paleta,
                    icono: Icons.lock_reset_rounded,
                    titulo: 'Cambiar contraseña',
                    subtitulo: 'Actualiza tu clave de acceso de forma segura',
                    alTocar: () {
                      Navigator.of(context).pop();
                      alCambiarContrasena();
                    },
                  ),
                  const SizedBox(height: 12),
                  _construirTituloGrupo(paleta, 'Mi actividad'),
                  ValueListenableBuilder<Set<String>>(
                    valueListenable: GestorFavoritos.instancia.favoritos,
                    builder: (_, favoritos, _) {
                      return _ElementoMenuPaciente(
                        key: const Key('menuPac_favoritos'),
                        paleta: paleta,
                        icono: Icons.favorite_border_rounded,
                        titulo: 'Profesionales favoritos',
                        subtitulo: 'Especialistas que guardaste',
                        insignia: favoritos.isNotEmpty
                            ? (favoritos.length > 99
                                  ? '99+'
                                  : '${favoritos.length}')
                            : null,
                        alTocar: () {
                          Navigator.of(context).pop();
                          alAbrirFavoritos();
                        },
                      );
                    },
                  ),
                  _ElementoMenuPaciente(
                    key: const Key('menuPac_historialCitas'),
                    paleta: paleta,
                    icono: Icons.history_rounded,
                    titulo: 'Historial de citas',
                    subtitulo: 'Sesiones realizadas, canceladas y adelantos',
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirHistorialCitas();
                    },
                  ),
                  _ElementoMenuPaciente(
                    key: const Key('menuPac_notificaciones'),
                    paleta: paleta,
                    icono: Icons.notifications_none_rounded,
                    titulo: 'Notificaciones',
                    subtitulo: 'Avisos recientes de tus citas',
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
                  _construirTituloGrupo(paleta, 'Ayuda y emergencias'),
                  _ElementoMenuPaciente(
                    key: const Key('menuPac_apoyoCrisis'),
                    paleta: paleta,
                    icono: Icons.health_and_safety_outlined,
                    titulo: 'Líneas de ayuda y crisis',
                    subtitulo: 'ECU 911, soporte emocional y confidencialidad',
                    colorIconoPersonalizado: paleta.colorSecundario,
                    colorFondoIconoPersonalizado: paleta.colorMenta,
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
                    key: const Key('menuPac_ajustes'),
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
                    label: const Text(
                      'Ajustes',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    key: const Key('menuPac_cerrarSesion'),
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
    required String nombreMostrar,
    required String correoMostrar,
  }) {
    return Material(
      color: paleta.colorLavanda.withValues(alpha: 0.48),
      child: InkWell(
        key: const Key('cabeceraMenuPacienteIrPerfil'),
        onTap: () {
          Navigator.of(context).pop();
          alAbrirMiCuenta();
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
          child: Row(
            children: [
              AvatarPaciente(
                nombreCompleto: nombreMostrar,
                fotoUrl: fotoUrl,
                diametro: 54,
                anchoBorde: 2,
                colorBorde: paleta.colorPrincipal.withValues(alpha: 0.4),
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
                        fontWeight: FontWeight.w800,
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
                    const SizedBox(height: 5),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Ver mi perfil',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: paleta.colorPrincipalOscuro,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: paleta.colorPrincipalOscuro,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const Key('botonCerrarMenuPaciente'),
                tooltip: 'Cerrar menú',
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: paleta.colorTexto),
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

class _ElementoMenuPaciente extends StatelessWidget {
  const _ElementoMenuPaciente({
    super.key,
    required this.paleta,
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.alTocar,
    this.insignia,
    this.colorIconoPersonalizado,
    this.colorFondoIconoPersonalizado,
  });

  final PaletaPsicobloom paleta;
  final IconData icono;
  final String titulo;
  final String subtitulo;
  final VoidCallback alTocar;
  final String? insignia;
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
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color:
                            colorFondoIconoPersonalizado ??
                            paleta.colorLavanda.withValues(alpha: 0.7),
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
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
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
