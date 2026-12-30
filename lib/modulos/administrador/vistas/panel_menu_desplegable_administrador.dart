import 'package:flutter/material.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/vistas/componentes_administracion.dart';
import 'package:boom/nucleo/servicios/servicio_soporte_reportes.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Menu lateral izquierdo (Drawer) para el rol administrador en PsicoBloom.
/// Sigue la estructura visual del menu del paciente y centraliza los accesos
/// directos de cuenta, soporte, gestion y mantenimiento del panel.
class PanelMenuDesplegableAdministrador extends StatelessWidget {
  const PanelMenuDesplegableAdministrador({
    super.key,
    required this.perfil,
    required this.alAbrirPerfilCuenta,
    required this.alAbrirReportesSoporte,
    required this.alAbrirEspecialidades,
    required this.alAbrirGestionEstados,
    required this.alAbrirRegistrosPrueba,
    required this.alAbrirProfesionalesDeshabilitados,
    required this.alAbrirCorreccionesInformacion,
    required this.alAbrirPreferenciasNotificaciones,
    this.alAbrirMantenimiento,
    required this.alCerrarSesion,
    this.estaCerrandoSesion = false,
  });

  final PerfilUsuario perfil;
  final VoidCallback alAbrirPerfilCuenta;
  final VoidCallback alAbrirReportesSoporte;
  final VoidCallback alAbrirEspecialidades;
  final VoidCallback alAbrirGestionEstados;
  final VoidCallback alAbrirRegistrosPrueba;
  final VoidCallback alAbrirProfesionalesDeshabilitados;
  final VoidCallback alAbrirCorreccionesInformacion;
  final VoidCallback alAbrirPreferenciasNotificaciones;
  final VoidCallback? alAbrirMantenimiento;
  final VoidCallback alCerrarSesion;
  final bool estaCerrandoSesion;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final anchoPantalla = MediaQuery.sizeOf(context).width;
    final anchoPanel = (anchoPantalla * 0.84).clamp(284.0, 356.0);
    final nombreMostrar = perfil.nombreCompleto.trim().isNotEmpty
        ? perfil.nombreCompleto.trim()
        : 'Administrador PsicoBloom';
    final correoMostrar = perfil.correo.trim();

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
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                children: [
                  _construirTituloGrupo(paleta, 'Mi cuenta'),
                  _ElementoMenuAdministrador(
                    key: const Key('menuAdmin_perfilCuenta'),
                    paleta: paleta,
                    icono: Icons.admin_panel_settings_outlined,
                    titulo: 'Perfil / cuenta del administrador',
                    subtitulo: 'Consulta tu cuenta y seguridad de acceso',
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirPerfilCuenta();
                    },
                  ),
                  const SizedBox(height: 12),
                  _construirTituloGrupo(paleta, 'Soporte y gestión'),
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
                        titulo: 'Reportes y soporte',
                        subtitulo: pendientes > 0
                            ? '$pendientes reporte${pendientes == 1 ? '' : 's'} pendiente${pendientes == 1 ? '' : 's'}'
                            : 'Revisar y resolver reportes enviados',
                        insignia: pendientes > 0
                            ? (pendientes > 99 ? '99+' : '$pendientes')
                            : null,
                        alTocar: () {
                          Navigator.of(context).pop();
                          alAbrirReportesSoporte();
                        },
                      ),
                    ),
                  ),
                  _ElementoMenuAdministrador(
                    key: const Key('menuAdmin_especialidades'),
                    paleta: paleta,
                    icono: Icons.menu_book_outlined,
                    titulo: 'Gestión de especialidades',
                    subtitulo: 'Crear, editar, activar o desactivar',
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirEspecialidades();
                    },
                  ),
                  _ElementoMenuAdministrador(
                    key: const Key('menuAdmin_profDeshabilitados'),
                    paleta: paleta,
                    icono: Icons.medical_services_outlined,
                    titulo: 'Profesionales deshabilitados',
                    subtitulo: 'Revisar y reactivar cuentas deshabilitadas',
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
                    titulo: 'Correcciones de información',
                    subtitulo: 'Ajustar nombre, apellido o registro',
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirCorreccionesInformacion();
                    },
                  ),
                  const SizedBox(height: 12),
                  _construirTituloGrupo(paleta, 'Mantenimiento y avisos'),
                  _ElementoMenuAdministrador(
                    key: const Key('menuAdmin_estados'),
                    paleta: paleta,
                    icono: Icons.flag_outlined,
                    titulo: 'Gestión de estados',
                    subtitulo: 'Transiciones válidas de citas y cuentas',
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
                    titulo: 'Registros de prueba',
                    subtitulo: 'Criterio de integridad antes de depurar',
                    colorIconoPersonalizado: paleta.colorAdvertencia,
                    colorFondoIconoPersonalizado: paleta.colorFondoAdvertencia,
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirRegistrosPrueba();
                    },
                  ),
                  _ElementoMenuAdministrador(
                    key: const Key('menuAdmin_preferenciasNotificaciones'),
                    paleta: paleta,
                    icono: Icons.notifications_active_outlined,
                    titulo: 'Preferencias de notificaciones',
                    subtitulo: 'Configurar alertas push del panel',
                    alTocar: () {
                      Navigator.of(context).pop();
                      alAbrirPreferenciasNotificaciones();
                    },
                  ),
                  if (alAbrirMantenimiento != null)
                    _ElementoMenuAdministrador(
                      key: const Key('botonMantenimientoAdmin'),
                      paleta: paleta,
                      icono: Icons.tune_rounded,
                      titulo: 'Mantenimiento de información',
                      subtitulo: 'Ver todas las herramientas de configuración',
                      alTocar: () {
                        Navigator.of(context).pop();
                        alAbrirMantenimiento!();
                      },
                    ),
                ],
              ),
            ),
            Divider(height: 1, color: paleta.colorBorde),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: TextButton.icon(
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
                  estaCerrandoSesion ? 'Cerrando sesión...' : 'Cerrar sesión',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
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
      color: paleta.colorLavanda.withValues(alpha: 0.45),
      child: InkWell(
        onTap: () {
          Navigator.of(context).pop();
          alAbrirPerfilCuenta();
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarInicialesOFotoAdmin(nombre: nombreMostrar, diametro: 46),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nombreMostrar,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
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
                          fontSize: 11.5,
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
                        color: paleta.colorSuperficie,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: paleta.colorPrincipal.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            size: 13,
                            color: paleta.colorPrincipal,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Administrador',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
              ),
              IconButton(
                key: const Key('botonCerrarMenuAdministrador'),
                tooltip: 'Cerrar menú',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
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

class _ElementoMenuAdministrador extends StatelessWidget {
  const _ElementoMenuAdministrador({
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
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: paleta.colorTexto,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            subtitulo,
                            maxLines: 2,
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
                        key: const Key('badgeReportesMenuAdmin'),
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
