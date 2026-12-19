import 'package:flutter/material.dart';

import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';
import 'package:boom/modulos/paciente/servicios/servicio_favoritos_paciente.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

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
    final etiqueta = esFavorito
        ? context.tr(
            'Quitar a ${profesional.nombre} de favoritos',
            'Remove ${profesional.nombre} from favorites',
          )
        : context.tr(
            'Agregar a ${profesional.nombre} a favoritos',
            'Add ${profesional.nombre} to favorites',
          );
    return Semantics(
      button: true,
      toggled: esFavorito,
      enabled: !estaProcesando,
      label: etiqueta,
      child: IconButton(
        key: claveBoton ?? Key('botonFavorito_${profesional.id}'),
        padding: compacto ? EdgeInsets.zero : const EdgeInsets.all(8),
        constraints: compacto
            ? const BoxConstraints(minWidth: 34, minHeight: 34)
            : null,
        visualDensity: compacto ? VisualDensity.compact : null,
        icon: estaProcesando
            ? SizedBox(
                width: tamanoIcono - 4,
                height: tamanoIcono - 4,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: context.paleta.colorPrincipal,
                ),
              )
            : Icon(
                esFavorito
                    ? Icons.favorite_rounded
                    : Icons.favorite_outline_rounded,
                color: esFavorito
                    ? context.paleta.colorPrincipal
                    : context.paleta.colorTextoSecundario,
                size: tamanoIcono,
              ),
        tooltip: esFavorito
            ? context.tr('Quitar de favoritos', 'Remove from favorites')
            : context.tr('Agregar a favoritos', 'Add to favorites'),
        onPressed: estaProcesando ? null : alAlternar,
      ),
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

  String get _textoEspecialidades {
    if (mostrarDireccionConsultorio && profesional.especialidades.isNotEmpty) {
      return profesional.especialidades.join(', ');
    }
    return profesional.especialidad;
  }

  String get _textoUbicacion {
    final personalizado = textoUbicacionPersonalizado?.trim();
    if (personalizado != null && personalizado.isNotEmpty) {
      return personalizado;
    }
    if (mostrarDireccionConsultorio) {
      final direccion = profesional.direccionConsultorio.trim();
      if (direccion.isNotEmpty) {
        return direccion;
      }
      if (profesional.modalidad.trim().toLowerCase() == 'virtual') {
        return TraduccionesPsicobloom.tr('Modalidad virtual', 'Online format');
      }
      return TraduccionesPsicobloom.tr(
        'Dirección por confirmar en Riobamba',
        'Address to be confirmed in Riobamba',
      );
    }
    return profesional.distanciaTexto;
  }

  Widget _construirAvatar({required double tamano, required double radio}) {
    return AvatarProfesional(
      nombre: profesional.nombre,
      fotoUrl: profesional.fotoUrl,
      tamano: tamano,
      radio: radio,
      mostrarIndicadorDisponible: profesional.estaDisponible,
    );
  }

  Widget _construirTarjetaCompactaInicio(
    BuildContext context,
    Widget botonVerPerfil,
  ) {
    final paleta = TemaPsicobloom.paleta(context);
    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: paleta.colorBorde.withValues(alpha: 0.8),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: paleta.colorTexto.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _construirAvatar(tamano: 82, radio: 16),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Primera fila: nombre del profesional e icono de favoritos
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          profesional.nombre,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                            color: paleta.colorTexto,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    _construirBotonFavorito(tamanoIcono: 21, compacto: true),
                  ],
                ),
                // Segunda fila: especialidades
                Text(
                  _textoEspecialidades,
                  style: TextStyle(
                    fontSize: 13,
                    color: paleta.colorTextoSecundario,
                    fontWeight: FontWeight.w500,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 5),
                // Tercera fila: icono de ubicacion y direccion del consultorio
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 14,
                      color: paleta.colorTextoSecundario,
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        _textoUbicacion,
                        style: TextStyle(
                          fontSize: 12,
                          color: paleta.colorTextoSecundario,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Cuarta fila: modalidad a la izquierda y boton Ver perfil a la derecha
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: paleta.colorFondo,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: paleta.colorBorde,
                            width: 0.9,
                          ),
                        ),
                        child: Text(
                          TraduccionesPsicobloom.etiquetaModalidad(
                            profesional.modalidad,
                          ),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: paleta.colorTextoSecundario,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    botonVerPerfil,
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final botonVerPerfil = ElevatedButton(
      onPressed: alVerPerfil,
      style: ElevatedButton.styleFrom(
        backgroundColor: paleta.colorPrincipal,
        foregroundColor: paleta.colorSobrePrincipal,
        minimumSize: const Size(98, 34),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        elevation: 0,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.tr('Ver perfil', 'View profile'),
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.arrow_forward_rounded, size: 13),
        ],
      ),
    );

    if (disenoCompactoInicio) {
      return _construirTarjetaCompactaInicio(context, botonVerPerfil);
    }

    return Container(
      padding: mostrarEtiquetaDisponibilidad
          ? const EdgeInsets.all(14.0)
          : const EdgeInsets.fromLTRB(14.0, 12.0, 14.0, 10.0),
      decoration: BoxDecoration(
        color: paleta.colorSuperficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: paleta.colorBorde.withValues(alpha: 0.8),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: paleta.colorTexto.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar con iniciales y punto de disponibilidad
              Stack(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: context.paleta.colorLavanda,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: context.paleta.colorBorde,
                        width: 1.0,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child:
                          (profesional.fotoUrl != null &&
                              profesional.fotoUrl!.trim().isNotEmpty)
                          ? Image.network(
                              profesional.fotoUrl!.trim(),
                              width: 58,
                              height: 58,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Center(
                                child: Text(
                                  _obtenerIniciales(profesional.nombre),
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: context.paleta.colorPrincipal,
                                  ),
                                ),
                              ),
                            )
                          : Center(
                              child: Text(
                                _obtenerIniciales(profesional.nombre),
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: context.paleta.colorPrincipal,
                                ),
                              ),
                            ),
                    ),
                  ),
                  if (profesional.estaDisponible)
                    Positioned(
                      right: 2,
                      bottom: 2,
                      child: Container(
                        width: 12,
                        height: 12,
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
              ),
              const SizedBox(width: 12),
              // Informacion del profesional
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profesional.nombre,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _textoEspecialidades,
                      style: TextStyle(
                        fontSize: 13,
                        color: paleta.colorTextoSecundario,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: context.paleta.colorTextoSecundario,
                        ),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            _textoUbicacion,
                            style: TextStyle(
                              fontSize: 12,
                              color: context.paleta.colorTextoSecundario,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: context.paleta.colorFondo,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: context.paleta.colorBorde,
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            profesional.modalidad,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: context.paleta.colorTextoSecundario,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Boton de favorito
              _construirBotonFavorito(tamanoIcono: 22),
            ],
          ),
          if (mostrarEtiquetaDisponibilidad) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: context.paleta.colorBorde),
            const SizedBox(height: 10),
            // Fila inferior: Disponibilidad y boton Ver perfil
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: profesional.estaDisponible
                          ? context.paleta.colorFondoExito
                          : context.paleta.colorFondoAdvertencia,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 13,
                          color: profesional.estaDisponible
                              ? context.paleta.colorExito
                              : context.paleta.colorAdvertencia,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            profesional.disponibilidadTexto,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: profesional.estaDisponible
                                  ? context.paleta.colorExito
                                  : context.paleta.colorAdvertencia,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                botonVerPerfil,
              ],
            ),
          ] else ...[
            const SizedBox(height: 8),
            Align(alignment: Alignment.centerRight, child: botonVerPerfil),
          ],
        ],
      ),
    );
  }

  String _obtenerIniciales(String nombreCompleto) {
    final partes = nombreCompleto
        .replaceAll('Dra. ', '')
        .replaceAll('Dr. ', '')
        .replaceAll('Lic. ', '')
        .trim()
        .split(' ');
    if (partes.length >= 2) {
      return '${partes[0][0]}${partes[1][0]}';
    } else if (partes.isNotEmpty && partes[0].isNotEmpty) {
      return partes[0][0];
    }
    return 'PB';
  }
}
