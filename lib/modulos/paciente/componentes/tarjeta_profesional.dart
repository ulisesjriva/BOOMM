import 'package:flutter/material.dart';

import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';
import 'package:boom/modulos/paciente/servicios/servicio_favoritos_paciente.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

import 'resumen_calificacion_profesional.dart';

/// Alterna el favorito de [profesional], persiste si hay backend y muestra aviso temporal.
Future<void> alternarFavoritoConAviso(
  BuildContext context, {
  required Profesional profesional,
  ServicioFavoritosPaciente? servicio,
}) async {
  final resultado = await GestorFavoritos.instancia.alternarFavoritoPersistente(
    idProfesional: profesional.id,
    idAlterno: profesional.idProfesionalEfectivo,
    servicio: servicio,
  );
  if (!context.mounted || resultado.ignoradoPorProceso) {
    return;
  }
  if (resultado.fueExitoso) {
    AvisoTemporalBloom.mostrarInformacion(
      context,
      mensaje: resultado.esFavorito == true
          ? context.tr(
              'Guardado en tus profesionales favoritos',
              'Saved to your favorite professionals',
            )
          : context.tr(
              'Eliminado de tus profesionales favoritos',
              'Removed from your favorite professionals',
            ),
    );
  } else if (resultado.mensajeError != null) {
    AvisoTemporalBloom.mostrarError(context, mensaje: resultado.mensajeError!);
  }
}

/// Recuadro redondeado con la fotografia del profesional o sus iniciales
/// sobre fondo lavanda suave, compartido entre Inicio, Buscar, Mapa y Mis citas.
class AvatarProfesional extends StatelessWidget {
  const AvatarProfesional({
    super.key,
    required this.nombre,
    this.fotoUrl,
    this.tamano = 52,
    this.radio = 13,
    this.mostrarIndicadorDisponible = false,
  });

  final String nombre;
  final String? fotoUrl;
  final double tamano;
  final double radio;
  final bool mostrarIndicadorDisponible;

  static String obtenerIniciales(String nombreCompleto) {
    final partes = nombreCompleto
        .replaceAll('Dra. ', '')
        .replaceAll('Dr. ', '')
        .replaceAll('Lic. ', '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (partes.length >= 2) {
      return '${partes[0][0]}${partes[1][0]}'.toUpperCase();
    } else if (partes.isNotEmpty) {
      return partes[0][0].toUpperCase();
    }
    return 'PB';
  }

  @override
  Widget build(BuildContext context) {
    final urlLimpia = fotoUrl?.trim();
    final double tamanoFuente = tamano >= 80 ? 22 : (tamano >= 56 ? 18 : 16);
    final iniciales = Center(
      child: Text(
        obtenerIniciales(nombre),
        style: TextStyle(
          fontSize: tamanoFuente,
          fontWeight: FontWeight.bold,
          color: context.paleta.colorPrincipal,
        ),
      ),
    );

    return Stack(
      children: [
        Container(
          width: tamano,
          height: tamano,
          decoration: BoxDecoration(
            color: context.paleta.colorLavanda,
            borderRadius: BorderRadius.circular(radio),
            border: Border.all(color: context.paleta.colorBorde, width: 1.0),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular((radio - 1).clamp(0, radio)),
            child: (urlLimpia != null && urlLimpia.isNotEmpty)
                ? Image.network(
                    urlLimpia,
                    width: tamano,
                    height: tamano,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => iniciales,
                  )
                : iniciales,
          ),
        ),
        if (mostrarIndicadorDisponible)
          Positioned(
            right: 3,
            bottom: 3,
            child: Container(
              width: tamano >= 80 ? 14 : 12,
              height: tamano >= 80 ? 14 : 12,
              decoration: BoxDecoration(
                color: context.paleta.colorExito,
                shape: BoxShape.circle,
                border: Border.all(
                  color: context.paleta.colorSuperficie,
                  width: 2.0,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Botón accesible reutilizable para guardar o quitar un profesional de favoritos.
class BotonFavoritoProfesional extends StatelessWidget {
  final Profesional profesional;
  final bool esFavorito;
  final bool estaProcesando;
  final VoidCallback alAlternar;
  final double tamanoIcono;
  final bool compacto;
  final Key? claveBoton;

  const BotonFavoritoProfesional({
    super.key,
    required this.profesional,
    required this.esFavorito,
    this.estaProcesando = false,
    required this.alAlternar,
    this.tamanoIcono = 22,
    this.compacto = false,
    this.claveBoton,
  });

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final etiqueta = esFavorito
        ? context.tr(
            'Quitar a ${profesional.nombre} de favoritos',
            'Remove ${profesional.nombre} from favorites',
          )
        : context.tr(
            'Agregar a ${profesional.nombre} a favoritos',
            'Add ${profesional.nombre} to favorites',
          );
    final colorFondo = esFavorito ? const Color(0xFFFCE7F3) : paleta.colorFondo;
    final colorBorde = esFavorito ? const Color(0xFFFBCFE8) : paleta.colorBorde;
    return Semantics(
      button: true,
      toggled: esFavorito,
      enabled: !estaProcesando,
      label: etiqueta,
      child: Container(
        decoration: BoxDecoration(
          color: colorFondo,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorBorde, width: 1),
        ),
        child: IconButton(
          key: claveBoton ?? Key('botonFavorito_${profesional.id}'),
          padding: compacto
              ? const EdgeInsets.all(6)
              : const EdgeInsets.all(10),
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          visualDensity: compacto ? VisualDensity.compact : null,
          icon: estaProcesando
              ? SizedBox(
                  width: tamanoIcono - 4,
                  height: tamanoIcono - 4,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: paleta.colorPrincipal,
                  ),
                )
              : Icon(
                  esFavorito
                      ? Icons.favorite_rounded
                      : Icons.favorite_outline_rounded,
                  color: esFavorito
                      ? const Color(0xFFE11D48)
                      : paleta.colorTextoSecundario,
                  size: tamanoIcono,
                ),
          tooltip: esFavorito
              ? context.tr('Quitar de favoritos', 'Remove from favorites')
              : context.tr('Agregar a favoritos', 'Add to favorites'),
          onPressed: estaProcesando ? null : alAlternar,
        ),
      ),
    );
  }
}

/// Decoración visual compartida entre las tarjetas de Buscar, Inicio y Mapa.
BoxDecoration decoracionTarjetaProfesional(
  BuildContext context, {
  bool seleccionada = false,
}) {
  final paleta = TemaPsicobloom.paleta(context);
  return BoxDecoration(
    color: paleta.colorSuperficie,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(
      color: seleccionada
          ? paleta.colorPrincipal
          : paleta.colorBorde.withValues(alpha: 0.9),
      width: seleccionada ? 1.5 : 1.1,
    ),
    boxShadow: [
      BoxShadow(
        color: paleta.colorTexto.withValues(alpha: 0.04),
        blurRadius: 10,
        offset: const Offset(0, 4),
      ),
    ],
  );
}

/// Etiquetas de especialidades con el estilo oficial de Buscar profesional:
/// fondo celeste, texto azul e icono de especialidad.
class InsigniasEspecialidadesProfesional extends StatelessWidget {
  final Profesional profesional;

  const InsigniasEspecialidadesProfesional({
    super.key,
    required this.profesional,
  });

  List<String> get _listaEspecialidades {
    final filtradas = profesional.especialidades
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
    if (filtradas.isNotEmpty) {
      return filtradas;
    }
    final principal = profesional.especialidad.trim();
    if (principal.isNotEmpty) {
      return <String>[principal];
    }
    return const <String>['Especialidad por confirmar'];
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: _listaEspecialidades.map((especialidad) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFFE0F2FE),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.psychology_outlined,
                size: 14,
                color: Color(0xFF0369A1),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  especialidad,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0369A1),
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

/// Etiqueta de ubicación compartida entre Buscar profesional y Mapa:
/// pin morado y fondo neutro claro con borde sutil.
class InsigniaUbicacionProfesional extends StatelessWidget {
  final String texto;

  const InsigniaUbicacionProfesional({super.key, required this.texto});

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: paleta.colorFondo,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: paleta.colorBorde.withValues(alpha: 0.7),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.location_on_outlined,
            size: 14,
            color: paleta.colorPrincipal,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              texto,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: paleta.colorTextoSecundario,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Etiqueta discreta de distancia para tarjetas del mapa, coherente con la
/// paleta de Buscar profesional.
class InsigniaDistanciaProfesional extends StatelessWidget {
  final String textoDistancia;
  final bool disponible;

  const InsigniaDistanciaProfesional({
    super.key,
    required this.textoDistancia,
    this.disponible = true,
  });

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: disponible ? paleta.colorLavanda : paleta.colorFondo,
        borderRadius: BorderRadius.circular(8),
        border: disponible
            ? null
            : Border.all(
                color: paleta.colorBorde.withValues(alpha: 0.7),
                width: 0.8,
              ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.near_me_outlined,
            size: 13.5,
            color: disponible
                ? paleta.colorPrincipalOscuro
                : paleta.colorTextoSecundario,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              textoDistancia,
              style: TextStyle(
                fontSize: 12,
                fontWeight: disponible ? FontWeight.w600 : FontWeight.w500,
                color: disponible
                    ? paleta.colorPrincipalOscuro
                    : paleta.colorTextoSecundario,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Etiqueta de modalidad compartida entre Buscar profesional y Mapa:
/// Virtual (verde + cámara), Presencial (lavanda + edificio) e
/// Híbrida (azul claro + computadora y teléfono).
class InsigniaModalidadProfesional extends StatelessWidget {
  final String modalidad;

  const InsigniaModalidadProfesional({super.key, required this.modalidad});

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final modalidadNormalizada = modalidad.trim().toLowerCase();
    final bool esVirtual = modalidadNormalizada == 'virtual';
    final bool esHibrida =
        modalidadNormalizada == 'híbrida' || modalidadNormalizada == 'hibrida';

    final Color colorFondo;
    final Color colorTexto;
    final IconData icono;
    final String etiqueta;

    if (esVirtual) {
      colorFondo = paleta.colorFondoExito;
      colorTexto = paleta.colorExito;
      icono = Icons.videocam_outlined;
      etiqueta = TraduccionesPsicobloom.etiquetaModalidad('Virtual');
    } else if (esHibrida) {
      colorFondo = const Color(0xFFEEF2FF);
      colorTexto = const Color(0xFF4338CA);
      icono = Icons.devices_outlined;
      etiqueta = TraduccionesPsicobloom.etiquetaModalidad('Híbrida');
    } else {
      colorFondo = paleta.colorLavanda;
      colorTexto = paleta.colorPrincipal;
      icono = Icons.apartment_outlined;
      etiqueta = TraduccionesPsicobloom.etiquetaModalidad(
        modalidad.trim().isNotEmpty ? modalidad.trim() : 'Presencial',
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: colorFondo,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 14, color: colorTexto),
          const SizedBox(width: 4),
          Text(
            etiqueta,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colorTexto,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta unificada de profesional para el Mapa (individual y grupos),
/// construida con los mismos componentes, colores e iconos de Buscar profesional.
class TarjetaProfesionalMapa extends StatelessWidget {
  final Profesional profesional;
  final String textoUbicacion;
  final String textoDistancia;
  final bool distanciaDisponible;
  final bool seleccionado;
  final bool esFavorito;
  final bool estaProcesandoFavorito;
  final bool errorCargaCalificaciones;
  final VoidCallback alAlternarFavorito;
  final VoidCallback? alTocarTarjeta;
  final VoidCallback? alVerPerfil;
  final VoidCallback? alComoLlegar;
  final VoidCallback? alCerrar;
  final bool mostrarAccionesPorDefecto;
  final bool fondoTransparente;
  final bool compacta;
  final Color? colorFondoPersonalizado;
  final EdgeInsetsGeometry? relleno;
  final Widget? seccionInferiorExtra;
  final Key? claveTarjeta;
  final Key? claveBotonFavorito;
  final Key? claveBotonVerPerfil;
  final Key? claveBotonComoLlegar;
  final Key? claveBotonCerrar;

  const TarjetaProfesionalMapa({
    super.key,
    required this.profesional,
    required this.textoUbicacion,
    required this.textoDistancia,
    this.distanciaDisponible = true,
    this.seleccionado = false,
    required this.esFavorito,
    this.estaProcesandoFavorito = false,
    this.errorCargaCalificaciones = false,
    required this.alAlternarFavorito,
    this.alTocarTarjeta,
    this.alVerPerfil,
    this.alComoLlegar,
    this.alCerrar,
    this.mostrarAccionesPorDefecto = true,
    this.fondoTransparente = false,
    this.compacta = false,
    this.colorFondoPersonalizado,
    this.relleno,
    this.seccionInferiorExtra,
    this.claveTarjeta,
    this.claveBotonFavorito,
    this.claveBotonVerPerfil,
    this.claveBotonComoLlegar,
    this.claveBotonCerrar,
  });

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final espacioPrincipal = compacta ? 6.0 : 10.0;
    final espacioPequeno = compacta ? 4.0 : 6.0;
    final tamanoAvatar = compacta ? 46.0 : (alCerrar != null ? 52.0 : 56.0);
    final BoxDecoration? decoracion = fondoTransparente
        ? null
        : (colorFondoPersonalizado == null
              ? decoracionTarjetaProfesional(
                  context,
                  seleccionada: seleccionado,
                )
              : decoracionTarjetaProfesional(
                  context,
                  seleccionada: seleccionado,
                ).copyWith(color: colorFondoPersonalizado));

    Widget contenido = Container(
      key: claveTarjeta,
      padding: relleno ?? EdgeInsets.all(compacta ? 10.0 : 14.0),
      decoration: decoracion,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarProfesional(
                nombre: profesional.nombre,
                fotoUrl: profesional.fotoUrl,
                tamano: tamanoAvatar,
                radio: compacta ? 12 : 14,
                mostrarIndicadorDisponible: false,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    profesional.nombre,
                    style: TextStyle(
                      fontSize: compacta ? 14.5 : 15.5,
                      fontWeight: FontWeight.w700,
                      color: paleta.colorTexto,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              BotonFavoritoProfesional(
                claveBoton: claveBotonFavorito,
                profesional: profesional,
                esFavorito: esFavorito,
                estaProcesando: estaProcesandoFavorito,
                alAlternar: alAlternarFavorito,
                tamanoIcono: compacta ? 19 : 20,
                compacto: compacta || alCerrar != null,
              ),
              if (alCerrar != null) ...[
                const SizedBox(width: 4),
                Semantics(
                  button: true,
                  label: context.tr(
                    'Cerrar ficha del profesional',
                    'Close specialist card',
                  ),
                  excludeSemantics: true,
                  child: Container(
                    decoration: BoxDecoration(
                      color: paleta.colorSuperficie,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: paleta.colorBorde, width: 1),
                    ),
                    child: IconButton(
                      key:
                          claveBotonCerrar ??
                          const Key('botonCerrarVentanaFlotanteMapa'),
                      tooltip: context.tr('Cerrar', 'Close'),
                      padding: const EdgeInsets.all(6),
                      constraints: const BoxConstraints(
                        minWidth: 40,
                        minHeight: 40,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: alCerrar,
                      icon: Icon(
                        Icons.close_rounded,
                        color: paleta.colorTextoSecundario,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: espacioPrincipal),
          InsigniasEspecialidadesProfesional(profesional: profesional),
          SizedBox(height: espacioPequeno),
          InsigniaUbicacionProfesional(texto: textoUbicacion),
          SizedBox(height: espacioPequeno),
          Wrap(
            spacing: 6,
            runSpacing: espacioPequeno,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              InsigniaModalidadProfesional(modalidad: profesional.modalidad),
              InsigniaDistanciaProfesional(
                textoDistancia: textoDistancia,
                disponible: distanciaDisponible,
              ),
            ],
          ),
          SizedBox(height: espacioPrincipal),
          Divider(height: 1, color: paleta.colorBorde),
          SizedBox(height: espacioPrincipal),
          ResumenCalificacionProfesional(
            promedio: profesional.calificacion,
            cantidad: profesional.cantidadCalificaciones,
            errorCarga: errorCargaCalificaciones,
          ),
          if (mostrarAccionesPorDefecto &&
              (alVerPerfil != null || alComoLlegar != null)) ...[
            SizedBox(height: espacioPrincipal),
            _construirAccionesTarjeta(context),
          ],
          if (seccionInferiorExtra != null) ...[
            SizedBox(height: espacioPrincipal),
            seccionInferiorExtra!,
          ],
        ],
      ),
    );

    if (alTocarTarjeta != null) {
      contenido = Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: alTocarTarjeta,
          child: contenido,
        ),
      );
    }

    return contenido;
  }

  Widget _construirAccionesTarjeta(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final textoVerPerfil = context.tr('Ver perfil', 'View profile');
    final textoComoLlegar = context.tr('Cómo llegar', 'Directions');

    final alturaBoton = compacta ? 36.0 : 42.0;
    final paddingVertical = compacta ? 6.0 : 10.0;

    Widget crearBotonVerPerfil({required bool primario}) {
      if (primario) {
        return ElevatedButton(
          key: claveBotonVerPerfil,
          onPressed: alVerPerfil,
          style: ElevatedButton.styleFrom(
            backgroundColor: paleta.colorPrincipal,
            foregroundColor: paleta.colorSobrePrincipal,
            minimumSize: Size(0, alturaBoton),
            padding: EdgeInsets.symmetric(
              horizontal: 14,
              vertical: paddingVertical,
            ),
            shape: const StadiumBorder(),
            elevation: 0,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  textoVerPerfil,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              const Icon(Icons.arrow_forward_rounded, size: 15),
            ],
          ),
        );
      }

      return OutlinedButton(
        key: claveBotonVerPerfil,
        onPressed: alVerPerfil,
        style: OutlinedButton.styleFrom(
          backgroundColor: paleta.colorLavanda.withValues(alpha: 0.45),
          foregroundColor: paleta.colorPrincipalOscuro,
          side: BorderSide(color: paleta.colorPrincipal.withValues(alpha: 0.4)),
          minimumSize: Size(0, alturaBoton),
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: paddingVertical,
          ),
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                textoVerPerfil,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 5),
            const Icon(Icons.arrow_forward_rounded, size: 15),
          ],
        ),
      );
    }

    Widget crearBotonComoLlegar() {
      return ElevatedButton(
        key: claveBotonComoLlegar,
        onPressed: alComoLlegar,
        style: ElevatedButton.styleFrom(
          backgroundColor: paleta.colorPrincipal,
          foregroundColor: paleta.colorSobrePrincipal,
          minimumSize: Size(0, alturaBoton),
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: paddingVertical,
          ),
          shape: const StadiumBorder(),
          elevation: 0,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.directions_outlined, size: 16),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                textoComoLlegar,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (alVerPerfil != null && alComoLlegar == null) {
      return Align(
        alignment: Alignment.centerRight,
        child: crearBotonVerPerfil(primario: true),
      );
    }
    if (alVerPerfil == null && alComoLlegar != null) {
      return Align(
        alignment: Alignment.centerRight,
        child: crearBotonComoLlegar(),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final textoEscalado = MediaQuery.textScalerOf(context).scale(13);
        final apilar = constraints.maxWidth < 250 || textoEscalado > 16.5;
        if (apilar) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              crearBotonVerPerfil(primario: false),
              const SizedBox(height: 8),
              crearBotonComoLlegar(),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: crearBotonVerPerfil(primario: false)),
            const SizedBox(width: 8),
            Expanded(child: crearBotonComoLlegar()),
          ],
        );
      },
    );
  }
}

/// Tarjeta reutilizable que presenta la informacion clave de un profesional
/// de la salud mental en las pantallas de Inicio y Buscar profesionales.
class TarjetaProfesional extends StatelessWidget {
  final Profesional profesional;
  final bool esFavorito;
  final bool estaProcesandoFavorito;
  final VoidCallback alAlternarFavorito;
  final VoidCallback alVerPerfil;
  final bool mostrarDireccionConsultorio;
  final String? textoUbicacionPersonalizado;
  final bool mostrarEtiquetaDisponibilidad;
  final bool disenoCompactoInicio;
  final bool errorCargaCalificaciones;

  const TarjetaProfesional({
    super.key,
    required this.profesional,
    required this.esFavorito,
    this.estaProcesandoFavorito = false,
    required this.alAlternarFavorito,
    required this.alVerPerfil,
    this.mostrarDireccionConsultorio = false,
    this.textoUbicacionPersonalizado,
    this.mostrarEtiquetaDisponibilidad = true,
    this.disenoCompactoInicio = false,
    this.errorCargaCalificaciones = false,
  });

  Widget _construirBotonFavorito({
    required double tamanoIcono,
    bool compacto = false,
  }) {
    return BotonFavoritoProfesional(
      profesional: profesional,
      esFavorito: esFavorito,
      estaProcesando: estaProcesandoFavorito,
      alAlternar: alAlternarFavorito,
      tamanoIcono: tamanoIcono,
      compacto: compacto,
    );
  }

  String get _textoUbicacion {
    final personalizado = textoUbicacionPersonalizado?.trim();
    if (personalizado != null && personalizado.isNotEmpty) {
      return personalizado;
    }
    final direccion = profesional.direccionConsultorio.trim();
    if (mostrarDireccionConsultorio) {
      if (direccion.isNotEmpty) {
        return direccion;
      }
      if (profesional.modalidad.trim().toLowerCase() == 'virtual') {
        return TraduccionesPsicobloom.tr('Modalidad virtual', 'Online format');
      }
      return TraduccionesPsicobloom.tr(
        'Ubicación de consultorio por confirmar',
        'Office location to be confirmed',
      );
    }
    if (direccion.isNotEmpty) {
      return direccion;
    }
    return profesional.distanciaTexto.trim().isNotEmpty
        ? profesional.distanciaTexto
        : 'Ubicación de consultorio por confirmar';
  }

  Widget _construirAvatar({required double tamano, required double radio}) {
    return AvatarProfesional(
      nombre: profesional.nombre,
      fotoUrl: profesional.fotoUrl,
      tamano: tamano,
      radio: radio,
      mostrarIndicadorDisponible: false,
    );
  }

  Widget _construirTarjetaCompactaInicio(
    BuildContext context,
    Widget botonVerPerfil,
  ) {
    final paleta = TemaPsicobloom.paleta(context);
    return Container(
      padding: const EdgeInsets.all(14.0),
      decoration: decoracionTarjetaProfesional(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _construirAvatar(tamano: 60, radio: 14),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    profesional.nombre,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: paleta.colorTexto,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _construirBotonFavorito(tamanoIcono: 20, compacto: true),
            ],
          ),
          const SizedBox(height: 10),
          _construirInsigniasEspecialidad(),
          const SizedBox(height: 6),
          _construirInsigniaUbicacion(context),
          const SizedBox(height: 6),
          _construirInsigniaModalidad(context),
          const SizedBox(height: 10),
          Divider(height: 1, color: paleta.colorBorde),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ResumenCalificacionProfesional(
                  promedio: profesional.calificacion,
                  cantidad: profesional.cantidadCalificaciones,
                  compacto: true,
                  errorCarga: errorCargaCalificaciones,
                ),
                botonVerPerfil,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirInsigniasEspecialidad() {
    return InsigniasEspecialidadesProfesional(profesional: profesional);
  }

  Widget _construirInsigniaUbicacion(BuildContext context) {
    return InsigniaUbicacionProfesional(texto: _textoUbicacion);
  }

  Widget _construirInsigniaModalidad(BuildContext context) {
    return InsigniaModalidadProfesional(modalidad: profesional.modalidad);
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final textoVerPerfil = context.tr('Ver perfil', 'View profile');
    final botonVerPerfilCompacto = ElevatedButton(
      onPressed: alVerPerfil,
      style: ElevatedButton.styleFrom(
        backgroundColor: paleta.colorPrincipal,
        foregroundColor: paleta.colorSobrePrincipal,
        minimumSize: const Size(98, 36),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        shape: const StadiumBorder(),
        elevation: 0,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            textoVerPerfil,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.arrow_forward_rounded, size: 14),
        ],
      ),
    );

    if (disenoCompactoInicio) {
      return _construirTarjetaCompactaInicio(context, botonVerPerfilCompacto);
    }

    final botonVerPerfil = ElevatedButton(
      onPressed: alVerPerfil,
      style: ElevatedButton.styleFrom(
        backgroundColor: paleta.colorPrincipal,
        foregroundColor: paleta.colorSobrePrincipal,
        minimumSize: const Size(112, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: const StadiumBorder(),
        elevation: 0,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            textoVerPerfil,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 6),
          const Icon(Icons.arrow_forward_rounded, size: 15),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(14.0),
      decoration: decoracionTarjetaProfesional(context),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final esPantallaAncha = constraints.maxWidth >= 520;
          if (esPantallaAncha) {
            return _construirTarjetaCompletaAncha(context, botonVerPerfil);
          }
          return _construirTarjetaCompletaMovil(context, botonVerPerfil);
        },
      ),
    );
  }

  Widget _construirTarjetaCompletaAncha(
    BuildContext context,
    Widget botonVerPerfil,
  ) {
    final paleta = context.paleta;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _construirAvatar(tamano: 68, radio: 14),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                profesional.nombre,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: paleta.colorTexto,
                ),
              ),
              const SizedBox(height: 6),
              _construirInsigniasEspecialidad(),
              const SizedBox(height: 6),
              _construirInsigniaUbicacion(context),
              const SizedBox(height: 6),
              _construirInsigniaModalidad(context),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            _construirBotonFavorito(tamanoIcono: 20),
            const SizedBox(height: 12),
            ResumenCalificacionProfesional(
              promedio: profesional.calificacion,
              cantidad: profesional.cantidadCalificaciones,
              errorCarga: errorCargaCalificaciones,
            ),
            const SizedBox(height: 12),
            botonVerPerfil,
          ],
        ),
      ],
    );
  }

  Widget _construirTarjetaCompletaMovil(
    BuildContext context,
    Widget botonVerPerfil,
  ) {
    final paleta = context.paleta;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _construirAvatar(tamano: 56, radio: 14),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  profesional.nombre,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: paleta.colorTexto,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _construirBotonFavorito(tamanoIcono: 20),
          ],
        ),
        const SizedBox(height: 10),
        _construirInsigniasEspecialidad(),
        const SizedBox(height: 6),
        _construirInsigniaUbicacion(context),
        const SizedBox(height: 6),
        _construirInsigniaModalidad(context),
        const SizedBox(height: 12),
        Divider(height: 1, color: paleta.colorBorde),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ResumenCalificacionProfesional(
                promedio: profesional.calificacion,
                cantidad: profesional.cantidadCalificaciones,
                errorCarga: errorCargaCalificaciones,
              ),
              botonVerPerfil,
            ],
          ),
        ),
      ],
    );
  }
}
