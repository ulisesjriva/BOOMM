import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/modulos/paciente/componentes/avatar_paciente.dart';
import 'package:boom/modulos/paciente/componentes/barra_navegacion_paciente.dart';
import 'package:boom/modulos/paciente/componentes/tarjeta_profesional.dart';
import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modelos/profesional.dart';
import 'package:boom/datos/profesionales_simulados.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';
import 'package:boom/modulos/paciente/controladores/gestor_resultado_orientacion.dart';
import 'package:boom/modulos/paciente/servicios/servicio_citas_paciente.dart';
import 'package:boom/modulos/paciente/servicios/servicio_perfil_paciente.dart';
import 'package:boom/repositorios/repositorio_profesionales.dart';
import 'package:boom/repositorios/repositorio_profesionales_supabase.dart';

import 'pantalla_buscar_profesionales.dart';
import 'pantalla_cuestionario_completado.dart';
import 'pantalla_cuestionario_orientacion.dart';
import 'pantalla_mapa_profesionales.dart';
import 'pantalla_mis_citas_paciente.dart';
import 'pantalla_perfil_paciente.dart';
import 'pantalla_perfil_publico_profesional.dart';

/// Pantalla 5: Inicio del paciente.
/// Representa la interfaz principal a la que accede el paciente tras autenticarse.
/// Concentra las acciones clave: busqueda de profesionales, orientacion,
/// accesos rapidos y profesionales recomendados cercanos a Riobamba.
class PantallaInicioPaciente extends StatefulWidget {
  final String nombrePaciente;
  final PerfilUsuario? perfilInicial;
  final ServicioSesion servicioSesion;
  final RepositorioProfesionales? repositorio;
  final ServicioCitasPaciente? servicioCitas;

  const PantallaInicioPaciente({
    super.key,
    this.nombrePaciente = 'María',
    this.perfilInicial,
    this.servicioSesion = const ServicioSesion(),
    this.repositorio,
    this.servicioCitas,
  });

  @override
  State<PantallaInicioPaciente> createState() => _PantallaInicioPacienteState();
}

class _PantallaInicioPacienteState extends State<PantallaInicioPaciente> {
  final int _indicePestana = 0;
  PerfilUsuario? _perfilActual;
  List<Profesional> _profesionalesReales = const <Profesional>[];
  bool _estaCargandoProfesionales = false;
  String? _mensajeErrorProfesionales;

  bool get _usaDatosReales =>
      widget.repositorio != null || ConfiguracionSupabase.estaConfigurado;

  bool get _habilitaPerfilPublico =>
      _usaDatosReales || widget.perfilInicial != null;

  @override
  void initState() {
    super.initState();
    _perfilActual = widget.perfilInicial;
    final sincronizado = ServicioSesion.perfilPacienteSincronizado.value;
    if (sincronizado != null &&
        (_perfilActual == null || sincronizado.id == _perfilActual!.id)) {
      _perfilActual = sincronizado;
    }
    ServicioSesion.perfilPacienteSincronizado.addListener(
      _alCambiarPerfilSincronizado,
    );
    if (ConfiguracionSupabase.estaConfigurado &&
        (_perfilActual == null ||
            !(_perfilActual!.fotoUrl?.trim().isNotEmpty ?? false))) {
      unawaited(_sincronizarPerfilDesdeServidor());
    }
    if (_usaDatosReales) {
      _cargarProfesionalesReales();
    }
  }

  Future<void> _sincronizarPerfilDesdeServidor() async {
    try {
      final perfilServidor = await const ServicioPerfilPaciente()
          .obtenerPerfilPropio();
      if (!mounted) return;
      if (_perfilActual != null && perfilServidor.id != _perfilActual!.id) {
        return;
      }
      setState(() {
        _perfilActual = perfilServidor;
      });
      ServicioSesion.notificarPerfilPacienteActualizado(perfilServidor);
    } catch (_) {
      // Mantiene el perfil inicial si no hay sesion remota o falla la red.
    }
  }

  void _alCambiarPerfilSincronizado() {
    if (!mounted) return;
    final actualizado = ServicioSesion.perfilPacienteSincronizado.value;
    if (actualizado == null) return;
    if (_perfilActual != null && actualizado.id != _perfilActual!.id) {
      return;
    }
    setState(() {
      _perfilActual = actualizado;
    });
  }

  @override
  void didUpdateWidget(covariant PantallaInicioPaciente oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.perfilInicial != oldWidget.perfilInicial &&
        widget.perfilInicial != null) {
      final nuevo = widget.perfilInicial!;
      final actualTieneFoto =
          _perfilActual != null &&
          _perfilActual!.id == nuevo.id &&
          (_perfilActual!.fotoUrl?.trim().isNotEmpty ?? false);
      final nuevoTieneFoto = nuevo.fotoUrl?.trim().isNotEmpty ?? false;
      if (!actualTieneFoto || nuevoTieneFoto) {
        _perfilActual = nuevo;
      }
    }
  }

  @override
  void dispose() {
    ServicioSesion.perfilPacienteSincronizado.removeListener(
      _alCambiarPerfilSincronizado,
    );
    super.dispose();
  }

  Future<void> _cargarProfesionalesReales() async {
    setState(() {
      _estaCargandoProfesionales = true;
      _mensajeErrorProfesionales = null;
    });
    try {
      final repositorio =
          widget.repositorio ?? RepositorioProfesionalesSupabase();
      final resultados = await repositorio.obtenerProfesionales();
      if (mounted) {
        setState(() {
          _profesionalesReales = resultados;
          _estaCargandoProfesionales = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _estaCargandoProfesionales = false;
          _mensajeErrorProfesionales =
              'No se pudo cargar el directorio de profesionales.';
        });
      }
    }
  }

  String get _nombreMostrado {
    final nombre = _perfilActual?.nombre.trim();
    if (nombre != null && nombre.isNotEmpty) {
      return nombre;
    }
    return widget.nombrePaciente;
  }

  String get _nombreCompletoMostrado {
    final completo = _perfilActual?.nombreCompleto.trim();
    if (completo != null && completo.isNotEmpty) {
      return completo;
    }
    return _nombreMostrado;
  }

  /// Resuelve la foto del paciente priorizando el perfil y, como respaldo,
  /// la imagen entregada por el proveedor de sesion (por ejemplo Google).
  String? get _fotoPacienteMostrada {
    final fotoPerfil = _perfilActual?.fotoUrl?.trim();
    if (fotoPerfil != null && fotoPerfil.isNotEmpty) {
      return fotoPerfil;
    }
    final fotoSesion = widget.servicioSesion.obtenerFotoUsuarioActual()?.trim();
    if (fotoSesion != null && fotoSesion.isNotEmpty) {
      return fotoSesion;
    }
    return null;
  }

  void _alternarFavorito(String idProfesional) {
    final bool esFavorito = GestorFavoritos.instancia.alternarFavorito(
      idProfesional,
    );
    _mostrarMensajeInformativo(
      esFavorito
          ? 'Guardado en tus profesionales favoritos'
          : 'Eliminado de tus profesionales favoritos',
    );
  }

  void _navegarABuscar() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            PantallaBuscarProfesionales(repositorio: widget.repositorio),
      ),
    );
  }

  void _mostrarMensajeInformativo(String mensaje) {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.info_outline_rounded,
              color: TemaPsicobloom.colorLavanda,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                mensaje,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: TemaPsicobloom.colorPrincipalOscuro,
        behavior: SnackBarBehavior.floating,
        elevation: 3,
        margin: const EdgeInsets.only(bottom: 12, left: 20, right: 20),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: TemaPsicobloom.colorLavanda.withValues(alpha: 0.35),
            width: 1.0,
          ),
        ),
        duration: const Duration(milliseconds: 2200),
      ),
    );
  }

  void _gestionarCambioPestana(int nuevoIndice) {
    if (nuevoIndice == _indicePestana) return;

    switch (nuevoIndice) {
      case 1:
        _navegarABuscar();
        break;
      case 2:
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (context) => PantallaMapaProfesionales(
              repositorio: widget.repositorio,
              perfilInicial: _perfilActual,
              servicioSesion: widget.servicioSesion,
            ),
          ),
        );
        break;
      case 3:
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (context) => PantallaMisCitasPaciente(
              servicioCitas: widget.servicioCitas,
              perfilInicial: _perfilActual,
              servicioSesion: widget.servicioSesion,
              repositorio: widget.repositorio,
            ),
          ),
        );
        break;
      case 4:
        Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (context) => PantallaPerfilPaciente(
              perfilInicial:
                  _perfilActual ??
                  PerfilUsuario(
                    id: 'paciente-sesion',
                    nombre: _nombreMostrado,
                    apellido: '',
                    rol: 'paciente',
                    aprobacion: 'no_aplica',
                    cuentaActiva: true,
                  ),
              servicioSesion: widget.servicioSesion,
              alActualizarPerfil: (nuevoPerfil) {
                if (mounted) {
                  setState(() {
                    _perfilActual = nuevoPerfil;
                  });
                }
              },
            ),
          ),
        );
        break;
      default:
        break;
    }
  }

  Future<void> _recargarInicioPaciente() async {
    if (_usaDatosReales) {
      await _cargarProfesionalesReales();
      return;
    }
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TemaPsicobloom.colorFondo,
      bottomNavigationBar: BarraNavegacionPaciente(
        indiceSeleccionado: _indicePestana,
        alCambiarPestana: _gestionarCambioPestana,
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: ContenedorRecargaBloom(
            alRecargar: _recargarInicioPaciente,
            child: ListView(
              physics: ContenedorRecargaBloom.fisicaDesplazamiento,
              padding: const EdgeInsets.symmetric(
                horizontal: 20.0,
                vertical: 16.0,
              ),
              children: [
                _construirCabeceraSuperior(),
                const SizedBox(height: 16),
                _construirSeccionBienvenida(),
                const SizedBox(height: 18),
                _construirTarjetasAccionRapida(),
                const SizedBox(height: 26),
                _construirEncabezadoSeccionProfesionales(),
                const SizedBox(height: 12),
                if (!_usaDatosReales) ...[
                  _construirAvisoDemostracion(),
                  const SizedBox(height: 14),
                ],
                _construirListaProfesionales(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Barra superior con el logo oficial de PsicoBloom y la campana de notificaciones.
  Widget _construirCabeceraSuperior() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: TemaPsicobloom.colorSuperficie,
                shape: BoxShape.circle,
                border: Border.all(
                  color: TemaPsicobloom.colorBorde,
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: TemaPsicobloom.colorPrincipal.withValues(
                      alpha: 0.08,
                    ),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.asset(
                  'assets/imagenes/icono_psicobloom.png',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.local_florist_rounded,
                    color: TemaPsicobloom.colorPrincipal,
                    size: 22,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'PsicoBloom',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: TemaPsicobloom.colorPrincipalOscuro,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        Stack(
          children: [
            IconButton(
              icon: const Icon(
                Icons.notifications_none_rounded,
                color: TemaPsicobloom.colorTexto,
                size: 26,
              ),
              tooltip: 'Notificaciones',
              onPressed: () {
                _mostrarMensajeInformativo('No tienes nuevas notificaciones.');
              },
            ),
            Positioned(
              top: 10,
              right: 12,
              child: Container(
                width: 9,
                height: 9,
                decoration: const BoxDecoration(
                  color: TemaPsicobloom.colorPrincipal,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Saludo al paciente acompañado de su foto circular o avatar con iniciales.
  Widget _construirSeccionBienvenida() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18.0, vertical: 12.0),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: TemaPsicobloom.colorBorde.withValues(alpha: 0.7),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: TemaPsicobloom.colorPrincipal.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              'Hola, $_nombreMostrado 👋',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: TemaPsicobloom.colorTexto,
                letterSpacing: -0.4,
              ),
            ),
          ),
          const SizedBox(width: 12),
          _construirAvatarPaciente(),
        ],
      ),
    );
  }

  /// Avatar circular compartido con Perfil: muestra foto de perfil/Google si existe
  /// o las iniciales del paciente.
  Widget _construirAvatarPaciente() {
    return AvatarPaciente(
      key: const Key('avatarPacienteInicio'),
      nombreCompleto: _nombreCompletoMostrado,
      fotoUrl: _fotoPacienteMostrada,
      diametro: 56,
    );
  }

  /// Tarjetas destacadas de accion rapida: Buscar profesional y Orientarme.
  Widget _construirTarjetasAccionRapida() {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _construirTarjetaAccion(
              clave: const Key('tarjetaAccionBuscarProfesional'),
              titulo: 'Buscar profesional',
              rutaImagen: 'assets/imagenes/mascota_buscar_profesional.png',
              colorFondo: const Color(0xFFF5EFFC),
              colorBorde: const Color(0xFFB69ACF),
              colorBrillo: const Color(0xFFC8A2F0),
              alPresionar: _navegarABuscar,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: _construirTarjetaAccion(
              clave: const Key('tarjetaAccionOrientarme'),
              titulo: 'Orientarme',
              rutaImagen: 'assets/imagenes/mascota_orientarme.png',
              colorFondo: const Color(0xFFF0FAF5),
              colorBorde: const Color(0xFFA1D4BF),
              colorBrillo: const Color(0xFF98DFC3),
              alPresionar: () {
                if (GestorResultadoOrientacion.instancia.tieneResultado) {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (context) =>
                          const PantallaCuestionarioCompletado(),
                    ),
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (context) =>
                          const PantallaCuestionarioOrientacion(),
                    ),
                  );
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirTarjetaAccion({
    required Key clave,
    required String titulo,
    required String rutaImagen,
    required Color colorFondo,
    required Color colorBorde,
    required Color colorBrillo,
    required VoidCallback alPresionar,
  }) {
    return Material(
      key: clave,
      color: colorFondo,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: alPresionar,
        borderRadius: BorderRadius.circular(20),
        splashColor: colorBorde.withValues(alpha: 0.25),
        highlightColor: colorBorde.withValues(alpha: 0.14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12.0, 10.0, 12.0, 12.0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colorBorde, width: 1.4),
            boxShadow: [
              BoxShadow(
                color: colorBorde.withValues(alpha: 0.16),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                height: 104,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 104,
                      height: 104,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            colorBrillo.withValues(alpha: 0.44),
                            colorBrillo.withValues(alpha: 0.18),
                            colorBrillo.withValues(alpha: 0.0),
                          ],
                          stops: const [0.0, 0.58, 1.0],
                        ),
                      ),
                    ),
                    Image.asset(
                      rutaImagen,
                      height: 96,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                titulo,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: TemaPsicobloom.colorTexto,
                  letterSpacing: -0.2,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Encabezado de la seccion con enlace "Ver todos".
  Widget _construirEncabezadoSeccionProfesionales() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Expanded(
          child: Text(
            'Profesionales cerca de ti',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: TemaPsicobloom.colorTexto,
              letterSpacing: -0.2,
            ),
          ),
        ),
        TextButton(
          onPressed: _navegarABuscar,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            visualDensity: VisualDensity.compact,
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Ver todos',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: TemaPsicobloom.colorPrincipal,
                ),
              ),
              SizedBox(width: 4),
              Icon(
                Icons.arrow_forward_rounded,
                size: 14,
                color: TemaPsicobloom.colorPrincipal,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Mensaje para identificar datos simulados sin crear falsas expectativas de geolocalizacion.
  Widget _construirAvisoDemostracion() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorLavanda.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: TemaPsicobloom.colorBorde, width: 0.8),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: TemaPsicobloom.colorPrincipal,
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Demostración con datos referenciales para Riobamba.',
              style: TextStyle(
                fontSize: 11.5,
                color: TemaPsicobloom.colorTextoSecundario,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Lista vertical de tarjetas de profesionales conectada a datos reales o demostracion.
  Widget _construirListaProfesionales() {
    if (_usaDatosReales && _estaCargandoProfesionales) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(
          child: CircularProgressIndicator(
            color: TemaPsicobloom.colorPrincipal,
          ),
        ),
      );
    }

    if (_usaDatosReales && _mensajeErrorProfesionales != null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: TemaPsicobloom.colorFondoError,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              _mensajeErrorProfesionales!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: TemaPsicobloom.colorError,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _cargarProfesionalesReales,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }

    final List<Profesional> profesionalesMostrados = _usaDatosReales
        ? _profesionalesReales.take(3).toList()
        : profesionalesSimulados.take(3).toList();

    if (_usaDatosReales && profesionalesMostrados.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: TemaPsicobloom.colorSuperficie,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: TemaPsicobloom.colorBorde),
        ),
        child: const Text(
          'Aún no hay profesionales aprobados publicados en el directorio.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            color: TemaPsicobloom.colorTextoSecundario,
          ),
        ),
      );
    }

    return ValueListenableBuilder<Set<String>>(
      valueListenable: GestorFavoritos.instancia.favoritos,
      builder: (context, conjuntoFavoritos, child) {
        return Column(
          children: profesionalesMostrados.map((profesional) {
            final bool esFavorito = conjuntoFavoritos.contains(profesional.id);

            return Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: TarjetaProfesional(
                profesional: profesional,
                esFavorito: esFavorito,
                mostrarEtiquetaDisponibilidad: false,
                disenoCompactoInicio: true,
                alAlternarFavorito: () => _alternarFavorito(profesional.id),
                alVerPerfil: () {
                  if (_habilitaPerfilPublico) {
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => PantallaPerfilPublicoProfesional(
                          profesional: profesional,
                          servicioCitas: widget.servicioCitas,
                        ),
                      ),
                    );
                  } else {
                    _mostrarMensajeInformativo(
                      'La visualización de perfil detallado se implementará en etapas posteriores.',
                    );
                  }
                },
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
