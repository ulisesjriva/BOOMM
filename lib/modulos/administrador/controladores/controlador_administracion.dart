import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:boom/modelos/especialidad.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';

/// Coordina todas las secciones del modulo Administrador:
/// Panel general, Usuarios, Profesionales, Especialidades y Mantenimiento.
class ControladorAdministracion extends ChangeNotifier {
  ControladorAdministracion({this.servicio = const ServicioAdministracion()});

  final ServicioAdministracion servicio;

  // Compatibilidad con flujo previo de pendientes
  List<ProfesionalPendienteRevision> _pendientes = const [];

  // Panel general
  ResumenAdministracion? _resumen;

  // Pacientes (paginado)
  List<UsuarioAdministracion> _usuarios = const [];
  String _busquedaUsuario = '';
  String _filtroRolUsuario = 'paciente';
  int _paginaUsuarios = 0;
  int _totalUsuarios = 0;
  static const int tamanoPaginaUsuarios = 20;

  // Profesionales
  List<ProfesionalAdministracion> _profesionales = const [];
  String _filtroEstadoProfesional = 'todos';

  // Especialidades
  List<Especialidad> _especialidades = const [];

  // Citas (paginado)
  List<CitaAdministracion> _citas = const [];
  String _filtroEstadoCita = 'todas';
  String? _fechaDesdeCita;
  String? _fechaHastaCita;
  int _paginaCitas = 0;
  int _totalCitas = 0;
  static const int tamanoPaginaCitas = 25;

  bool _estaCargando = false;
  bool _estaProcesando = false;
  bool _cerrado = false;
  bool _notificando = false;
  String? _mensajeError;
  String? _mensajeExito;

  // Perfil propio, asignacion de administradores y validacion demo
  PerfilAdministradorPropio? _perfilPropio;
  List<AdministradorResumen> _administradores = const [];
  CuentaCandidataAdmin? _candidatoAdmin;
  bool _busquedaCandidatoActiva = false;
  EstadoValidacionDemo? _estadoValidacionDemo;

  // Historial general de acciones administrativas (paginado por cursor)
  static const int tamanoPaginaHistorial = 20;
  List<RegistroEstadoCuentaAdmin> _accionesHistorial = const [];
  String _busquedaHistorial = '';
  PeriodoHistorialAdmin _periodoHistorial = PeriodoHistorialAdmin.ultimos7Dias;
  DateTime? _rangoInicioHistorial;
  DateTime? _rangoFinHistorial;
  CategoriaHistorialAdmin _categoriaHistorial = CategoriaHistorialAdmin.todas;
  bool _cargandoHistorial = false;
  bool _cargandoMasHistorial = false;
  bool _hayMasHistorial = false;
  String? _errorHistorial;
  int _epocaConsultaHistorial = 0;
  Timer? _temporizadorBusquedaHistorial;

  List<ProfesionalPendienteRevision> get pendientes => _pendientes;
  ResumenAdministracion? get resumen => _resumen;

  List<UsuarioAdministracion> get usuarios => _usuarios;
  String get busquedaUsuario => _busquedaUsuario;
  String get filtroRolUsuario => _filtroRolUsuario;
  int get totalUsuarios => _totalUsuarios;
  bool get hayMasUsuarios => _usuarios.length < _totalUsuarios;

  List<ProfesionalAdministracion> get profesionales => _profesionales;
  String get filtroEstadoProfesional => _filtroEstadoProfesional;

  List<Especialidad> get especialidades => _especialidades;

  List<CitaAdministracion> get citas => _citas;
  PerfilAdministradorPropio? get perfilPropio => _perfilPropio;
  List<AdministradorResumen> get administradores => _administradores;
  CuentaCandidataAdmin? get candidatoAdmin => _candidatoAdmin;
  bool get busquedaCandidatoActiva => _busquedaCandidatoActiva;
  EstadoValidacionDemo? get estadoValidacionDemo => _estadoValidacionDemo;

  List<RegistroEstadoCuentaAdmin> get accionesHistorial => _accionesHistorial;
  String get busquedaHistorial => _busquedaHistorial;
  PeriodoHistorialAdmin get periodoHistorial => _periodoHistorial;
  DateTime? get rangoInicioHistorial => _rangoInicioHistorial;
  DateTime? get rangoFinHistorial => _rangoFinHistorial;
  CategoriaHistorialAdmin get categoriaHistorial => _categoriaHistorial;
  bool get cargandoHistorial => _cargandoHistorial;
  bool get cargandoMasHistorial => _cargandoMasHistorial;
  bool get hayMasHistorial => _hayMasHistorial;
  String? get errorHistorial => _errorHistorial;
  bool get tieneFiltrosHistorialPersonalizados =>
      _busquedaHistorial.trim().isNotEmpty ||
      _periodoHistorial != PeriodoHistorialAdmin.ultimos7Dias ||
      _categoriaHistorial != CategoriaHistorialAdmin.todas;
  String get filtroEstadoCita => _filtroEstadoCita;
  String? get fechaDesdeCita => _fechaDesdeCita;
  String? get fechaHastaCita => _fechaHastaCita;
  int get totalCitas => _totalCitas;
  bool get hayMasCitas => _citas.length < _totalCitas;

  bool get estaCargando => _estaCargando;
  bool get estaProcesando => _estaProcesando;
  bool get ocupado => _estaCargando || _estaProcesando;
  String? get mensajeError => _mensajeError;
  String? get mensajeExito => _mensajeExito;

  void limpiarMensajes() {
    _mensajeError = null;
    _mensajeExito = null;
  }

  bool get _puedeNotificar => !_cerrado && hasListeners && !_notificando;

  /// Notifica listeners evitando reentradas o carreras con dispose().
  void _notifySafe() {
    if (!_puedeNotificar) return;
    _notificando = true;
    try {
      if (_cerrado || !hasListeners) return;
      notifyListeners();
    } on AssertionError catch (error) {
      final mensaje = error.message?.toString() ?? '';
      if (mensaje.contains('_dependents.isEmpty')) {
        _cerrado = true;
      } else {
        rethrow;
      }
    } finally {
      _notificando = false;
    }
  }

  Future<void> cargarPendientes() async {
    if (_cerrado || _estaCargando) return;
    _estaCargando = true;
    _mensajeError = null;
    _notifySafe();

    try {
      final lista = await servicio.listarProfesionalesPendientes();
      if (_cerrado) return;
      _pendientes = List.unmodifiable(lista);
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
    } finally {
      if (!_cerrado) {
        _estaCargando = false;
        _notifySafe();
      }
    }
  }

  Future<void> cargarResumen() async {
    if (_cerrado || _estaCargando) return;
    _estaCargando = true;
    _mensajeError = null;
    _notifySafe();

    try {
      final resultado = await servicio.obtenerResumenGeneral();
      if (_cerrado) return;
      _resumen = resultado;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
    } finally {
      if (!_cerrado) {
        _estaCargando = false;
        _notifySafe();
      }
    }
  }

  Future<void> cargarUsuarios({
    String? busqueda,
    String? rol,
    bool reiniciar = true,
  }) async {
    if (_cerrado || _estaCargando) return;
    if (busqueda != null) _busquedaUsuario = busqueda;
    if (rol != null) _filtroRolUsuario = rol;
    if (reiniciar) {
      _paginaUsuarios = 0;
    } else {
      _paginaUsuarios += 1;
    }

    _estaCargando = true;
    _mensajeError = null;
    _notifySafe();

    try {
      final pagina = await servicio.listarUsuarios(
        busqueda: _busquedaUsuario,
        rol: _filtroRolUsuario,
        pagina: _paginaUsuarios,
        tamano: tamanoPaginaUsuarios,
      );
      if (_cerrado) return;

      final total = pagina.isNotEmpty
          ? pagina.first.totalRegistros
          : (reiniciar ? 0 : _totalUsuarios);
      _totalUsuarios = total;
      _usuarios = List.unmodifiable(
        reiniciar ? pagina : [..._usuarios, ...pagina],
      );
    } catch (error) {
      if (!_cerrado) {
        if (!reiniciar && _paginaUsuarios > 0) _paginaUsuarios -= 1;
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
    } finally {
      if (!_cerrado) {
        _estaCargando = false;
        _notifySafe();
      }
    }
  }

  Future<void> cargarProfesionales({String? estado}) async {
    if (_cerrado || _estaCargando) return;
    if (estado != null) _filtroEstadoProfesional = estado;

    _estaCargando = true;
    _mensajeError = null;
    _notifySafe();

    try {
      final lista = await servicio.listarProfesionales(
        estado: _filtroEstadoProfesional,
      );
      if (_cerrado) return;
      _profesionales = List.unmodifiable(lista);
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
    } finally {
      if (!_cerrado) {
        _estaCargando = false;
        _notifySafe();
      }
    }
  }

  Future<void> cargarEspecialidades() async {
    if (_cerrado || _estaCargando) return;
    _estaCargando = true;
    _mensajeError = null;
    _notifySafe();

    try {
      final lista = await servicio.listarEspecialidades();
      if (_cerrado) return;
      _especialidades = List.unmodifiable(lista);
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
    } finally {
      if (!_cerrado) {
        _estaCargando = false;
        _notifySafe();
      }
    }
  }

  Future<void> cargarCitas({
    String? estado,
    String? fechaDesde,
    String? fechaHasta,
    bool limpiarFechas = false,
    bool reiniciar = true,
  }) async {
    if (_cerrado) return;
    if (estado != null) _filtroEstadoCita = estado;
    if (limpiarFechas) {
      _fechaDesdeCita = null;
      _fechaHastaCita = null;
    } else {
      if (fechaDesde != null) _fechaDesdeCita = fechaDesde;
      if (fechaHasta != null) _fechaHastaCita = fechaHasta;
    }

    if (reiniciar) {
      _paginaCitas = 0;
    } else {
      _paginaCitas += 1;
    }

    _estaCargando = true;
    _mensajeError = null;
    _notifySafe();

    try {
      final pagina = await servicio.listarCitas(
        estado: _filtroEstadoCita,
        fechaDesde: _fechaDesdeCita,
        fechaHasta: _fechaHastaCita,
        pagina: _paginaCitas,
        tamano: tamanoPaginaCitas,
      );
      if (_cerrado) return;

      final total = pagina.isNotEmpty
          ? pagina.first.totalRegistros
          : (reiniciar ? 0 : _totalCitas);
      _totalCitas = total;
      _citas = List.unmodifiable(reiniciar ? pagina : [..._citas, ...pagina]);
    } catch (error) {
      if (!_cerrado) {
        if (!reiniciar && _paginaCitas > 0) _paginaCitas -= 1;
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
    } finally {
      if (!_cerrado) {
        _estaCargando = false;
        _notifySafe();
      }
    }
  }

  Future<bool> decidirSolicitud({
    required String profesionalId,
    required bool aprobar,
    String? motivo,
  }) async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      await servicio.revisarProfesional(
        profesionalId: profesionalId,
        aprobar: aprobar,
        motivo: motivo,
      );
      if (_cerrado) return false;
      _pendientes = List.unmodifiable(
        _pendientes.where(
          (item) =>
              item.idUsuario != profesionalId &&
              item.id != profesionalId &&
              item.idProfesional != profesionalId,
        ),
      );
      _profesionales = List.unmodifiable(
        _profesionales.map((p) {
          if (p.idUsuario != profesionalId &&
              p.idProfesional != profesionalId) {
            return p;
          }
          return ProfesionalAdministracion(
            idUsuario: p.idUsuario,
            idProfesional: p.idProfesional,
            nombre: p.nombre,
            apellido: p.apellido,
            correo: p.correo,
            aprobacion: aprobar ? 'aprobado' : 'rechazado',
            cuentaActiva: p.cuentaActiva,
            especialidad: p.especialidad,
            numeroRegistro: p.numeroRegistro,
            descripcion: p.descripcion,
            aniosExperiencia: p.aniosExperiencia,
            telefonoContacto: p.telefonoContacto,
            modalidad: p.modalidad,
            direccionConsultorio: p.direccionConsultorio,
            fotoUrl: p.fotoUrl,
            motivoRechazo: aprobar ? null : motivo?.trim(),
            creadoEn: p.creadoEn,
          );
        }),
      );
      _mensajeExito = aprobar
          ? 'Solicitud profesional aprobada.'
          : 'Solicitud profesional rechazada con su motivo registrado.';
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  Future<bool> cambiarEstadoCuenta({
    required String usuarioId,
    required bool activo,
    required String motivo,
  }) async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      await servicio.cambiarEstadoCuenta(
        usuarioId: usuarioId,
        activo: activo,
        motivo: motivo,
      );
      if (_cerrado) return false;

      _usuarios = List.unmodifiable(
        _usuarios.map(
          (u) => u.id == usuarioId
              ? UsuarioAdministracion(
                  id: u.id,
                  nombre: u.nombre,
                  apellido: u.apellido,
                  correo: u.correo,
                  rol: u.rol,
                  cuentaActiva: activo,
                  aprobacion: u.aprobacion,
                  fotoUrl: u.fotoUrl,
                  creadoEn: u.creadoEn,
                  totalRegistros: u.totalRegistros,
                )
              : u,
        ),
      );
      _profesionales = List.unmodifiable(
        _profesionales.map(
          (p) => p.idUsuario == usuarioId
              ? ProfesionalAdministracion(
                  idUsuario: p.idUsuario,
                  idProfesional: p.idProfesional,
                  nombre: p.nombre,
                  apellido: p.apellido,
                  correo: p.correo,
                  aprobacion: p.aprobacion,
                  cuentaActiva: activo,
                  especialidad: p.especialidad,
                  numeroRegistro: p.numeroRegistro,
                  descripcion: p.descripcion,
                  aniosExperiencia: p.aniosExperiencia,
                  telefonoContacto: p.telefonoContacto,
                  modalidad: p.modalidad,
                  direccionConsultorio: p.direccionConsultorio,
                  fotoUrl: p.fotoUrl,
                  motivoRechazo: p.motivoRechazo,
                  creadoEn: p.creadoEn,
                )
              : p,
        ),
      );
      _mensajeExito = activo
          ? 'Cuenta reactivada correctamente.'
          : 'Cuenta deshabilitada correctamente.';
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  /// Consulta el historial de desactivaciones y reactivaciones de una cuenta
  /// (o de todas si `usuarioId` es null), propagando errores reales traducidos.
  Future<List<RegistroEstadoCuentaAdmin>> consultarHistorialEstadoCuenta({
    String? usuarioId,
    int limite = 50,
  }) async {
    try {
      return await servicio.listarHistorialEstadoCuenta(
        usuarioId: usuarioId,
        limite: limite,
      );
    } catch (error) {
      throw ErrorAdministracion(ServicioAdministracion.explicarError(error));
    }
  }

  /// Consulta el historial general de todas las acciones administrativas.
  Future<List<RegistroEstadoCuentaAdmin>> consultarAccionesAdministrativas({
    int limite = 100,
  }) async {
    try {
      return await servicio.listarAccionesAdministrativas(limite: limite);
    } catch (error) {
      throw ErrorAdministracion(ServicioAdministracion.explicarError(error));
    }
  }

  /// Calcula limites [desdeUtc, hastaExclusivaUtc) segun Ecuador continental (UTC-5).
  static ({DateTime? desdeUtc, DateTime? hastaExclusivaUtc})
  calcularLimitesEcuador(
    PeriodoHistorialAdmin periodo, {
    DateTime? ahoraUtc,
    DateTime? inicioPersonalizado,
    DateTime? finPersonalizado,
  }) {
    final referenciaUtc = (ahoraUtc ?? DateTime.now().toUtc()).toUtc();
    final hoyEcuador = referenciaUtc.subtract(const Duration(hours: 5));
    DateTime inicioDiaEcuador(DateTime fecha) => DateTime.utc(
      fecha.year,
      fecha.month,
      fecha.day,
    ).add(const Duration(hours: 5));

    final mananaEcuador = DateTime.utc(
      hoyEcuador.year,
      hoyEcuador.month,
      hoyEcuador.day,
    ).add(const Duration(days: 1, hours: 5));

    switch (periodo) {
      case PeriodoHistorialAdmin.hoy:
        return (
          desdeUtc: inicioDiaEcuador(hoyEcuador),
          hastaExclusivaUtc: mananaEcuador,
        );
      case PeriodoHistorialAdmin.ultimos7Dias:
        final inicio7 = DateTime.utc(
          hoyEcuador.year,
          hoyEcuador.month,
          hoyEcuador.day,
        ).subtract(const Duration(days: 6));
        return (
          desdeUtc: inicioDiaEcuador(inicio7),
          hastaExclusivaUtc: mananaEcuador,
        );
      case PeriodoHistorialAdmin.ultimos30Dias:
        final inicio30 = DateTime.utc(
          hoyEcuador.year,
          hoyEcuador.month,
          hoyEcuador.day,
        ).subtract(const Duration(days: 29));
        return (
          desdeUtc: inicioDiaEcuador(inicio30),
          hastaExclusivaUtc: mananaEcuador,
        );
      case PeriodoHistorialAdmin.todasLasFechas:
        return (desdeUtc: null, hastaExclusivaUtc: null);
      case PeriodoHistorialAdmin.personalizado:
        final inicio = inicioPersonalizado ?? hoyEcuador;
        final fin = finPersonalizado ?? inicio;
        final finExclusivo = DateTime.utc(
          fin.year,
          fin.month,
          fin.day,
        ).add(const Duration(days: 1, hours: 5));
        return (
          desdeUtc: inicioDiaEcuador(inicio),
          hastaExclusivaUtc: finExclusivo,
        );
    }
  }

  /// Carga el historial administrativo paginado por cursor compuesto.
  Future<void> cargarHistorialAcciones({bool reiniciar = true}) async {
    if (_cerrado) return;
    if (!reiniciar) {
      if (_cargandoHistorial ||
          _cargandoMasHistorial ||
          !_hayMasHistorial ||
          _accionesHistorial.isEmpty) {
        return;
      }
    }

    final int epoca = reiniciar
        ? ++_epocaConsultaHistorial
        : _epocaConsultaHistorial;

    DateTime? cursorFecha;
    String? cursorId;
    if (reiniciar) {
      _accionesHistorial = const [];
      _cargandoHistorial = true;
      _cargandoMasHistorial = false;
      _errorHistorial = null;
      _hayMasHistorial = false;
    } else {
      final ultimo = _accionesHistorial.last;
      cursorFecha = ultimo.fechaEvento?.toUtc();
      cursorId = ultimo.idAuditoria;
      _cargandoMasHistorial = true;
      _errorHistorial = null;
    }
    _notifySafe();

    try {
      final limites = calcularLimitesEcuador(
        _periodoHistorial,
        inicioPersonalizado: _rangoInicioHistorial,
        finPersonalizado: _rangoFinHistorial,
      );
      final pagina = await servicio.listarAccionesAdministrativasPaginado(
        busqueda: _busquedaHistorial,
        categoria: _categoriaHistorial,
        desdeUtc: limites.desdeUtc,
        hastaExclusivaUtc: limites.hastaExclusivaUtc,
        cursorFecha: cursorFecha,
        cursorId: cursorId,
        limite: tamanoPaginaHistorial,
      );
      if (_cerrado || epoca != _epocaConsultaHistorial) return;

      if (reiniciar) {
        _accionesHistorial = List.unmodifiable(pagina);
      } else {
        final existentes = _accionesHistorial.map((e) => e.idAuditoria).toSet();
        final combinados = <RegistroEstadoCuentaAdmin>[
          ..._accionesHistorial,
          ...pagina.where(
            (item) =>
                item.idAuditoria.isEmpty || existentes.add(item.idAuditoria),
          ),
        ];
        _accionesHistorial = List.unmodifiable(combinados);
      }
      _hayMasHistorial = pagina.length >= tamanoPaginaHistorial;
    } catch (error) {
      if (_cerrado || epoca != _epocaConsultaHistorial) return;
      _errorHistorial = ServicioAdministracion.explicarError(error);
    } finally {
      if (!_cerrado && epoca == _epocaConsultaHistorial) {
        _cargandoHistorial = false;
        _cargandoMasHistorial = false;
        _notifySafe();
      }
    }
  }

  /// Actualiza la busqueda de historial aplicando debounce y reiniciando paginacion.
  void actualizarBusquedaHistorial(
    String texto, {
    Duration debounce = const Duration(milliseconds: 350),
  }) {
    if (_cerrado) return;
    _busquedaHistorial = texto;
    _temporizadorBusquedaHistorial?.cancel();
    _notifySafe();
    if (debounce == Duration.zero) {
      unawaited(cargarHistorialAcciones(reiniciar: true));
      return;
    }
    _temporizadorBusquedaHistorial = Timer(debounce, () {
      if (!_cerrado) {
        unawaited(cargarHistorialAcciones(reiniciar: true));
      }
    });
  }

  /// Cambia el periodo del historial y reinicia la paginacion.
  Future<void> cambiarPeriodoHistorial(
    PeriodoHistorialAdmin periodo, {
    DateTime? inicioPersonalizado,
    DateTime? finPersonalizado,
  }) async {
    if (_cerrado) return;
    _temporizadorBusquedaHistorial?.cancel();
    _periodoHistorial = periodo;
    if (periodo == PeriodoHistorialAdmin.personalizado) {
      _rangoInicioHistorial = inicioPersonalizado;
      _rangoFinHistorial = finPersonalizado ?? inicioPersonalizado;
    } else {
      _rangoInicioHistorial = null;
      _rangoFinHistorial = null;
    }
    await cargarHistorialAcciones(reiniciar: true);
  }

  /// Cambia la categoria del historial y reinicia la paginacion.
  Future<void> cambiarCategoriaHistorial(
    CategoriaHistorialAdmin categoria,
  ) async {
    if (_cerrado) return;
    _temporizadorBusquedaHistorial?.cancel();
    _categoriaHistorial = categoria;
    await cargarHistorialAcciones(reiniciar: true);
  }

  /// Restaura filtros predeterminados del historial y recarga.
  Future<void> limpiarFiltrosHistorial() async {
    if (_cerrado) return;
    _temporizadorBusquedaHistorial?.cancel();
    _busquedaHistorial = '';
    _periodoHistorial = PeriodoHistorialAdmin.ultimos7Dias;
    _rangoInicioHistorial = null;
    _rangoFinHistorial = null;
    _categoriaHistorial = CategoriaHistorialAdmin.todas;
    await cargarHistorialAcciones(reiniciar: true);
  }

  Future<bool> guardarEspecialidad({
    String? idEspecialidad,
    required String nombre,
    String? descripcion,
  }) async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      await servicio.guardarEspecialidad(
        idEspecialidad: idEspecialidad,
        nombre: nombre,
        descripcion: descripcion,
      );
      if (_cerrado) return false;
      final lista = await servicio.listarEspecialidades();
      if (_cerrado) return false;
      _especialidades = List.unmodifiable(lista);
      _mensajeExito = idEspecialidad == null
          ? 'Especialidad creada correctamente.'
          : 'Especialidad actualizada correctamente.';
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  Future<bool> cambiarEstadoEspecialidad({
    required String idEspecialidad,
    required bool activa,
  }) async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      await servicio.cambiarEstadoEspecialidad(
        idEspecialidad: idEspecialidad,
        activa: activa,
      );
      if (_cerrado) return false;
      _especialidades = List.unmodifiable(
        _especialidades.map(
          (e) => e.id == idEspecialidad
              ? Especialidad(
                  id: e.id,
                  nombre: e.nombre,
                  descripcion: e.descripcion,
                  activa: activa,
                )
              : e,
        ),
      );
      _mensajeExito = activa ? 'Especialidad activada.' : 'Especialidad desactivada (se conservan sus relaciones históricas).';
      _notifySafe();
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        // Solo notificar si no lo hicimos ya en el try (evita doble notificación)
        if (!_notificando) {
          _notifySafe();
        }
      }
    }
  }

  Future<bool> corregirDatosUsuario({
    required String usuarioId,
    required String nombre,
    required String apellido,
    String? numeroRegistro,
  }) async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      await servicio.corregirDatosUsuario(
        usuarioId: usuarioId,
        nombre: nombre,
        apellido: apellido,
        numeroRegistro: numeroRegistro,
      );
      if (_cerrado) return false;
      _mensajeExito = 'Información actualizada y auditada correctamente.';
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  /// Edita los campos de un profesional desde administración conservando su historial.
  Future<bool> editarProfesionalCompleto({
    required String usuarioId,
    String? nombre,
    String? apellido,
    String? especialidadId,
    List<String>? especialidadesIds,
    String? numeroRegistro,
    String? descripcion,
    int? aniosExperiencia,
    String? telefonoContacto,
    String? modalidad,
    String? direccionConsultorio,
    String? fotoUrl,
  }) async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      await servicio.editarProfesionalCompleto(
        usuarioId: usuarioId,
        nombre: nombre,
        apellido: apellido,
        especialidadId: especialidadId,
        especialidadesIds: especialidadesIds,
        numeroRegistro: numeroRegistro,
        descripcion: descripcion,
        aniosExperiencia: aniosExperiencia,
        telefonoContacto: telefonoContacto,
        modalidad: modalidad,
        direccionConsultorio: direccionConsultorio,
        fotoUrl: fotoUrl,
      );
      if (_cerrado) return false;
      _profesionales = List.unmodifiable(
        _profesionales.map((p) {
          if (p.idUsuario != usuarioId) return p;
          return p.copyWith(
            nombre: nombre?.trim().isNotEmpty == true ? nombre!.trim() : null,
            apellido: apellido?.trim().isNotEmpty == true
                ? apellido!.trim()
                : null,
            numeroRegistro: numeroRegistro?.trim().isNotEmpty == true
                ? numeroRegistro!.trim()
                : null,
            descripcion: descripcion?.trim().isNotEmpty == true
                ? descripcion!.trim()
                : null,
            aniosExperiencia: aniosExperiencia,
            telefonoContacto: telefonoContacto?.trim().isNotEmpty == true
                ? telefonoContacto!.trim()
                : null,
            modalidad: modalidad?.trim().isNotEmpty == true
                ? modalidad!.trim()
                : null,
            direccionConsultorio:
                direccionConsultorio?.trim().isNotEmpty == true
                ? direccionConsultorio!.trim()
                : null,
            fotoUrl: fotoUrl?.trim().isNotEmpty == true
                ? fotoUrl!.trim()
                : null,
          );
        }),
      );
      _mensajeExito = 'Profesional actualizado correctamente.';
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  /// Sube una fotografia para un profesional (variante administrativa).
  Future<String?> subirFotoProfesionalAdmin({
    required String usuarioIdObjetivo,
    required Uint8List bytesImagen,
  }) async {
    if (_cerrado || ocupado) return null;
    _estaProcesando = true;
    _mensajeError = null;
    _notifySafe();

    try {
      final url = await servicio.subirFotoProfesionalAdmin(
        usuarioIdObjetivo: usuarioIdObjetivo,
        bytesImagen: bytesImagen,
      );
      if (_cerrado) return null;
      _mensajeExito = 'Fotografía actualizada correctamente.';
      return url;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return null;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  /// Actualiza la direccion y coordenadas de un profesional desde administracion.
  Future<bool> actualizarUbicacionProfesional({
    required String usuarioId,
    String? direccionConsultorio,
    double? latitud,
    double? longitud,
  }) async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      await servicio.actualizarUbicacionProfesional(
        usuarioId: usuarioId,
        direccionConsultorio: direccionConsultorio,
        latitud: latitud,
        longitud: longitud,
      );
      if (_cerrado) return false;
      _profesionales = List.unmodifiable(
        _profesionales.map((p) {
          if (p.idUsuario != usuarioId) return p;
          return p.copyWith(
            direccionConsultorio:
                direccionConsultorio?.trim().isNotEmpty == true
                ? direccionConsultorio!.trim()
                : null,
          );
        }),
      );
      _mensajeExito = 'Ubicación actualizada correctamente.';
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  /// Consulta el historial de auditoria administrativa de un profesional.
  Future<List<EntradaAuditoriaProfesional>>
  obtenerHistorialAuditoriaProfesional({
    required String usuarioId,
    int limite = 50,
    int offset = 0,
  }) async {
    try {
      return await servicio.obtenerHistorialAuditoriaProfesional(
        usuarioId: usuarioId,
        limite: limite,
        offset: offset,
      );
    } catch (error) {
      throw ErrorAdministracion(ServicioAdministracion.explicarError(error));
    }
  }

  String generarCsvCitas() => servicio.exportarCitasCsv(_citas);

  /// Carga los datos propios del administrador autenticado.
  Future<void> cargarPerfilPropio() async {
    if (_cerrado) return;
    try {
      final perfil = await servicio.obtenerPerfilAdministradorPropio();
      if (_cerrado) return;
      _perfilPropio = perfil;
      _notifySafe();
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
        _notifySafe();
      }
    }
  }

  /// Actualiza el nombre y apellido del administrador autenticado.
  Future<bool> actualizarNombreApellidoPropio({
    required String nombre,
    required String apellido,
  }) async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      final perfil = await servicio.actualizarNombreApellidoPropio(
        nombre: nombre,
        apellido: apellido,
      );
      if (_cerrado) return false;
      _perfilPropio = perfil;
      _mensajeExito = 'Perfil actualizado correctamente.';
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  /// Sube o reemplaza la fotografia propia del administrador.
  Future<bool> subirFotoAdministrador(Uint8List bytesImagen) async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      final perfil = await servicio.subirFotoAdministrador(bytesImagen);
      if (_cerrado) return false;
      _perfilPropio = perfil;
      _mensajeExito = 'Fotografía actualizada correctamente.';
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  /// Elimina la fotografia propia del administrador.
  Future<bool> eliminarFotoAdministrador() async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      final perfil = await servicio.eliminarFotoAdministrador();
      if (_cerrado) return false;
      _perfilPropio = perfil;
      _mensajeExito = 'Fotografía eliminada correctamente.';
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  /// Carga la lista de administradores registrados.
  Future<void> cargarAdministradores() async {
    if (_cerrado || _estaCargando) return;
    _estaCargando = true;
    _mensajeError = null;
    _notifySafe();

    try {
      final lista = await servicio.listarAdministradores();
      if (_cerrado) return;
      _administradores = List.unmodifiable(lista);
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
    } finally {
      if (!_cerrado) {
        _estaCargando = false;
        _notifySafe();
      }
    }
  }

  /// Busca una cuenta por correo exacto para evaluar si puede recibir rol administrador.
  Future<CuentaCandidataAdmin?> buscarCuentaParaAdmin(String correo) async {
    if (_cerrado || _busquedaCandidatoActiva) return null;
    _busquedaCandidatoActiva = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      final resultado = await servicio.buscarCuentaParaAdminPorCorreo(correo);
      if (_cerrado) return null;
      _candidatoAdmin = resultado;
      return resultado;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return null;
    } finally {
      if (!_cerrado) {
        _busquedaCandidatoActiva = false;
        _notifySafe();
      }
    }
  }

  void limpiarCandidatoAdmin() {
    if (_cerrado) return;
    _candidatoAdmin = null;
    _notifySafe();
  }

  /// Asigna el rol administrador a la cuenta indicada y recarga la lista.
  Future<bool> asignarRolAdministrador(String usuarioId) async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      await servicio.asignarRolAdministrador(usuarioId);
      if (_cerrado) return false;
      final lista = await servicio.listarAdministradores();
      if (_cerrado) return false;
      _administradores = List.unmodifiable(lista);
      _candidatoAdmin = null;
      _mensajeExito = 'Rol de administrador asignado. La cuenta deberá iniciar sesión nuevamente para activar el acceso.';
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  /// Retira los permisos administrativos de una cuenta y la convierte en paciente.
  Future<bool> cambiarAdministradorAPaciente(String usuarioId) async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      await servicio.cambiarAdministradorAPaciente(usuarioId);
      if (_cerrado) return false;
      final lista = await servicio.listarAdministradores();
      if (_cerrado) return false;
      _administradores = List.unmodifiable(lista);
      if (_candidatoAdmin != null && _candidatoAdmin!.idUsuario == usuarioId) {
        _candidatoAdmin = null;
      }
      _mensajeExito = 'La cuenta cambió a paciente. Deberá iniciar sesión nuevamente para actualizar su acceso.';
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  /// Carga el estado y los casos de Validacion automatica — Demostracion.
  Future<void> cargarValidacionDemo() async {
    if (_cerrado || _estaCargando) return;
    _estaCargando = true;
    _mensajeError = null;
    _notifySafe();

    try {
      final estado = await servicio.obtenerEstadoValidacionDemo();
      if (_cerrado) return;
      _estadoValidacionDemo = estado;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
    } finally {
      if (!_cerrado) {
        _estaCargando = false;
        _notifySafe();
      }
    }
  }

  /// Activa o desactiva el interruptor persistente de validacion automatica demo.
  Future<bool> cambiarValidacionAutomaticaDemo(bool activa) async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      final estado = await servicio.cambiarValidacionAutomaticaDemo(activa);
      if (_cerrado) return false;
      _estadoValidacionDemo = estado;
      _mensajeExito = activa
          ? 'Validación automática de demostración activada.'
          : 'Validación automática de demostración desactivada.';
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  /// Agrega una solicitud ficticia dentro del entorno aislado de demostracion.
  Future<bool> crearSolicitudDemoValidacion({
    required String numeroIdentificacion,
    required String nombreCompleto,
    required String numeroRegistro,
    required String titulo,
  }) async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      final estado = await servicio.crearSolicitudDemoValidacion(
        numeroIdentificacion: numeroIdentificacion,
        nombreCompleto: nombreCompleto,
        numeroRegistro: numeroRegistro,
        titulo: titulo,
      );
      if (_cerrado) return false;
      _estadoValidacionDemo = estado;
      _mensajeExito = 'Solicitud ficticia registrada en la demostración.';
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  /// Restablece los cuatro casos iniciales.
  Future<bool> reiniciarCasosDemoValidacion() async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      final estado = await servicio.reiniciarCasosDemoValidacion();
      if (_cerrado) return false;
      _estadoValidacionDemo = estado;
      _mensajeExito = 'Casos restablecidos.';
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  /// Corrige manualmente el resultado de una accion automatica.
  Future<bool> corregirResultadoValidacionAutomatica({
    required String idSolicitud,
    required String nuevoEstado,
    required String motivo,
  }) async {
    if (_cerrado || ocupado) return false;
    _estaProcesando = true;
    _mensajeError = null;
    _mensajeExito = null;
    _notifySafe();

    try {
      final estado = await servicio.corregirResultadoValidacionAutomatica(
        idSolicitud: idSolicitud,
        nuevoEstado: nuevoEstado,
        motivo: motivo,
      );
      if (_cerrado) return false;
      _estadoValidacionDemo = estado;
      _mensajeExito = 'Resultado corregido y auditado correctamente.';
      return true;
    } catch (error) {
      if (!_cerrado) {
        _mensajeError = ServicioAdministracion.explicarError(error);
      }
      return false;
    } finally {
      if (!_cerrado) {
        _estaProcesando = false;
        _notifySafe();
      }
    }
  }

  @override
  void dispose() {
    _cerrado = true;
    _temporizadorBusquedaHistorial?.cancel();
    // Evitar que dispose() lance excepciones si hay listeners colgados
    try {
      super.dispose();
    } catch (_) {
      // Ignorar errores en dispose (p.ej. _dependents.isEmpty)
    }
  }
}
