import 'package:flutter/material.dart';

import 'package:boom/modulos/administrador/vistas/componentes_administracion.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Estado posible de una solicitud ficticia en la demostracion de validacion automatica.
enum EstadoValidacionDemo {
  pendienteEjecutar,
  aprobacionSugerida,
  revisionManual,
  rechazoSugerido,
}

/// Regla individual evaluada por el motor simulado de validacion automatica.
class ReglaValidacionDemo {
  const ReglaValidacionDemo({
    required this.nombreEs,
    required this.nombreEn,
    required this.cumple,
    required this.detalleEs,
    required this.detalleEn,
  });

  final String nombreEs;
  final String nombreEn;
  final bool cumple;
  final String detalleEs;
  final String detalleEn;
}

/// Caso ficticio de postulacion profesional (100% simulado en memoria, nunca
/// modifica profesionales ni cuentas reales de Supabase).
class CasoValidacionDemo {
  const CasoValidacionDemo({
    required this.id,
    required this.nombreFicticio,
    required this.cedulaFicticia,
    required this.registroSenescyt,
    required this.registroMsp,
    required this.especialidadDeclarada,
    required this.estadoEsperado,
    required this.puntajeConfianza,
    required this.resumenEs,
    required this.resumenEn,
    required this.reglas,
    this.estadoActual = EstadoValidacionDemo.pendienteEjecutar,
    this.corregidoPorAdmin = false,
    this.notaCorreccion,
  });

  final String id;
  final String nombreFicticio;
  final String cedulaFicticia;
  final String registroSenescyt;
  final String registroMsp;
  final String especialidadDeclarada;
  final EstadoValidacionDemo estadoEsperado;
  final int puntajeConfianza;
  final String resumenEs;
  final String resumenEn;
  final List<ReglaValidacionDemo> reglas;
  final EstadoValidacionDemo estadoActual;
  final bool corregidoPorAdmin;
  final String? notaCorreccion;

  CasoValidacionDemo copiarCon({
    EstadoValidacionDemo? estadoActual,
    bool? corregidoPorAdmin,
    String? notaCorreccion,
  }) {
    return CasoValidacionDemo(
      id: id,
      nombreFicticio: nombreFicticio,
      cedulaFicticia: cedulaFicticia,
      registroSenescyt: registroSenescyt,
      registroMsp: registroMsp,
      especialidadDeclarada: especialidadDeclarada,
      estadoEsperado: estadoEsperado,
      puntajeConfianza: puntajeConfianza,
      resumenEs: resumenEs,
      resumenEn: resumenEn,
      reglas: reglas,
      estadoActual: estadoActual ?? this.estadoActual,
      corregidoPorAdmin: corregidoPorAdmin ?? this.corregidoPorAdmin,
      notaCorreccion: notaCorreccion ?? this.notaCorreccion,
    );
  }
}

/// Pantalla aislada y claramente etiquetada como SIMULACION / DEMO para mostrar
/// como operaria un motor de validacion automatica de credenciales (SENESCYT /
/// MSP / cedula / coherencia de especialidad) con supervision humana
/// (human-in-the-loop) y correccion manual auditada.
class PantallaValidacionAutomaticaDemoAdmin extends StatefulWidget {
  const PantallaValidacionAutomaticaDemoAdmin({super.key});

  @override
  State<PantallaValidacionAutomaticaDemoAdmin> createState() =>
      _PantallaValidacionAutomaticaDemoAdminState();
}

class _PantallaValidacionAutomaticaDemoAdminState
    extends State<PantallaValidacionAutomaticaDemoAdmin> {
  late List<CasoValidacionDemo> _casos;
  String _filtro = 'todos';
  bool _ejecutandoLote = false;

  @override
  void initState() {
    super.initState();
    _casos = _crearCasosFicticiosIniciales();
  }

  @override
  void dispose() {
    AvisoTemporalBloom.ocultarActual(context);
    super.dispose();
  }

  static List<CasoValidacionDemo> _crearCasosFicticiosIniciales() {
    return const <CasoValidacionDemo>[
      CasoValidacionDemo(
        id: 'demo-01',
        nombreFicticio: 'Dra. Valeria Mendoza Paredes (Demo)',
        cedulaFicticia: '0604123456',
        registroSenescyt: '1005-2019-2098412',
        registroMsp: 'MSP-ACESS-2020-1142',
        especialidadDeclarada: 'Psicología Clínica',
        estadoEsperado: EstadoValidacionDemo.aprobacionSugerida,
        puntajeConfianza: 98,
        resumenEs: 'Coincidencia completa de cédula, título en SENESCYT, habilitación MSP vigente y especialidad clínica.',
        resumenEn: 'Full match on national ID, SENESCYT degree, active MSP license, and clinical specialty.',
        reglas: <ReglaValidacionDemo>[
          ReglaValidacionDemo(
            nombreEs: 'Cédula ecuatoriana válida',
            nombreEn: 'Valid Ecuadorian ID',
            cumple: true,
            detalleEs: 'Dígito verificador y formato de 10 dígitos correctos.',
            detalleEn: 'Check digit and 10-digit format verified.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Título registrado en SENESCYT (simulado)',
            nombreEn: 'SENESCYT degree match (simulated)',
            cumple: true,
            detalleEs:
                'Psicóloga Clínica — Universidad Nacional de Chimborazo.',
            detalleEn: 'Clinical Psychologist — UNACH (simulated catalog).',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Habilitación MSP / ACESS (simulado)',
            nombreEn: 'MSP / ACESS active license (simulated)',
            cumple: true,
            detalleEs: 'Registro sanitario vigente sin observaciones.',
            detalleEn: 'Active healthcare registration without alerts.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Coherencia de especialidad',
            nombreEn: 'Specialty consistency',
            cumple: true,
            detalleEs: 'Especialidad declarada coincide con el título.',
            detalleEn: 'Declared specialty matches registered degree.',
          ),
        ],
      ),
      CasoValidacionDemo(
        id: 'demo-02',
        nombreFicticio: 'Ps. Andrés Villacís Torres (Demo)',
        cedulaFicticia: '0603987654',
        registroSenescyt: '1005-2021-3182204',
        registroMsp: 'MSP-EN-TRAMITE-089',
        especialidadDeclarada: 'Psicoterapia Cognitiva',
        estadoEsperado: EstadoValidacionDemo.revisionManual,
        puntajeConfianza: 68,
        resumenEs: 'Título válido en catálogo simulado, pero la habilitación MSP aparece en trámite y requiere verificación humana.',
        resumenEn: 'Degree valid in simulated catalog, but MSP license appears pending and requires human review.',
        reglas: <ReglaValidacionDemo>[
          ReglaValidacionDemo(
            nombreEs: 'Cédula ecuatoriana válida',
            nombreEn: 'Valid Ecuadorian ID',
            cumple: true,
            detalleEs: 'Formato válido en la simulación.',
            detalleEn: 'Valid format in simulation.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Título registrado en SENESCYT (simulado)',
            nombreEn: 'SENESCYT degree match (simulated)',
            cumple: true,
            detalleEs: 'Psicólogo General con posgrado en Psicoterapia.',
            detalleEn: 'General Psychologist with Psychotherapy degree.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Habilitación MSP / ACESS (simulado)',
            nombreEn: 'MSP / ACESS active license (simulated)',
            cumple: false,
            detalleEs: 'Consta en estado "En renovación"; revisar certificado.',
            detalleEn:
                'Listed as "Renewal pending"; inspect uploaded certificate.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Coherencia de especialidad',
            nombreEn: 'Specialty consistency',
            cumple: true,
            detalleEs: 'Coincide con formación de posgrado.',
            detalleEn: 'Matches postgraduate training.',
          ),
        ],
      ),
      CasoValidacionDemo(
        id: 'demo-03',
        nombreFicticio: 'Lic. Camila Rojas Benítez (Demo)',
        cedulaFicticia: '0605112233',
        registroSenescyt: '1024-2020-1955012',
        registroMsp: 'MSP-ACESS-2021-4421',
        especialidadDeclarada: 'Neuropsicología',
        estadoEsperado: EstadoValidacionDemo.revisionManual,
        puntajeConfianza: 56,
        resumenEs: 'Discrepancia detectada: declaró Neuropsicología, pero el título simulado corresponde a Psicología Educativa.',
        resumenEn: 'Discrepancy detected: declared Neuropsychology, while simulated degree is Educational Psychology.',
        reglas: <ReglaValidacionDemo>[
          ReglaValidacionDemo(
            nombreEs: 'Cédula ecuatoriana válida',
            nombreEn: 'Valid Ecuadorian ID',
            cumple: true,
            detalleEs: 'Identidad verificada en catálogo de prueba.',
            detalleEn: 'Identity verified in demo catalog.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Título registrado en SENESCYT (simulado)',
            nombreEn: 'SENESCYT degree match (simulated)',
            cumple: true,
            detalleEs: 'Licenciatura en Psicología Educativa.',
            detalleEn: 'B.Sc. in Educational Psychology.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Habilitación MSP / ACESS (simulado)',
            nombreEn: 'MSP / ACESS active license (simulated)',
            cumple: true,
            detalleEs: 'Registro activo en simulación.',
            detalleEn: 'Active license in simulation.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Coherencia de especialidad',
            nombreEn: 'Specialty consistency',
            cumple: false,
            detalleEs: 'No consta respaldo de posgrado en Neuropsicología.',
            detalleEn: 'No postgraduate Neuropsychology credential found.',
          ),
        ],
      ),
      CasoValidacionDemo(
        id: 'demo-04',
        nombreFicticio: 'Sr. Marcos Cárdenas L. (Demo)',
        cedulaFicticia: '0609000111',
        registroSenescyt: 'SIN-REGISTRO-9999',
        registroMsp: 'NO-ENCONTRADO',
        especialidadDeclarada: 'Psicología Clínica',
        estadoEsperado: EstadoValidacionDemo.rechazoSugerido,
        puntajeConfianza: 16,
        resumenEs: 'No se encontró título habilitante ni registro sanitario en el catálogo simulado. Se sugiere rechazo preventivo.',
        resumenEn: 'No qualifying degree or health registration found in simulated catalog. Preventive rejection suggested.',
        reglas: <ReglaValidacionDemo>[
          ReglaValidacionDemo(
            nombreEs: 'Cédula ecuatoriana válida',
            nombreEn: 'Valid Ecuadorian ID',
            cumple: false,
            detalleEs: 'Dígito verificador inconsistente en datos ficticios.',
            detalleEn: 'Inconsistent check digit in fictitious data.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Título registrado en SENESCYT (simulado)',
            nombreEn: 'SENESCYT degree match (simulated)',
            cumple: false,
            detalleEs: 'Código inexistente en catálogo de prueba.',
            detalleEn: 'Code not found in test catalog.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Habilitación MSP / ACESS (simulado)',
            nombreEn: 'MSP / ACESS active license (simulated)',
            cumple: false,
            detalleEs: 'Sin registro sanitario.',
            detalleEn: 'No healthcare license on file.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Coherencia de especialidad',
            nombreEn: 'Specialty consistency',
            cumple: false,
            detalleEs: 'No verificable sin título.',
            detalleEn: 'Cannot verify without a registered degree.',
          ),
        ],
      ),
      CasoValidacionDemo(
        id: 'demo-05',
        nombreFicticio: 'Dra. Gabriela Orbe Cevallos (Demo)',
        cedulaFicticia: '0604778899',
        registroSenescyt: '1005-2018-1744109',
        registroMsp: 'MSP-ACESS-2019-7820',
        especialidadDeclarada: 'Psicología Clínica y Familiar',
        estadoEsperado: EstadoValidacionDemo.aprobacionSugerida,
        puntajeConfianza: 96,
        resumenEs: 'Credenciales simuladas completas para atención clínica y terapia familiar.',
        resumenEn: 'Complete simulated credentials for clinical care and family therapy.',
        reglas: <ReglaValidacionDemo>[
          ReglaValidacionDemo(
            nombreEs: 'Cédula ecuatoriana válida',
            nombreEn: 'Valid Ecuadorian ID',
            cumple: true,
            detalleEs: 'Validación sintáctica aprobada.',
            detalleEn: 'Format check passed.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Título registrado en SENESCYT (simulado)',
            nombreEn: 'SENESCYT degree match (simulated)',
            cumple: true,
            detalleEs: 'Magíster en Psicología Clínica y Familiar.',
            detalleEn: 'M.Sc. in Clinical & Family Psychology.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Habilitación MSP / ACESS (simulado)',
            nombreEn: 'MSP / ACESS active license (simulated)',
            cumple: true,
            detalleEs: 'Registro sanitario activo.',
            detalleEn: 'Active healthcare registration.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Coherencia de especialidad',
            nombreEn: 'Specialty consistency',
            cumple: true,
            detalleEs: 'Cobertura exacta de especialidades declaradas.',
            detalleEn: 'Exact match with declared specialties.',
          ),
        ],
      ),
      CasoValidacionDemo(
        id: 'demo-06',
        nombreFicticio: 'Ps. Mateo Guevara Ríos (Demo)',
        cedulaFicticia: '0603554422',
        registroSenescyt: '1005-2019-2098412',
        registroMsp: 'MSP-VENCIDO-2018',
        especialidadDeclarada: 'Psicología General',
        estadoEsperado: EstadoValidacionDemo.rechazoSugerido,
        puntajeConfianza: 24,
        resumenEs: 'Alerta de duplicidad: el número SENESCYT coincide con otro postulante ficticio y el registro MSP consta vencido.',
        resumenEn: 'Duplicate alert: SENESCYT number matches another fictitious applicant and MSP license is expired.',
        reglas: <ReglaValidacionDemo>[
          ReglaValidacionDemo(
            nombreEs: 'Cédula ecuatoriana válida',
            nombreEn: 'Valid Ecuadorian ID',
            cumple: true,
            detalleEs: 'Formato correcto.',
            detalleEn: 'Valid format.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Título registrado en SENESCYT (simulado)',
            nombreEn: 'SENESCYT degree match (simulated)',
            cumple: false,
            detalleEs: 'Número de registro duplicado en otra ficha ficticia.',
            detalleEn: 'Registration number duplicated on another demo record.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Habilitación MSP / ACESS (simulado)',
            nombreEn: 'MSP / ACESS active license (simulated)',
            cumple: false,
            detalleEs: 'Documento caducado en la simulación.',
            detalleEn: 'Expired document in simulation.',
          ),
          ReglaValidacionDemo(
            nombreEs: 'Coherencia de especialidad',
            nombreEn: 'Specialty consistency',
            cumple: false,
            detalleEs: 'Bloqueada por alerta de duplicidad.',
            detalleEn: 'Blocked due to duplicate alert.',
          ),
        ],
      ),
    ];
  }

  List<CasoValidacionDemo> get _casosFiltrados {
    return _casos.where((caso) {
      switch (_filtro) {
        case 'aprobacion':
          return caso.estadoActual == EstadoValidacionDemo.aprobacionSugerida;
        case 'revision':
          return caso.estadoActual == EstadoValidacionDemo.revisionManual;
        case 'rechazo':
          return caso.estadoActual == EstadoValidacionDemo.rechazoSugerido;
        case 'corregidos':
          return caso.corregidoPorAdmin;
        default:
          return true;
      }
    }).toList();
  }

  Future<void> _ejecutarValidacionMasiva() async {
    if (_ejecutandoLote) return;
    setState(() => _ejecutandoLote = true);
    await Future<void>.delayed(const Duration(milliseconds: 280));
    if (!mounted) return;
    setState(() {
      _casos = _casos
          .map(
            (c) => c.corregidoPorAdmin
                ? c
                : c.copiarCon(estadoActual: c.estadoEsperado),
          )
          .toList();
      _ejecutandoLote = false;
    });
    AvisoTemporalBloom.mostrarExito(
      context,
      mensaje: context.tr(
        'Simulación completada: ${_casos.length} solicitudes ficticias evaluadas.',
        'Simulation complete: ${_casos.length} fictitious applications evaluated.',
      ),
    );
  }

  void _evaluarCasoIndividual(String id) {
    setState(() {
      _casos = _casos
          .map(
            (c) => c.id == id
                ? c.copiarCon(
                    estadoActual: c.estadoEsperado,
                    corregidoPorAdmin: false,
                  )
                : c,
          )
          .toList();
    });
  }

  void _reiniciarDemo() {
    setState(() {
      _filtro = 'todos';
      _casos = _crearCasosFicticiosIniciales();
    });
    AvisoTemporalBloom.mostrarInformacion(
      context,
      mensaje: context.tr(
        'Demostración reiniciada a su estado inicial.',
        'Demo reset to its initial state.',
      ),
    );
  }

  Future<void> _abrirDialogoCorregirResultado(CasoValidacionDemo caso) async {
    final resultado =
        await showDialog<({EstadoValidacionDemo estado, String nota})>(
          context: context,
          builder: (_) => _DialogoCorregirResultadoDemo(caso: caso),
        );

    if (resultado == null || !mounted) return;
    setState(() {
      _casos = _casos
          .map(
            (c) => c.id == caso.id
                ? c.copiarCon(
                    estadoActual: resultado.estado,
                    corregidoPorAdmin: true,
                    notaCorreccion: resultado.nota,
                  )
                : c,
          )
          .toList();
    });
    AvisoTemporalBloom.mostrarExito(
      context,
      mensaje: context.tr(
        'Decisión manual registrada en la simulación.',
        'Manual override recorded in the simulation.',
      ),
    );
  }

  ({String texto, Color textoColor, Color fondoColor}) _estiloEstado(
    BuildContext context,
    EstadoValidacionDemo estado,
  ) {
    final paleta = context.paleta;
    switch (estado) {
      case EstadoValidacionDemo.pendienteEjecutar:
        return (
          texto: context.tr('Sin evaluar', 'Not evaluated'),
          textoColor: paleta.colorTextoSecundario,
          fondoColor: paleta.colorSuperficieElevada,
        );
      case EstadoValidacionDemo.aprobacionSugerida:
        return (
          texto: context.tr('Aprobación sugerida', 'Approval suggested'),
          textoColor: paleta.colorExito,
          fondoColor: paleta.colorFondoExito,
        );
      case EstadoValidacionDemo.revisionManual:
        return (
          texto: context.tr('Revisión manual', 'Manual review'),
          textoColor: paleta.colorAdvertencia,
          fondoColor: paleta.colorFondoAdvertencia,
        );
      case EstadoValidacionDemo.rechazoSugerido:
        return (
          texto: context.tr('Rechazo sugerido', 'Rejection suggested'),
          textoColor: paleta.colorError,
          fondoColor: paleta.colorFondoError,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final en = context.esIngles;
    final filtrados = _casosFiltrados;
    final evaluados = _casos
        .where((c) => c.estadoActual != EstadoValidacionDemo.pendienteEjecutar)
        .length;

    return Scaffold(
      key: const Key('pantallaValidacionAutomaticaDemoAdmin'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        title: Text(
          context.tr(
            'Validación automática (Demo)',
            'Automated validation (Demo)',
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            key: const Key('botonReiniciarDemoValidacion'),
            tooltip: context.tr('Reiniciar demostración', 'Reset demo'),
            onPressed: _reiniciarDemo,
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // Banner explicito de simulacion aislada
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: paleta.colorFondoAdvertencia,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: paleta.colorAdvertencia.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.science_outlined,
                    color: paleta.colorAdvertencia,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(
                            'Entorno simulado — Solo demostración',
                            'Simulated environment — Demo only',
                          ),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: paleta.colorAdvertencia,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          context.tr(
                            'Todos los postulantes, cédulas y registros SENESCYT/MSP mostrados aquí son ficticios. Ejecutar o corregir casos no modifica profesionales ni cuentas reales.',
                            'All applicants, IDs, and SENESCYT/MSP records shown here are fictitious. Running or overriding cases never modifies real accounts.',
                          ),
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.38,
                            color: paleta.colorTexto,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Boton de ejecucion masiva + progreso
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    key: const Key('botonEjecutarValidacionMasivaDemo'),
                    onPressed: _ejecutandoLote
                        ? null
                        : _ejecutarValidacionMasiva,
                    icon: _ejecutandoLote
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.auto_awesome_rounded, size: 19),
                    label: Text(
                      context.tr(
                        'Ejecutar validación automática ($evaluados/${_casos.length})',
                        'Run automated validation ($evaluados/${_casos.length})',
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Filtros rapidos
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final opcion in <(String, String, String)>[
                    ('todos', 'Todos', 'All'),
                    ('aprobacion', 'Aprobación sugerida', 'Approval'),
                    ('revision', 'Revisión manual', 'Manual review'),
                    ('rechazo', 'Rechazo sugerido', 'Rejection'),
                    ('corregidos', 'Corregidos', 'Overridden'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(context.tr(opcion.$2, opcion.$3)),
                        selected: _filtro == opcion.$1,
                        onSelected: (_) => setState(() => _filtro = opcion.$1),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Lista de casos ficticios
            if (filtrados.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: paleta.colorSuperficie,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: paleta.colorBorde),
                ),
                child: Text(
                  context.tr(
                    'No hay casos simulados en este filtro. Ejecuta la validación automática o cambia de filtro.',
                    'No simulated cases in this filter. Run automated validation or switch filters.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: paleta.colorTextoSecundario),
                ),
              )
            else
              ...filtrados.map((caso) {
                final estilo = _estiloEstado(context, caso.estadoActual);
                final yaEvaluado =
                    caso.estadoActual != EstadoValidacionDemo.pendienteEjecutar;
                return Container(
                  key: Key('tarjetaCasoDemo_${caso.id}'),
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: paleta.colorSuperficie,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: paleta.colorBorde),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  caso.nombreFicticio,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: paleta.colorTexto,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${caso.especialidadDeclarada} · CI ${caso.cedulaFicticia}',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: paleta.colorTextoSecundario,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          EtiquetaEstadoAdministracion(
                            texto: estilo.texto,
                            colorTexto: estilo.textoColor,
                            colorFondo: estilo.fondoColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'SENESCYT: ${caso.registroSenescyt}  |  MSP: ${caso.registroMsp}',
                        style: TextStyle(
                          fontSize: 11.8,
                          fontWeight: FontWeight.w600,
                          color: paleta.colorPrincipalOscuro,
                        ),
                      ),
                      if (yaEvaluado) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: caso.puntajeConfianza / 100.0,
                                  minHeight: 7,
                                  backgroundColor: paleta.colorBorde.withValues(
                                    alpha: 0.4,
                                  ),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    estilo.textoColor,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${caso.puntajeConfianza}%',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: estilo.textoColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          en ? caso.resumenEn : caso.resumenEs,
                          style: TextStyle(
                            fontSize: 12.8,
                            height: 1.38,
                            color: paleta.colorTexto,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...caso.reglas.map(
                          (regla) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  regla.cumple
                                      ? Icons.check_circle_outline_rounded
                                      : Icons.error_outline_rounded,
                                  size: 16,
                                  color: regla.cumple
                                      ? paleta.colorExito
                                      : paleta.colorError,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${en ? regla.nombreEn : regla.nombreEs}: ${en ? regla.detalleEn : regla.detalleEs}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: paleta.colorTextoSecundario,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (caso.corregidoPorAdmin &&
                          caso.notaCorreccion != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: paleta.colorLavanda.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            context.tr(
                              'Corrección humana: ${caso.notaCorreccion}',
                              'Human override: ${caso.notaCorreccion}',
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: paleta.colorPrincipalOscuro,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (!yaEvaluado)
                            OutlinedButton.icon(
                              key: Key('botonEvaluarCasoDemo_${caso.id}'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 44),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                              ),
                              onPressed: () => _evaluarCasoIndividual(caso.id),
                              icon: const Icon(
                                Icons.play_arrow_rounded,
                                size: 18,
                              ),
                              label: Text(context.tr('Evaluar', 'Evaluate')),
                            ),
                          OutlinedButton.icon(
                            key: Key('botonCorregirCasoDemo_${caso.id}'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                            ),
                            onPressed: () =>
                                _abrirDialogoCorregirResultado(caso),
                            icon: const Icon(Icons.edit_note_rounded, size: 18),
                            label: Text(
                              context.tr(
                                'Corregir resultado',
                                'Override result',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _DialogoCorregirResultadoDemo extends StatefulWidget {
  const _DialogoCorregirResultadoDemo({required this.caso});

  final CasoValidacionDemo caso;

  @override
  State<_DialogoCorregirResultadoDemo> createState() =>
      _DialogoCorregirResultadoDemoState();
}

class _DialogoCorregirResultadoDemoState
    extends State<_DialogoCorregirResultadoDemo> {
  late EstadoValidacionDemo _nuevoEstado;
  late final TextEditingController _controladorNota;
  String? _errorLocal;

  @override
  void initState() {
    super.initState();
    _nuevoEstado =
        widget.caso.estadoActual == EstadoValidacionDemo.pendienteEjecutar
        ? widget.caso.estadoEsperado
        : widget.caso.estadoActual;
    _controladorNota = TextEditingController(
      text: widget.caso.notaCorreccion ?? '',
    );
  }

  @override
  void dispose() {
    _controladorNota.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    return AlertDialog(
      key: const Key('dialogoCorregirResultadoDemo'),
      backgroundColor: paleta.colorSuperficie,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        context.tr('Corregir resultado (Demo)', 'Override result (Demo)'),
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.bold,
          color: paleta.colorTexto,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.caso.nombreFicticio,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: paleta.colorTexto,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text(context.tr('Aprobar', 'Approve')),
                  selected:
                      _nuevoEstado == EstadoValidacionDemo.aprobacionSugerida,
                  onSelected: (_) => setState(() {
                    _nuevoEstado = EstadoValidacionDemo.aprobacionSugerida;
                  }),
                ),
                ChoiceChip(
                  label: Text(context.tr('Revisión manual', 'Manual review')),
                  selected: _nuevoEstado == EstadoValidacionDemo.revisionManual,
                  onSelected: (_) => setState(() {
                    _nuevoEstado = EstadoValidacionDemo.revisionManual;
                  }),
                ),
                ChoiceChip(
                  label: Text(context.tr('Rechazar', 'Reject')),
                  selected:
                      _nuevoEstado == EstadoValidacionDemo.rechazoSugerido,
                  onSelected: (_) => setState(() {
                    _nuevoEstado = EstadoValidacionDemo.rechazoSugerido;
                  }),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('campoNotaCorreccionDemo'),
              controller: _controladorNota,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: context.tr(
                  'Justificación humana (obligatoria)',
                  'Human review note (required)',
                ),
                hintText: context.tr(
                  'Ej. Se verificó certificado actualizado en sesión demo...',
                  'E.g. Verified updated certificate during demo review...',
                ),
                errorText: _errorLocal,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.tr('Cancelar', 'Cancel')),
        ),
        ElevatedButton(
          key: const Key('botonGuardarCorreccionDemo'),
          style: ElevatedButton.styleFrom(minimumSize: const Size(120, 44)),
          onPressed: () {
            final nota = _controladorNota.text.trim();
            if (nota.length < 5) {
              setState(() {
                _errorLocal = context.tr(
                  'Escribe al menos 5 caracteres de justificación.',
                  'Enter at least 5 characters of justification.',
                );
              });
              return;
            }
            Navigator.of(context).pop((estado: _nuevoEstado, nota: nota));
          },
          child: Text(context.tr('Guardar cambio', 'Save override')),
        ),
      ],
    );
  }
}
