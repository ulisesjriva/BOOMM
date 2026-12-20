import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/main.dart';
import 'package:boom/modelos/perfil_usuario.dart';
import 'package:boom/modulos/administrador/vistas/pantalla_inicio_administrador.dart';
import 'package:boom/modulos/autenticacion/controladores/controlador_inicio_sesion.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_inicio_sesion.dart';
import 'package:boom/modulos/autenticacion/servicios/servicio_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_carga.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_estado_cuenta.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_iniciar_sesion.dart';
import 'package:boom/modulos/autenticacion/vistas/pantalla_opciones_acceso.dart';
import 'package:boom/modulos/paciente/vistas/pantalla_inicio_paciente.dart';
import 'package:boom/modulos/profesional/vistas/pantalla_inicio_profesional.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

class _ServicioInicioSesionOAuthFalso extends ServicioInicioSesion {
  _ServicioInicioSesionOAuthFalso({this.alIniciarConCorreo});

  final Future<PerfilUsuario> Function(String correo, String clave)?
  alIniciarConCorreo;

  int llamadasGoogle = 0;

  @override
  Future<void> iniciarConGoogle() async {
    llamadasGoogle++;
  }

  @override
  Future<PerfilUsuario> iniciarSesionPaciente({
    required String correo,
    required String clave,
  }) async {
    if (alIniciarConCorreo != null) {
      return alIniciarConCorreo!(correo, clave);
    }
    throw const ErrorInicioSesion('Método no configurado en prueba.');
  }
}

class _ServicioSesionOAuthFalso extends ServicioSesion {
  _ServicioSesionOAuthFalso({
    required this.resultadoActual,
    this.esperaResolucion,
  });

  ResultadoResolucionSesion resultadoActual;
  Completer<ResultadoResolucionSesion>? esperaResolucion;
  int llamadasResolver = 0;

  @override
  Future<ResultadoResolucionSesion> resolverSesionActual() async {
    llamadasResolver++;
    if (esperaResolucion != null) {
      return esperaResolucion!.future;
    }
    return resultadoActual;
  }
}

class _ObservadorNavegacionPrueba extends NavigatorObserver {
  final List<Route<dynamic>> rutasPush = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    rutasPush.add(route);
  }
}

User _crearUsuarioPrueba({
  String id = 'pac-oauth-1',
  required Map<String, dynamic> appMetadata,
  List<UserIdentity>? identidades,
}) {
  return User(
    id: id,
    appMetadata: appMetadata,
    userMetadata: const {'nombre': 'Ana', 'apellido': 'Mora'},
    aud: 'authenticated',
    email: 'ana.mora@ejemplo.com',
    createdAt: '2026-12-18T10:00:00Z',
    emailConfirmedAt: '2026-12-18T10:01:00Z',
    identities: identidades,
  );
}

Session _crearSesionPrueba(User usuario) {
  return Session(
    accessToken: 'token-simulado-prueba',
    tokenType: 'bearer',
    user: usuario,
  );
}

const _perfilPaciente = PerfilUsuario(
  id: 'pac-oauth-1',
  nombre: 'Ana',
  apellido: 'Mora',
  correo: 'ana.mora@ejemplo.com',
  rol: 'paciente',
  aprobacion: 'no_aplica',
  cuentaActiva: true,
);

const _perfilProfesional = PerfilUsuario(
  id: 'prof-oauth-1',
  nombre: 'Carlos',
  apellido: 'Vega',
  correo: 'carlos.vega@ejemplo.com',
  rol: 'profesional',
  aprobacion: 'aprobado',
  cuentaActiva: true,
);

const _perfilAdmin = PerfilUsuario(
  id: 'admin-oauth-1',
  nombre: 'Elena',
  apellido: 'Ríos',
  correo: 'elena.rios@ejemplo.com',
  rol: 'administrador',
  aprobacion: 'no_aplica',
  cuentaActiva: true,
);

const _perfilInactivo = PerfilUsuario(
  id: 'pac-inactivo-1',
  nombre: 'Luis',
  apellido: 'Paz',
  correo: 'luis.paz@ejemplo.com',
  rol: 'paciente',
  aprobacion: 'no_aplica',
  cuentaActiva: false,
);

Future<void> _completarCargaApp(WidgetTester probador) async {
  final contexto = probador.element(find.byType(PantallaCarga));
  await probador.runAsync(() async {
    await precacheImage(
      const AssetImage('assets/imagenes/icono_psicobloom.png'),
      contexto,
    );
  });
  await probador.pump(const Duration(milliseconds: 1600));
  await probador.pumpAndSettle();
}

void _configurarPantallaMovil(WidgetTester probador) {
  probador.view.physicalSize = const Size(1080, 2400);
  probador.view.devicePixelRatio = 2;
  addTearDown(probador.view.resetPhysicalSize);
  addTearDown(probador.view.resetDevicePixelRatio);
}

void main() {
  group('ControladorInicioSesion - Detección de proveedor Google y retorno OAuth', () {
    test(
      'Reconoce usuario creado con email que posteriormente vinculó Google (PF-01.4)',
      () {
        final usuarioVinculado = _crearUsuarioPrueba(
          appMetadata: const {
            'provider': 'email',
            'providers': ['email', 'google'],
          },
          identidades: const [
            UserIdentity(
              id: 'id-email',
              userId: 'pac-oauth-1',
              identityData: null,
              identityId: 'id-email',
              provider: 'email',
              createdAt: '2026-12-18T10:00:00Z',
              lastSignInAt: '2026-12-18T10:05:00Z',
            ),
            UserIdentity(
              id: 'id-google',
              userId: 'pac-oauth-1',
              identityData: null,
              identityId: 'id-google',
              provider: 'google',
              createdAt: '2026-12-18T10:10:00Z',
              lastSignInAt: '2026-12-18T10:10:00Z',
            ),
          ],
        );

        final usuarioSoloIdentidad = _crearUsuarioPrueba(
          appMetadata: const {'provider': 'email'},
          identidades: const [
            UserIdentity(
              id: 'id-google-2',
              userId: 'pac-oauth-1',
              identityData: null,
              identityId: 'id-google-2',
              provider: 'google',
              createdAt: '2026-12-18T10:10:00Z',
              lastSignInAt: '2026-12-18T10:10:00Z',
            ),
          ],
        );

        final usuarioSoloCorreo = _crearUsuarioPrueba(
          appMetadata: const {
            'provider': 'email',
            'providers': ['email'],
          },
        );

        expect(
          ControladorInicioSesion.usuarioTieneProveedorGoogle(usuarioVinculado),
          isTrue,
        );
        expect(
          ControladorInicioSesion.usuarioTieneProveedorGoogle(
            usuarioSoloIdentidad,
          ),
          isTrue,
        );
        expect(
          ControladorInicioSesion.usuarioTieneProveedorGoogle(
            usuarioSoloCorreo,
          ),
          isFalse,
        );
        expect(
          ControladorInicioSesion.usuarioTieneProveedorGoogle(null),
          isFalse,
        );
      },
    );

    test(
      'Resuelve el perfil existente al recibir signedIn tras Google OAuth con cuenta email vinculada y mantiene carga durante la verificación',
      () async {
        final flujoAuth = StreamController<AuthState>.broadcast();
        final esperaPerfil = Completer<ResultadoResolucionSesion>();
        final servicioSesion = _ServicioSesionOAuthFalso(
          resultadoActual: const ResultadoResolucionSesion.autenticado(
            _perfilPaciente,
          ),
          esperaResolucion: esperaPerfil,
        );
        final controlador = ControladorInicioSesion(
          servicio: _ServicioInicioSesionOAuthFalso(),
          servicioSesion: servicioSesion,
          flujoEstadoAuth: flujoAuth.stream,
        );
        addTearDown(() async {
          controlador.dispose();
          await flujoAuth.close();
        });

        final inicioOk = await controlador.iniciarConGoogle();
        expect(inicioOk, isTrue);
        expect(controlador.estaCargando, isFalse);

        // Simula llegada del enlace de retorno OAuth antes de completar intercambio.
        ControladorInicioSesion.notificarRetornoOAuthRecibido();
        expect(controlador.verificandoSesionGoogle, isTrue);
        expect(controlador.estaCargando, isTrue);

        // Supabase Auth emite signedIn con provider='email' y providers=['email','google'].
        final usuarioVinculado = _crearUsuarioPrueba(
          appMetadata: const {
            'provider': 'email',
            'providers': ['email', 'google'],
          },
        );
        flujoAuth.add(
          AuthState(
            AuthChangeEvent.signedIn,
            _crearSesionPrueba(usuarioVinculado),
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(servicioSesion.llamadasResolver, 1);
        expect(controlador.estaCargando, isTrue);
        expect(controlador.perfilGoogle, isNull);

        // Un segundo evento duplicado no dispara otra resolución.
        flujoAuth.add(
          AuthState(
            AuthChangeEvent.signedIn,
            _crearSesionPrueba(usuarioVinculado),
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(servicioSesion.llamadasResolver, 1);

        esperaPerfil.complete(
          const ResultadoResolucionSesion.autenticado(_perfilPaciente),
        );
        await Future<void>.delayed(Duration.zero);

        expect(controlador.perfilGoogle, same(_perfilPaciente));
        expect(
          controlador.resultadoGoogle?.estado,
          EstadoResolucionSesion.autenticado,
        );
        expect(controlador.mensajeError, isNull);
      },
    );

    test(
      'Al reanudar la app desde el navegador recupera una sesión Google ya activa sin duplicar llamadas',
      () async {
        final flujoAuth = StreamController<AuthState>.broadcast();
        final usuarioVinculado = _crearUsuarioPrueba(
          appMetadata: const {
            'provider': 'email',
            'providers': ['email', 'google'],
          },
        );
        var sesionActiva = false;
        final servicioSesion = _ServicioSesionOAuthFalso(
          resultadoActual: const ResultadoResolucionSesion.autenticado(
            _perfilPaciente,
          ),
        );
        final controlador = ControladorInicioSesion(
          servicio: _ServicioInicioSesionOAuthFalso(),
          servicioSesion: servicioSesion,
          flujoEstadoAuth: flujoAuth.stream,
          haySesionActiva: () => sesionActiva,
          obtenerUsuarioActual: () => sesionActiva ? usuarioVinculado : null,
        );
        addTearDown(() async {
          controlador.dispose();
          await flujoAuth.close();
        });

        await controlador.iniciarConGoogle();

        // El usuario regresa al reanudar Android cuando la sesión ya existe.
        sesionActiva = true;
        controlador.verificarSesionAlReanudar();
        controlador.verificarSesionAlReanudar();
        await Future<void>.delayed(Duration.zero);

        expect(servicioSesion.llamadasResolver, 1);
        expect(controlador.perfilGoogle, same(_perfilPaciente));
      },
    );

    test(
      'Comunica errores o cancelación de OAuth en español y permite reintentar sin acumular listeners',
      () async {
        final flujoAuth = StreamController<AuthState>.broadcast();
        final servicioOAuth = _ServicioInicioSesionOAuthFalso();
        final servicioSesion = _ServicioSesionOAuthFalso(
          resultadoActual: const ResultadoResolucionSesion.autenticado(
            _perfilPaciente,
          ),
        );
        final controlador = ControladorInicioSesion(
          servicio: servicioOAuth,
          servicioSesion: servicioSesion,
          flujoEstadoAuth: flujoAuth.stream,
        );
        addTearDown(() async {
          controlador.dispose();
          await flujoAuth.close();
        });

        // Primer intento: cancelado por el usuario en Google.
        expect(await controlador.iniciarConGoogle(), isTrue);
        flujoAuth.addError(
          const AuthException(
            'User denied access',
            code: 'access_denied',
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(controlador.estaCargando, isFalse);
        expect(controlador.perfilGoogle, isNull);
        expect(
          controlador.mensajeError,
          'Se canceló el inicio de sesión con Google. Puedes intentarlo nuevamente cuando quieras.',
        );
        expect(
          controlador.tomarErrorGoogle(),
          'Se canceló el inicio de sesión con Google. Puedes intentarlo nuevamente cuando quieras.',
        );
        // El error se consume una sola vez.
        expect(controlador.tomarErrorGoogle(), isNull);

        // Segundo intento: exitoso, sin acumular múltiples suscripciones.
        expect(await controlador.iniciarConGoogle(), isTrue);
        final usuarioGoogle = _crearUsuarioPrueba(
          appMetadata: const {
            'provider': 'google',
            'providers': ['google'],
          },
        );
        flujoAuth.add(
          AuthState(AuthChangeEvent.signedIn, _crearSesionPrueba(usuarioGoogle)),
        );
        await Future<void>.delayed(Duration.zero);

        expect(servicioOAuth.llamadasGoogle, 2);
        expect(servicioSesion.llamadasResolver, 1);
        expect(controlador.perfilGoogle, same(_perfilPaciente));
      },
    );

    test(
      'Iniciar sesión con correo cancela cualquier espera previa de Google para evitar interferencias',
      () async {
        final flujoAuth = StreamController<AuthState>.broadcast();
        final servicioSesion = _ServicioSesionOAuthFalso(
          resultadoActual: const ResultadoResolucionSesion.autenticado(
            _perfilPaciente,
          ),
        );
        final usuarioVinculado = _crearUsuarioPrueba(
          appMetadata: const {
            'provider': 'email',
            'providers': ['email', 'google'],
          },
        );
        final servicio = _ServicioInicioSesionOAuthFalso(
          alIniciarConCorreo: (correo, clave) async {
            flujoAuth.add(
              AuthState(
                AuthChangeEvent.signedIn,
                _crearSesionPrueba(usuarioVinculado),
              ),
            );
            return _perfilPaciente;
          },
        );
        final controlador = ControladorInicioSesion(
          servicio: servicio,
          servicioSesion: servicioSesion,
          flujoEstadoAuth: flujoAuth.stream,
        );
        addTearDown(() async {
          controlador.dispose();
          await flujoAuth.close();
        });

        // Usuario abrió Google, regresó atrás y decidió usar correo y clave.
        await controlador.iniciarConGoogle();
        final perfil = await controlador.iniciarSesion(
          correo: 'ana.mora@ejemplo.com',
          clave: 'ClaveSegura2026!',
        );

        expect(perfil, same(_perfilPaciente));
        expect(servicioSesion.llamadasResolver, 0);
        expect(controlador.perfilGoogle, isNull);
      },
    );
  });

  group('Navegación automática en pantallas tras retorno de Google OAuth', () {
    testWidgets(
      'PantallaIniciarSesion navega automáticamente al inicio del Paciente tras Google OAuth con cuenta email vinculada sin duplicar rutas',
      (WidgetTester probador) async {
        _configurarPantallaMovil(probador);
        final flujoAuth = StreamController<AuthState>.broadcast();
        final observador = _ObservadorNavegacionPrueba();
        final servicioSesion = _ServicioSesionOAuthFalso(
          resultadoActual: const ResultadoResolucionSesion.autenticado(
            _perfilPaciente,
          ),
        );
        final controlador = ControladorInicioSesion(
          servicio: _ServicioInicioSesionOAuthFalso(),
          servicioSesion: servicioSesion,
          flujoEstadoAuth: flujoAuth.stream,
        );
        addTearDown(() async {
          controlador.dispose();
          await flujoAuth.close();
        });

        await probador.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            navigatorObservers: [observador],
            home: PantallaIniciarSesion(
              servicioSesion: servicioSesion,
              controlador: controlador,
            ),
          ),
        );
        await probador.pumpAndSettle();
        final pushIniciales = observador.rutasPush.length;

        final botonGoogle = find.widgetWithText(
          OutlinedButton,
          'Continuar con Google',
        );
        await probador.ensureVisible(botonGoogle);
        await probador.tap(botonGoogle);
        await probador.pump();

        final usuarioVinculado = _crearUsuarioPrueba(
          appMetadata: const {
            'provider': 'email',
            'providers': ['email', 'google'],
          },
        );
        flujoAuth.add(
          AuthState(
            AuthChangeEvent.signedIn,
            _crearSesionPrueba(usuarioVinculado),
          ),
        );
        await probador.pumpAndSettle();

        expect(find.byType(PantallaInicioPaciente), findsOneWidget);
        expect(find.byType(PantallaIniciarSesion), findsNothing);
        expect(observador.rutasPush.length, pushIniciales + 1);

        await probador.pumpWidget(const SizedBox.shrink());
        await probador.pumpAndSettle();
      },
    );

    testWidgets(
      'PantallaIniciarSesion dirige al rol Profesional o Administrador según el perfil resuelto',
      (WidgetTester probador) async {
        _configurarPantallaMovil(probador);
        final flujoAuthProf = StreamController<AuthState>.broadcast();
        final servicioSesionProf = _ServicioSesionOAuthFalso(
          resultadoActual: const ResultadoResolucionSesion.autenticado(
            _perfilProfesional,
          ),
        );
        final controladorProf = ControladorInicioSesion(
          servicio: _ServicioInicioSesionOAuthFalso(),
          servicioSesion: servicioSesionProf,
          flujoEstadoAuth: flujoAuthProf.stream,
        );
        addTearDown(() async {
          controladorProf.dispose();
          await flujoAuthProf.close();
        });

        await probador.pumpWidget(
          MaterialApp(
            key: const ValueKey('appOAuthProfesional'),
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaIniciarSesion(
              servicioSesion: servicioSesionProf,
              controlador: controladorProf,
            ),
          ),
        );
        await probador.pumpAndSettle();

        final botonGoogleProf = find.widgetWithText(
          OutlinedButton,
          'Continuar con Google',
        );
        await probador.ensureVisible(botonGoogleProf);
        await probador.tap(botonGoogleProf);
        await probador.pump();

        flujoAuthProf.add(
          AuthState(
            AuthChangeEvent.signedIn,
            _crearSesionPrueba(
              _crearUsuarioPrueba(
                id: _perfilProfesional.id,
                appMetadata: const {
                  'provider': 'google',
                  'providers': ['google'],
                },
              ),
            ),
          ),
        );
        await probador.pumpAndSettle();

        expect(find.byType(PantallaInicioProfesional), findsOneWidget);
        expect(find.byType(PantallaIniciarSesion), findsNothing);

        // Desmonta el primer MaterialApp y su Navigator antes del segundo rol.
        await probador.pumpWidget(const SizedBox.shrink());
        await probador.pumpAndSettle();

        // Ahora comprueba el rol Administrador desde PantallaOpcionesAcceso.
        final flujoAuthAdmin = StreamController<AuthState>.broadcast();
        final servicioSesionAdmin = _ServicioSesionOAuthFalso(
          resultadoActual: const ResultadoResolucionSesion.autenticado(
            _perfilAdmin,
          ),
        );
        final controladorAdmin = ControladorInicioSesion(
          servicio: _ServicioInicioSesionOAuthFalso(),
          servicioSesion: servicioSesionAdmin,
          flujoEstadoAuth: flujoAuthAdmin.stream,
        );
        addTearDown(() async {
          controladorAdmin.dispose();
          await flujoAuthAdmin.close();
        });

        await probador.pumpWidget(
          MaterialApp(
            key: const ValueKey('appOAuthAdministrador'),
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaOpcionesAcceso(
              servicioSesion: servicioSesionAdmin,
              controlador: controladorAdmin,
            ),
          ),
        );
        await probador.pumpAndSettle();
        expect(find.byType(PantallaOpcionesAcceso), findsOneWidget);

        final botonGoogleAdmin = find.widgetWithText(
          OutlinedButton,
          'Continuar con Google',
        );
        await probador.ensureVisible(botonGoogleAdmin);
        await probador.tap(botonGoogleAdmin);
        await probador.pump();

        flujoAuthAdmin.add(
          AuthState(
            AuthChangeEvent.signedIn,
            _crearSesionPrueba(
              _crearUsuarioPrueba(
                id: _perfilAdmin.id,
                appMetadata: const {
                  'provider': 'email',
                  'providers': ['email', 'google'],
                },
              ),
            ),
          ),
        );
        await probador.pumpAndSettle();

        expect(find.byType(PantallaInicioAdministrador), findsOneWidget);
        expect(find.byType(PantallaOpcionesAcceso), findsNothing);

        await probador.pumpWidget(const SizedBox.shrink());
        await probador.pumpAndSettle();
      },
    );

    testWidgets(
      'PantallaIniciarSesion muestra error comprensible si OAuth falla o la cuenta está inactiva dirige a PantallaEstadoCuenta',
      (WidgetTester probador) async {
        _configurarPantallaMovil(probador);
        final flujoAuth = StreamController<AuthState>.broadcast();
        final servicioSesion = _ServicioSesionOAuthFalso(
          resultadoActual: const ResultadoResolucionSesion.cuentaInactiva(
            perfil: _perfilInactivo,
          ),
        );
        final controlador = ControladorInicioSesion(
          servicio: _ServicioInicioSesionOAuthFalso(),
          servicioSesion: servicioSesion,
          flujoEstadoAuth: flujoAuth.stream,
        );
        addTearDown(() async {
          controlador.dispose();
          await flujoAuth.close();
        });

        await probador.pumpWidget(
          MaterialApp(
            theme: TemaPsicobloom.obtenerTema(),
            home: PantallaIniciarSesion(
              servicioSesion: servicioSesion,
              controlador: controlador,
            ),
          ),
        );
        await probador.pumpAndSettle();

        final botonGoogle = find.widgetWithText(
          OutlinedButton,
          'Continuar con Google',
        );
        await probador.ensureVisible(botonGoogle);
        await probador.tap(botonGoogle);
        await probador.pump();

        // Error real de cancelación: permanece en inicio de sesión con mensaje claro.
        flujoAuth.addError(
          const AuthException('Access denied', code: 'access_denied'),
        );
        await probador.pumpAndSettle();

        expect(
          find.text(
            'Se canceló el inicio de sesión con Google. Puedes intentarlo nuevamente cuando quieras.',
          ),
          findsOneWidget,
        );
        expect(find.byType(PantallaIniciarSesion), findsOneWidget);

        // Reintento con cuenta inactiva: dirige a PantallaEstadoCuenta.
        await probador.tap(botonGoogle);
        await probador.pump();
        flujoAuth.add(
          AuthState(
            AuthChangeEvent.signedIn,
            _crearSesionPrueba(
              _crearUsuarioPrueba(
                id: _perfilInactivo.id,
                appMetadata: const {
                  'provider': 'google',
                  'providers': ['google'],
                },
              ),
            ),
          ),
        );
        await probador.pumpAndSettle();

        expect(find.byType(PantallaEstadoCuenta), findsOneWidget);
        expect(find.text('Cuenta inactiva'), findsOneWidget);

        await probador.pumpWidget(const SizedBox.shrink());
        await probador.pumpAndSettle();
      },
    );

    testWidgets(
      'AplicacionPsicoBloom recupera sesión al reiniciar y procesa retorno OAuth en arranque en frío sin pantallas intermedias inválidas',
      (WidgetTester probador) async {
        _configurarPantallaMovil(probador);

        // Caso 1: Recuperación directa al reiniciar la aplicación.
        final servicioSesionRecuperada = _ServicioSesionOAuthFalso(
          resultadoActual: const ResultadoResolucionSesion.autenticado(
            _perfilPaciente,
          ),
        );
        await probador.pumpWidget(
          AplicacionPsicoBloom(
            flujoEnlaces: const Stream<Uri>.empty(),
            servicioSesion: servicioSesionRecuperada,
          ),
        );
        await _completarCargaApp(probador);

        expect(find.byType(PantallaInicioPaciente), findsOneWidget);
        expect(find.byType(PantallaOpcionesAcceso), findsNothing);
        expect(find.byType(PantallaIniciarSesion), findsNothing);

        await probador.pumpWidget(const SizedBox.shrink());
        await probador.pumpAndSettle();

        // Caso 2: Retorno OAuth en arranque en frío (Android recreó el proceso).
        final flujoAuthFrio = StreamController<AuthState>.broadcast();
        final servicioSesionFrio = _ServicioSesionOAuthFalso(
          resultadoActual: const ResultadoResolucionSesion.sinSesion(),
        );
        addTearDown(flujoAuthFrio.close);

        await probador.pumpWidget(
          AplicacionPsicoBloom(
            flujoEnlaces: const Stream<Uri>.empty(),
            obtenerEnlaceInicial: () async =>
                Uri.parse('psicobloom://acceso/?code=codigo_pkce_prueba'),
            flujoEstadoAuth: flujoAuthFrio.stream,
            servicioSesion: servicioSesionFrio,
          ),
        );

        // El intercambio PKCE termina mientras aún se muestra PantallaCarga.
        servicioSesionFrio.resultadoActual =
            const ResultadoResolucionSesion.autenticado(_perfilPaciente);
        flujoAuthFrio.add(
          AuthState(
            AuthChangeEvent.signedIn,
            _crearSesionPrueba(
              _crearUsuarioPrueba(
                appMetadata: const {
                  'provider': 'email',
                  'providers': ['email', 'google'],
                },
              ),
            ),
          ),
        );
        await _completarCargaApp(probador);

        expect(find.byType(PantallaInicioPaciente), findsOneWidget);
        expect(find.text('Enlace no válido'), findsNothing);
        expect(find.byType(PantallaOpcionesAcceso), findsNothing);

        await probador.pumpWidget(const SizedBox.shrink());
        await probador.pumpAndSettle();

        // Caso 3: Callback OAuth cancelado/con error no abre pantalla de enlace inválido.
        final enlacesError = StreamController<Uri>();
        addTearDown(enlacesError.close);
        final servicioSinSesion = _ServicioSesionOAuthFalso(
          resultadoActual: const ResultadoResolucionSesion.sinSesion(),
        );
        await probador.pumpWidget(
          AplicacionPsicoBloom(
            flujoEnlaces: enlacesError.stream,
            servicioSesion: servicioSinSesion,
          ),
        );
        await _completarCargaApp(probador);
        expect(find.byType(PantallaOpcionesAcceso), findsOneWidget);

        enlacesError.add(
          Uri.parse(
            'psicobloom://acceso/?error=access_denied&error_description=User+cancelled',
          ),
        );
        await probador.pumpAndSettle();

        expect(find.byType(PantallaOpcionesAcceso), findsOneWidget);
        expect(find.text('Enlace no válido'), findsNothing);
        expect(
          find.text(
            'Se canceló el inicio de sesión con Google. Puedes intentarlo nuevamente cuando quieras.',
          ),
          findsOneWidget,
        );
        final botonReintentoGoogle = probador.widget<OutlinedButton>(
          find.widgetWithText(OutlinedButton, 'Continuar con Google'),
        );
        expect(botonReintentoGoogle.onPressed, isNotNull);

        await probador.pumpWidget(const SizedBox.shrink());
        await probador.pumpAndSettle();
      },
    );
  });
}
