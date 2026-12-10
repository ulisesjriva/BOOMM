import 'package:flutter/material.dart';

import 'package:boom/modelos/profesional.dart';
import 'package:boom/modulos/paciente/componentes/mapa_consultorio_ruta.dart';
import 'package:boom/modulos/paciente/modelos/area_mapa_profesionales.dart';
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
      backgroundColor: TemaPsicobloom.colorSuperficie,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return PanelProfesionalesAreaMapa(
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
  late final ScrollController _controladorDesplazamiento;

  @override
  void initState() {
    super.initState();
    _controladorDesplazamiento = ScrollController();
  }

  @override
  void dispose() {
    _controladorDesplazamiento.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final alturaPantalla = MediaQuery.sizeOf(context).height;
    final alturaMaxima = (alturaPantalla * 0.68).clamp(320.0, 560.0);
    final area = widget.area;
    final profesionales = area.profesionales;
    final textoDistancia = area.distanciaAproximadaTexto;
    final esListaLarga = profesionales.length > 4;
    final alSeleccionar = widget.alSeleccionarProfesional;

    return ConstrainedBox(
      key: const Key('panelProfesionalesAreaMapa'),
      constraints: BoxConstraints(maxHeight: alturaMaxima),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: TemaPsicobloom.colorBorde,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: TemaPsicobloom.colorLavanda,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    area.agrupaMultiplesUbicaciones
                        ? Icons.hub_outlined
                        : Icons.location_on_outlined,
                    color: TemaPsicobloom.colorPrincipal,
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
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: TemaPsicobloom.colorTexto,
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
                            colorFondo: TemaPsicobloom.colorLavanda,
                            colorTexto: TemaPsicobloom.colorPrincipalOscuro,
                          ),
                          if (area.agrupaMultiplesUbicaciones)
                            _construirEtiqueta(
                              texto: '${area.cantidadUbicaciones} ubicaciones',
                              colorFondo: TemaPsicobloom.colorMenta,
                              colorTexto: TemaPsicobloom.colorSecundario,
                            ),
                          if (textoDistancia != null)
                            _construirEtiqueta(
                              texto: textoDistancia,
                              colorFondo: TemaPsicobloom.colorFondo,
                              colorTexto: TemaPsicobloom.colorTextoSecundario,
                              conBorde: true,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const Key('botonCerrarPanelAreaMapa'),
                  tooltip: 'Cerrar',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(
                    Icons.close_rounded,
                    color: TemaPsicobloom.colorTextoSecundario,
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
                  label: const Text(
                    'Acercar para ver ubicaciones separadas',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
            ],
            if (profesionales.length > 1) ...[
              const SizedBox(height: 8),
              const Text(
                'Ordenados alfabéticamente (A–Z)',
                style: TextStyle(
                  fontSize: 11.5,
                  color: TemaPsicobloom.colorTextoSecundario,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const SizedBox(height: 10),
            const Divider(height: 1, color: TemaPsicobloom.colorBorde),
            const SizedBox(height: 10),
            Flexible(
              child: Scrollbar(
                controller: _controladorDesplazamiento,
                thumbVisibility: esListaLarga,
                child: ListView.separated(
                  key: const Key('listaProfesionalesAreaMapa'),
                  controller: _controladorDesplazamiento,
                  shrinkWrap: !esListaLarga,
                  itemCount: profesionales.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, indice) {
                    final profesional = profesionales[indice];
                    final esSeleccionado =
                        profesional.id == widget.idProfesionalSeleccionado;
                    return _TarjetaProfesionalEnArea(
                      profesional: profesional,
                      seleccionado: esSeleccionado,
                      alTocar: alSeleccionar == null
                          ? null
                          : () => alSeleccionar(profesional),
                      alVerPerfil: () => widget.alVerPerfil(profesional),
                      alComoLlegar: () => widget.alComoLlegar(profesional),
                    );
                  },
                ),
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
        border: conBorde ? Border.all(color: TemaPsicobloom.colorBorde) : null,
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
  final VoidCallback? alTocar;
  final VoidCallback alVerPerfil;
  final VoidCallback alComoLlegar;

  const _TarjetaProfesionalEnArea({
    required this.profesional,
    required this.seleccionado,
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
          ? TemaPsicobloom.colorLavanda.withValues(alpha: 0.42)
          : TemaPsicobloom.colorFondo,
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
                  ? TemaPsicobloom.colorPrincipal
                  : TemaPsicobloom.colorBorde,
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
                        ? TemaPsicobloom.colorPrincipal
                        : TemaPsicobloom.colorBorde,
                    anchoBorde: seleccionado ? 2.0 : 1.2,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profesional.nombre,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: TemaPsicobloom.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          especialidadesTexto,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: TemaPsicobloom.colorTextoSecundario,
                            height: 1.25,
                          ),
                        ),
                        if (direccion.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 1.5),
                                child: Icon(
                                  Icons.location_on_outlined,
                                  size: 13.5,
                                  color: TemaPsicobloom.colorPrincipal,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  direccion,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: TemaPsicobloom.colorTextoSecundario,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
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
