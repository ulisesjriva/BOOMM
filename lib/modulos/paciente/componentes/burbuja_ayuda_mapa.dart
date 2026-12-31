import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Persistencia local por cuenta en el dispositivo para mostrar la ayuda
/// flotante de la pestaña Mapa únicamente en la primera visita del paciente.
class EstadoAyudaMapaLocal {
  const EstadoAyudaMapaLocal._();

  static const String _prefijoClave = 'psicobloom_ayuda_mapa_vista_v1_';
  static final Set<String> _cuentasVistasEnMemoria = <String>{};

  static String _claveParaCuenta(String idCuenta) {
    final limpio = idCuenta.trim();
    return '$_prefijoClave${limpio.isEmpty ? 'invitado' : limpio}';
  }

  /// Indica si la ayuda del mapa ya se mostró previamente a [idCuenta].
  static Future<bool> yaFueMostrada(String idCuenta) async {
    final clave = _claveParaCuenta(idCuenta);
    if (_cuentasVistasEnMemoria.contains(clave)) {
      return true;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final vista = prefs.getBool(clave) ?? false;
      if (vista) {
        _cuentasVistasEnMemoria.add(clave);
      }
      return vista;
    } catch (_) {
      return false;
    }
  }

  /// Guarda localmente que la ayuda ya se mostró a [idCuenta] en este dispositivo.
  static Future<void> marcarComoMostrada(String idCuenta) async {
    final clave = _claveParaCuenta(idCuenta);
    _cuentasVistasEnMemoria.add(clave);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(clave, true);
    } catch (_) {
      // Mantiene el registro en memoria si el almacenamiento falla.
    }
  }

  /// Limpia la caché en memoria para aislar pruebas automatizadas.
  @visibleForTesting
  static void restablecerCachePruebas() {
    _cuentasVistasEnMemoria.clear();
  }
}

/// Burbuja flotante de primera visita dentro del mapa del paciente.
/// Permite tocar marcadores del mapa incluso si coinciden con el área de la
/// burbuja (el cuerpo no bloquea el primer toque; únicamente la × captura su
/// propio cierre manual).
class BurbujaAyudaMapa extends StatelessWidget {
  final VoidCallback alCerrar;

  const BurbujaAyudaMapa({super.key, required this.alCerrar});

  static const String rutaMascota = 'assets/imagenes/mascota_ayuda_mapa.png';

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final fondoLavanda = Color.lerp(
      paleta.colorSuperficie,
      paleta.colorLavanda,
      0.78,
    )!.withValues(alpha: 0.94);

    return Semantics(
      container: true,
      liveRegion: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 332),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            IgnorePointer(
              child: Material(
                key: const Key('burbujaAyudaMapa'),
                color: fondoLavanda,
                elevation: 3,
                shadowColor: paleta.colorPrincipalOscuro.withValues(
                  alpha: 0.18,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: paleta.colorPrincipal.withValues(alpha: 0.28),
                    width: 1.1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 40, 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Image.asset(
                        rutaMascota,
                        key: const Key('imagenMascotaAyudaMapa'),
                        width: 56,
                        height: 56,
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) => Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: paleta.colorLavanda,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.local_florist_rounded,
                            color: paleta.colorPrincipal,
                            size: 30,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr(
                                '¿A quién puedes encontrar cerca?',
                                'Who can you find nearby?',
                              ),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: paleta.colorPrincipalOscuro,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              context.tr(
                                'Explora el mapa y toca una foto para conocer al profesional.',
                                'Explore the map and tap a photo to meet the specialist.',
                              ),
                              style: TextStyle(
                                fontSize: 12.2,
                                fontWeight: FontWeight.w500,
                                color: paleta.colorPrincipalOscuro,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: Semantics(
                button: true,
                label: context.tr('Cerrar ayuda', 'Close help'),
                excludeSemantics: true,
                child: IconButton(
                  key: const Key('botonCerrarAyudaMapa'),
                  tooltip: context.tr('Cerrar ayuda', 'Close help'),
                  onPressed: alCerrar,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 19,
                    color: paleta.colorPrincipalOscuro,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
