import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import 'package:boom/modelos/especialidad.dart';
import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/administrador/vistas/selector_ubicacion_mapa.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Diálogo para editar TODOS los campos de un profesional desde administración.
/// Se abre desde la pestaña "Profesionales" al tocar el botón "Editar".
class DialogoEditarProfesional extends StatefulWidget {
  final ProfesionalAdministracion profesional;
  final List<Especialidad> especialidadesDisponibles;
  final ControladorAdministracion controlador;

  const DialogoEditarProfesional({
    super.key,
    required this.profesional,
    required this.especialidadesDisponibles,
    required this.controlador,
  });

  @override
  State<DialogoEditarProfesional> createState() =>
      _DialogoEditarProfesionalState();
}

class _DialogoEditarProfesionalState extends State<DialogoEditarProfesional> {
  late final TextEditingController _ctrlNombre;
  late final TextEditingController _ctrlApellido;
  late final TextEditingController _ctrlNumeroRegistro;
  late final TextEditingController _ctrlDescripcion;
  late final TextEditingController _ctrlAnosExperiencia;
  late final TextEditingController _ctrlTelefono;
  late final TextEditingController _ctrlDireccion;

  String? _especialidadSeleccionadaId;
  List<String> _especialidadesSeleccionadasIds = [];
  String? _modalidadSeleccionada;
  bool _usarMultiplesEspecialidades = false;

  // Foto
  Uint8List? _fotoBytes;
  String? _fotoUrlActual;

  // Ubicación (mapa)
  double? _latitudSeleccionada;
  double? _longitudSeleccionada;
  String? _direccionSeleccionada;

  String? _errorLocal;
  bool _guardando = false;
  bool _subiendoFoto = false;
  bool _cargandoMapa = false;

  @override
  void initState() {
    super.initState();
    _ctrlNombre = TextEditingController(text: widget.profesional.nombre);
    _ctrlApellido = TextEditingController(text: widget.profesional.apellido);
    _ctrlNumeroRegistro = TextEditingController(
      text: widget.profesional.numeroRegistro ?? '',
    );
    _ctrlDescripcion = TextEditingController(
      text: widget.profesional.descripcion ?? '',
    );
    _ctrlAnosExperiencia = TextEditingController(
      text: widget.profesional.aniosExperiencia?.toString() ?? '',
    );
    _ctrlTelefono = TextEditingController(
      text: widget.profesional.telefonoContacto ?? '',
    );
    _ctrlDireccion = TextEditingController(
      text: widget.profesional.direccionConsultorio ?? '',
    );

    _fotoUrlActual = widget.profesional.fotoUrl;

    // Inicializar ubicación si existe
    _inicializarUbicacion();

    // Inicializar especialidad/es actual(es)
    _inicializarEspecialidades();
    _modalidadSeleccionada = widget.profesional.modalidad == 'Híbrido'
        ? 'Híbrida'
        : widget.profesional.modalidad;
  }

  void _inicializarUbicacion() {
    // Si el profesional ya tiene dirección, intentar geocodificarla
    // Por ahora solo guardamos la dirección textual
    _direccionSeleccionada = widget.profesional.direccionConsultorio;
  }

  void _inicializarEspecialidades() {
    final especialidadActual = widget.profesional.especialidad.trim();
    if (especialidadActual.isEmpty ||
        especialidadActual == 'Psicología General') {
      _usarMultiplesEspecialidades = false;
      return;
    }

    // Buscar coincidencias en la lista disponible
    final coincidencias = widget.especialidadesDisponibles
        .where(
          (e) =>
              e.nombre.trim().toLowerCase() == especialidadActual.toLowerCase(),
        )
        .toList();

    if (coincidencias.length == 1) {
      _especialidadSeleccionadaId = coincidencias.first.id;
      _usarMultiplesEspecialidades = false;
    } else if (coincidencias.length > 1) {
      _especialidadesSeleccionadasIds = coincidencias.map((e) => e.id).toList();
      _usarMultiplesEspecialidades = true;
    } else {
      _usarMultiplesEspecialidades = false;
    }
  }

  @override
  void dispose() {
    _ctrlNombre.dispose();
    _ctrlApellido.dispose();
    _ctrlNumeroRegistro.dispose();
    _ctrlDescripcion.dispose();
    _ctrlAnosExperiencia.dispose();
    _ctrlTelefono.dispose();
    _ctrlDireccion.dispose();
    super.dispose();
  }

  Future<void> _seleccionarFoto() async {
    try {
      final picker = ImagePicker();
      final archivo = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (archivo == null) return;

      final bytes = await archivo.readAsBytes();
      if (bytes.isEmpty) {
        throw Exception('El archivo está vacío');
      }
      if (bytes.lengthInBytes > 5 * 1024 * 1024) {
        throw Exception('La imagen supera 5 MB');
      }

      // Validar formato
      final esJpg =
          bytes.length >= 3 &&
          bytes[0] == 0xFF &&
          bytes[1] == 0xD8 &&
          bytes[2] == 0xFF;
      final esPng =
          bytes.length >= 8 &&
          bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4E &&
          bytes[3] == 0x47 &&
          bytes[4] == 0x0D &&
          bytes[5] == 0x0A &&
          bytes[6] == 0x1A &&
          bytes[7] == 0x0A;

      if (!esJpg && !esPng) {
        throw Exception('Solo se permiten JPG o PNG');
      }

      setState(() {
        _fotoBytes = bytes;
        _fotoUrlActual = null; // Mostrar preview local
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al seleccionar foto: $e'),
          backgroundColor: context.paleta.colorError,
        ),
      );
    }
  }

  Future<void> _subirFoto() async {
    if (_fotoBytes == null) return;
    if (_subiendoFoto) return;

    setState(() => _subiendoFoto = true);

    try {
      final url = await widget.controlador.subirFotoProfesionalAdmin(
        usuarioIdObjetivo: widget.profesional.idUsuario,
        bytesImagen: _fotoBytes!,
      );
      if (!mounted) return;

      if (url != null) {
        setState(() {
          _fotoUrlActual = url;
          _fotoBytes = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.tr(
                'Foto subida correctamente',
                'Photo uploaded successfully',
              ),
            ),
            backgroundColor: context.paleta.colorExito,
          ),
        );
      } else {
        setState(() {
          _errorLocal =
              widget.controlador.mensajeError ??
              'No se pudo subir la fotografía.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al subir foto: $e'),
          backgroundColor: context.paleta.colorError,
        ),
      );
    } finally {
      if (mounted) setState(() => _subiendoFoto = false);
    }
  }

  Future<void> _abrirSelectorMapa() async {
    if (_cargandoMapa) return;
    setState(() => _cargandoMapa = true);

    try {
      final resultado = await SelectorUbicacionMapa.mostrar(
        context,
        ubicacionInicial:
            (_latitudSeleccionada != null && _longitudSeleccionada != null)
            ? LatLng(_latitudSeleccionada!, _longitudSeleccionada!)
            : null,
        direccionInicial: _direccionSeleccionada,
      );

      if (resultado != null && mounted) {
        setState(() {
          _latitudSeleccionada = resultado.coordenadas.latitude;
          _longitudSeleccionada = resultado.coordenadas.longitude;
          _direccionSeleccionada = resultado.direccion ?? _ctrlDireccion.text;
          _ctrlDireccion.text = _direccionSeleccionada ?? '';
        });
      }
    } finally {
      if (mounted) setState(() => _cargandoMapa = false);
    }
  }

  Future<void> _guardar() async {
    // Validaciones
    if (_ctrlNombre.text.trim().length < 2 ||
        _ctrlApellido.text.trim().length < 2) {
      setState(
        () =>
            _errorLocal = 'Nombre y apellido requieren al menos 2 caracteres.',
      );
      return;
    }

    final anosExp = _ctrlAnosExperiencia.text.trim();
    if (anosExp.isNotEmpty) {
      final valor = int.tryParse(anosExp);
      if (valor == null || valor < 0 || valor > 80) {
        setState(() => _errorLocal = 'Años de experiencia inválidos (0-80).');
        return;
      }
    }

    // Validar que si hay foto pendiente, se suba primero
    if (_fotoBytes != null && !_subiendoFoto) {
      setState(() => _errorLocal = 'Sube la fotografía antes de guardar.');
      return;
    }

    setState(() {
      _errorLocal = null;
      _guardando = true;
    });

    try {
      // Si hay foto nueva subida, usar su URL; si no, mantener la actual
      final fotoUrlFinal = _fotoUrlActual;

      final ok = await widget.controlador.editarProfesionalCompleto(
        usuarioId: widget.profesional.idUsuario,
        nombre: _ctrlNombre.text.trim(),
        apellido: _ctrlApellido.text.trim(),
        especialidadId: _usarMultiplesEspecialidades
            ? null
            : _especialidadSeleccionadaId,
        especialidadesIds: _usarMultiplesEspecialidades
            ? _especialidadesSeleccionadasIds
            : null,
        numeroRegistro: _ctrlNumeroRegistro.text.trim().isEmpty
            ? null
            : _ctrlNumeroRegistro.text.trim(),
        descripcion: _ctrlDescripcion.text.trim().isEmpty
            ? null
            : _ctrlDescripcion.text.trim(),
        aniosExperiencia: anosExp.isEmpty ? null : int.parse(anosExp),
        telefonoContacto: _ctrlTelefono.text.trim().isEmpty
            ? null
            : _ctrlTelefono.text.trim(),
        modalidad: _modalidadSeleccionada == 'Híbrido'
            ? 'Híbrida'
            : _modalidadSeleccionada,
        direccionConsultorio: _ctrlDireccion.text.trim().isEmpty
            ? null
            : _ctrlDireccion.text.trim(),
        fotoUrl: fotoUrlFinal,
      );

      if (!mounted) return;

      // Si hay coordenadas nuevas, actualizar ubicación por separado
      var okFinal = ok;
      if (ok && _latitudSeleccionada != null && _longitudSeleccionada != null) {
        okFinal = await widget.controlador.actualizarUbicacionProfesional(
          usuarioId: widget.profesional.idUsuario,
          direccionConsultorio: _ctrlDireccion.text.trim().isEmpty
              ? null
              : _ctrlDireccion.text.trim(),
          latitud: _latitudSeleccionada,
          longitud: _longitudSeleccionada,
        );
      }

      if (!mounted) return;
      if (okFinal) {
        // Mostrar confirmación de guardado exitoso
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: context.paleta.colorSuperficie,
            title: Row(
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  color: context.paleta.colorExito,
                  size: 28,
                ),
                const SizedBox(width: 10),
                Text(ctx.tr('Cambios guardados', 'Changes saved')),
              ],
            ),
            content: Text(
              ctx.tr(
                'Los datos del profesional "${widget.profesional.nombre} ${widget.profesional.apellido}" '
                    'se han actualizado correctamente.',
                'The profile of "${widget.profesional.nombre} ${widget.profesional.apellido}" '
                    'has been updated successfully.',
              ),
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.paleta.colorPrincipal,
                  foregroundColor: Colors.white,
                ),
                child: Text(ctx.tr('Entendido', 'Got it')),
              ),
            ],
          ),
        );
        if (!mounted) return;
        Navigator.pop(context, true);
      } else {
        setState(() {
          _guardando = false;
          _errorLocal = widget.controlador.mensajeError;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _errorLocal = 'Error inesperado: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final especialidadesActivas = widget.especialidadesDisponibles
        .where((e) => e.activa)
        .toList();

    return AlertDialog(
      backgroundColor: context.paleta.colorSuperficie,
      title: Text(
        context.tr(
          'Editar profesional: ${widget.profesional.nombreCompleto}',
          'Edit specialist: ${widget.profesional.nombreCompleto}',
        ),
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Form(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // --- SECCIÓN: DATOS PERSONALES ---
                _buildSeccionTitulo(
                  context.tr('Datos personales', 'Personal details'),
                  Icons.person_outline_rounded,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _ctrlNombre,
                        decoration: InputDecoration(
                          labelText: context.tr('Nombre *', 'First name *'),
                          border: const OutlineInputBorder(),
                        ),
                        textCapitalization: TextCapitalization.words,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _ctrlApellido,
                        decoration: InputDecoration(
                          labelText: context.tr('Apellido *', 'Last name *'),
                          border: const OutlineInputBorder(),
                        ),
                        textCapitalization: TextCapitalization.words,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // --- SECCIÓN: ESPECIALIDADES ---
                _buildSeccionTitulo(
                  context.tr('Especialidad(es)', 'Specialty(ies)'),
                  Icons.menu_book_outlined,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Checkbox(
                      value: _usarMultiplesEspecialidades,
                      onChanged: (valor) => setState(
                        () => _usarMultiplesEspecialidades = valor ?? false,
                      ),
                    ),
                    Text(
                      context.tr(
                        'Múltiples especialidades',
                        'Multiple specialties',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (!_usarMultiplesEspecialidades)
                  DropdownButtonFormField<String>(
                    initialValue:
                        _especialidadSeleccionadaId?.isNotEmpty == true
                        ? _especialidadSeleccionadaId
                        : null,
                    decoration: InputDecoration(
                      labelText: context.tr(
                        'Especialidad principal',
                        'Primary specialty',
                      ),
                      border: const OutlineInputBorder(),
                    ),
                    items: [
                      DropdownMenuItem<String>(
                        value: '',
                        child: Text(
                          context.tr('— Seleccionar —', '— Select —'),
                        ),
                      ),
                      ...especialidadesActivas.map(
                        (e) => DropdownMenuItem<String>(
                          value: e.id,
                          child: Text(e.nombre),
                        ),
                      ),
                    ],
                    onChanged: (valor) => setState(
                      () => _especialidadSeleccionadaId =
                          valor?.isNotEmpty == true ? valor : null,
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: especialidadesActivas.map((esp) {
                      final seleccionada = _especialidadesSeleccionadasIds
                          .contains(esp.id);
                      return FilterChip(
                        label: Text(esp.nombre),
                        selected: seleccionada,
                        onSelected: (sel) {
                          setState(() {
                            if (sel) {
                              _especialidadesSeleccionadasIds.add(esp.id);
                            } else {
                              _especialidadesSeleccionadasIds.remove(esp.id);
                            }
                          });
                        },
                        selectedColor: context.paleta.colorLavanda,
                        checkmarkColor: context.paleta.colorPrincipal,
                      );
                    }).toList(),
                  ),
                if (_usarMultiplesEspecialidades &&
                    _especialidadesSeleccionadasIds.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Selecciona al menos una especialidad',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.paleta.colorError,
                      ),
                    ),
                  ),
                const SizedBox(height: 16),

                // --- SECCIÓN: INFORMACIÓN PROFESIONAL ---
                _buildSeccionTitulo(
                  context.tr(
                    'Información profesional',
                    'Professional information',
                  ),
                  Icons.work_outline_rounded,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _ctrlNumeroRegistro,
                  decoration: InputDecoration(
                    labelText: context.tr(
                      'Número de registro profesional',
                      'Professional license number',
                    ),
                    border: const OutlineInputBorder(),
                    hintText: context.tr('Ej: PSI-12345', 'E.g. PSI-12345'),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _ctrlAnosExperiencia,
                  decoration: InputDecoration(
                    labelText: context.tr(
                      'Años de experiencia',
                      'Years of experience',
                    ),
                    border: const OutlineInputBorder(),
                    hintText: context.tr('Ej: 10', 'E.g. 10'),
                  ),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _modalidadSeleccionada,
                  decoration: InputDecoration(
                    labelText: context.tr(
                      'Modalidad de atención',
                      'Care modality',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'Presencial',
                      child: Text(context.tr('Presencial', 'In-person')),
                    ),
                    DropdownMenuItem(
                      value: 'Virtual',
                      child: Text(context.tr('Virtual', 'Online')),
                    ),
                    DropdownMenuItem(
                      value: 'Híbrida',
                      child: Text(context.tr('Híbrida', 'Hybrid')),
                    ),
                  ],
                  onChanged: (valor) =>
                      setState(() => _modalidadSeleccionada = valor),
                ),
                const SizedBox(height: 16),

                // --- SECCIÓN: CONTACTO Y UBICACIÓN ---
                _buildSeccionTitulo(
                  context.tr('Contacto y ubicación', 'Contact & location'),
                  Icons.contact_mail_outlined,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _ctrlTelefono,
                  decoration: InputDecoration(
                    labelText: context.tr(
                      'Teléfono de contacto',
                      'Contact phone',
                    ),
                    border: const OutlineInputBorder(),
                    hintText: context.tr(
                      'Ej: +593 99 123 4567',
                      'E.g. +593 99 123 4567',
                    ),
                  ),
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 12),
                // Selector de mapa para dirección + coordenadas
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _ctrlDireccion,
                            decoration: InputDecoration(
                              labelText: context.tr(
                                'Dirección del consultorio',
                                'Office address',
                              ),
                              border: const OutlineInputBorder(),
                              hintText: context.tr(
                                'Calle, número, ciudad',
                                'Street, number, city',
                              ),
                            ),
                            maxLines: 2,
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: _cargandoMapa ? null : _abrirSelectorMapa,
                          icon: _cargandoMapa
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.map_outlined, size: 24),
                          tooltip: context.tr(
                            'Seleccionar en mapa',
                            'Pick on map',
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: context.paleta.colorLavanda,
                            foregroundColor: context.paleta.colorPrincipal,
                          ),
                        ),
                      ],
                    ),
                    if (_latitudSeleccionada != null &&
                        _longitudSeleccionada != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: context.paleta.colorMenta.withValues(
                              alpha: 0.3,
                            ),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: context.paleta.colorSecundario,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.gps_fixed,
                                size: 16,
                                color: context.paleta.colorSecundario,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Coordenadas: ${_latitudSeleccionada!.toStringAsFixed(6)}, ${_longitudSeleccionada!.toStringAsFixed(6)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.paleta.colorTexto,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                // --- SECCIÓN: FOTO DE PERFIL ---
                _buildSeccionTitulo(
                  context.tr('Foto de perfil', 'Profile photo'),
                  Icons.image_outlined,
                ),
                const SizedBox(height: 8),
                _buildSelectorFoto(),
                const SizedBox(height: 16),

                // --- SECCIÓN: DESCRIPCIÓN ---
                _buildSeccionTitulo(
                  context.tr('Descripción / Biografía', 'Bio / Description'),
                  Icons.description_outlined,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _ctrlDescripcion,
                  decoration: InputDecoration(
                    labelText: context.tr(
                      'Descripción profesional',
                      'Professional bio',
                    ),
                    border: const OutlineInputBorder(),
                    hintText: context.tr(
                      'Breve descripción de su experiencia, enfoque, etc.',
                      'Brief overview of experience, clinical approach, etc.',
                    ),
                  ),
                  maxLines: 3,
                ),

                // --- ERROR ---
                if (_errorLocal != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.paleta.colorFondoError,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          color: context.paleta.colorError,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorLocal!,
                            style: TextStyle(color: context.paleta.colorError),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.pop(context, false),
          child: Text(context.tr('Cancelar', 'Cancel')),
        ),
        ElevatedButton(
          onPressed: _guardando ? null : _guardar,
          style: ElevatedButton.styleFrom(minimumSize: const Size(120, 42)),
          child: _guardando
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(context.tr('Guardar cambios', 'Save changes')),
        ),
      ],
    );
  }

  Widget _buildSelectorFoto() {
    final tieneFotoLocal = _fotoBytes != null;
    final tieneFotoUrl = _fotoUrlActual != null && _fotoUrlActual!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Preview de la foto
        if (tieneFotoLocal || tieneFotoUrl)
          Container(
            width: double.infinity,
            height: 180,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.paleta.colorBorde),
              color: context.paleta.colorFondo,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: tieneFotoLocal
                  ? Image.memory(
                      _fotoBytes!,
                      fit: BoxFit.cover,
                      width: double.infinity,
                    )
                  : Image.network(
                      _fotoUrlActual!,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      errorBuilder: (_, _, _) => _buildPlaceholderFoto(),
                    ),
            ),
          ),

        // Botones de acción
        Row(
          children: [
            // Seleccionar de galería
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _subiendoFoto ? null : _seleccionarFoto,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(context.tr('Galería', 'Gallery')),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Cámara
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _subiendoFoto
                    ? null
                    : () => _seleccionarFotoCamara(),
                icon: const Icon(Icons.camera_alt_outlined),
                label: Text(context.tr('Cámara', 'Camera')),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Subir / Eliminar
            if (tieneFotoLocal)
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _subiendoFoto ? null : _subirFoto,
                  icon: _subiendoFoto
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.cloud_upload_outlined),
                  label: Text(
                    _subiendoFoto
                        ? context.tr('Subiendo...', 'Uploading...')
                        : context.tr('Subir', 'Upload'),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.paleta.colorPrincipal,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              )
            else if (tieneFotoUrl)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _fotoUrlActual = null;
                    _fotoBytes = null;
                  }),
                  icon: const Icon(Icons.delete_outline),
                  label: Text(context.tr('Eliminar', 'Remove')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.paleta.colorError,
                    side: BorderSide(color: context.paleta.colorError),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
          ],
        ),
        if (tieneFotoUrl && _fotoBytes == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Foto actual guardada en Cloudinary',
              style: TextStyle(
                fontSize: 11.5,
                color: context.paleta.colorTextoSecundario,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPlaceholderFoto() {
    return Container(
      color: context.paleta.colorLavanda,
      alignment: Alignment.center,
      child: Icon(
        Icons.person_outline_rounded,
        size: 48,
        color: context.paleta.colorPrincipalOscuro,
      ),
    );
  }

  Future<void> _seleccionarFotoCamara() async {
    try {
      final picker = ImagePicker();
      final archivo = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (archivo == null) return;

      final bytes = await archivo.readAsBytes();
      if (bytes.isEmpty) throw Exception('Archivo vacío');
      if (bytes.lengthInBytes > 5 * 1024 * 1024) throw Exception('Supera 5 MB');

      setState(() {
        _fotoBytes = bytes;
        _fotoUrlActual = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al tomar foto: $e'),
          backgroundColor: context.paleta.colorError,
        ),
      );
    }
  }

  Widget _buildSeccionTitulo(String titulo, IconData icono) {
    return Row(
      children: [
        Icon(icono, size: 18, color: context.paleta.colorPrincipal),
        const SizedBox(width: 6),
        Text(
          titulo,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: context.paleta.colorTexto,
          ),
        ),
      ],
    );
  }
}
