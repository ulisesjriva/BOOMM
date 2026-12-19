import 'dart:async';

import 'package:flutter/material.dart';

import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/componentes/mapa_consultorio_ruta.dart';
import 'package:boom/modulos/paciente/componentes/resumen_calificacion_profesional.dart';
import 'package:boom/modulos/paciente/componentes/tarjeta_profesional.dart';
import 'package:boom/modulos/paciente/controladores/gestor_favoritos.dart';
import 'package:boom/modulos/paciente/modelos/area_mapa_profesionales.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Panel inferior deslizable que muestra todos los profesionales de un area
/// o ubicacion del mapa mediante construccion diferida (sin limites fijos).
class PanelProfesionalesAreaMapa extends StatefulWidget {
  final AreaMapaProfesionales area;
  final String? idProfesionalSeleccionado;
  final ValueChanged<Profesional> alVerPerfil;
  final ValueChanged<Profesional> alComoLlegar;
  final ValueChanged<Profesional>? alSeleccionarProfesional;
  final VoidCallback? alAcercarArea;

  const PanelProfesionalesAreaMapa({
    super.key,
    required this.area,
    this.idProfesionalSeleccionado,
    required this.alVerPerfil,
    required this.alComoLlegar,
    this.alSeleccionarProfesional,
    this.alAcercarArea,
  });

  static Future<void> mostrar({
    required BuildContext context,
    required AreaMapaProfesionales area,
    String? idProfesionalSeleccionado,
    required ValueChanged<Profesional> alVerPerfil,
    required ValueChanged<Profesional> alComoLlegar,
    ValueChanged<Profesional>? alSeleccionarProfesional,
    VoidCallback? alAcercarArea,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.paleta.colorSuperficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        final espacioTeclado = MediaQuery.viewInsetsOf(sheetContext).bottom;
        return Padding(
          padding: EdgeInsets.only(bottom: espacioTeclado),
          child: PanelProfesionalesAreaMapa(
            area: area,
            idProfesionalSeleccionado: idProfesionalSeleccionado,
            alVerPerfil: (profesional) {
              Navigator.of(sheetContext).pop();
              alVerPerfil(profesional);
            },
            alComoLlegar: (profesional) {
              Navigator.of(sheetContext).pop();
              alComoLlegar(profesional);
            },
            alSeleccionarProfesional: alSeleccionarProfesional == null
                ? null
                : (profesional) {
                    Navigator.of(sheetContext).pop();
                    alSeleccionarProfesional(profesional);
                  },
            alAcercarArea: alAcercarArea == null
                ? null
                : () {
                    Navigator.of(sheetContext).pop();
                    alAcercarArea();
                  },
          ),
        );
      },
    );
  }

  @override
  State<PanelProfesionalesAreaMapa> createState() =>
      _PanelProfesionalesAreaMapaState();
}

class _PanelProfesionalesAreaMapaState
    extends State<PanelProfesionalesAreaMapa> {
  static const int _umbralBuscadorProfesionales = 5;

  late final ScrollController _controladorDesplazamiento;
  late final TextEditingController _controladorBusqueda;
  String _consultaBusqueda = '';

  @override
  void initState() {
    super.initState();
    _controladorDesplazamiento = ScrollController();
    _controladorBusqueda = TextEditingController();
  }

  @override
  void dispose() {
    _controladorBusqueda.dispose();
    _controladorDesplazamiento.dispose();
    super.dispose();
  }

  void _actualizarBusqueda(String valor) {
    setState(() {
      _consultaBusqueda = valor;
    });
    if (_controladorDesplazamiento.hasClients &&
        _controladorDesplazamiento.offset > 0) {
      _controladorDesplazamiento.jumpTo(0);
    }
  }

  void _limpiarBusqueda() {
    _controladorBusqueda.clear();
    _actualizarBusqueda('');
  }

  bool _coincideBusqueda(Profesional profesional, String consultaNormalizada) {
    if (consultaNormalizada.isEmpty) return true;
    final nombre = AgrupadorMapaProfesionales.normalizarTextoComparacion(
      profesional.nombre,
    );
    final especialidad = AgrupadorMapaProfesionales.normalizarTextoComparacion(
      profesional.especialidad,
    );
    final especialidades =
        AgrupadorMapaProfesionales.normalizarTextoComparacion(
          profesional.especialidades.join(' '),
        );
    return nombre.contains(consultaNormalizada) ||
        especialidad.contains(consultaNormalizada) ||
        especialidades.contains(consultaNormalizada);
  }

  @override
  Widget build(BuildContext context) {
    final alturaPantalla = MediaQuery.sizeOf(context).height;
    final alturaTeclado = MediaQuery.viewInsetsOf(context).bottom;
    final alturaSinTeclado = (alturaPantalla - alturaTeclado).clamp(
      140.0,
      alturaPantalla,
    );
    final limiteSuperior = alturaSinTeclado.clamp(140.0, 560.0);
    final area = widget.area;
    final profesionales = area.profesionales;
    final mostrarBuscador = profesionales.length > _umbralBuscadorProfesionales;
    final consultaNormalizada =
        AgrupadorMapaProfesionales.normalizarTextoComparacion(
          _consultaBusqueda,
        );
    final hayFiltroActivo = mostrarBuscador && consultaNormalizada.isNotEmpty;
    final profesionalesVisibles = hayFiltroActivo
        ? profesionales
              .where((p) => _coincideBusqueda(p, consultaNormalizada))
              .toList(growable: false)
        : profesionales;
    final textoDistancia = area.distanciaAproximadaTexto;
    final esListaLarga = profesionalesVisibles.length > 4;
    final factorAltura = (esListaLarga || alturaTeclado > 0) ? 0.86 : 0.72;
    final alturaMaxima = (alturaSinTeclado * factorAltura).clamp(
      140.0,
      limiteSuperior,
    );
    final pantallaCompacta = alturaSinTeclado < 340;
    final alSeleccionar = widget.alSeleccionarProfesional;

    return ConstrainedBox(
      key: const Key('panelProfesionalesAreaMapa'),
      constraints: BoxConstraints(maxHeight: alturaMaxima),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          pantallaCompacta ? 8 : 10,
          18,
          pantallaCompacta ? 10 : 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: context.paleta.colorBorde,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            SizedBox(height: pantallaCompacta ? 8 : 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: context.paleta.colorLavanda,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    area.agrupaMultiplesUbicaciones
                        ? Icons.hub_outlined
                        : Icons.location_on_outlined,
                    color: context.paleta.colorPrincipal,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        area.titulo,
                        maxLines: pantallaCompacta ? 1 : 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: context.paleta.colorTexto,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _construirEtiqueta(
                            texto: area.cantidadProfesionales == 1
                                ? '1 profesional'
                                : '${area.cantidadProfesionales} profesionales',
                            colorFondo: context.paleta.colorLavanda,
                            colorTexto: context.paleta.colorPrincipalOscuro,
                          ),
                          if (area.agrupaMultiplesUbicaciones)
                            _construirEtiqueta(
                              texto: '${area.cantidadUbicaciones} ubicaciones',
                              colorFondo: context.paleta.colorMenta,
                              colorTexto: context.paleta.colorSecundario,
                            ),
                          if (textoDistancia != null)
                            _construirEtiqueta(
                              texto: textoDistancia,
                              colorFondo: context.paleta.colorFondo,
                              colorTexto: context.paleta.colorTextoSecundario,
                              conBorde: true,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('botonCerrarPanelAreaMapa'),
                  tooltip: context.tr('Cerrar', 'Close'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(
                    Icons.close_rounded,
                    color: context.paleta.colorTextoSecundario,
                    size: 20,
                  ),
                ),
              ],
            ),
            if (area.agrupaMultiplesUbicaciones &&
                widget.alAcercarArea != null) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: const Key('botonAcercarAreaMapa'),
                  onPressed: widget.alAcercarArea,
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                  ),
                  icon: const Icon(Icons.zoom_in_rounded, size: 17),
                  label: Text(
                    context.tr(
                      'Acercar para ver ubicaciones separadas',
                      'Zoom in to see separate locations',
                    ),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
            ],
            if (mostrarBuscador) ...[
              SizedBox(height: pantallaCompacta ? 8 : 10),
              TextField(
                key: const Key('buscadorPanelAreaMapa'),
                controller: _controladorBusqueda,
                textInputAction: TextInputAction.search,
                onChanged: _actualizarBusqueda,
                style: TextStyle(
                  fontSize: 13.5,
                  color: context.paleta.colorTexto,
                ),
                decoration: InputDecoration(
                  hintText: context.tr(
                    'Buscar por nombre o especialidad',
                    'Search by name or specialty',
                  ),
                  hintStyle: TextStyle(
                    fontSize: 13,
                    color: context.paleta.colorTextoSecundario,
                  ),
                  isDense: true,
                  filled: true,
                  fillColor: context.paleta.colorFondo,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 19,
                    color: context.paleta.colorPrincipal,
                  ),
                  suffixIcon: _consultaBusqueda.isNotEmpty
                      ? IconButton(
                          key: const Key('limpiarBusquedaPanelAreaMapa'),
                          tooltip: context.tr(
                            'Limpiar búsqueda',
                            'Clear search',
                          ),
                          onPressed: _limpiarBusqueda,
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: context.paleta.colorTextoSecundario,
                          ),
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: context.paleta.colorBorde),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: context.paleta.colorBorde),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: context.paleta.colorPrincipal,
                      width: 1.4,
                    ),
                  ),
                ),
              ),
            ],
            if (hayFiltroActivo) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr(
                        'Mostrando ${profesionalesVisibles.length} de ${profesionales.length} profesionales',
                        'Showing ${profesionalesVisibles.length} of ${profesionales.length} specialists',
                      ),
                      key: const Key('conteoFiltradoPanelAreaMapa'),
                      style: TextStyle(
                        fontSize: 12,
                        color: context.paleta.colorPrincipalOscuro,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    'A–Z',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: context.paleta.colorTextoSecundario,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ] else if (profesionales.length > 1 && !pantallaCompacta) ...[
              const SizedBox(height: 8),
              Text(
                context.tr(
                  'Ordenados alfabéticamente (A–Z)',
                  'Sorted alphabetically (A–Z)',
                ),
                style: TextStyle(
                  fontSize: 11.5,
                  color: context.paleta.colorTextoSecundario,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            SizedBox(height: pantallaCompacta ? 8 : 10),
            Divider(height: 1, color: context.paleta.colorBorde),
            SizedBox(height: pantallaCompacta ? 8 : 10),
            Flexible(
              child: profesionalesVisibles.isEmpty
                  ? SingleChildScrollView(
                      child: Container(
                        key: const Key('estadoVacioBusquedaPanelAreaMapa'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 18,
                        ),
                        decoration: BoxDecoration(
                          color: context.paleta.colorFondo,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: context.paleta.colorBorde),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.search_off_rounded,
                              size: 28,
                              color: context.paleta.colorPrincipal,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              context.tr(
                                'No encontramos coincidencias. Prueba con otro nombre o especialidad.',
                                'No matches found. Try another name or specialty.',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: context.paleta.colorTexto,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              context.tr(
                                'Ningún profesional de esta ${area.agrupaMultiplesUbicaciones ? 'área' : 'ubicación'} coincide con "${_consultaBusqueda.trim()}".',
                                'No specialist in this ${area.agrupaMultiplesUbicaciones ? 'area' : 'location'} matches "${_consultaBusqueda.trim()}".',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: context.paleta.colorTextoSecundario,
                              ),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: _limpiarBusqueda,
                              icon: const Icon(Icons.clear_rounded, size: 16),
                              label: Text(
                                context.tr('Limpiar búsqueda', 'Clear search'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListenableBuilder(
                      listenable: Listenable.merge(<Listenable>[
                        GestorFavoritos.instancia.favoritos,
                        GestorFavoritos.instancia.enProceso,
                      ]),
                      builder: (context, _) {
                        return Scrollbar(
                          controller: _controladorDesplazamiento,
                          thumbVisibility: esListaLarga,
                          child: ListView.separated(
                            key: const Key('listaProfesionalesAreaMapa'),
                            controller: _controladorDesplazamiento,
                            shrinkWrap: !esListaLarga,
                            itemCount: profesionalesVisibles.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, indice) {
                              final profesional = profesionalesVisibles[indice];
                              final esSeleccionado =
                                  profesional.id ==
                                  widget.idProfesionalSeleccionado;
                              final esFavorito = GestorFavoritos.instancia
                                  .esFavoritoProfesional(profesional);
                              final estaProcesandoFavorito = GestorFavoritos
                                  .instancia
                                  .estaProcesando(
                                    profesional.id,
                                    idAlterno:
                                        profesional.idProfesionalEfectivo,
                                  );
                              return _TarjetaProfesionalEnArea(
                                profesional: profesional,
                                seleccionado: esSeleccionado,
                                esFavorito: esFavorito,
                                estaProcesandoFavorito: estaProcesandoFavorito,
                                alAlternarFavorito: () => unawaited(
                                  alternarFavoritoConAviso(
                                    context,
                                    profesional: profesional,
                                  ),
                                ),
                                alTocar: alSeleccionar == null
                                    ? null
                                    : () => alSeleccionar(profesional),
                                alVerPerfil: () =>
                                    widget.alVerPerfil(profesional),
                                alComoLlegar: () =>
                                    widget.alComoLlegar(profesional),
                              );
                            },
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirEtiqueta({
    required String texto,
    required Color colorFondo,
    required Color colorTexto,
    bool conBorde = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: colorFondo,
        borderRadius: BorderRadius.circular(10),
        border: conBorde ? Border.all(color: context.paleta.colorBorde) : null,
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: colorTexto,
        ),
      ),
    );
  }
}

class _TarjetaProfesionalEnArea extends StatelessWidget {
  final Profesional profesional;
  final bool seleccionado;
  final bool esFavorito;
  final bool estaProcesandoFavorito;
  final VoidCallback alAlternarFavorito;
  final VoidCallback? alTocar;
  final VoidCallback alVerPerfil;
  final VoidCallback alComoLlegar;

  const _TarjetaProfesionalEnArea({
    required this.profesional,
    required this.seleccionado,
    required this.esFavorito,
    required this.estaProcesandoFavorito,
    required this.alAlternarFavorito,
    required this.alTocar,
    required this.alVerPerfil,
    required this.alComoLlegar,
  });

  @override
  Widget build(BuildContext context) {
    final especialidadesTexto = profesional.especialidades.isNotEmpty
        ? profesional.especialidades.join(', ')
        : profesional.especialidad;
    final direccion = profesional.direccionConsultorio.trim();

    return Material(
      color: seleccionado
          ? context.paleta.colorLavanda.withValues(alpha: 0.42)
          : context.paleta.colorFondo,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: Key('itemProfesionalArea_${profesional.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: alTocar,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: seleccionado
                  ? context.paleta.colorPrincipal
                  : context.paleta.colorBorde,
              width: seleccionado ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AvatarFotoProfesional(
                    nombre: profesional.nombre,
                    fotoUrl: profesional.fotoUrl,
                    diametro: 48,
                    colorBorde: seleccionado
                        ? context.paleta.colorPrincipal
                        : context.paleta.colorBorde,
                    anchoBorde: seleccionado ? 2.0 : 1.2,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profesional.nombre,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: context.paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          especialidadesTexto,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.paleta.colorTextoSecundario,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ResumenCalificacionProfesional(
                          promedio: profesional.calificacion,
                          cantidad: profesional.cantidadCalificaciones,
                          compacto: true,
                        ),
                        if (direccion.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(top: 1.5),
                                child: Icon(
                                  Icons.location_on_outlined,
                                  size: 13.5,
                                  color: context.paleta.colorPrincipal,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  direccion,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.paleta.colorTextoSecundario,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  BotonFavoritoProfesional(
                    claveBoton: Key('botonFavoritoArea_${profesional.id}'),
                    profesional: profesional,
                    esFavorito: esFavorito,
                    estaProcesando: estaProcesandoFavorito,
                    alAlternar: alAlternarFavorito,
                    tamanoIcono: 20,
                    compacto: true,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: Key('botonVerPerfilArea_${profesional.id}'),
                      onPressed: alVerPerfil,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      child: const Text(
                        'Ver perfil',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      key: Key('botonComoLlegarArea_${profesional.id}'),
                      onPressed: alComoLlegar,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      icon: const Icon(Icons.directions_outlined, size: 16),
                      label: const Text(
                        'Cómo llegar',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
