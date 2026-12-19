import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_estado_cuenta.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_opciones_acceso.dart';
import 'package:boom/modulos/paciente/componentes/panel_menu_desplegable_paciente.dart';
import 'package:boom/modulos/paciente/modelos/cita_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_buscar_profesionales.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_inicio_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mapa_profesionales.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mis_citas_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_perfil_paciente.dart';
import 'package:boom/nucleo/componentes/hoja_notificaciones_sistema.dart';
import 'package:boom/nucleo/componentes/notificacion_flotante_bloom.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_adelantos_citas.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_ajustes_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apariencia_psicobloom.dart';
import 'package:boom/nucleo/vistas/pantalla_apoyo_crisis.dart';
import 'package:boom/nucleo/vistas/pantalla_cambiar_clave.dart';
import 'package:boom/nucleo/vistas/pantalla_historial_citas.dart';
import 'package:boom/nucleo/vistas/pantalla_idioma_psicobloom.dart';
import 'package:boom/repositorios/repositorio_profesionales.dart';

/// Boton hamburguesa accesible (WCAG 2.2 >= 44x44) para abrir el menu lateral
/// izquierdo desde cualquiera de las cinco pestanas del paciente.
class BotonMenuIzquierdoPaciente extends StatelessWidget {
  const BotonMenuIzquierdoPaciente({
    super.key,
    required this.alPresionar,
    this.tamanoIcono = 26,
  });

  final VoidCallback alPresionar;
  final double tamanoIcono;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    return Semantics(
      button: true,
      label: context.tr('Abrir menú lateral', 'Open side menu'),
      child: IconButton(
        key: const Key('botonMenuPaciente'),
        tooltip: context.tr('Menú', 'Menu'),
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        padding: EdgeInsets.zero,
        onPressed: alPresionar,
        icon: Icon(
          Icons.menu_rounded,
          color: paleta.colorPrincipalOscuro,
          size: tamanoIcono,
        ),
      ),
    );
  }
}

/// Boton accesible de campana de notificaciones compartido en las cinco
/// pestanas del paciente, con badge numerico sincronizado.
class BotonNotificacionesPaciente extends StatelessWidget {
  const BotonNotificacionesPaciente({
    super.key,
    required this.noLeidas,
    required this.alPresionar,
    this.tamanoIcono = 26,
  });

  final int noLeidas;
  final VoidCallback alPresionar;
  final double tamanoIcono;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final etiquetaAccesible = noLeidas == 0
        ? context.tr(
            'Notificaciones, sin avisos nuevos',
            'Notifications, no new alerts',
          )
        : noLeidas == 1
        ? context.tr(
            'Notificaciones, 1 aviso sin leer',
            'Notifications, 1 unread alert',
          )
        : context.tr(
            'Notificaciones, $noLeidas avisos sin leer',
            'Notifications, $noLeidas unread alerts',
          );

    return Semantics(
      button: true,
      label: etiquetaAccesible,
      child: IconButton(
        key: const Key('botonNotificacionesPaciente'),
        tooltip: context.tr('Notificaciones', 'Notifications'),
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        onPressed: alPresionar,
        icon: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(
              noLeidas > 0
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_none_rounded,
              color: paleta.colorTexto,
              size: tamanoIcono,
            ),
            if (noLeidas > 0)
              Positioned(
                right: -5,
                top: -4,
                child: Container(
                  key: const Key('badgeNotificacionesPaciente'),
                  constraints: const BoxConstraints(
                    minWidth: 17,
                    minHeight: 17,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: paleta.colorPrincipal,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: paleta.colorFondo, width: 1.4),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    noLeidas > 9 ? '9+' : '$noLeidas',
                    style: TextStyle(
                      color: paleta.colorSobrePrincipal,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Cabecera institucional unificada para Inicio, Buscar y Mapa del paciente:
/// [Menu hamburguesa] [Logo] [PsicoBloom] a la izquierda y [Campana] a la derecha.
class CabeceraMarcaPaciente extends StatelessWidget {
  const CabeceraMarcaPaciente({
    super.key,
    required this.alAbrirMenu,
    required this.alAbrirNotificaciones,
    required this.notificacionesNoLeidas,
  });

  final VoidCallback alAbrirMenu;
  final VoidCallback alAbrirNotificaciones;
  final int notificacionesNoLeidas;

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              BotonMenuIzquierdoPaciente(alPresionar: alAbrirMenu),
              const SizedBox(width: 4),
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: paleta.colorSuperficie,
                  shape: BoxShape.circle,
                  border: Border.all(color: paleta.colorBorde, width: 1.0),
                  boxShadow: [
                    BoxShadow(
                      color: paleta.colorPrincipal.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/imagenes/icono_psicobloom.png',
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Icon(
                      Icons.local_florist_rounded,
                      color: paleta.colorPrincipal,
                      size: 22,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'PsicoBloom',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: paleta.colorPrincipalOscuro,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
        ),
        BotonNotificacionesPaciente(
          noLeidas: notificacionesNoLeidas,
          alPresionar: alAbrirNotificaciones,
        ),
      ],
    );
  }
}

/// Utilidades compartidas de navegacion lateral, notificaciones y cierre de
/// sesion para las cinco pantallas del rol paciente.
class NavegacionLateralPaciente {
  const NavegacionLateralPaciente._();

  /// Contador reactivo compartido de avisos no leidos del paciente.
  static final ValueNotifier<int> contadorNoLeidas = ValueNotifier<int>(0);

  static Future<void> refrescarConteoNotificaciones(
    ServicioNotificacionesSistema servicio,
  ) async {
    if (!servicio.estaDisponible) return;
    try {
      final lista = await servicio.listarNotificaciones();
      final total = lista.where((n) => !n.leida).length;
      if (contadorNoLeidas.value != total) {
        contadorNoLeidas.value = total;
      }
    } catch (_) {
      // Mantiene el conteo actual ante errores transitorios de red.
    }
  }

  static Future<void> abrirCentroNotificaciones(
    BuildContext context, {
    required ServicioNotificacionesSistema servicioNotificaciones,
    PerfilUsuario? perfilActual,
    ServicioSesion servicioSesion = const ServicioSesion(),
    RepositorioProfesionales? repositorio,
    ServicioCitasPaciente? servicioCitas,
    ValueChanged<int>? alCambiarNoLeidas,
  }) async {
    NotificacionFlotanteBloom.cerrarActual(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => HojaNotificacionesSistema(
        servicio: servicioNotificaciones,
        descripcionSinNotificaciones: context.tr(
          'Cuando un profesional confirme o actualice tus citas, o recibas un recordatorio, aparecerá aquí.',
          'When a professional confirms or updates your appointments, or you receive a reminder, it will appear here.',
        ),
        notificacionesIniciales: servicioNotificaciones.estaDisponible
            ? null
            : const <NotificacionSistema>[],
        alCambiarNoLeidas: (total) {
          contadorNoLeidas.value = total;
          alCambiarNoLeidas?.call(total);
        },
        alSeleccionarNotificacion: (item) {
          unawaited(
            navegarADestinoNotificacion(
              context,
              destino: item.destino,
              perfilActual: perfilActual,
              servicioSesion: servicioSesion,
              repositorio: repositorio,
              servicioCitas: servicioCitas,
            ),
          );
        },
      ),
    );
    if (servicioNotificaciones.estaDisponible) {
      unawaited(refrescarConteoNotificaciones(servicioNotificaciones));
    }
  }

  static Future<void> navegarADestinoNotificacion(
    BuildContext context, {
    required DestinoNotificacionPush destino,
    PerfilUsuario? perfilActual,
    ServicioSesion servicioSesion = const ServicioSesion(),
    RepositorioProfesionales? repositorio,
    ServicioCitasPaciente? servicioCitas,
  }) async {
    if (!context.mounted) return;
    if (destino.ruta == 'estado_cuenta') {
      final motivo = destino.motivo?.trim();
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => PantallaEstadoCuenta(
            perfil: perfilActual,
            mensaje: (motivo != null && motivo.isNotEmpty)
                ? context.tr(
                    'Tu cuenta recibió una actualización administrativa. Motivo registrado: $motivo',
                    'Your account received an administrative update. Recorded reason: $motivo',
                  )
                : context.tr(
                    'Tu cuenta recibió una actualización administrativa.',
                    'Your account received an administrative update.',
                  ),
            servicioSesion: servicioSesion,
          ),
        ),
      );
      return;
    }

    final seccion =
        destino.filtro == 'rechazadas' || destino.tipoEvento == 'cita_rechazada'
        ? SeccionMisCitas.historial
        : (destino.ruta == 'detalle_cita_paciente' ||
              destino.tipoEvento == 'cita_confirmada' ||
              destino.tipoEvento == 'recordatorio_cita_24h' ||
              destino.tipoEvento == 'recordatorio_cita_1h')
        ? SeccionMisCitas.proximas
        : SeccionMisCitas.pendientes;

    final fecha = (destino.fechaIso != null && destino.fechaIso!.isNotEmpty)
        ? DateTime.tryParse(destino.fechaIso!)
        : null;

    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PantallaMisCitasPaciente(
          servicioCitas: servicioCitas,
          perfilInicial: perfilActual,
          servicioSesion: servicioSesion,
          repositorio: repositorio,
          seccionInicial: seccion,
          fechaInicialSeleccionada: fecha,
        ),
      ),
    );
  }

  static Future<void> abrirHistorialCitasDesdeMenu(
    BuildContext context, {
    List<CitaPaciente>? citasIniciales,
    ServicioCitasPaciente? servicioCitas,
    PerfilUsuario? perfilActual,
    ServicioSesion servicioSesion = const ServicioSesion(),
    RepositorioProfesionales? repositorio,
  }) async {
    NotificacionFlotanteBloom.cerrarActual(context);
    final referenciaUtc = DateTime.now().toUtc();
    List<CitaPaciente> citas = citasIniciales ?? const <CitaPaciente>[];
    if (citas.isEmpty &&
        (servicioCitas != null || ConfiguracionSupabase.estaConfigurado)) {
      try {
        final servicio = servicioCitas ?? const ServicioCitasPaciente();
        citas = await servicio.listarCitasPropias();
      } catch (_) {}
    }

    Map<String, dynamic> adelantosMapa = const {};
    if (ConfiguracionSupabase.estaConfigurado) {
      try {
        adelantosMapa = await const ServicioAdelantosCitas()
            .listarResumenAdelantosVisibles();
      } catch (_) {}
    }
    if (!context.mounted) return;

    List<ElementoHistorialCita> mapear(List<CitaPaciente> origen) {
      return origen
          .map(
            (cita) => ElementoHistorialCita.desdeCitaPaciente(
              cita,
              referenciaUtc: referenciaUtc,
              adelanto: adelantosMapa[cita.idCita],
            ),
          )
          .toList(growable: false);
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PantallaHistorialCitas(
          elementos: mapear(citas),
          esProfesional: false,
          alRecargar: () async {
            if (servicioCitas != null ||
                ConfiguracionSupabase.estaConfigurado) {
              try {
                final servicio = servicioCitas ?? const ServicioCitasPaciente();
                final recargadas = await servicio.listarCitasPropias();
                return mapear(recargadas);
              } catch (_) {}
            }
            return mapear(citas);
          },
          alSeleccionarElemento: (item) {
            Navigator.of(context).pop();
            final seccion = switch (item.categoria) {
              FiltroHistorialCitas.proximas => SeccionMisCitas.proximas,
              FiltroHistorialCitas.pendientes => SeccionMisCitas.pendientes,
              _ => SeccionMisCitas.historial,
            };
            Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => PantallaMisCitasPaciente(
                  servicioCitas: servicioCitas,
                  perfilInicial: perfilActual,
                  servicioSesion: servicioSesion,
                  repositorio: repositorio,
                  seccionInicial: seccion,
                  fechaInicialSeleccionada: item.fecha,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Navegacion centralizada entre las 5 pestanas del rol paciente.
  /// Mantiene Inicio (indice 0) como raiz unica y reemplaza entre pestanas
  /// secundarias (Buscar, Mapa, Citas, Perfil) para evitar pilas duplicadas,
  /// congelamientos y fugas de memoria del mapa.
  static void navegarAPestana(
    BuildContext context, {
    required int indiceActual,
    required int nuevoIndice,
    PerfilUsuario? perfil,
    ServicioSesion servicioSesion = const ServicioSesion(),
    ServicioNotificacionesSistema servicioNotificaciones =
        const ServicioNotificacionesSistema(),
    RepositorioProfesionales? repositorio,
  }) {
    if (nuevoIndice == indiceActual || !context.mounted) return;
    NotificacionFlotanteBloom.cerrarActual(context);

    final navegador = Navigator.of(context);
    final perfilEfectivo =
        perfil ?? ServicioSesion.perfilPacienteSincronizado.value;

    if (nuevoIndice == 0) {
      if (navegador.canPop()) {
        navegador.popUntil((ruta) => ruta.isFirst);
      } else {
        navegador.pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => PantallaInicioPaciente(
              nombrePaciente:
                  (perfilEfectivo?.nombre.trim().isNotEmpty ?? false)
                  ? perfilEfectivo!.nombre.trim()
                  : 'Paciente',
              perfilInicial: perfilEfectivo,
              servicioSesion: servicioSesion,
              repositorio: repositorio,
              servicioNotificaciones: servicioNotificaciones,
            ),
          ),
        );
      }
      return;
    }

    final Widget destino;
    switch (nuevoIndice) {
      case 1:
        destino = PantallaBuscarProfesionales(
          repositorio: repositorio,
          servicioNotificaciones: servicioNotificaciones,
        );
        break;
      case 2:
        destino = PantallaMapaProfesionales(
          repositorio: repositorio,
          perfilInicial: perfilEfectivo,
          servicioSesion: servicioSesion,
          servicioNotificaciones: servicioNotificaciones,
        );
        break;
      case 3:
        destino = PantallaMisCitasPaciente(
          repositorio: repositorio,
          perfilInicial: perfilEfectivo,
          servicioSesion: servicioSesion,
          servicioNotificaciones: servicioNotificaciones,
        );
        break;
      case 4:
        destino = PantallaPerfilPaciente(
          perfilInicial: perfilEfectivo,
          servicioSesion: servicioSesion,
          repositorio: repositorio,
          servicioNotificaciones: servicioNotificaciones,
        );
        break;
      default:
        return;
    }

    final ruta = MaterialPageRoute<void>(builder: (_) => destino);
    if (indiceActual == 0) {
      navegador.push<void>(ruta);
    } else {
      navegador.pushReplacement<void, void>(ruta);
    }
  }

  static Future<void> confirmarYCerrarSesion(
    BuildContext context, {
    ServicioSesion servicioSesion = const ServicioSesion(),
  }) async {
    if (!context.mounted) return;
    final paleta = TemaPsicobloom.paleta(context);
    final navegadorRaiz = Navigator.of(context, rootNavigator: true);
    final confirmar = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (contextoDialogo) => AlertDialog(
        backgroundColor: paleta.colorSuperficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(contextoDialogo.tr('Cerrar sesión', 'Sign out')),
        content: Text(
          contextoDialogo.tr(
            '¿Deseas cerrar tu sesión actual en PsicoBloom?',
            'Do you want to sign out of your current PsicoBloom session?',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contextoDialogo, false),
            child: Text(contextoDialogo.tr('Cancelar', 'Cancel')),
          ),
          ElevatedButton(
            key: const Key('botonConfirmarCerrarSesionMenuPac'),
            style: ElevatedButton.styleFrom(
              backgroundColor: paleta.colorError,
              foregroundColor: Colors.white,
              minimumSize: const Size(120, 44),
            ),
            onPressed: () => Navigator.pop(contextoDialogo, true),
            child: Text(contextoDialogo.tr('Cerrar sesión', 'Sign out')),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    await servicioSesion.cerrarSesion();
    if (!navegadorRaiz.mounted) return;
    navegadorRaiz.pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(builder: (_) => const PantallaOpcionesAcceso()),
      (_) => false,
    );
  }

  /// Construye el Drawer izquierdo estandar del paciente para pantallas
  /// secundarias (Buscar, Mapa, Citas, Perfil) con datos sincronizados.
  /// Usa [contextoPagina] (nunca el contexto interno efimero del Drawer) para
  /// que dialogos, navegacion y cierre de sesion sigan activos tras cerrar el menu.
  static Widget construirDrawerEstandar(
    BuildContext contextoPagina, {
    PerfilUsuario? perfil,
    ServicioSesion servicioSesion = const ServicioSesion(),
    ServicioNotificacionesSistema servicioNotificaciones =
        const ServicioNotificacionesSistema(),
    RepositorioProfesionales? repositorio,
    ServicioCitasPaciente? servicioCitas,
    List<CitaPaciente>? citasIniciales,
    bool yaEstaEnPerfil = false,
    VoidCallback? alAbrirMiCuenta,
    VoidCallback? alAbrirFavoritos,
    VoidCallback? alAbrirNotificaciones,
    VoidCallback? alSolicitarCierreSesion,
  }) {
    final perfilEfectivo =
        perfil ?? ServicioSesion.perfilPacienteSincronizado.value;
    final nombreMostrar =
        perfilEfectivo?.nombreCompleto.trim().isNotEmpty == true
        ? perfilEfectivo!.nombreCompleto.trim()
        : contextoPagina.tr('Paciente PsicoBloom', 'PsicoBloom Patient');
    final fotoUrl = (perfilEfectivo?.fotoUrl?.trim().isNotEmpty ?? false)
        ? perfilEfectivo!.fotoUrl!.trim()
        : servicioSesion.obtenerFotoUsuarioActual()?.trim();

    return ValueListenableBuilder<int>(
      valueListenable: contadorNoLeidas,
      builder: (_, noLeidas, _) {
        return PanelMenuDesplegablePaciente(
          nombreCompleto: nombreMostrar,
          correo: perfilEfectivo?.correo ?? '',
          fotoUrl: fotoUrl,
          perfil: perfilEfectivo,
          notificacionesNoLeidas: noLeidas,
          alAbrirMiCuenta:
              alAbrirMiCuenta ??
              () {
                if (yaEstaEnPerfil || !contextoPagina.mounted) return;
                Navigator.of(contextoPagina).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => PantallaPerfilPaciente(
                      perfilInicial: perfilEfectivo,
                      servicioSesion: servicioSesion,
                      repositorio: repositorio,
                      servicioNotificaciones: servicioNotificaciones,
                    ),
                  ),
                );
              },
          alAbrirApariencia: () {
            if (!contextoPagina.mounted) return;
            Navigator.of(contextoPagina).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const PantallaAparienciaPsicobloom(),
              ),
            );
          },
          alAbrirIdioma: () {
            if (!contextoPagina.mounted) return;
            Navigator.of(contextoPagina).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const PantallaIdiomaPsicobloom(),
              ),
            );
          },
          alCambiarContrasena: () {
            if (!contextoPagina.mounted) return;
            unawaited(PantallaCambiarClave.abrir(contextoPagina));
          },
          alAbrirHistorialCitas: () => unawaited(
            abrirHistorialCitasDesdeMenu(
              contextoPagina,
              citasIniciales: citasIniciales,
              servicioCitas: servicioCitas,
              perfilActual: perfilEfectivo,
              servicioSesion: servicioSesion,
              repositorio: repositorio,
            ),
          ),
          alAbrirFavoritos:
              alAbrirFavoritos ??
              () {
                if (!contextoPagina.mounted) return;
                Navigator.of(contextoPagina).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => PantallaBuscarProfesionales(
                      repositorio: repositorio,
                      servicioNotificaciones: servicioNotificaciones,
                      soloFavoritosInicial: true,
                    ),
                  ),
                );
              },
          alAbrirNotificaciones:
              alAbrirNotificaciones ??
              () => unawaited(
                abrirCentroNotificaciones(
                  contextoPagina,
                  servicioNotificaciones: servicioNotificaciones,
                  perfilActual: perfilEfectivo,
                  servicioSesion: servicioSesion,
                  repositorio: repositorio,
                  servicioCitas: servicioCitas,
                ),
              ),
          alAbrirApoyoCrisis: () {
            if (!contextoPagina.mounted) return;
            Navigator.of(contextoPagina).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const PantallaApoyoCrisis(),
              ),
            );
          },
          alAbrirAjustes: () {
            if (!contextoPagina.mounted) return;
            Navigator.of(contextoPagina).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => PantallaAjustesPsicobloom(
                  rol: 'paciente',
                  perfil: perfilEfectivo,
                  servicioNotificaciones: servicioNotificaciones,
                ),
              ),
            );
          },
          alSolicitarCierreSesion:
              alSolicitarCierreSesion ??
              () => unawaited(
                confirmarYCerrarSesion(
                  contextoPagina,
                  servicioSesion: servicioSesion,
                ),
              ),
        );
      },
    );
  }
}
