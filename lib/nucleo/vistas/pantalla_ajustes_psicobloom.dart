import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_seguridad_cuenta.dart';
import 'package:boom/nucleo/componentes/dialogo_cambiar_clave.dart';
import 'package:boom/nucleo/componentes/dialogo_eliminar_cuenta.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/componentes/tarjeta_preferencias_notificaciones.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apoyo_crisis.dart';
import 'package:boom/nucleo/vistas/pantalla_documentos_legales.dart';

/// Pantalla unificada de Ajustes de PsicoBloom para Paciente y Profesional.
/// Reune Apariencia (Clasico, Verde pastel, Azul y blanco, Blanco y naranja),
/// Notificaciones, Seguridad (Cambiar contraseña), Apoyo en crisis, Documentos
/// legales, Version, Cerrar sesion y Eliminar cuenta.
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
    this.alAbrirMiCuenta,
    required this.alSolicitarCierreSesion,
    this.alCompletarEliminacionCuenta,
    this.estaCerrandoSesion = false,
  });

  final String rol;
  final String titulo;
  final PerfilUsuario? perfil;
  final ServicioNotificacionesSistema servicioNotificaciones;
  final ServicioSeguridadCuenta servicioSeguridad;
  final Widget? seccionSuperiorRol;
  final Widget? seccionAdicionalRol;
  final VoidCallback? alAbrirMiCuenta;
  final VoidCallback alSolicitarCierreSesion;
  final VoidCallback? alCompletarEliminacionCuenta;
  final bool estaCerrandoSesion;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);

    return Scaffold(
      key: const Key('pantallaAjustesPsicobloom'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(title: Text(titulo)),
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
              const TarjetaSelectorAparienciaBloom(
                key: Key('tarjetaSelectorAparienciaAjustes'),
              ),
              const SizedBox(height: 16),
              TarjetaPreferenciasNotificaciones(
                key: Key('tarjetaPreferenciasAjustes_$rol'),
                rol: rol,
                servicio: servicioNotificaciones,
              ),
              if (seccionAdicionalRol != null) ...[
                const SizedBox(height: 16),
                seccionAdicionalRol!,
              ],
              const SizedBox(height: 16),
              _construirTarjetaCuentaYSeguridad(context, paleta),
              const SizedBox(height: 16),
              _construirTarjetaInformacionYRespaldo(context, paleta),
              const SizedBox(height: 16),
              _construirTarjetaSesionYBaja(context, paleta),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirTarjetaCuentaYSeguridad(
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
          Text(
            'Cuenta y seguridad',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: paleta.colorPrincipalOscuro,
            ),
          ),
          if (perfil?.correo.trim().isNotEmpty == true) ...[
            const SizedBox(height: 4),
            Text(
              perfil!.correo.trim(),
              style: TextStyle(
                fontSize: 12.5,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (alAbrirMiCuenta != null) ...[
            _FilaAjusteBloom(
              key: const Key('ajuste_miCuenta'),
              paleta: paleta,
              icono: Icons.person_outline_rounded,
              titulo: 'Mi cuenta',
              subtitulo: 'Consulta o actualiza tus datos personales',
              alTocar: () {
                Navigator.of(context).pop();
                alAbrirMiCuenta!();
              },
            ),
            Divider(height: 1, color: paleta.colorBorde),
          ],
          _FilaAjusteBloom(
            key: const Key('ajuste_cambiarClave'),
            paleta: paleta,
            icono: Icons.lock_reset_rounded,
            titulo: 'Cambiar contraseña',
            subtitulo: 'Actualiza tu clave de acceso de forma segura',
            alTocar: () => unawaited(
              DialogoCambiarClave.mostrar(context, servicio: servicioSeguridad),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaInformacionYRespaldo(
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
          Text(
            'Respaldo e información',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: paleta.colorPrincipalOscuro,
            ),
          ),
          const SizedBox(height: 10),
          _FilaAjusteBloom(
            key: const Key('ajuste_apoyoCrisis'),
            paleta: paleta,
            icono: Icons.health_and_safety_outlined,
            titulo: 'Apoyo en crisis y seguridad',
            subtitulo: 'Líneas de emergencia en Ecuador y confidencialidad',
            alTocar: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const PantallaApoyoCrisis(),
              ),
            ),
          ),
          Divider(height: 1, color: paleta.colorBorde),
          _FilaAjusteBloom(
            key: const Key('ajuste_documentosLegales'),
            paleta: paleta,
            icono: Icons.description_outlined,
            titulo: 'Documentos legales y Acerca de',
            subtitulo: 'Términos, privacidad y aviso de orientación IA',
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
                        'Versión de la aplicación',
                        style: TextStyle(
                          fontSize: 14.2,
                          fontWeight: FontWeight.w600,
                          color: paleta.colorTexto,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'PsicoBloom ${PantallaDocumentosLegales.versionAplicacion}',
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

  Widget _construirTarjetaSesionYBaja(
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            key: const Key('ajuste_cerrarSesion'),
            onPressed: estaCerrandoSesion
                ? null
                : () {
                    Navigator.of(context).pop();
                    alSolicitarCierreSesion();
                  },
            style: OutlinedButton.styleFrom(
              foregroundColor: paleta.colorPrincipalOscuro,
              side: BorderSide(color: paleta.colorBorde, width: 1.3),
              minimumSize: const Size(double.infinity, 48),
            ),
            icon: const Icon(Icons.logout_rounded, size: 20),
            label: Text(
              estaCerrandoSesion ? 'Cerrando sesión...' : 'Cerrar sesión',
            ),
          ),
          const SizedBox(height: 10),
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
                          'Apariencia',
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
