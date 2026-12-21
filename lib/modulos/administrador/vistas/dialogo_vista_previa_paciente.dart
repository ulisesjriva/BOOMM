import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/modulos/paciente/componentes/resumen_calificacion_profesional.dart';
import 'package:boom/modulos/paciente/servicios/servicio_calificaciones_paciente.dart';
import 'package:boom/nucleo/componentes/mapa_geoapify.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Diálogo para previsualizar cómo se ve el perfil del profesional desde la vista de paciente.
class DialogoVistaPreviaPaciente extends StatefulWidget {
  final ProfesionalAdministracion profesional;
  final ControladorAdministracion controlador;
  final ServicioAdministracion servicio;
  final ResumenCalificacionProfesionalDto? resumenCalificacion;
  final bool errorCargaCalificaciones;

  const DialogoVistaPreviaPaciente({
    super.key,
    required this.profesional,
    required this.controlador,
    required this.servicio,
    this.resumenCalificacion,
    this.errorCargaCalificaciones = false,
  });

  static Future<void> mostrar(
    BuildContext context, {
    required ProfesionalAdministracion profesional,
    required ControladorAdministracion controlador,
    required ServicioAdministracion servicio,
    ResumenCalificacionProfesionalDto? resumenCalificacion,
    bool errorCargaCalificaciones = false,
  }) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => DialogoVistaPreviaPaciente(
        profesional: profesional,
        controlador: controlador,
        servicio: servicio,
        resumenCalificacion: resumenCalificacion,
        errorCargaCalificaciones: errorCargaCalificaciones,
      ),
    );
  }

  @override
  State<DialogoVistaPreviaPaciente> createState() =>
      _DialogoVistaPreviaPacienteState();
}

class _DialogoVistaPreviaPacienteState
    extends State<DialogoVistaPreviaPaciente> {
  Profesional? _perfilPublico;
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarPerfilPublico();
  }

  Future<void> _cargarPerfilPublico() async {
    try {
      // Usar la RPC del directorio completo para obtener el perfil público
      final respuesta = await widget.servicio.listarProfesionales(
        estado: 'aprobado',
      );
      if (!mounted) return;

      // Buscar el profesional específico por ID
      final encontrado = respuesta.firstWhere(
        (p) => p.idUsuario == widget.profesional.idUsuario,
        orElse: () => throw StateError('No encontrado en directorio público'),
      );

      // Convertir a modelo Profesional (vista pública) usando calificaciones reales (nunca 5.0 simulado)
      final califReal = widget.resumenCalificacion;
      final mapa = {
        'id': widget.profesional.idUsuario,
        'id_profesional':
            widget.profesional.idProfesional ?? widget.profesional.idUsuario,
        'nombre': widget.profesional.nombre,
        'apellido': widget.profesional.apellido,
        'especialidad': encontrado.especialidad,
        'descripcion': encontrado.descripcion,
        'anios_experiencia': encontrado.aniosExperiencia,
        'foto_url': encontrado.fotoUrl,
        'modalidad': encontrado.modalidad,
        'direccion_consultorio': encontrado.direccionConsultorio,
        'latitud': 0.0,
        'longitud': 0.0,
        'disponibilidad_texto': TraduccionesPsicobloom.tr(
          'Disponible para citas',
          'Available for appointments',
        ),
        'distancia_texto': TraduccionesPsicobloom.tr(
          'Ubicación disponible',
          'Location available',
        ),
        'calificacion': califReal?.promedioCalificacion,
        'cantidad_calificaciones': califReal?.cantidadCalificaciones ?? 0,
        'esta_disponible': true,
        'es_destacado': false,
      };

      setState(() {
        _perfilPublico = Profesional.desdeMapa(mapa);
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _error = TraduccionesPsicobloom.tr(
          'No se pudo cargar la vista previa: el profesional puede no estar aprobado/activo.',
          'Could not load preview: the specialist may not be approved/active.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.paleta.colorSuperficie,
      title: Row(
        children: [
          Icon(Icons.visibility_outlined, color: context.paleta.colorPrincipal),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.tr(
                'Vista previa: Perfil público',
                'Preview: Public profile',
              ),
              style: const TextStyle(fontSize: 17),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: context.paleta.colorFondoExito,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              context.tr('Paciente', 'Patient'),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: context.paleta.colorExito,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        height: 550,
        child: _cargando
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: Padding(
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
                        style: TextStyle(color: context.paleta.colorError),
                      ),
                    ],
                  ),
                ),
              )
            : _perfilPublico == null
            ? Center(
                child: Text(
                  context.tr('Perfil no disponible', 'Profile unavailable'),
                ),
              )
            : _buildPerfilPublico(_perfilPublico!),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.tr('Cerrar', 'Close')),
        ),
      ],
    );
  }

  Widget _buildPerfilPublico(Profesional prof) {
    return SingleChildScrollView(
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
                      Row(
                        children: [
                          Icon(
                            Icons.verified_rounded,
                            size: 16,
                            color: context.paleta.colorExito,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              context.tr(
                                'Profesional verificado',
                                'Verified specialist',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: context.paleta.colorExito,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ResumenCalificacionProfesional(
                        key: const Key('calificacionVistaPreviaAdmin'),
                        promedio: prof.calificacion,
                        cantidad: prof.cantidadCalificaciones,
                        errorCarga: widget.errorCargaCalificaciones,
                        compacto: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // --- ESPECIALIDAD Y MODALIDAD ---
          Row(
            children: [
              Expanded(
                child: _InfoChip(
                  icono: Icons.menu_book_outlined,
                  etiqueta: prof.especialidad,
                  color: context.paleta.colorPrincipal,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _InfoChip(
                  icono: prof.modalidad == 'Virtual'
                      ? Icons.videocam_outlined
                      : prof.modalidad == 'Híbrida' ||
                            prof.modalidad == 'Híbrido'
                      ? Icons.devices_outlined
                      : Icons.location_on_outlined,
                  etiqueta: TraduccionesPsicobloom.etiquetaModalidad(
                    prof.modalidad,
                  ),
                  color: context.paleta.colorSecundario,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // --- UBICACIÓN Y MAPA ---
          if (prof.direccionConsultorio.isNotEmpty) ...[
            _buildSeccionTitulo(
              context.tr('Ubicación del consultorio', 'Office location'),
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
            _buildSeccionTitulo(
              context.tr('Sobre mí', 'About me'),
              Icons.description_outlined,
            ),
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
          Row(
            children: [
              if (prof.aniosExperiencia != null && prof.aniosExperiencia! > 0)
                Expanded(
                  child: _InfoChip(
                    icono: Icons.work_history_outlined,
                    etiqueta: context.tr(
                      '${prof.aniosExperiencia} años de experiencia',
                      '${prof.aniosExperiencia} years of experience',
                    ),
                    color: context.paleta.colorAdvertencia,
                  ),
                ),
              if (prof.servicios.isNotEmpty)
                Expanded(
                  child: _InfoChip(
                    icono: Icons.medical_services_outlined,
                    etiqueta: context.tr(
                      'Servicios: ${prof.servicios}',
                      'Services: ${prof.servicios}',
                    ),
                    color: context.paleta.colorInformacion,
                  ),
                ),
            ],
          ),

          const SizedBox(height: 16),

          // --- BOTÓN SIMULADO DE CITA ---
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.calendar_month_outlined,
                  color: context.paleta.colorPrincipal,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    context.tr(
                      'El paciente vería: "Solicitar cita"',
                      'Patient sees: "Request appointment"',
                    ),
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: context.paleta.colorPrincipal,
                    ),
                  ),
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
                    context.tr(
                      'Esta es una vista previa de cómo ve el paciente el perfil. '
                          'Los datos y calificaciones mostrados provienen del servidor.',
                      'This is a preview of how patients see this profile. '
                          'Displayed details and ratings come directly from the server.',
                    ),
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
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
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
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icono, size: 16, color: color),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              etiqueta,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
