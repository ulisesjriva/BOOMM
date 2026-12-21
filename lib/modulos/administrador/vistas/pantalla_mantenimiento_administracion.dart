import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla de Estado y politicas del modulo Administrador.
///
/// Reemplaza el antiguo centro redundante de mantenimiento siguiendo estandares
/// ISO 9241-110, IEEE / ISO 25010, WCAG 2.1-2.2 AA y practicas de plataformas
/// lideres en salud mental (sin duplicar Areas, Usuarios, Equipo ni Ajustes):
/// 1. Estado operativo real de la plataforma (Supabase, Notificaciones e IA).
/// 2. Control de integridad y alertas operativas con accesos directos a resolver.
/// 3. Respaldo rapido administrativo (exportacion CSV/XLSX/PDF sin notas clinicas).
/// 4. Politicas y reglas vigentes del sistema con divulgacion progresiva.
class PantallaMantenimientoAdministracion extends StatelessWidget {
  const PantallaMantenimientoAdministracion({
    super.key,
    this.servicioNotificaciones = const ServicioNotificacionesSistema(),
    this.baseDatosOperativa,
    this.usuariosRegistrados = 0,
    this.profesionalesActivos = 0,
    this.profesionalesPendientes = 0,
    this.citasPendientes = 0,
    this.citasFinalizadas = 0,
    this.adelantosPorRevisar = 0,
    this.cuentasBloqueadas = 0,
    this.alAbrirSolicitudesPendientes,
    this.alAbrirCitasPendientes,
    this.alAbrirCuentasBloqueadas,
    this.alExportarCitas,
    this.alExportarUsuarios,
    @Deprecated('Conservado solo por compatibilidad de firmas anteriores')
    this.alAbrirEspecialidades,
    @Deprecated('Conservado solo por compatibilidad de firmas anteriores')
    this.alAbrirProfesionalesDeshabilitados,
    @Deprecated('Conservado solo por compatibilidad de firmas anteriores')
    this.alAbrirUsuariosParaCorreccion,
  });

  final ServicioNotificacionesSistema servicioNotificaciones;
  final bool? baseDatosOperativa;
  final int usuariosRegistrados;
  final int profesionalesActivos;
  final int profesionalesPendientes;
  final int citasPendientes;
  final int citasFinalizadas;
  final int adelantosPorRevisar;
  final int cuentasBloqueadas;
  final VoidCallback? alAbrirSolicitudesPendientes;
  final VoidCallback? alAbrirCitasPendientes;
  final VoidCallback? alAbrirCuentasBloqueadas;
  final VoidCallback? alExportarCitas;
  final VoidCallback? alExportarUsuarios;
  final VoidCallback? alAbrirEspecialidades;
  final VoidCallback? alAbrirProfesionalesDeshabilitados;
  final VoidCallback? alAbrirUsuariosParaCorreccion;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final supabaseActivo =
        baseDatosOperativa ?? ConfiguracionSupabase.estaConfigurado;
    final notificacionesActivas = servicioNotificaciones.estaDisponible;

    return Scaffold(
      key: const Key('pantallaEstadoYPoliticasAdmin'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        title: Text(context.tr('Estado y políticas', 'Status & policies')),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Text(
              context.tr(
                'Monitorea la operación real de PsicoBloom, revisa alertas de integridad, genera respaldos y consulta las políticas vigentes.',
                'Monitor live PsicoBloom operations, review integrity alerts, export administrative backups, and inspect active system policies.',
              ),
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: paleta.colorTextoSecundario,
              ),
            ),
            const SizedBox(height: 16),

            // 1. Estado operativo de la plataforma
            _EncabezadoSeccionEstado(
              titulo: context.tr(
                'Estado operativo de la plataforma',
                'Platform operational status',
              ),
            ),
            const SizedBox(height: 8),
            _TarjetaContenedoraSeccion(
              key: const Key('seccionEstadoServiciosAdmin'),
              child: Column(
                children: [
                  _FilaEstadoServicio(
                    clave: const Key('estadoServicio_supabase'),
                    icono: Icons.storage_rounded,
                    titulo: context.tr(
                      'Base de datos y autenticación',
                      'Database & authentication',
                    ),
                    detalle: supabaseActivo
                        ? context.tr(
                            'Conectado a Supabase con control de roles (RBAC)',
                            'Connected to Supabase with role-based access (RBAC)',
                          )
                        : context.tr(
                            'Modo local sin credenciales de servidor activas',
                            'Local mode without active server credentials',
                          ),
                    activo: supabaseActivo,
                    etiquetaEstado: supabaseActivo
                        ? context.tr('Operativo', 'Operational')
                        : context.tr('Local', 'Local'),
                  ),
                  Divider(height: 1, color: paleta.colorBorde),
                  _FilaEstadoServicio(
                    clave: const Key('estadoServicio_notificaciones'),
                    icono: Icons.notifications_active_outlined,
                    titulo: context.tr(
                      'Servicio de notificaciones',
                      'Notification service',
                    ),
                    detalle: notificacionesActivas
                        ? context.tr(
                            'Canal operativo para alertas y solicitudes',
                            'Channel active for operational alerts and requests',
                          )
                        : context.tr(
                            'Sin canal remoto activo en esta sesión',
                            'No remote channel active in this session',
                          ),
                    activo: notificacionesActivas,
                    etiquetaEstado: notificacionesActivas
                        ? context.tr('Activo', 'Active')
                        : context.tr('Inactivo', 'Inactive'),
                  ),
                  Divider(height: 1, color: paleta.colorBorde),
                  _FilaEstadoServicio(
                    clave: const Key('estadoServicio_ia'),
                    icono: Icons.auto_awesome_outlined,
                    titulo: context.tr(
                      'Orientación IA (Edge Function)',
                      'AI guidance (Edge Function)',
                    ),
                    detalle: supabaseActivo
                        ? context.tr(
                            'Disponible en servidor con respaldo local automático',
                            'Server-side with automatic local fallback',
                          )
                        : context.tr(
                            'Opera con motor de reglas local de respaldo',
                            'Running with local rule-based fallback engine',
                          ),
                    activo: supabaseActivo,
                    etiquetaEstado: supabaseActivo
                        ? context.tr('Disponible', 'Available')
                        : context.tr('Respaldo', 'Fallback'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // 2. Control de integridad y alertas operativas
            _EncabezadoSeccionEstado(
              titulo: context.tr(
                'Control de integridad y alertas',
                'Integrity & operational alerts',
              ),
            ),
            const SizedBox(height: 8),
            _TarjetaContenedoraSeccion(
              key: const Key('seccionIntegridadOperativaAdmin'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _FilaAlertaIntegridad(
                    clave: const Key('alertaIntegridad_profPendientes'),
                    icono: Icons.verified_user_outlined,
                    titulo: context.tr(
                      'Profesionales pendientes de aprobación',
                      'Specialists pending approval',
                    ),
                    cantidad: profesionalesPendientes,
                    alTocar: alAbrirSolicitudesPendientes == null
                        ? null
                        : () {
                            Navigator.of(context).pop();
                            alAbrirSolicitudesPendientes!();
                          },
                  ),
                  Divider(height: 1, color: paleta.colorBorde),
                  _FilaAlertaIntegridad(
                    clave: const Key('alertaIntegridad_citasPendientes'),
                    icono: Icons.pending_actions_rounded,
                    titulo: context.tr(
                      'Citas pendientes de respuesta',
                      'Appointments awaiting response',
                    ),
                    cantidad: citasPendientes,
                    alTocar: alAbrirCitasPendientes == null
                        ? null
                        : () {
                            Navigator.of(context).pop();
                            alAbrirCitasPendientes!();
                          },
                  ),
                  Divider(height: 1, color: paleta.colorBorde),
                  _FilaAlertaIntegridad(
                    clave: const Key('alertaIntegridad_adelantosRevision'),
                    icono: Icons.receipt_long_outlined,
                    titulo: context.tr(
                      'Comprobantes de adelanto en revisión u observados',
                      'Deposit receipts under review or flagged',
                    ),
                    cantidad: adelantosPorRevisar,
                    alTocar: alAbrirCitasPendientes == null
                        ? null
                        : () {
                            Navigator.of(context).pop();
                            alAbrirCitasPendientes!();
                          },
                  ),
                  Divider(height: 1, color: paleta.colorBorde),
                  _FilaAlertaIntegridad(
                    clave: const Key('alertaIntegridad_cuentasBloqueadas'),
                    icono: Icons.person_off_outlined,
                    titulo: context.tr(
                      'Cuentas inactivas o bloqueadas',
                      'Inactive or blocked accounts',
                    ),
                    cantidad: cuentasBloqueadas,
                    alTocar: alAbrirCuentasBloqueadas == null
                        ? null
                        : () {
                            Navigator.of(context).pop();
                            alAbrirCuentasBloqueadas!();
                          },
                  ),
                  Divider(height: 1, color: paleta.colorBorde),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _EtiquetaMetricaCompacta(
                          texto: context.tr(
                            '$usuariosRegistrados usuarios',
                            '$usuariosRegistrados users',
                          ),
                        ),
                        _EtiquetaMetricaCompacta(
                          texto: context.tr(
                            '$profesionalesActivos especialistas activos',
                            '$profesionalesActivos active specialists',
                          ),
                        ),
                        _EtiquetaMetricaCompacta(
                          texto: context.tr(
                            '$citasFinalizadas citas finalizadas',
                            '$citasFinalizadas completed appts',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // 3. Respaldo rapido administrativo
            if (alExportarCitas != null || alExportarUsuarios != null) ...[
              _EncabezadoSeccionEstado(
                titulo: context.tr(
                  'Respaldo rápido administrativo',
                  'Quick administrative backup',
                ),
              ),
              const SizedBox(height: 8),
              _TarjetaContenedoraSeccion(
                key: const Key('seccionRespaldoRapidoAdmin'),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        context.tr(
                          'Descarga reportes operativos en CSV, Excel o PDF. Se excluyen notas clínicas y puedes activar seudonimización.',
                          'Download operational reports in CSV, Excel, or PDF. Clinical notes are excluded and pseudonymization is supported.',
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: paleta.colorTextoSecundario,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (alExportarCitas != null)
                            Expanded(
                              child: OutlinedButton.icon(
                                key: const Key(
                                  'botonRespaldoCitasEstadoPoliticas',
                                ),
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  alExportarCitas!();
                                },
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 44),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.calendar_month_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  context.tr('Exportar citas', 'Export appts'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          if (alExportarCitas != null &&
                              alExportarUsuarios != null)
                            const SizedBox(width: 10),
                          if (alExportarUsuarios != null)
                            Expanded(
                              child: OutlinedButton.icon(
                                key: const Key(
                                  'botonRespaldoUsuariosEstadoPoliticas',
                                ),
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  alExportarUsuarios!();
                                },
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 44),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.group_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  context.tr(
                                    'Exportar usuarios',
                                    'Export users',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ],

            // 4. Politicas y reglas vigentes del sistema (divulgacion progresiva)
            _EncabezadoSeccionEstado(
              titulo: context.tr(
                'Políticas y reglas vigentes',
                'Active policies & system rules',
              ),
            ),
            const SizedBox(height: 8),
            _TarjetaContenedoraSeccion(
              key: const Key('seccionPoliticasReglasAdmin'),
              child: Column(
                children: [
                  _AcordeonPoliticaSistema(
                    clave: const Key('politica_flujoCitas'),
                    icono: Icons.alt_route_rounded,
                    titulo: context.tr(
                      'Estados válidos de citas',
                      'Valid appointment states',
                    ),
                    contenido: context.tr(
                      '• Pendiente → Confirmada, Rechazada o Cancelada.\n'
                          '• Confirmada → Cancelada o Finalizada (cuando el profesional confirma atención).\n'
                          '• Rechazada, Cancelada y Finalizada son estados finales y conservan su trazabilidad.',
                      '• Pending → Confirmed, Declined, or Cancelled.\n'
                          '• Confirmed → Cancelled or Completed (once the specialist confirms care).\n'
                          '• Declined, Cancelled, and Completed are final auditable states.',
                    ),
                  ),
                  Divider(height: 1, color: paleta.colorBorde),
                  _AcordeonPoliticaSistema(
                    clave: const Key('politica_aprobacionCuentas'),
                    icono: Icons.admin_panel_settings_outlined,
                    titulo: context.tr(
                      'Aprobación profesional y control de roles',
                      'Specialist approval & role control',
                    ),
                    contenido: context.tr(
                      '• La aprobación profesional (Pendiente → Aprobado / Rechazado con motivo) es independiente de si la cuenta está activa.\n'
                          '• Reactivar una cuenta deshabilitada nunca aprueba automáticamente el perfil profesional.\n'
                          '• El sistema impide quedarse sin administradores activos y bloquea el cambio de rol propio.',
                      '• Specialist approval (Pending → Approved / Declined with reason) is separate from account activation.\n'
                          '• Reactivating a disabled account never auto-approves the specialist profile.\n'
                          '• Concurrency locks protect the last active administrator and prevent self-demotion.',
                    ),
                  ),
                  Divider(height: 1, color: paleta.colorBorde),
                  _AcordeonPoliticaSistema(
                    clave: const Key('politica_privacidadAuditoria'),
                    icono: Icons.gpp_good_outlined,
                    titulo: context.tr(
                      'Privacidad, auditoría e integridad de datos',
                      'Privacy, audit & data integrity',
                    ),
                    contenido: context.tr(
                      '• Cada aprobación, bloqueo, edición de especialidad o cambio de rol queda registrado en el Historial de acciones administrativas.\n'
                          '• El panel administrativo no expone notas clínicas privadas y exige motivo auditable en bloqueos o rechazos.\n'
                          '• Por seguridad e integridad referencial, el sistema no ejecuta depuraciones masivas automáticas sin marca explícita en servidor.',
                      '• Every approval, account suspension, specialty edit, or role update is recorded in the Admin action history.\n'
                          '• The admin dashboard never exposes private clinical notes and requires an auditable reason for blocks or rejections.\n'
                          '• For referential integrity, bulk automated purges are disabled unless explicitly flagged on the server.',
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
}

class _EncabezadoSeccionEstado extends StatelessWidget {
  const _EncabezadoSeccionEstado({required this.titulo});

  final String titulo;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        titulo,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: context.paleta.colorPrincipalOscuro,
        ),
      ),
    );
  }
}

class _TarjetaContenedoraSeccion extends StatelessWidget {
  const _TarjetaContenedoraSeccion({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Material(
      color: paleta.colorSuperficie,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: paleta.colorBorde),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _FilaEstadoServicio extends StatelessWidget {
  const _FilaEstadoServicio({
    required this.clave,
    required this.icono,
    required this.titulo,
    required this.detalle,
    required this.activo,
    required this.etiquetaEstado,
  });

  final Key clave;
  final IconData icono;
  final String titulo;
  final String detalle;
  final bool activo;
  final String etiquetaEstado;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final colorBadgeFondo = activo
        ? paleta.colorFondoExito
        : paleta.colorFondoAdvertencia;
    final colorBadgeTexto = activo
        ? paleta.colorExito
        : paleta.colorAdvertencia;
    final iconoEstado = activo
        ? Icons.check_circle_outline_rounded
        : Icons.info_outline_rounded;

    return Padding(
      key: clave,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: paleta.colorLavanda.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icono, size: 20, color: paleta.colorPrincipalOscuro),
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
                    fontWeight: FontWeight.w700,
                    color: paleta.colorTexto,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detalle,
                  style: TextStyle(
                    fontSize: 12.2,
                    height: 1.35,
                    color: paleta.colorTextoSecundario,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: colorBadgeFondo,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(iconoEstado, size: 13, color: colorBadgeTexto),
                const SizedBox(width: 4),
                Text(
                  etiquetaEstado,
                  style: TextStyle(
                    fontSize: 11.2,
                    fontWeight: FontWeight.w700,
                    color: colorBadgeTexto,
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

class _FilaAlertaIntegridad extends StatelessWidget {
  const _FilaAlertaIntegridad({
    required this.clave,
    required this.icono,
    required this.titulo,
    required this.cantidad,
    this.alTocar,
  });

  final Key clave;
  final IconData icono;
  final String titulo;
  final int cantidad;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final hayPendientes = cantidad > 0;
    final colorFondoBadge = hayPendientes
        ? paleta.colorFondoAdvertencia
        : paleta.colorFondoExito;
    final colorTextoBadge = hayPendientes
        ? paleta.colorAdvertencia
        : paleta.colorExito;

    return InkWell(
      key: clave,
      onTap: alTocar,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(icono, size: 20, color: paleta.colorPrincipalOscuro),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  titulo,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: paleta.colorTexto,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: colorFondoBadge,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  hayPendientes
                      ? '$cantidad'
                      : context.tr('Al día', 'All clear'),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: colorTextoBadge,
                  ),
                ),
              ),
              if (alTocar != null) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: paleta.colorTextoSecundario,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EtiquetaMetricaCompacta extends StatelessWidget {
  const _EtiquetaMetricaCompacta({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: paleta.colorFondo,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: paleta.colorTextoSecundario,
        ),
      ),
    );
  }
}

class _AcordeonPoliticaSistema extends StatelessWidget {
  const _AcordeonPoliticaSistema({
    required this.clave,
    required this.icono,
    required this.titulo,
    required this.contenido,
  });

  final Key clave;
  final IconData icono;
  final String titulo;
  final String contenido;

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: clave,
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        leading: Icon(icono, size: 20, color: paleta.colorPrincipalOscuro),
        title: Text(
          titulo,
          style: TextStyle(
            fontSize: 13.8,
            fontWeight: FontWeight.w700,
            color: paleta.colorTexto,
          ),
        ),
        iconColor: paleta.colorPrincipalOscuro,
        collapsedIconColor: paleta.colorTextoSecundario,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              contenido,
              style: TextStyle(
                fontSize: 12.8,
                height: 1.45,
                color: paleta.colorTextoSecundario,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
