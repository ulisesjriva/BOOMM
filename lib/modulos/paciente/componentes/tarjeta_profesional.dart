import 'package:flutter/material.dart';

import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';
import 'package:boom/modulos/paciente/servicios/servicio_favoritos_paciente.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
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
          ? 'Guardado en tus profesionales favoritos'
          : 'Eliminado de tus profesionales favoritos',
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
          color: TemaPsicobloom.colorPrincipal,
        ),
      ),
    );

    return Stack(
      children: [
        Container(
          width: tamano,
          height: tamano,
          decoration: BoxDecoration(
            color: TemaPsicobloom.colorLavanda,
            borderRadius: BorderRadius.circular(radio),
            border: Border.all(color: TemaPsicobloom.colorBorde, width: 1.0),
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
                color: TemaPsicobloom.colorExito,
                shape: BoxShape.circle,
                border: Border.all(
                  color: TemaPsicobloom.colorSuperficie,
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
        ? 'Quitar a ${profesional.nombre} de favoritos'
        : 'Agregar a ${profesional.nombre} a favoritos';
    final colorFondo = esFavorito
        ? const Color(0xFFFCE7F3)
        : TemaPsicobloom.colorFondo;
    final colorBorde = esFavorito
        ? const Color(0xFFFBCFE8)
        : TemaPsicobloom.colorBorde;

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
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    color: TemaPsicobloom.colorPrincipal,
                  ),
                )
              : Icon(
                  esFavorito
                      ? Icons.favorite_rounded
                      : Icons.favorite_outline_rounded,
                  color: esFavorito
                      ? const Color(0xFFE11D48)
                      : TemaPsicobloom.colorTextoSecundario,
                  size: tamanoIcono,
                ),
          tooltip: esFavorito ? 'Quitar de favoritos' : 'Agregar a favoritos',
          onPressed: estaProcesando ? null : alAlternar,
        ),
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
        return 'Modalidad virtual';
      }
      return 'Ubicación de consultorio por confirmar';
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

  Widget _construirTarjetaCompactaInicio(Widget botonVerPerfil) {
    return Container(
      padding: const EdgeInsets.all(14.0),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: TemaPsicobloom.colorBorde.withValues(alpha: 0.9),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: TemaPsicobloom.colorTexto.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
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
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: TemaPsicobloom.colorTexto,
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
          _construirInsigniaUbicacion(),
          const SizedBox(height: 6),
          _construirInsigniaModalidad(),
          const SizedBox(height: 10),
          const Divider(height: 1, color: TemaPsicobloom.colorBorde),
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

  Widget _construirInsigniaUbicacion() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorFondo,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: TemaPsicobloom.colorBorde.withValues(alpha: 0.7),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.location_on_outlined,
            size: 14,
            color: TemaPsicobloom.colorPrincipal,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              _textoUbicacion,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: TemaPsicobloom.colorTextoSecundario,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirInsigniaModalidad() {
    final modalidadNormalizada = profesional.modalidad.trim().toLowerCase();
    final bool esVirtual = modalidadNormalizada == 'virtual';
    final bool esHibrida =
        modalidadNormalizada == 'híbrida' || modalidadNormalizada == 'hibrida';

    final Color colorFondo;
    final Color colorTexto;
    final IconData icono;
    final String etiqueta;

    if (esVirtual) {
      colorFondo = TemaPsicobloom.colorFondoExito;
      colorTexto = TemaPsicobloom.colorExito;
      icono = Icons.videocam_outlined;
      etiqueta = 'Virtual';
    } else if (esHibrida) {
      colorFondo = const Color(0xFFEEF2FF);
      colorTexto = const Color(0xFF4338CA);
      icono = Icons.devices_outlined;
      etiqueta = 'Híbrida';
    } else {
      colorFondo = TemaPsicobloom.colorLavanda;
      colorTexto = TemaPsicobloom.colorPrincipal;
      icono = Icons.apartment_outlined;
      etiqueta = profesional.modalidad.trim().isNotEmpty
          ? profesional.modalidad.trim()
          : 'Presencial';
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

  @override
  Widget build(BuildContext context) {
    final botonVerPerfilCompacto = ElevatedButton(
      onPressed: alVerPerfil,
      style: ElevatedButton.styleFrom(
        backgroundColor: TemaPsicobloom.colorPrincipal,
        foregroundColor: TemaPsicobloom.colorSobrePrincipal,
        minimumSize: const Size(98, 36),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        shape: const StadiumBorder(),
        elevation: 0,
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Ver perfil',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          SizedBox(width: 4),
          Icon(Icons.arrow_forward_rounded, size: 14),
        ],
      ),
    );

    if (disenoCompactoInicio) {
      return _construirTarjetaCompactaInicio(botonVerPerfilCompacto);
    }

    final botonVerPerfil = ElevatedButton(
      onPressed: alVerPerfil,
      style: ElevatedButton.styleFrom(
        backgroundColor: TemaPsicobloom.colorPrincipal,
        foregroundColor: TemaPsicobloom.colorSobrePrincipal,
        minimumSize: const Size(112, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: const StadiumBorder(),
        elevation: 0,
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Ver perfil',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          SizedBox(width: 6),
          Icon(Icons.arrow_forward_rounded, size: 15),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(14.0),
      decoration: BoxDecoration(
        color: TemaPsicobloom.colorSuperficie,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: TemaPsicobloom.colorBorde.withValues(alpha: 0.9),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: TemaPsicobloom.colorTexto.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final esPantallaAncha = constraints.maxWidth >= 520;
          if (esPantallaAncha) {
            return _construirTarjetaCompletaAncha(botonVerPerfil);
          }
          return _construirTarjetaCompletaMovil(botonVerPerfil);
        },
      ),
    );
  }

  Widget _construirTarjetaCompletaAncha(Widget botonVerPerfil) {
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
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: TemaPsicobloom.colorTexto,
                ),
              ),
              const SizedBox(height: 6),
              _construirInsigniasEspecialidad(),
              const SizedBox(height: 6),
              _construirInsigniaUbicacion(),
              const SizedBox(height: 6),
              _construirInsigniaModalidad(),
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

  Widget _construirTarjetaCompletaMovil(Widget botonVerPerfil) {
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
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: TemaPsicobloom.colorTexto,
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
        _construirInsigniaUbicacion(),
        const SizedBox(height: 6),
        _construirInsigniaModalidad(),
        const SizedBox(height: 12),
        const Divider(height: 1, color: TemaPsicobloom.colorBorde),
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
