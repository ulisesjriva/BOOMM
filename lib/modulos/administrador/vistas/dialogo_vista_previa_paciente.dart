import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/nucleo/componentes/mapa_geoapify.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Diálogo para previsualizar cómo se ve el perfil del profesional desde la vista de paciente.
class DialogoVistaPreviaPaciente extends StatefulWidget {
  final ProfesionalAdministracion profesional;
  final ControladorAdministracion controlador;
  final ServicioAdministracion servicio;

  const DialogoVistaPreviaPaciente({
    super.key,
    required this.profesional,
    required this.controlador,
    required this.servicio,
  });

  static Future<void> mostrar(
    BuildContext context, {
    required ProfesionalAdministracion profesional,
    required ControladorAdministracion controlador,
    required ServicioAdministracion servicio,
  }) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => DialogoVistaPreviaPaciente(
        profesional: profesional,
        controlador: controlador,
        servicio: servicio,
      ),
    );
  }

  @override
  State<DialogoVistaPreviaPaciente> createState() =>
      _DialogoVistaPreviaPacienteState();
}

class _DialogoVistaPreviaPacienteState
    extends State<DialogoVistaPreviaPaciente> {
  VistaPreviaProfesionalAdmin? _vistaPrevia;
  Profesional? _perfilPublico;
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarPerfilPublico();
  }

  Future<void> _cargarPerfilPublico() async {
    if (mounted) {
      setState(() {
        _cargando = true;
        _error = null;
      });
    }
    try {
      final vistaPrevia = await widget.servicio.obtenerVistaPreviaProfesional(
        widget.profesional.idUsuario,
      );
      if (!mounted) return;
      setState(() {
        _vistaPrevia = vistaPrevia;
        _perfilPublico = vistaPrevia.aProfesionalPublico();
        _cargando = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _error = ServicioAdministracion.explicarError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tamano = MediaQuery.sizeOf(context);
    final maxAncho = (tamano.width - 24).clamp(280.0, 480.0);
    final maxAlto = (tamano.height * 0.85).clamp(320.0, 680.0);

    return Dialog(
      backgroundColor: context.paleta.colorSuperficie,
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxAncho, maxHeight: maxAlto),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.visibility_outlined,
                      color: context.paleta.colorPrincipal,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Vista previa: Perfil público',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: context.paleta.colorTexto,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: context.paleta.colorFondoExito,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Paciente',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: context.paleta.colorExito,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: context.paleta.colorBorde),
              Flexible(
                child: _cargando
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(28),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    : _error != null
                    ? SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              size: 48,
                              color: context.paleta.colorError,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: context.paleta.colorError,
                              ),
                            ),
                            const SizedBox(height: 14),
                            OutlinedButton.icon(
                              key: const Key('botonReintentarVistaPrevia'),
                              onPressed: _cargarPerfilPublico,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Reintentar'),
                            ),
                          ],
                        ),
                      )
                    : _perfilPublico == null
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text('Perfil no disponible'),
                        ),
                      )
                    : _buildPerfilPublico(_perfilPublico!),
              ),
              Divider(height: 1, color: context.paleta.colorBorde),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const Key('botonCerrarVistaPrevia'),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cerrar'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _construirEstadoVisibilidad(BuildContext context) {
    final vista = _vistaPrevia;
    final aprobacion = (vista?.aprobacion ?? widget.profesional.aprobacion)
        .trim()
        .toLowerCase();
    final activa = vista?.cuentaActiva ?? widget.profesional.cuentaActiva;

    final Color color;
    final IconData icono;
    final String texto;

    if (!activa) {
      color = context.paleta.colorError;
      icono = Icons.block_rounded;
      texto = 'Cuenta inactiva — No visible para pacientes';
    } else if (aprobacion == 'pendiente') {
      color = context.paleta.colorAdvertencia;
      icono = Icons.hourglass_top_rounded;
      texto = 'Pendiente de aprobación — No visible aún para pacientes';
    } else if (aprobacion == 'rechazado') {
      color = context.paleta.colorError;
      icono = Icons.cancel_outlined;
      texto = 'Solicitud rechazada — No visible para pacientes';
    } else {
      color = context.paleta.colorExito;
      icono = Icons.verified_rounded;
      texto = 'Profesional verificado';
    }

    return Row(
      children: [
        Icon(icono, size: 16, color: color),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            texto,
            style: TextStyle(
              fontSize: 12.5,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPerfilPublico(Profesional prof) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- CABECERA CON FOTO Y NOMBRE ---
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.paleta.colorLavanda.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.paleta.colorBorde),
            ),
            child: Row(
              children: [
                // Avatar
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: context.paleta.colorBorde,
                      width: 2,
                    ),
                  ),
                  child: ClipOval(
                    child: prof.fotoUrl != null && prof.fotoUrl!.isNotEmpty
                        ? Image.network(
                            prof.fotoUrl!,
                            width: 72,
                            height: 72,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                _avatarPlaceholder(prof.nombre),
                          )
                        : _avatarPlaceholder(prof.nombre),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        prof.nombre,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: context.paleta.colorTexto,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _construirEstadoVisibilidad(context),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // --- ESPECIALIDAD Y MODALIDAD ---
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(
                icono: Icons.menu_book_outlined,
                etiqueta: prof.especialidad,
                color: context.paleta.colorPrincipal,
              ),
              _InfoChip(
                icono: prof.modalidad == 'Virtual'
                    ? Icons.videocam_outlined
                    : prof.modalidad == 'Híbrido'
                    ? Icons.devices_outlined
                    : Icons.location_on_outlined,
                etiqueta: prof.modalidad,
                color: context.paleta.colorSecundario,
              ),
            ],
          ),

          const SizedBox(height: 16),

          // --- UBICACIÓN Y MAPA ---
          if (prof.direccionConsultorio.isNotEmpty) ...[
            _buildSeccionTitulo(
              'Ubicación del consultorio',
              Icons.location_on_outlined,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.paleta.colorFondo,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.paleta.colorBorde),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.home_outlined,
                    color: context.paleta.colorPrincipal,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      prof.direccionConsultorio,
                      style: const TextStyle(fontSize: 13.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (prof.tieneCoordenadasValidas)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 180,
                  child: MapaGeoapify(
                    centro: LatLng(prof.latitud, prof.longitud),
                    marcadores: [
                      Marker(
                        point: LatLng(prof.latitud, prof.longitud),
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.location_on_rounded,
                          color: context.paleta.colorError,
                          size: 36,
                        ),
                      ),
                    ],
                    altura: 180,
                  ),
                ),
              ),
            const SizedBox(height: 16),
          ],

          // --- DESCRIPCIÓN ---
          if (prof.descripcion.isNotEmpty) ...[
            _buildSeccionTitulo('Sobre mí', Icons.description_outlined),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.paleta.colorFondo,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.paleta.colorBorde),
              ),
              child: Text(
                prof.descripcion,
                style: TextStyle(
                  fontSize: 14,
                  color: context.paleta.colorTexto,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // --- EXPERIENCIA Y SERVICIOS ---
          if ((prof.aniosExperiencia != null && prof.aniosExperiencia! > 0) ||
              prof.servicios.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (prof.aniosExperiencia != null && prof.aniosExperiencia! > 0)
                  _InfoChip(
                    icono: Icons.work_history_outlined,
                    etiqueta: '${prof.aniosExperiencia} años de experiencia',
                    color: context.paleta.colorAdvertencia,
                  ),
                if (prof.servicios.isNotEmpty)
                  _InfoChip(
                    icono: Icons.medical_services_outlined,
                    etiqueta: 'Servicios: ${prof.servicios}',
                    color: context.paleta.colorInformacion,
                  ),
              ],
            ),
            const SizedBox(height: 16),
          ],

          // --- ACCION DEMOSTRATIVA DE CITA ---
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.paleta.colorLavanda,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: context.paleta.colorPrincipal.withValues(alpha: 0.5),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  'Acción disponible para el paciente',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: context.paleta.colorTextoSecundario,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.calendar_month_outlined,
                      size: 18,
                      color: context.paleta.colorPrincipal,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Solicitar cita',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: context.paleta.colorPrincipal,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Nota informativa
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.paleta.colorFondoInformacion.withValues(
                alpha: 0.3,
              ),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: context.paleta.colorInformacion.withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: context.paleta.colorInformacion,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Esta es una simulación de cómo ve el paciente el perfil. '
                    'Los datos mostrados dependen del estado de aprobación y activación del profesional.',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.paleta.colorTextoSecundario,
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

  Widget _avatarPlaceholder(String nombre) {
    final partes = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    String iniciales = 'U';
    if (partes.isNotEmpty) {
      if (partes.length == 1) {
        iniciales = partes[0][0].toUpperCase();
      } else {
        iniciales = '${partes[0][0]}${partes[1][0]}'.toUpperCase();
      }
    }
    return Container(
      color: context.paleta.colorLavanda,
      alignment: Alignment.center,
      child: Text(
        iniciales,
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: context.paleta.colorPrincipalOscuro,
        ),
      ),
    );
  }

  Widget _buildSeccionTitulo(String titulo, IconData icono) {
    return Row(
      children: [
        Icon(icono, size: 18, color: context.paleta.colorPrincipal),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            titulo,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: context.paleta.colorTexto,
            ),
          ),
        ),
      ],
    );
  }
}

/// Chip informativo reutilizable
class _InfoChip extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final Color color;

  const _InfoChip({
    required this.icono,
    required this.etiqueta,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icono, size: 16, color: color),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              etiqueta,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
