import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_inicio_administrador.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_estado_cuenta.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_opciones_acceso.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_inicio_paciente.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_inicio_profesional.dart';
import 'package:boom/nucleo/modelos/notificacion_sistema.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_push.dart';
import 'package:boom/nucleo/tema/controlador_tema_psicobloom.dart';

/// Resuelve la pantalla de inicio correspondiente al rol y estado de la cuenta,
/// y provee proteccion de rutas por rol.
class NavegadorRoles {
  const NavegadorRoles._();

  static Widget construirDestinoPorPerfil(
    PerfilUsuario perfil, {
    ServicioSesion servicioSesion = const ServicioSesion(),
    DestinoNotificacionPush? destinoNotificacionInicial,
  }) {
    if (!perfil.cuentaActiva) {
      ControladorTemaPsicobloom.instancia.restablecerAClasicoAlCerrarSesion();
      final motivo = destinoNotificacionInicial?.motivo?.trim();
      return PantallaEstadoCuenta(
        perfil: perfil,
        mensaje: (motivo != null && motivo.isNotEmpty)
            ? 'Tu cuenta se encuentra desactivada temporalmente. Motivo registrado: $motivo'
            : 'Tu cuenta se encuentra desactivada temporalmente. Contacta al administrador de PsicoBloom para revisar tu acceso.',
        servicioSesion: servicioSesion,
      );
    }

    unawaited(ControladorTemaPsicobloom.instancia.cargarParaUsuario(perfil.id));

    if (ConfiguracionSupabase.estaConfigurado) {
      unawaited(
        ServicioNotificacionesPush.instancia.sincronizarTokenSesionActiva(),
      );
    }

    if (destinoNotificacionInicial?.ruta == 'estado_cuenta') {
      final motivo = destinoNotificacionInicial?.motivo?.trim();
      return PantallaEstadoCuenta(
        perfil: perfil,
        titulo: 'Estado de cuenta',
        mensaje: (motivo != null && motivo.isNotEmpty)
            ? 'Estado actualizado de tu cuenta. Motivo registrado: $motivo'
            : 'El administrador actualizó el estado de tu cuenta.',
        servicioSesion: servicioSesion,
      );
    }

    switch (perfil.rol) {
      case 'paciente':
        return PantallaInicioPaciente(
          nombrePaciente: perfil.nombre.trim().isEmpty
              ? 'Paciente'
              : perfil.nombre.trim(),
          perfilInicial: perfil,
          servicioSesion: servicioSesion,
          destinoNotificacionInicial: destinoNotificacionInicial,
        );
      case 'profesional':
        final pestanaProfesional = _mapearPestanaProfesional(
          destinoNotificacionInicial?.ruta,
        );
        final fechaAgenda =
            destinoNotificacionInicial?.fechaIso != null &&
                destinoNotificacionInicial!.fechaIso!.isNotEmpty
            ? DateTime.tryParse(destinoNotificacionInicial.fechaIso!)
            : null;
        return PantallaInicioProfesional(
          perfilInicial: perfil,
          servicioSesion: servicioSesion,
          pestanaInicial: pestanaProfesional,
          fechaInicialAgenda: fechaAgenda,
        );
      case 'administrador':
        return PantallaInicioAdministrador(
          perfilInicial: perfil,
          servicioSesion: servicioSesion,
          pestanaInicial: _mapearPestanaAdministrador(
            destinoNotificacionInicial?.ruta,
          ),
        );
      default:
        return PantallaEstadoCuenta(
          perfil: perfil,
          titulo: 'Rol no autorizado',
          mensaje: 'La cuenta no tiene un rol válido asignado en PsicoBloom.',
          servicioSesion: servicioSesion,
        );
    }
  }

  static int _mapearPestanaProfesional(String? ruta) {
    switch (ruta) {
      case 'solicitudes_profesional':
        return 1;
      case 'agenda_profesional':
        return 2;
      case 'perfil_profesional':
        return 3;
      case 'calendario_inicio_profesional':
      default:
        return 0;
    }
  }

  static int _mapearPestanaAdministrador(String? ruta) {
    switch (ruta) {
      case 'admin_usuarios':
        return 1;
      case 'admin_profesionales':
        return 2;
      case 'admin_citas_usuario':
        return 4;
      case 'admin_panel':
      default:
        return 0;
    }
  }

  /// Verifica que el perfil tenga el rol requerido y cuenta activa; si no,
  /// muestra una pantalla de restriccion de acceso.
  static Widget protegerPorRol({
    required PerfilUsuario? perfil,
    required String rolRequerido,
    required Widget Function(PerfilUsuario perfilValido) constructorContenido,
    ServicioSesion servicioSesion = const ServicioSesion(),
  }) {
    if (perfil == null) {
      return const PantallaOpcionesAcceso();
    }
    if (!perfil.cuentaActiva) {
      return PantallaEstadoCuenta(
        perfil: perfil,
        servicioSesion: servicioSesion,
      );
    }
    if (perfil.rol != rolRequerido) {
      return PantallaEstadoCuenta(
        perfil: perfil,
        titulo: 'Acceso restringido',
        mensaje:
            'Tu cuenta tiene el rol de ${perfil.rol} y no tiene permisos para acceder al módulo de $rolRequerido.',
        servicioSesion: servicioSesion,
      );
    }
    return constructorContenido(perfil);
  }
}
