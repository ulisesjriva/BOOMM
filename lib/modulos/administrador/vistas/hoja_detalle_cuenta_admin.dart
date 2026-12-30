import 'package:flutter/material.dart';

import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/modulos/administrador/vistas/componentes_administracion.dart';
import 'package:boom/modulos/administrador/vistas/dialogo_historial_auditoria.dart';
import 'package:boom/modulos/administrador/vistas/dialogo_vista_previa_paciente.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Formatea un DateTime en hora oficial de Ecuador (America/Guayaquil, UTC-5).
String formatearFechaHoraEcuadorAdmin(DateTime fecha) {
  final ecuador = fecha.toUtc().subtract(const Duration(hours: 5));
  final dia = ecuador.day.toString().padLeft(2, '0');
  final mes = ecuador.month.toString().padLeft(2, '0');
  final hora = ecuador.hour.toString().padLeft(2, '0');
  final minuto = ecuador.minute.toString().padLeft(2, '0');
  return '$dia/$mes/${ecuador.year} · $hora:$minuto';
}

IconData _iconoModalidadAdmin(String modalidad) {
  final texto = modalidad.trim().toLowerCase();
  if (texto.contains('virtual')) return Icons.videocam_outlined;
  if (texto.contains('hibrid') || texto.contains('híbrid')) {
    return Icons.devices_outlined;
  }
  return Icons.location_on_outlined;
}

/// Hoja flotante de detalle completo y acciones para una cuenta en Usuarios.
class HojaDetalleUsuarioAdmin extends StatelessWidget {
  const HojaDetalleUsuarioAdmin({
    super.key,
    required this.usuarioInicial,
    required this.controlador,
    required this.onCorregirDatos,
    required this.onCambiarEstadoCuenta,
    required this.onVerHistorialEstado,
    this.onAprobarProfesional,
    this.onRechazarProfesional,
  });

  final UsuarioAdministracion usuarioInicial;
  final ControladorAdministracion controlador;
  final ValueChanged<UsuarioAdministracion> onCorregirDatos;
  final ValueChanged<UsuarioAdministracion> onCambiarEstadoCuenta;
  final ValueChanged<UsuarioAdministracion> onVerHistorialEstado;
  final ValueChanged<UsuarioAdministracion>? onAprobarProfesional;
  final ValueChanged<UsuarioAdministracion>? onRechazarProfesional;

  static Future<void> mostrar(
    BuildContext context, {
    required UsuarioAdministracion usuario,
    required ControladorAdministracion controlador,
    required ValueChanged<UsuarioAdministracion> onCorregirDatos,
    required ValueChanged<UsuarioAdministracion> onCambiarEstadoCuenta,
    required ValueChanged<UsuarioAdministracion> onVerHistorialEstado,
    ValueChanged<UsuarioAdministracion>? onAprobarProfesional,
    ValueChanged<UsuarioAdministracion>? onRechazarProfesional,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => HojaDetalleUsuarioAdmin(
        usuarioInicial: usuario,
        controlador: controlador,
        onCorregirDatos: onCorregirDatos,
        onCambiarEstadoCuenta: onCambiarEstadoCuenta,
        onVerHistorialEstado: onVerHistorialEstado,
        onAprobarProfesional: onAprobarProfesional,
        onRechazarProfesional: onRechazarProfesional,
      ),
    );
  }

  UsuarioAdministracion _resolverUsuarioActual() {
    for (final item in controlador.usuarios) {
      if (item.id == usuarioInicial.id) return item;
    }
    return usuarioInicial;
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final alturaMaxima = MediaQuery.sizeOf(context).height * 0.88;

    return AnimatedBuilder(
      animation: controlador,
      builder: (context, _) {
        final usuario = _resolverUsuarioActual();
        final esProfesional = usuario.rol == 'profesional';
        final puedeAprobar =
            esProfesional &&
            usuario.cuentaActiva &&
            usuario.aprobacion != 'aprobado' &&
            onAprobarProfesional != null;
        final puedeRechazar =
            esProfesional &&
            usuario.cuentaActiva &&
            usuario.aprobacion == 'pendiente' &&
            onRechazarProfesional != null;

        return Container(
          key: Key('hojaDetalleUsuarioAdmin_${usuario.id}'),
          constraints: BoxConstraints(maxHeight: alturaMaxima),
          decoration: BoxDecoration(
            color: paleta.colorSuperficie,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _EncabezadoHojaDetalleAdmin(
                  titulo: 'Detalle de la cuenta',
                  claveCerrar: const Key('botonCerrarDetalleUsuarioAdmin'),
                ),
                Divider(height: 1, color: paleta.colorBorde),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            AvatarInicialesOFotoAdmin(
                              nombre: usuario.nombreCompleto,
                              fotoUrl: usuario.fotoUrl,
                              diametro: 56,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    usuario.nombreCompleto,
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      color: paleta.colorTexto,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      EtiquetaEstadoAdministracion(
                                        texto: usuario.rolLegible,
                                        colorTexto: paleta.colorPrincipalOscuro,
                                        colorFondo: paleta.colorLavanda,
                                      ),
                                      EtiquetaEstadoAdministracion.desdeCuenta(
                                        activa: usuario.cuentaActiva,
                                        rol: usuario.rol,
                                        aprobacion: usuario.aprobacion,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        _SeccionDetalleAdmin(
                          titulo: 'Información general',
                          children: [
                            _FilaDatoDetalleAdmin(
                              icono: Icons.email_outlined,
                              etiqueta: 'Correo',
                              valor: usuario.correo,
                            ),
                            _FilaDatoDetalleAdmin(
                              icono: Icons.badge_outlined,
                              etiqueta: 'Rol',
                              valor: usuario.rolLegible,
                            ),
                            _FilaDatoDetalleAdmin(
                              icono: Icons.verified_user_outlined,
                              etiqueta: 'Estado de cuenta',
                              valor: usuario.cuentaActiva
                                  ? 'Activa'
                                  : 'Deshabilitada',
                            ),
                            if (esProfesional &&
                                (usuario.aprobacion?.trim().isNotEmpty ??
                                    false))
                              _FilaDatoDetalleAdmin(
                                icono: Icons.fact_check_outlined,
                                etiqueta: 'Aprobación',
                                valor: _etiquetaAprobacion(usuario.aprobacion!),
                              ),
                            if (usuario.creadoEn != null)
                              _FilaDatoDetalleAdmin(
                                icono: Icons.calendar_today_outlined,
                                etiqueta: 'Fecha de registro',
                                valor: formatearFechaHoraEcuadorAdmin(
                                  usuario.creadoEn!,
                                ),
                              ),
                          ],
                        ),
                        if (usuario.motivoEstadoCuenta != null &&
                            usuario.motivoEstadoCuenta!.trim().isNotEmpty) ...[
                          const SizedBox(height: 12),
                          _BloqueAvisoDetalleAdmin(
                            key: Key('motivoEstadoUsuario_${usuario.id}'),
                            titulo: 'Motivo de estado de cuenta',
                            mensaje: usuario.motivoEstadoCuenta!.trim(),
                            esError: !usuario.cuentaActiva,
                          ),
                        ],
                        const SizedBox(height: 18),
                        Text(
                          'Acciones',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: paleta.colorTextoSecundario,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (puedeAprobar)
                              ElevatedButton.icon(
                                key: Key(
                                  'botonDetalleAprobarUsuario_${usuario.id}',
                                ),
                                onPressed: controlador.ocupado
                                    ? null
                                    : () => onAprobarProfesional!(usuario),
                                icon: const Icon(
                                  Icons.check_circle_outlined,
                                  size: 18,
                                ),
                                label: const Text('Aprobar'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: paleta.colorExito,
                                  minimumSize: const Size(0, 42),
                                ),
                              ),
                            if (puedeRechazar)
                              OutlinedButton.icon(
                                key: Key(
                                  'botonDetalleRechazarUsuario_${usuario.id}',
                                ),
                                onPressed: controlador.ocupado
                                    ? null
                                    : () => onRechazarProfesional!(usuario),
                                icon: const Icon(
                                  Icons.cancel_outlined,
                                  size: 18,
                                ),
                                label: const Text('Rechazar'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: paleta.colorError,
                                  side: BorderSide(color: paleta.colorError),
                                  minimumSize: const Size(0, 42),
                                ),
                              ),
                            OutlinedButton.icon(
                              key: Key(
                                'botonCorregirUsuarioAdmin_${usuario.id}',
                              ),
                              onPressed: controlador.ocupado
                                  ? null
                                  : () => onCorregirDatos(usuario),
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: const Text('Corregir datos'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 42),
                              ),
                            ),
                            ElevatedButton.icon(
                              key: Key('botonEstadoCuenta_${usuario.id}'),
                              onPressed: controlador.ocupado
                                  ? null
                                  : () => onCambiarEstadoCuenta(usuario),
                              icon: Icon(
                                usuario.cuentaActiva
                                    ? Icons.block_outlined
                                    : Icons.check_circle_outlined,
                                size: 18,
                              ),
                              label: Text(
                                usuario.cuentaActiva
                                    ? 'Desactivar'
                                    : 'Reactivar',
                              ),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(0, 42),
                                backgroundColor: usuario.cuentaActiva
                                    ? paleta.colorError
                                    : paleta.colorSecundario,
                              ),
                            ),
                            TextButton.icon(
                              key: Key('botonHistorialCuenta_${usuario.id}'),
                              onPressed: controlador.ocupado
                                  ? null
                                  : () => onVerHistorialEstado(usuario),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 42),
                              ),
                              icon: const Icon(Icons.history_rounded, size: 18),
                              label: const Text('Ver historial de estado'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Hoja flotante de detalle completo y acciones para un profesional en Admin.
class HojaDetalleProfesionalAdmin extends StatelessWidget {
  const HojaDetalleProfesionalAdmin({
    super.key,
    required this.profesionalInicial,
    required this.controlador,
    required this.servicioAdministracion,
    required this.onAprobar,
    required this.onRechazar,
    required this.onCambiarEstadoCuenta,
    required this.onEditar,
    required this.onHistorialEstadoCuenta,
  });

  final ProfesionalAdministracion profesionalInicial;
  final ControladorAdministracion controlador;
  final ServicioAdministracion servicioAdministracion;
  final ValueChanged<ProfesionalAdministracion> onAprobar;
  final ValueChanged<ProfesionalAdministracion> onRechazar;
  final ValueChanged<ProfesionalAdministracion> onCambiarEstadoCuenta;
  final ValueChanged<ProfesionalAdministracion> onEditar;
  final ValueChanged<ProfesionalAdministracion> onHistorialEstadoCuenta;

  static Future<void> mostrar(
    BuildContext context, {
    required ProfesionalAdministracion profesional,
    required ControladorAdministracion controlador,
    required ServicioAdministracion servicioAdministracion,
    required ValueChanged<ProfesionalAdministracion> onAprobar,
    required ValueChanged<ProfesionalAdministracion> onRechazar,
    required ValueChanged<ProfesionalAdministracion> onCambiarEstadoCuenta,
    required ValueChanged<ProfesionalAdministracion> onEditar,
    required ValueChanged<ProfesionalAdministracion> onHistorialEstadoCuenta,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => HojaDetalleProfesionalAdmin(
        profesionalInicial: profesional,
        controlador: controlador,
        servicioAdministracion: servicioAdministracion,
        onAprobar: onAprobar,
        onRechazar: onRechazar,
        onCambiarEstadoCuenta: onCambiarEstadoCuenta,
        onEditar: onEditar,
        onHistorialEstadoCuenta: onHistorialEstadoCuenta,
      ),
    );
  }

  ProfesionalAdministracion _resolverProfesionalActual() {
    for (final item in controlador.profesionales) {
      if (item.idUsuario == profesionalInicial.idUsuario) return item;
    }
    return profesionalInicial;
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final alturaMaxima = MediaQuery.sizeOf(context).height * 0.9;

    return AnimatedBuilder(
      animation: controlador,
      builder: (context, _) {
        final prof = _resolverProfesionalActual();
        final tieneDatosCompletos =
            (prof.numeroRegistro?.trim().isNotEmpty ?? false) &&
            (prof.descripcion?.trim().isNotEmpty ?? false) &&
            (prof.telefonoContacto?.trim().isNotEmpty ?? false) &&
            (prof.direccionConsultorio?.trim().isNotEmpty ?? false);
        final mostrarMotivoRechazo =
            prof.aprobacion.trim().toLowerCase() == 'rechazado' &&
            (prof.motivoRechazo?.trim().isNotEmpty ?? false);
        final mostrarMotivoEstado =
            !prof.cuentaActiva &&
            (prof.motivoEstadoCuenta?.trim().isNotEmpty ?? false);

        return Container(
          key: Key('hojaDetalleProfesionalAdmin_${prof.idUsuario}'),
          constraints: BoxConstraints(maxHeight: alturaMaxima),
          decoration: BoxDecoration(
            color: paleta.colorSuperficie,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _EncabezadoHojaDetalleAdmin(
                  titulo: 'Detalle del profesional',
                  claveCerrar: Key('botonCerrarDetalleProfesionalAdmin'),
                ),
                Divider(height: 1, color: paleta.colorBorde),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            AvatarInicialesOFotoAdmin(
                              nombre: prof.nombreCompleto,
                              fotoUrl: prof.fotoUrl,
                              diametro: 56,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    prof.nombreCompleto,
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                      color: paleta.colorTexto,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      EtiquetaEstadoAdministracion(
                                        texto: 'Profesional',
                                        colorTexto: paleta.colorPrincipalOscuro,
                                        colorFondo: paleta.colorLavanda,
                                      ),
                                      EtiquetaEstadoAdministracion.desdeProfesional(
                                        cuentaActiva: prof.cuentaActiva,
                                        aprobacion: prof.aprobacion,
                                      ),
                                      _IndicadorCompletitudDetalle(
                                        completo: tieneDatosCompletos,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        _SeccionDetalleAdmin(
                          titulo: 'Información profesional',
                          children: [
                            _FilaDatoDetalleAdmin(
                              icono: Icons.email_outlined,
                              etiqueta: 'Correo',
                              valor: prof.correo,
                            ),
                            if (prof.telefonoContacto?.trim().isNotEmpty ??
                                false)
                              _FilaDatoDetalleAdmin(
                                icono: Icons.phone_outlined,
                                etiqueta: 'Teléfono',
                                valor: prof.telefonoContacto!.trim(),
                              ),
                            _FilaDatoDetalleAdmin(
                              icono: Icons.menu_book_outlined,
                              etiqueta: 'Especialidad',
                              valor: prof.especialidad,
                            ),
                            if (prof.numeroRegistro?.trim().isNotEmpty ?? false)
                              _FilaDatoDetalleAdmin(
                                icono: Icons.badge_outlined,
                                etiqueta: 'Número de registro',
                                valor: prof.numeroRegistro!.trim(),
                              ),
                            if (prof.aniosExperiencia != null &&
                                prof.aniosExperiencia! > 0)
                              _FilaDatoDetalleAdmin(
                                icono: Icons.work_history_outlined,
                                etiqueta: 'Años de experiencia',
                                valor: '${prof.aniosExperiencia} años',
                              ),
                            _FilaDatoDetalleAdmin(
                              icono: _iconoModalidadAdmin(prof.modalidad),
                              etiqueta: 'Modalidad',
                              valor: prof.modalidad,
                            ),
                            if (prof.direccionConsultorio?.trim().isNotEmpty ??
                                false)
                              _FilaDatoDetalleAdmin(
                                icono: Icons.location_on_outlined,
                                etiqueta: 'Dirección del consultorio',
                                valor: prof.direccionConsultorio!.trim(),
                              ),
                            if (prof.creadoEn != null)
                              _FilaDatoDetalleAdmin(
                                icono: Icons.calendar_today_outlined,
                                etiqueta: 'Fecha de registro',
                                valor: formatearFechaHoraEcuadorAdmin(
                                  prof.creadoEn!,
                                ),
                              ),
                          ],
                        ),
                        if (prof.descripcion?.trim().isNotEmpty ?? false) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: paleta.colorFondo,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: paleta.colorBorde),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.description_outlined,
                                      size: 16,
                                      color: paleta.colorTextoSecundario,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Descripción profesional',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: paleta.colorTextoSecundario,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  prof.descripcion!.trim(),
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: paleta.colorTexto,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (mostrarMotivoRechazo) ...[
                          const SizedBox(height: 12),
                          _BloqueAvisoDetalleAdmin(
                            key: Key('motivoRechazoDetalle_${prof.idUsuario}'),
                            titulo: 'Motivo de rechazo',
                            mensaje: prof.motivoRechazo!.trim(),
                            esError: true,
                          ),
                        ],
                        if (mostrarMotivoEstado) ...[
                          const SizedBox(height: 12),
                          _BloqueAvisoDetalleAdmin(
                            key: Key(
                              'motivoEstadoProfesional_${prof.idUsuario}',
                            ),
                            titulo: 'Motivo de estado de cuenta',
                            mensaje: prof.motivoEstadoCuenta!.trim(),
                            esError: true,
                          ),
                        ],
                        const SizedBox(height: 18),
                        Text(
                          'Acciones',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: paleta.colorTextoSecundario,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (prof.cuentaActiva &&
                                prof.aprobacion != 'aprobado')
                              ElevatedButton.icon(
                                key: Key('botonAprobarProf_${prof.idUsuario}'),
                                onPressed: controlador.ocupado
                                    ? null
                                    : () => onAprobar(prof),
                                icon: const Icon(
                                  Icons.check_circle_outlined,
                                  size: 18,
                                ),
                                label: const Text('Aprobar'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: paleta.colorExito,
                                  minimumSize: const Size(0, 42),
                                ),
                              ),
                            if (prof.cuentaActiva &&
                                prof.aprobacion == 'pendiente')
                              OutlinedButton.icon(
                                key: Key('botonRechazarProf_${prof.idUsuario}'),
                                onPressed: controlador.ocupado
                                    ? null
                                    : () => onRechazar(prof),
                                icon: const Icon(
                                  Icons.cancel_outlined,
                                  size: 18,
                                ),
                                label: const Text('Rechazar'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: paleta.colorError,
                                  side: BorderSide(color: paleta.colorError),
                                  minimumSize: const Size(0, 42),
                                ),
                              ),
                            OutlinedButton.icon(
                              key: Key(
                                'botonEstadoCuentaProf_${prof.idUsuario}',
                              ),
                              onPressed: controlador.ocupado
                                  ? null
                                  : () => onCambiarEstadoCuenta(prof),
                              icon: Icon(
                                prof.cuentaActiva
                                    ? Icons.block_outlined
                                    : Icons.check_circle_outlined,
                                size: 18,
                              ),
                              label: Text(
                                prof.cuentaActiva ? 'Desactivar' : 'Reactivar',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: prof.cuentaActiva
                                    ? paleta.colorError
                                    : paleta.colorSecundario,
                                side: BorderSide(
                                  color: prof.cuentaActiva
                                      ? paleta.colorError
                                      : paleta.colorSecundario,
                                ),
                                minimumSize: const Size(0, 42),
                              ),
                            ),
                            OutlinedButton.icon(
                              key: Key(
                                'botonEditarProfesionalAdmin_${prof.idUsuario}',
                              ),
                              onPressed: controlador.ocupado
                                  ? null
                                  : () => onEditar(prof),
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: const Text('Editar datos'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: paleta.colorPrincipal,
                                side: BorderSide(color: paleta.colorPrincipal),
                                minimumSize: const Size(0, 42),
                              ),
                            ),
                            OutlinedButton.icon(
                              key: Key(
                                'botonAuditoriaProfesionalAdmin_${prof.idUsuario}',
                              ),
                              onPressed: controlador.ocupado
                                  ? null
                                  : () => DialogoHistorialAuditoria.mostrar(
                                      context,
                                      profesional: prof,
                                      controlador: controlador,
                                    ),
                              icon: const Icon(Icons.history_rounded, size: 18),
                              label: const Text('Historial de cambios'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: paleta.colorPrincipal,
                                side: BorderSide(color: paleta.colorPrincipal),
                                minimumSize: const Size(0, 42),
                              ),
                            ),
                            TextButton.icon(
                              key: Key(
                                'botonHistorialCuentaProf_${prof.idUsuario}',
                              ),
                              onPressed: controlador.ocupado
                                  ? null
                                  : () => onHistorialEstadoCuenta(prof),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 42),
                              ),
                              icon: const Icon(
                                Icons.manage_history_rounded,
                                size: 18,
                              ),
                              label: const Text('Historial de cuenta'),
                            ),
                            OutlinedButton.icon(
                              key: Key(
                                'botonVistaPreviaProfesionalAdmin_${prof.idUsuario}',
                              ),
                              onPressed: controlador.ocupado
                                  ? null
                                  : () => DialogoVistaPreviaPaciente.mostrar(
                                      context,
                                      profesional: prof,
                                      controlador: controlador,
                                      servicio: servicioAdministracion,
                                    ),
                              icon: const Icon(
                                Icons.visibility_outlined,
                                size: 18,
                              ),
                              label: const Text('Ver como paciente'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: paleta.colorSecundario,
                                side: BorderSide(color: paleta.colorSecundario),
                                minimumSize: const Size(0, 42),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

String _etiquetaAprobacion(String aprobacion) {
  switch (aprobacion.trim().toLowerCase()) {
    case 'aprobado':
      return 'Aprobado';
    case 'rechazado':
      return 'Rechazado';
    case 'pendiente':
      return 'Pendiente';
    default:
      return aprobacion;
  }
}

class _EncabezadoHojaDetalleAdmin extends StatelessWidget {
  const _EncabezadoHojaDetalleAdmin({
    required this.titulo,
    required this.claveCerrar,
  });

  final String titulo;
  final Key claveCerrar;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 8, 8),
      child: Column(
        children: [
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: paleta.colorBorde,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: paleta.colorTexto,
                  ),
                ),
              ),
              IconButton(
                key: claveCerrar,
                tooltip: 'Cerrar detalle',
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: paleta.colorTexto),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SeccionDetalleAdmin extends StatelessWidget {
  const _SeccionDetalleAdmin({required this.titulo, required this.children});

  final String titulo;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: paleta.colorFondo,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: paleta.colorPrincipalOscuro,
            ),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _FilaDatoDetalleAdmin extends StatelessWidget {
  const _FilaDatoDetalleAdmin({
    required this.icono,
    required this.etiqueta,
    required this.valor,
  });

  final IconData icono;
  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icono, size: 17, color: paleta.colorPrincipal),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                etiqueta,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: paleta.colorTextoSecundario,
                ),
              ),
              const SizedBox(height: 1),
              if (etiqueta == 'Correo')
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    valor,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: paleta.colorTexto,
                      height: 1.3,
                    ),
                  ),
                )
              else
                Text(
                  valor,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: paleta.colorTexto,
                    height: 1.3,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BloqueAvisoDetalleAdmin extends StatelessWidget {
  const _BloqueAvisoDetalleAdmin({
    super.key,
    required this.titulo,
    required this.mensaje,
    required this.esError,
  });

  final String titulo;
  final String mensaje;
  final bool esError;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final colorFondo = esError ? paleta.colorFondoError : paleta.colorFondo;
    final colorTexto = esError
        ? paleta.colorError
        : paleta.colorTextoSecundario;
    final colorBorde = esError ? paleta.colorError : paleta.colorBorde;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorFondo,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                esError ? Icons.block_outlined : Icons.info_outline_rounded,
                size: 16,
                color: colorTexto,
              ),
              const SizedBox(width: 6),
              Text(
                titulo,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: colorTexto,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            mensaje,
            style: TextStyle(fontSize: 13, color: colorTexto, height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _IndicadorCompletitudDetalle extends StatelessWidget {
  const _IndicadorCompletitudDetalle({required this.completo});

  final bool completo;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: completo ? paleta.colorFondoExito : paleta.colorFondoAdvertencia,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            completo ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
            size: 14,
            color: completo ? paleta.colorExito : paleta.colorAdvertencia,
          ),
          const SizedBox(width: 4),
          Text(
            completo ? 'Completo' : 'Incompleto',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: completo ? paleta.colorExito : paleta.colorAdvertencia,
            ),
          ),
        ],
      ),
    );
  }
}
