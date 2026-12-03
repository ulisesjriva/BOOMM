import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_opciones_acceso.dart';
import 'package:boom/modulos/paciente/componentes/avatar_paciente.dart';
import 'package:boom/modulos/paciente/componentes/barra_navegacion_paciente.dart';
import 'package:boom/modulos/paciente/componentes/dialogo_camara_web_paciente.dart';
import 'package:boom/modulos/paciente/controladores/controlador_perfil_paciente.dart';
import 'package:boom/modulos/paciente/servicios/capturador_camara_web.dart';
import 'package:boom/modulos/paciente/servicios/servicio_perfil_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_buscar_profesionales.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_inicio_paciente.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_mis_citas_paciente.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla de consulta y edicion del perfil basico y fotografia del paciente autenticado.
class PantallaPerfilPaciente extends StatefulWidget {
  final PerfilUsuario? perfilInicial;
  final ServicioPerfilPaciente servicio;
  final ServicioSesion servicioSesion;
  final ValueChanged<PerfilUsuario>? alActualizarPerfil;
  final FabricaSesionCamaraWeb? fabricaSesionCamaraWeb;
  final bool? usarCamaraWeb;

  const PantallaPerfilPaciente({
    super.key,
    this.perfilInicial,
    this.servicio = const ServicioPerfilPaciente(),
    this.servicioSesion = const ServicioSesion(),
    this.alActualizarPerfil,
    this.fabricaSesionCamaraWeb,
    this.usarCamaraWeb,
  });

  @override
  State<PantallaPerfilPaciente> createState() => _PantallaPerfilPacienteState();
}

class _PantallaPerfilPacienteState extends State<PantallaPerfilPaciente> {
  final _claveFormulario = GlobalKey<FormState>();
  late final TextEditingController _controladorNombre;
  late final TextEditingController _controladorApellido;
  late final ControladorPerfilPaciente _controlador;

  @override
  void initState() {
    super.initState();
    _controladorNombre = TextEditingController(
      text: widget.perfilInicial?.nombre ?? '',
    );
    _controladorApellido = TextEditingController(
      text: widget.perfilInicial?.apellido ?? '',
    );
    _controlador = ControladorPerfilPaciente(
      servicio: widget.servicio,
      servicioSesion: widget.servicioSesion,
      perfilInicial: widget.perfilInicial,
    );
    _controlador.addListener(_actualizarVista);
    if (widget.perfilInicial == null) {
      unawaited(_cargarDesdeServidor());
    }
  }

  Future<void> _cargarDesdeServidor() async {
    final perfil = await _controlador.cargarPerfil();
    if (!mounted || perfil == null) return;
    _controladorNombre.text = perfil.nombre;
    _controladorApellido.text = perfil.apellido;
    widget.alActualizarPerfil?.call(perfil);
  }

  void _actualizarVista() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controlador.removeListener(_actualizarVista);
    _controlador.dispose();
    _controladorNombre.dispose();
    _controladorApellido.dispose();
    super.dispose();
  }

  Future<void> _guardarCambios() async {
    if (_controlador.ocupado ||
        !(_claveFormulario.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();

    final exito = await _controlador.guardarPerfil(
      nombre: _controladorNombre.text,
      apellido: _controladorApellido.text,
    );
    if (!mounted) return;

    final perfilActualizado = _controlador.perfil;
    if (exito && perfilActualizado != null) {
      _controladorNombre.text = perfilActualizado.nombre;
      _controladorApellido.text = perfilActualizado.apellido;
      widget.alActualizarPerfil?.call(perfilActualizado);
      _mostrarMensaje(
        _controlador.mensajeExito ?? 'Perfil actualizado correctamente.',
        esError: false,
      );
    } else if (_controlador.mensajeError != null) {
      _mostrarMensaje(_controlador.mensajeError!, esError: true);
    }
  }

  Future<void> _abrirMenuFotografia() async {
    if (_controlador.ocupado) return;
    FocusScope.of(context).unfocus();

    final mostrarEliminar = _controlador.tieneFotoPersonalizada;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: TemaPsicobloom.colorSuperficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (contextoHoja) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: TemaPsicobloom.colorBorde,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    'Cambiar foto',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: TemaPsicobloom.colorTexto,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  key: const Key('opcionFotoGaleria'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: TemaPsicobloom.colorLavanda,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.photo_library_outlined,
                      color: TemaPsicobloom.colorPrincipal,
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Elegir de la galería',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: TemaPsicobloom.colorTexto,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(contextoHoja);
                    unawaited(_cambiarFotoDesde(ImageSource.gallery));
                  },
                ),
                ListTile(
                  key: const Key('opcionFotoCamara'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: TemaPsicobloom.colorLavanda,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.photo_camera_outlined,
                      color: TemaPsicobloom.colorPrincipal,
                      size: 20,
                    ),
                  ),
                  title: const Text(
                    'Tomar foto',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: TemaPsicobloom.colorTexto,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(contextoHoja);
                    unawaited(_tomarFotografia());
                  },
                ),
                if (mostrarEliminar) ...[
                  const Divider(height: 12, color: TemaPsicobloom.colorBorde),
                  ListTile(
                    key: const Key('opcionFotoEliminar'),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: TemaPsicobloom.colorFondoError,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        color: TemaPsicobloom.colorError,
                        size: 20,
                      ),
                    ),
                    title: const Text(
                      'Eliminar foto',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: TemaPsicobloom.colorError,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(contextoHoja);
                      unawaited(_confirmarEliminacionFoto());
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  bool get _debeUsarCamaraWeb {
    if (widget.usarCamaraWeb != null) {
      return widget.usarCamaraWeb!;
    }
    // En Flutter Web, image_picker abre el selector de archivos al pedir camara.
    // Abrimos la captura en vivo por webcam salvo que un entorno de prueba inyecte
    // un proveedor manual sin fabrica de camara web.
    return kIsWeb &&
        (widget.fabricaSesionCamaraWeb != null ||
            widget.servicio.proveedorSeleccionFoto == null);
  }

  Future<void> _tomarFotografia() async {
    if (_controlador.ocupado) return;
    if (_debeUsarCamaraWeb) {
      await _tomarFotoConCamaraWeb();
      return;
    }
    await _cambiarFotoDesde(ImageSource.camera);
  }

  Future<void> _tomarFotoConCamaraWeb() async {
    final imagenCapturada = await DialogoCamaraWebPaciente.mostrar(
      context,
      fabricaSesion: widget.fabricaSesionCamaraWeb,
    );
    if (!mounted || imagenCapturada == null) return;

    final resultado = await _controlador.guardarFotografiaCapturada(
      imagenCapturada,
    );
    if (!mounted) return;
    _procesarResultadoCambioFoto(resultado);
  }

  Future<void> _cambiarFotoDesde(ImageSource origen) async {
    final resultado = await _controlador.cambiarFotografia(origen: origen);
    if (!mounted) return;
    _procesarResultadoCambioFoto(resultado);
  }

  void _procesarResultadoCambioFoto(ResultadoOperacionFotoPaciente resultado) {
    if (resultado.estado == EstadoOperacionFotoPaciente.actualizada) {
      final perfilActualizado = _controlador.perfil;
      if (perfilActualizado != null) {
        widget.alActualizarPerfil?.call(perfilActualizado);
      }
      _mostrarMensaje(resultado.mensaje ?? 'Foto actualizada', esError: false);
    } else if (resultado.esError) {
      _mostrarMensaje(
        resultado.mensaje ?? 'No se pudo actualizar la foto',
        esError: true,
      );
    }
  }

  Future<void> _confirmarEliminacionFoto() async {
    if (_controlador.ocupado || !_controlador.tieneFotoPersonalizada) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        backgroundColor: TemaPsicobloom.colorSuperficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('¿Eliminar tu foto de perfil?'),
        content: const Text(
          'Se quitará tu fotografía guardada y se mostrará tu foto de Google o tus iniciales.',
        ),
        actions: [
          TextButton(
            key: const Key('botonCancelarEliminarFoto'),
            onPressed: () => Navigator.pop(contextoDialogo, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            key: const Key('botonConfirmarEliminarFoto'),
            style: ElevatedButton.styleFrom(
              backgroundColor: TemaPsicobloom.colorError,
              minimumSize: const Size(110, 42),
            ),
            onPressed: () => Navigator.pop(contextoDialogo, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    final resultado = await _controlador.eliminarFotografia();
    if (!mounted) return;

    if (resultado.estado == EstadoOperacionFotoPaciente.eliminada) {
      final perfilActualizado = _controlador.perfil;
      if (perfilActualizado != null) {
        widget.alActualizarPerfil?.call(perfilActualizado);
      }
      _mostrarMensaje(resultado.mensaje ?? 'Foto eliminada', esError: false);
    } else if (resultado.esError) {
      _mostrarMensaje(
        resultado.mensaje ?? 'No se pudo eliminar la foto',
        esError: true,
      );
    }
  }

  Future<void> _confirmarCierreSesion() async {
    if (_controlador.ocupado) return;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        backgroundColor: TemaPsicobloom.colorSuperficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Cerrar sesión'),
        content: const Text('¿Deseas cerrar tu sesión actual en PsicoBloom?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contextoDialogo, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: TemaPsicobloom.colorError,
              minimumSize: const Size(120, 42),
            ),
            onPressed: () => Navigator.pop(contextoDialogo, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;
    await _controlador.cerrarSesion();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(builder: (_) => const PantallaOpcionesAcceso()),
      (_) => false,
    );
  }

  void _mostrarMensaje(String texto, {required bool esError}) {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: esError
            ? TemaPsicobloom.colorError
            : TemaPsicobloom.colorExito,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(
          texto,
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
      ),
    );
  }

  void _gestionarCambioPestana(int nuevoIndice) {
    if (nuevoIndice == 4 || _controlador.ocupado) return;
    final perfil = _controlador.perfil ?? widget.perfilInicial;

    switch (nuevoIndice) {
      case 0:
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => PantallaInicioPaciente(
                nombrePaciente: perfil?.nombre ?? 'Paciente',
                perfilInicial: perfil,
                servicioSesion: widget.servicioSesion,
              ),
            ),
          );
        }
        break;
      case 1:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => const PantallaBuscarProfesionales(),
          ),
        );
        break;
      case 2:
        _mostrarMensaje(
          'El Mapa interactivo de profesionales se encuentra en la pestaña de consulta.',
          esError: false,
        );
        break;
      case 3:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => PantallaMisCitasPaciente(
              perfilInicial: perfil,
              servicioSesion: widget.servicioSesion,
            ),
          ),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final perfil = _controlador.perfil ?? widget.perfilInicial;
    final correoMostrado = (perfil?.correo.isNotEmpty ?? false)
        ? perfil!.correo
        : 'Sincronizado con tu cuenta de acceso';

    return Scaffold(
      backgroundColor: TemaPsicobloom.colorFondo,
      bottomNavigationBar: BarraNavegacionPaciente(
        indiceSeleccionado: 4,
        alCambiarPestana: _gestionarCambioPestana,
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: ContenedorRecargaBloom(
            alRecargar: _cargarDesdeServidor,
            child: ListView(
              physics: ContenedorRecargaBloom.fisicaDesplazamiento,
              padding: const EdgeInsets.symmetric(
                horizontal: 20.0,
                vertical: 16.0,
              ),
              children: [
                const Text(
                  'Mi perfil',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: TemaPsicobloom.colorTexto,
                  ),
                ),
                const SizedBox(height: 16),
                if (_controlador.estaCargando && _controlador.perfil == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: TemaPsicobloom.colorPrincipal,
                      ),
                    ),
                  )
                else ...[
                  _construirTarjetaEncabezado(perfil, correoMostrado),
                  const SizedBox(height: 20),
                  _construirFormularioDatos(correoMostrado),
                  const SizedBox(height: 20),
                  _construirSeccionSesion(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Prioriza la fotografia guardada del paciente y, si no existe, usa la de Google OAuth.
  String? _resolverFotoActual(PerfilUsuario? perfil) {
    final fotoPerfil = perfil?.fotoUrl?.trim();
    if (fotoPerfil != null && fotoPerfil.isNotEmpty) {
      return fotoPerfil;
    }
    final fotoSesion = widget.servicioSesion.obtenerFotoUsuarioActual()?.trim();
    if (fotoSesion != null && fotoSesion.isNotEmpty) {
      return fotoSesion;
    }
    return null;
  }

  Widget _construirTarjetaEncabezado(
    PerfilUsuario? perfil,
    String correoMostrado,
  ) {
    final nombre = perfil?.nombreCompleto.isNotEmpty == true
        ? perfil!.nombreCompleto
        : 'Paciente PsicoBloom';
    final fotoActual = _resolverFotoActual(perfil);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TemaPsicobloom.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 108,
            height: 108,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                AvatarPaciente(
                  key: const Key('avatarPacientePerfil'),
                  nombreCompleto: nombre,
                  fotoUrl: fotoActual,
                  bytesVistaPrevia: _controlador.fotoTemporal?.bytes,
                  diametro: 104,
                  anchoBorde: 3,
                  colorBorde: TemaPsicobloom.colorPrincipal.withValues(
                    alpha: 0.22,
                  ),
                  estaCargando: _controlador.estaProcesandoFoto,
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Tooltip(
                    message: 'Cambiar foto',
                    child: Material(
                      color: TemaPsicobloom.colorSuperficie,
                      shape: CircleBorder(
                        side: BorderSide(
                          color: TemaPsicobloom.colorBorde.withValues(
                            alpha: 0.9,
                          ),
                          width: 1.2,
                        ),
                      ),
                      elevation: 3,
                      shadowColor: TemaPsicobloom.colorPrincipal.withValues(
                        alpha: 0.22,
                      ),
                      child: InkWell(
                        key: const Key('botonCambiarFotoPaciente'),
                        customBorder: const CircleBorder(),
                        onTap: _controlador.ocupado
                            ? null
                            : _abrirMenuFotografia,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Icon(
                            Icons.photo_camera_outlined,
                            size: 19,
                            color: _controlador.ocupado
                                ? TemaPsicobloom.colorTextoSecundario
                                : TemaPsicobloom.colorPrincipal,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            nombre,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: TemaPsicobloom.colorTexto,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            correoMostrado,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              color: TemaPsicobloom.colorTextoSecundario,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: TemaPsicobloom.colorFondoExito,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'Rol: Paciente · Cuenta activa',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: TemaPsicobloom.colorExito,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirFormularioDatos(String correoMostrado) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TemaPsicobloom.colorBorde),
      ),
      child: Form(
        key: _claveFormulario,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Datos personales',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: TemaPsicobloom.colorTexto,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Actualiza tu nombre y apellido',
              style: TextStyle(
                fontSize: 13,
                color: TemaPsicobloom.colorTextoSecundario,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Nombre',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: TemaPsicobloom.colorTexto,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              key: const Key('campoNombrePaciente'),
              controller: _controladorNombre,
              enabled: !_controlador.ocupado,
              decoration: const InputDecoration(
                hintText: 'Ingresa tu nombre',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
              validator: (valor) =>
                  ControladorPerfilPaciente.validarNombreOApellido(
                    valor,
                    'nombre',
                  ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Apellido',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: TemaPsicobloom.colorTexto,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              key: const Key('campoApellidoPaciente'),
              controller: _controladorApellido,
              enabled: !_controlador.ocupado,
              decoration: const InputDecoration(
                hintText: 'Ingresa tu apellido',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
              validator: (valor) =>
                  ControladorPerfilPaciente.validarNombreOApellido(
                    valor,
                    'apellido',
                  ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Correo electrónico',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: TemaPsicobloom.colorTexto,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: TemaPsicobloom.colorFondo,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: TemaPsicobloom.colorBorde),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.mail_outline_rounded,
                    color: TemaPsicobloom.colorTextoSecundario,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      correoMostrado,
                      style: const TextStyle(
                        fontSize: 14,
                        color: TemaPsicobloom.colorTextoSecundario,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_controlador.mensajeError != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: TemaPsicobloom.colorFondoError,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: TemaPsicobloom.colorError,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _controlador.mensajeError!,
                        style: const TextStyle(
                          fontSize: 13,
                          color: TemaPsicobloom.colorError,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_controlador.mensajeExito != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: TemaPsicobloom.colorFondoExito,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline_rounded,
                      color: TemaPsicobloom.colorExito,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _controlador.mensajeExito!,
                        style: const TextStyle(
                          fontSize: 13,
                          color: TemaPsicobloom.colorExito,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            ElevatedButton.icon(
              key: const Key('botonGuardarPerfilPaciente'),
              onPressed: _controlador.ocupado ? null : _guardarCambios,
              icon: _controlador.estaGuardando
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(
                _controlador.estaGuardando
                    ? 'Guardando cambios...'
                    : 'Guardar cambios',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirSeccionSesion() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TemaPsicobloom.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Seguridad y sesión',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: TemaPsicobloom.colorTexto,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Al cerrar sesión se limpiarán tus datos temporales en este dispositivo.',
            style: TextStyle(
              fontSize: 13,
              color: TemaPsicobloom.colorTextoSecundario,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            key: const Key('botonCerrarSesionPaciente'),
            onPressed: _controlador.ocupado ? null : _confirmarCierreSesion,
            style: OutlinedButton.styleFrom(
              foregroundColor: TemaPsicobloom.colorError,
              side: const BorderSide(
                color: TemaPsicobloom.colorError,
                width: 1.2,
              ),
            ),
            icon: const Icon(Icons.logout_rounded),
            label: Text(
              _controlador.estaCerrandoSesion
                  ? 'Cerrando sesión...'
                  : 'Cerrar sesión',
            ),
          ),
        ],
      ),
    );
  }
}
