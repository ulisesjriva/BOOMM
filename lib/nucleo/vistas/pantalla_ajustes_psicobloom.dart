import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_seguridad_cuenta.dart';
import 'package:boom/modulos/profesional/servicios/servicio_ubicacion_consultorio.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/dialogo_eliminar_cuenta.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/tarjeta_preferencias_notificaciones.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/servicios/gestor_ubicacion_sesion_paciente.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_documentos_legales.dart';

/// Pantalla unificada de Ajustes de PsicoBloom para Paciente y Profesional.
/// Arquitectura sin duplicados con el menu hamburguesa:
/// - Configuracion del rol (consulta/agenda en profesional)
/// - Alertas y notificaciones (push, recordatorios y canales externos)
/// - Informacion legal y version de la aplicacion
/// - Zona de cuenta (eliminacion definitiva con validacion de citas/adelantos)
///
/// Apariencia, Cambiar contraseña, Datos de perfil, Ayuda en crisis y Cerrar
/// sesion viven exclusivamente en el menu hamburguesa para evitar duplicados.
class PantallaAjustesPsicobloom extends StatelessWidget {
  const PantallaAjustesPsicobloom({
    super.key,
    required this.rol,
    this.titulo = 'Ajustes',
    this.perfil,
    this.servicioNotificaciones = const ServicioNotificacionesSistema(),
    this.servicioSeguridad = const ServicioSeguridadCuenta(),
    this.seccionSuperiorRol,
    this.seccionAdicionalRol,
    this.pieNotificacionesRol,
    this.alCompletarEliminacionCuenta,
    this.mostrarZonaCuenta = true,
  });

  final String rol;
  final String titulo;
  final PerfilUsuario? perfil;
  final ServicioNotificacionesSistema servicioNotificaciones;
  final ServicioSeguridadCuenta servicioSeguridad;
  final Widget? seccionSuperiorRol;
  final Widget? seccionAdicionalRol;
  final Widget? pieNotificacionesRol;
  final VoidCallback? alCompletarEliminacionCuenta;
  final bool mostrarZonaCuenta;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);

    return Scaffold(
      key: const Key('pantallaAjustesPsicobloom'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(title: Text(context.t(titulo))),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              if (seccionSuperiorRol != null) ...[
                seccionSuperiorRol!,
                const SizedBox(height: 16),
              ],
              if (seccionAdicionalRol != null) ...[
                seccionAdicionalRol!,
                const SizedBox(height: 16),
              ],
              if (rol == 'paciente' || rol == 'profesional') ...[
                _TarjetaControlUbicacionPaciente(paleta: paleta, rol: rol),
                const SizedBox(height: 16),
              ],
              TarjetaPreferenciasNotificaciones(
                key: Key('tarjetaPreferenciasAjustes_$rol'),
                rol: rol,
                servicio: servicioNotificaciones,
              ),
              if (pieNotificacionesRol != null) ...[
                const SizedBox(height: 12),
                pieNotificacionesRol!,
              ],
              const SizedBox(height: 16),
              _construirTarjetaInformacionLegal(context, paleta),
              const SizedBox(height: 16),
              if (mostrarZonaCuenta)
                _construirTarjetaZonaCuenta(context, paleta)
              else
                _construirTarjetaProteccionAdmin(context, paleta),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirTarjetaInformacionLegal(
    BuildContext context,
    PaletaPsicobloom paleta,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              context.tr(
                'Información legal y aplicación',
                'Legal information & app',
              ),
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: paleta.colorPrincipalOscuro,
              ),
            ),
          ),
          const SizedBox(height: 10),
          _FilaAjusteBloom(
            key: const Key('ajuste_documentosLegales'),
            paleta: paleta,
            icono: Icons.description_outlined,
            titulo: context.tr(
              'Términos, privacidad y aviso IA',
              'Terms, privacy & AI notice',
            ),
            subtitulo: context.tr(
              'Condiciones de uso, confidencialidad y Acerca de',
              'Terms of use, confidentiality, and About',
            ),
            alTocar: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const PantallaDocumentosLegales(),
              ),
            ),
          ),
          Divider(height: 1, color: paleta.colorBorde),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: paleta.colorLavanda.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.smartphone_rounded,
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
                        context.tr(
                          'Versión de PsicoBloom',
                          'PsicoBloom version',
                        ),
                        style: TextStyle(
                          fontSize: 14.2,
                          fontWeight: FontWeight.w600,
                          color: paleta.colorTexto,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'v${PantallaDocumentosLegales.versionAplicacion}',
                        style: TextStyle(
                          fontSize: 12.2,
                          color: paleta.colorTextoSecundario,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaProteccionAdmin(
    BuildContext context,
    PaletaPsicobloom paleta,
  ) {
    return Container(
      key: const Key('tarjetaProteccionCuentaAdmin'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: paleta.colorLavanda.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              Icons.verified_user_outlined,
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
                  context.tr(
                    'Protección de cuenta administrativa',
                    'Administrator account protection',
                  ),
                  style: TextStyle(
                    fontSize: 14.2,
                    fontWeight: FontWeight.w700,
                    color: paleta.colorTexto,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr(
                    'Por seguridad e integridad del sistema, las cuentas de administrador no se auto-eliminan desde la aplicación móvil.',
                    'For system security and integrity, administrator accounts cannot be self-deleted from the mobile app.',
                  ),
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: paleta.colorTextoSecundario,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaZonaCuenta(
    BuildContext context,
    PaletaPsicobloom paleta,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorError.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              context.tr('Zona de cuenta', 'Account zone'),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: paleta.colorError,
              ),
            ),
          ),
          if (perfil?.correo.trim().isNotEmpty == true) ...[
            const SizedBox(height: 4),
            Text(
              context.tr(
                'Cuenta activa: ${perfil!.correo.trim()}',
                'Active account: ${perfil!.correo.trim()}',
              ),
              style: TextStyle(
                fontSize: 12.5,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            context.tr(
              'Antes de eliminar tu cuenta verificamos que no tengas citas activas ni adelantos o devoluciones pendientes.',
              'Before deleting your account we verify that you have no active appointments, deposits, or pending refunds.',
            ),
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: paleta.colorTextoSecundario,
            ),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            key: const Key('ajuste_eliminarCuenta'),
            onPressed: () => unawaited(
              DialogoEliminarCuenta.mostrar(
                context,
                servicio: servicioSeguridad,
                alCompletarEliminacion: alCompletarEliminacionCuenta,
              ),
            ),
            style: TextButton.styleFrom(
              foregroundColor: paleta.colorError,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: paleta.colorError.withValues(alpha: 0.4),
                ),
              ),
            ),
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            label: Text(
              context.tr('Eliminar mi cuenta', 'Delete my account'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta interactiva para seleccionar la paleta visual clara de PsicoBloom:
/// Clasico, Verde pastel (menta/salvia), Azul y blanco, y Blanco y naranja.
class TarjetaSelectorAparienciaBloom extends StatelessWidget {
  const TarjetaSelectorAparienciaBloom({super.key});

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);

    return ValueListenableBuilder<TemaAparienciaPsicobloom>(
      valueListenable: ControladorTemaPsicobloom.instancia,
      builder: (context, aparienciaActual, _) {
        return Container(
          padding: const EdgeInsets.all(16),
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
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: paleta.colorLavanda.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.palette_outlined,
                      color: paleta.colorPrincipalOscuro,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('Apariencia', 'Appearance'),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: paleta.colorPrincipalOscuro,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          ControladorTemaPsicobloom.etiquetaApariencia(
                            aparienciaActual,
                          ),
                          style: TextStyle(
                            fontSize: 12.4,
                            color: paleta.colorTextoSecundario,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _OpcionAparienciaTema(
                key: const Key('opcionTema_clasico'),
                paletaActiva: paleta,
                apariencia: TemaAparienciaPsicobloom.clasico,
                paletaMuestra: PaletaPsicobloom.clasica,
                seleccionado:
                    aparienciaActual == TemaAparienciaPsicobloom.clasico,
                icono: Icons.local_florist_outlined,
              ),
              const SizedBox(height: 8),
              _OpcionAparienciaTema(
                key: const Key('opcionTema_verdePastel'),
                paletaActiva: paleta,
                apariencia: TemaAparienciaPsicobloom.verdePastel,
                paletaMuestra: PaletaPsicobloom.verdePastel,
                seleccionado:
                    aparienciaActual == TemaAparienciaPsicobloom.verdePastel,
                icono: Icons.spa_outlined,
              ),
              const SizedBox(height: 8),
              _OpcionAparienciaTema(
                key: const Key('opcionTema_azulBlanco'),
                paletaActiva: paleta,
                apariencia: TemaAparienciaPsicobloom.azulBlanco,
                paletaMuestra: PaletaPsicobloom.azulBlanco,
                seleccionado:
                    aparienciaActual == TemaAparienciaPsicobloom.azulBlanco,
                icono: Icons.water_drop_outlined,
              ),
              const SizedBox(height: 8),
              _OpcionAparienciaTema(
                key: const Key('opcionTema_blancoNaranja'),
                paletaActiva: paleta,
                apariencia: TemaAparienciaPsicobloom.blancoNaranja,
                paletaMuestra: PaletaPsicobloom.blancoNaranja,
                seleccionado:
                    aparienciaActual == TemaAparienciaPsicobloom.blancoNaranja,
                icono: Icons.wb_sunny_outlined,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _OpcionAparienciaTema extends StatelessWidget {
  const _OpcionAparienciaTema({
    super.key,
    required this.paletaActiva,
    required this.apariencia,
    required this.paletaMuestra,
    required this.seleccionado,
    required this.icono,
  });

  final PaletaPsicobloom paletaActiva;
  final TemaAparienciaPsicobloom apariencia;
  final PaletaPsicobloom paletaMuestra;
  final bool seleccionado;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: seleccionado
          ? paletaActiva.colorLavanda.withValues(alpha: 0.65)
          : paletaActiva.colorFondo,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => unawaited(
          ControladorTemaPsicobloom.instancia.cambiarApariencia(apariencia),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: seleccionado
                  ? paletaActiva.colorPrincipal
                  : paletaActiva.colorBorde,
              width: seleccionado ? 1.6 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: paletaMuestra.colorLavanda,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: paletaMuestra.colorPrincipal,
                    width: 2,
                  ),
                ),
                child: Icon(
                  icono,
                  size: 18,
                  color: paletaMuestra.colorPrincipalOscuro,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            ControladorTemaPsicobloom.etiquetaApariencia(
                              apariencia,
                            ),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: paletaActiva.colorTexto,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _PuntoMuestraColor(color: paletaMuestra.colorPrincipal),
                        const SizedBox(width: 4),
                        _PuntoMuestraColor(
                          color: paletaMuestra.colorLavanda,
                          conBorde: true,
                        ),
                        const SizedBox(width: 4),
                        _PuntoMuestraColor(
                          color: paletaMuestra.colorSecundario,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ControladorTemaPsicobloom.descripcionApariencia(
                        apariencia,
                      ),
                      style: TextStyle(
                        fontSize: 11.8,
                        height: 1.3,
                        color: paletaActiva.colorTextoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                seleccionado
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: seleccionado
                    ? paletaActiva.colorPrincipal
                    : paletaActiva.colorTextoSecundario,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PuntoMuestraColor extends StatelessWidget {
  const _PuntoMuestraColor({required this.color, this.conBorde = false});

  final Color color;
  final bool conBorde;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: conBorde
            ? Border.all(
                color: TemaPsicobloom.paleta(context).colorBorde,
                width: 0.8,
              )
            : null,
      ),
    );
  }
}

class _FilaAjusteBloom extends StatelessWidget {
  const _FilaAjusteBloom({
    super.key,
    required this.paleta,
    required this.icono,
    required this.titulo,
    required this.subtitulo,
    required this.alTocar,
  });

  final PaletaPsicobloom paleta;
  final IconData icono;
  final String titulo;
  final String subtitulo;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: alTocar,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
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
                      style: TextStyle(
                        fontSize: 14.2,
                        fontWeight: FontWeight.w600,
                        color: paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitulo,
                      style: TextStyle(
                        fontSize: 12.2,
                        color: paleta.colorTextoSecundario,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: paleta.colorTextoSecundario,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Permite activar o desactivar el uso de la ubicacion (GPS) en cualquier
/// momento desde Ajustes (Paciente y Profesional).
class _TarjetaControlUbicacionPaciente extends StatelessWidget {
  const _TarjetaControlUbicacionPaciente({
    required this.paleta,
    required this.rol,
  });

  final PaletaPsicobloom paleta;
  final String rol;

  Future<void> _cambiarUbicacion(BuildContext context, bool activar) async {
    const servicio = ServicioUbicacionConsultorio();
    if (!activar) {
      GestorUbicacionSesionPaciente.instancia.establecerHabilitada(false);
      AvisoTemporalBloom.mostrarInformacion(
        context,
        mensaje: context.tr(
          'Ubicación desactivada para esta sesión.',
          'Location disabled for this session.',
        ),
      );
      return;
    }

    GestorUbicacionSesionPaciente.instancia.establecerHabilitada(true);
    final resultado = await servicio.obtenerUbicacionActual();
    if (!context.mounted) return;
    if (resultado.estado == EstadoUbicacionDispositivo.obtenida) {
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: context.tr(
          'Ubicación activada correctamente.',
          'Location enabled successfully.',
        ),
      );
      return;
    }

    GestorUbicacionSesionPaciente.instancia.establecerHabilitada(false);
    final esGpsApagado =
        resultado.estado == EstadoUbicacionDispositivo.servicioDesactivado;
    AvisoTemporalBloom.mostrar(
      context,
      tipo: TipoAvisoTemporal.advertencia,
      mensaje: esGpsApagado
          ? context.tr(
              'El GPS del dispositivo está desactivado. Habilítalo en los ajustes del sistema.',
              'Device GPS is turned off. Enable it in system settings.',
            )
          : context.tr(
              'No se pudo obtener permiso de ubicación. Habilítalo en los ajustes del navegador o teléfono.',
              'Could not obtain location permission. Enable it in browser or device settings.',
            ),
      etiquetaAccion: context.tr('Ajustes', 'Settings'),
      alPulsarAccion: () => unawaited(
        esGpsApagado
            ? servicio.abrirConfiguracionUbicacion()
            : servicio.abrirConfiguracionAplicacion(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('tarjetaUbicacionAjustesPaciente'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: ValueListenableBuilder<bool>(
        valueListenable:
            GestorUbicacionSesionPaciente.instancia.ubicacionHabilitada,
        builder: (context, habilitada, _) {
          return Material(
            color: Colors.transparent,
            child: SwitchListTile.adaptive(
              key: const Key('switchUbicacionAjustesPaciente'),
              contentPadding: EdgeInsets.zero,
              value: habilitada,
              onChanged: (valor) =>
                  unawaited(_cambiarUbicacion(context, valor)),
              secondary: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: paleta.colorLavanda.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  habilitada
                      ? Icons.my_location_rounded
                      : Icons.location_off_outlined,
                  size: 20,
                  color: paleta.colorPrincipalOscuro,
                ),
              ),
              title: Text(
                context.tr(
                  'Servicios de ubicación (GPS)',
                  'Location services (GPS)',
                ),
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: paleta.colorTexto,
                ),
              ),
              subtitle: Text(
                habilitada
                    ? (rol == 'profesional'
                          ? context.tr(
                              'Activa para ubicar tu consultorio con GPS.',
                              'Active to locate your office with GPS.',
                            )
                          : context.tr(
                              'Activa para encontrar especialistas cercanos en el mapa.',
                              'Active to find nearby specialists on the map.',
                            ))
                    : (rol == 'profesional'
                          ? context.tr(
                              'Desactivada. Actívala cuando quieras usar GPS en tu consultorio.',
                              'Turned off. Enable anytime to use GPS for your office.',
                            )
                          : context.tr(
                              'Desactivada. Actívala cuando quieras buscar cerca de ti.',
                              'Turned off. Enable anytime to search near you.',
                            )),
                style: TextStyle(
                  fontSize: 12.2,
                  color: paleta.colorTextoSecundario,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
