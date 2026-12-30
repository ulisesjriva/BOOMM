import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_opciones_acceso.dart';
import 'package:boom/modulos/paciente/componentes/avatar_paciente.dart';
import 'package:boom/modulos/paciente/componentes/barra_navegacion_paciente.dart';
import 'package:boom/modulos/paciente/componentes/navegacion_lateral_paciente.dart';
import 'package:boom/modulos/paciente/controladores/controlador_perfil_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_perfil_paciente.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/boton_mensajes_barra.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/componentes/dialogo_camara_web.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/servicios/servicio_chat.dart';
import 'package:boom/nucleo/servicios/servicio_notificaciones_sistema.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/repositorios/repositorio_profesionales.dart';

/// Pantalla de consulta y edicion del perfil basico y fotografia del paciente autenticado.
class PantallaPerfilPaciente extends StatefulWidget {
  final PerfilUsuario? perfilInicial;
  final ServicioPerfilPaciente servicio;
  final ServicioSesion servicioSesion;
  final RepositorioProfesionales? repositorio;
  final Future<ImagenCrudaPaciente?> Function(BuildContext)?
  capturadorCamaraWeb;
  final ValueChanged<PerfilUsuario>? alActualizarPerfil;
  final ServicioNotificacionesSistema servicioNotificaciones;

  const PantallaPerfilPaciente({
    super.key,
    this.perfilInicial,
    this.servicio = const ServicioPerfilPaciente(),
    this.servicioSesion = const ServicioSesion(),
    this.repositorio,
    this.capturadorCamaraWeb,
    this.alActualizarPerfil,
    this.servicioNotificaciones = const ServicioNotificacionesSistema(),
  });

  @override
  State<PantallaPerfilPaciente> createState() => _PantallaPerfilPacienteState();
}

class _PantallaPerfilPacienteState extends State<PantallaPerfilPaciente> {
  final GlobalKey<ScaffoldState> _claveScaffold = GlobalKey<ScaffoldState>();
  final _claveFormulario = GlobalKey<FormState>();
  late final TextEditingController _controladorNombre;
  late final TextEditingController _controladorApellido;
  late final ControladorPerfilPaciente _controlador;

  @override
  void initState() {
    super.initState();
    final sincronizado = ServicioSesion.perfilPacienteSincronizado.value;
    final perfilBase =
        (sincronizado != null &&
            widget.perfilInicial != null &&
            sincronizado.id == widget.perfilInicial!.id &&
            (sincronizado.fotoUrl?.trim().isNotEmpty ?? false) &&
            !(widget.perfilInicial!.fotoUrl?.trim().isNotEmpty ?? false))
        ? sincronizado
        : (widget.perfilInicial ?? sincronizado);

    _controladorNombre = TextEditingController(text: perfilBase?.nombre ?? '');
    _controladorApellido = TextEditingController(
      text: perfilBase?.apellido ?? '',
    );
    _controlador = ControladorPerfilPaciente(
      servicio: widget.servicio,
      servicioSesion: widget.servicioSesion,
      perfilInicial: perfilBase,
    );
    _controlador.addListener(_actualizarVista);
    // Consulta siempre `obtener_perfil_paciente_propio()` al abrir el perfil para
    // recuperar la fotografia y datos persistidos actualizados desde Supabase.
    unawaited(_cargarDesdeServidor());
    unawaited(
      NavegacionLateralPaciente.refrescarConteoNotificaciones(
        widget.servicioNotificaciones,
      ),
    );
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
        _controlador.mensajeExito ??
            context.tr(
              'Perfil actualizado correctamente.',
              'Profile updated successfully.',
            ),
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
      backgroundColor: context.paleta.colorSuperficie,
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
                      color: context.paleta.colorBorde,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    contextoHoja.tr('Cambiar foto', 'Change photo'),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: context.paleta.colorTexto,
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
                    decoration: BoxDecoration(
                      color: context.paleta.colorLavanda,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.photo_library_outlined,
                      color: context.paleta.colorPrincipal,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    contextoHoja.tr(
                      'Elegir de la galería',
                      'Choose from gallery',
                    ),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: context.paleta.colorTexto,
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
                    decoration: BoxDecoration(
                      color: context.paleta.colorLavanda,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.photo_camera_outlined,
                      color: context.paleta.colorPrincipal,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    contextoHoja.tr('Tomar foto', 'Take photo'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: context.paleta.colorTexto,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(contextoHoja);
                    unawaited(_cambiarFotoDesde(ImageSource.camera));
                  },
                ),
                if (mostrarEliminar) ...[
                  Divider(height: 12, color: context.paleta.colorBorde),
                  ListTile(
                    key: const Key('opcionFotoEliminar'),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: context.paleta.colorFondoError,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        color: context.paleta.colorError,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      contextoHoja.tr('Eliminar foto', 'Remove photo'),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: context.paleta.colorError,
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

  Future<void> _cambiarFotoDesde(ImageSource origen) async {
    final usarCamaraWeb =
        origen == ImageSource.camera &&
        (widget.capturadorCamaraWeb != null ||
            (kIsWeb && widget.servicio.proveedorSeleccionFoto == null));

    final ResultadoOperacionFotoPaciente resultado;
    if (usarCamaraWeb) {
      final capturador = widget.capturadorCamaraWeb ?? mostrarDialogoCamaraWeb;
      resultado = await _controlador.cambiarFotografiaDesdeCaptura(
        () => capturador(context),
      );
    } else {
      resultado = await _controlador.cambiarFotografia(origen: origen);
    }
    if (!mounted) return;

    if (resultado.estado == EstadoOperacionFotoPaciente.actualizada) {
      final perfilActualizado = _controlador.perfil;
      if (perfilActualizado != null) {
        widget.alActualizarPerfil?.call(perfilActualizado);
      }
      _mostrarMensaje(
        resultado.mensaje ?? context.tr('Foto actualizada', 'Photo updated'),
        esError: false,
      );
    } else if (resultado.esError) {
      _mostrarMensaje(
        resultado.mensaje ??
            context.tr(
              'No se pudo actualizar la foto',
              'Could not update the photo',
            ),
        esError: true,
      );
    }
  }

  Future<void> _confirmarEliminacionFoto() async {
    if (_controlador.ocupado || !_controlador.tieneFotoPersonalizada) return;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        backgroundColor: context.paleta.colorSuperficie,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          contextoDialogo.tr(
            '¿Eliminar tu foto de perfil?',
            'Remove your profile photo?',
          ),
        ),
        content: Text(
          contextoDialogo.tr(
            'Se quitará tu fotografía guardada y se mostrará tu foto de Google o tus iniciales.',
            'Your saved photo will be removed and your Google photo or initials will be shown.',
          ),
        ),
        actions: [
          TextButton(
            key: const Key('botonCancelarEliminarFoto'),
            onPressed: () => Navigator.pop(contextoDialogo, false),
            child: Text(contextoDialogo.tr('Cancelar', 'Cancel')),
          ),
          ElevatedButton(
            key: const Key('botonConfirmarEliminarFoto'),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.paleta.colorError,
              minimumSize: const Size(110, 42),
            ),
            onPressed: () => Navigator.pop(contextoDialogo, true),
            child: Text(contextoDialogo.tr('Eliminar', 'Remove')),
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
      _mostrarMensaje(
        resultado.mensaje ?? context.tr('Foto eliminada', 'Photo removed'),
        esError: false,
      );
    } else if (resultado.esError) {
      _mostrarMensaje(
        resultado.mensaje ??
            context.tr(
              'No se pudo eliminar la foto',
              'Could not remove the photo',
            ),
        esError: true,
      );
    }
  }

  Future<void> _confirmarCierreSesion() async {
    if (_controlador.ocupado) return;
    final navegadorRaiz = Navigator.of(context, rootNavigator: true);
    final confirmar = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (contextoDialogo) => AlertDialog(
        backgroundColor: context.paleta.colorSuperficie,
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
            style: ElevatedButton.styleFrom(
              backgroundColor: context.paleta.colorError,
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
    await _controlador.cerrarSesion();
    if (!navegadorRaiz.mounted) return;
    navegadorRaiz.pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(builder: (_) => const PantallaOpcionesAcceso()),
      (_) => false,
    );
  }

  void _mostrarMensaje(String texto, {required bool esError}) {
    if (!mounted) return;
    AvisoTemporalBloom.mostrar(
      context,
      mensaje: texto,
      tipo: esError ? TipoAvisoTemporal.error : TipoAvisoTemporal.exito,
    );
  }

  void _gestionarCambioPestana(int nuevoIndice) {
    if (nuevoIndice == 4 ||
        _controlador.estaGuardando ||
        _controlador.estaProcesandoFoto ||
        _controlador.estaCerrandoSesion) {
      return;
    }
    final perfil = _controlador.perfil ?? widget.perfilInicial;
    NavegacionLateralPaciente.navegarAPestana(
      context,
      indiceActual: 4,
      nuevoIndice: nuevoIndice,
      perfil: perfil,
      servicioSesion: widget.servicioSesion,
      servicioNotificaciones: widget.servicioNotificaciones,
      repositorio: widget.repositorio,
    );
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final perfil = _controlador.perfil ?? widget.perfilInicial;
    final correoMostrado = (perfil?.correo.isNotEmpty ?? false)
        ? perfil!.correo
        : context.tr(
            'Sincronizado con tu cuenta de acceso',
            'Synced with your sign-in account',
          );

    return Scaffold(
      key: _claveScaffold,
      backgroundColor: paleta.colorFondo,
      drawer: NavegacionLateralPaciente.construirDrawerEstandar(
        context,
        perfil: perfil,
        servicioSesion: widget.servicioSesion,
        servicioNotificaciones: widget.servicioNotificaciones,
        repositorio: widget.repositorio,
        yaEstaEnPerfil: true,
        alSolicitarCierreSesion: () => unawaited(_confirmarCierreSesion()),
      ),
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
                Row(
                  key: const Key('cabeceraIntegradaPerfilPaciente'),
                  children: [
                    BotonMenuIzquierdoPaciente(
                      alPresionar: () =>
                          _claveScaffold.currentState?.openDrawer(),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              context.tr('Mi perfil', 'My profile'),
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: paleta.colorTexto,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('botonGuardarRapidoPerfilPaciente'),
                      tooltip: context.tr('Guardar', 'Save'),
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      onPressed: _controlador.ocupado ? null : _guardarCambios,
                      icon: Icon(
                        Icons.save_outlined,
                        color: _controlador.ocupado
                            ? paleta.colorTextoSecundario
                            : paleta.colorPrincipal,
                      ),
                    ),
                    ValueListenableBuilder<int>(
                      valueListenable: ServicioChat.contadorNoLeidos,
                      builder: (context, mensajesNoLeidos, _) =>
                          BotonMensajesBarra(
                            claveBoton: const Key('botonMensajesPaciente'),
                            claveBadge: const Key('badgeMensajesPaciente'),
                            noLeidos: mensajesNoLeidos,
                            alPresionar: () => unawaited(
                              CoordinadorChatPsicobloom.abrirBandejaConversaciones(
                                context,
                                servicioNotificaciones:
                                    widget.servicioNotificaciones,
                              ),
                            ),
                          ),
                    ),
                    ValueListenableBuilder<int>(
                      valueListenable:
                          NavegacionLateralPaciente.contadorNoLeidas,
                      builder: (context, noLeidas, _) {
                        return BotonNotificacionesPaciente(
                          noLeidas: noLeidas,
                          alPresionar: () => unawaited(
                            NavegacionLateralPaciente.abrirCentroNotificaciones(
                              context,
                              servicioNotificaciones:
                                  widget.servicioNotificaciones,
                              perfilActual: perfil,
                              servicioSesion: widget.servicioSesion,
                              repositorio: widget.repositorio,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_controlador.estaCargando && _controlador.perfil == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: paleta.colorPrincipal,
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

  /// Calcula el porcentaje real de completitud del perfil del paciente
  /// basado en 4 criterios reales: nombre, apellido, correo y fotografia.
  ({int porcentaje, String? siguientePaso}) _calcularCompletitudPerfil(
    PerfilUsuario? perfil,
    String? fotoActual,
  ) {
    final tieneNombre = _controladorNombre.text.trim().length >= 2;
    final tieneApellido = _controladorApellido.text.trim().length >= 2;
    final tieneCorreo = perfil?.correo.trim().isNotEmpty ?? false;
    final tieneFoto =
        (fotoActual != null && fotoActual.trim().isNotEmpty) ||
        _controlador.fotoTemporal != null;

    var completados = 0;
    if (tieneNombre) completados++;
    if (tieneApellido) completados++;
    if (tieneCorreo) completados++;
    if (tieneFoto) completados++;

    String? pendiente;
    if (!tieneNombre) {
      pendiente = context.tr(
        'Completa tu nombre para personalizar tu cuenta.',
        'Add your first name to personalize your account.',
      );
    } else if (!tieneApellido) {
      pendiente = context.tr(
        'Agrega tu apellido en Datos personales.',
        'Add your last name under Personal details.',
      );
    } else if (!tieneFoto) {
      pendiente = context.tr(
        'Agrega una foto de perfil para alcanzar el 100%.',
        'Add a profile photo to reach 100%.',
      );
    } else if (!tieneCorreo) {
      pendiente = context.tr(
        'Tu correo se sincronizará al confirmar la sesión.',
        'Your email will sync once your session is confirmed.',
      );
    }

    return (
      porcentaje: ((completados / 4) * 100).round(),
      siguientePaso: pendiente,
    );
  }

  Widget _construirTarjetaEncabezado(
    PerfilUsuario? perfil,
    String correoMostrado,
  ) {
    final paleta = TemaPsicobloom.paleta(context);
    final nombre = perfil?.nombreCompleto.isNotEmpty == true
        ? perfil!.nombreCompleto
        : context.tr('Paciente PsicoBloom', 'PsicoBloom Patient');
    final fotoActual = _resolverFotoActual(perfil);
    final completitud = _calcularCompletitudPerfil(perfil, fotoActual);
    final estaCompleto = completitud.porcentaje == 100;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 112,
            height: 112,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Semantics(
                  image: true,
                  label: context.tr(
                    'Fotografía de perfil de $nombre',
                    'Profile photo of $nombre',
                  ),
                  child: AvatarPaciente(
                    key: const Key('avatarPacientePerfil'),
                    nombreCompleto: nombre,
                    fotoUrl: fotoActual,
                    bytesVistaPrevia: _controlador.fotoTemporal?.bytes,
                    diametro: 104,
                    anchoBorde: 3,
                    colorBorde: paleta.colorPrincipal.withValues(alpha: 0.25),
                    estaCargando: _controlador.estaProcesandoFoto,
                  ),
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Semantics(
                    button: true,
                    label: context.tr(
                      'Cambiar foto de perfil',
                      'Change profile photo',
                    ),
                    child: Tooltip(
                      message: context.tr('Cambiar foto', 'Change photo'),
                      child: Material(
                        color: paleta.colorSuperficie,
                        shape: CircleBorder(
                          side: BorderSide(
                            color: paleta.colorBorde.withValues(alpha: 0.9),
                            width: 1.2,
                          ),
                        ),
                        elevation: 3,
                        shadowColor: paleta.colorPrincipal.withValues(
                          alpha: 0.22,
                        ),
                        child: InkWell(
                          key: const Key('botonCambiarFotoPaciente'),
                          customBorder: const CircleBorder(),
                          onTap: _controlador.ocupado
                              ? null
                              : _abrirMenuFotografia,
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Icon(
                              Icons.photo_camera_outlined,
                              size: 20,
                              color: _controlador.ocupado
                                  ? paleta.colorTextoSecundario
                                  : paleta.colorPrincipal,
                            ),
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
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            correoMostrado,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              color: paleta.colorTextoSecundario,
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            label: context.tr(
              'Completitud de tu perfil: ${completitud.porcentaje} por ciento',
              'Profile completion: ${completitud.porcentaje} percent',
            ),
            child: Container(
              key: const Key('indicadorCompletitudPerfilPaciente'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: paleta.colorFondo,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: paleta.colorBorde),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        estaCompleto
                            ? Icons.verified_rounded
                            : Icons.tune_rounded,
                        size: 18,
                        color: estaCompleto
                            ? paleta.colorExito
                            : paleta.colorPrincipal,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.tr(
                            'Completitud de tu perfil',
                            'Profile completion',
                          ),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: paleta.colorTexto,
                          ),
                        ),
                      ),
                      Text(
                        '${completitud.porcentaje}%',
                        key: const Key('porcentajeCompletitudPerfilPaciente'),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: estaCompleto
                              ? paleta.colorExito
                              : paleta.colorPrincipal,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: completitud.porcentaje / 100.0,
                      minHeight: 7,
                      backgroundColor: paleta.colorLavanda,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        estaCompleto
                            ? paleta.colorExito
                            : paleta.colorPrincipal,
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    estaCompleto
                        ? context.tr(
                            'Tu perfil cuenta con todos los datos completos.',
                            'Your profile is complete.',
                          )
                        : (completitud.siguientePaso ??
                              context.tr(
                                'Completa tus datos para una mejor atención.',
                                'Complete your details for a better experience.',
                              )),
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.32,
                      color: paleta.colorTextoSecundario,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirFormularioDatos(String correoMostrado) {
    final paleta = TemaPsicobloom.paleta(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: paleta.colorBorde),
      ),
      child: Form(
        key: _claveFormulario,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr('Datos personales', 'Personal details'),
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: paleta.colorTexto,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              context.tr(
                'Actualiza tu nombre y apellido',
                'Update your first and last name',
              ),
              style: TextStyle(
                fontSize: 13,
                color: paleta.colorTextoSecundario,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              context.tr('Nombre', 'First name'),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: paleta.colorTexto,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              key: const Key('campoNombrePaciente'),
              controller: _controladorNombre,
              enabled: !_controlador.ocupado,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const <String>[AutofillHints.givenName],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: context.tr(
                  'Ingresa tu nombre',
                  'Enter your first name',
                ),
                prefixIcon: const Icon(Icons.person_outline_rounded),
              ),
              validator: (valor) =>
                  ControladorPerfilPaciente.validarNombreOApellido(
                    valor,
                    'nombre',
                  ),
            ),
            const SizedBox(height: 16),
            Text(
              context.tr('Apellido', 'Last name'),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: paleta.colorTexto,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              key: const Key('campoApellidoPaciente'),
              controller: _controladorApellido,
              enabled: !_controlador.ocupado,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              autofillHints: const <String>[AutofillHints.familyName],
              onChanged: (_) => setState(() {}),
              onFieldSubmitted: (_) => unawaited(_guardarCambios()),
              decoration: InputDecoration(
                hintText: context.tr(
                  'Ingresa tu apellido',
                  'Enter your last name',
                ),
                prefixIcon: const Icon(Icons.badge_outlined),
              ),
              validator: (valor) =>
                  ControladorPerfilPaciente.validarNombreOApellido(
                    valor,
                    'apellido',
                  ),
            ),
            const SizedBox(height: 16),
            Text(
              context.tr('Correo electrónico', 'Email address'),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: paleta.colorTexto,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: paleta.colorFondo,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: paleta.colorBorde),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.mail_outline_rounded,
                    color: paleta.colorTextoSecundario,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      correoMostrado,
                      style: TextStyle(
                        fontSize: 14,
                        color: paleta.colorTextoSecundario,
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
                  color: context.paleta.colorFondoError,
                  borderRadius: BorderRadius.circular(12),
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
                        _controlador.mensajeError!,
                        style: TextStyle(
                          fontSize: 13,
                          color: context.paleta.colorError,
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
                    ? context.tr('Guardando cambios...', 'Saving changes...')
                    : context.tr('Guardar cambios', 'Save changes'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirSeccionSesion() {
    final paleta = TemaPsicobloom.paleta(context);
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
          Semantics(
            header: true,
            child: Text(
              context.tr('Sesión de la cuenta', 'Account session'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: paleta.colorTexto,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.tr(
              'Puedes administrar tu contraseña, notificaciones y cuenta desde Ajustes en el menú lateral.',
              'You can manage your password, notifications, and account from Settings in the side menu.',
            ),
            style: TextStyle(
              fontSize: 12.4,
              height: 1.35,
              color: paleta.colorTextoSecundario,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('botonCerrarSesionPaciente'),
            onPressed: _controlador.ocupado ? null : _confirmarCierreSesion,
            style: OutlinedButton.styleFrom(
              foregroundColor: paleta.colorError,
              minimumSize: const Size(double.infinity, 48),
              side: BorderSide(color: paleta.colorError, width: 1.2),
            ),
            icon: const Icon(Icons.logout_rounded),
            label: Text(
              _controlador.estaCerrandoSesion
                  ? context.tr('Cerrando sesión...', 'Signing out...')
                  : context.tr('Cerrar sesión', 'Sign out'),
            ),
          ),
        ],
      ),
    );
  }
}
