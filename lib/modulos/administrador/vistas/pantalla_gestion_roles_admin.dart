import 'package:flutter/material.dart';

import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/administrador/servicios/servicio_administracion.dart';
import 'package:boom/modulos/administrador/vistas/componentes_administracion.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/contenedor_recarga_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla dedicada de gestion bidireccional de roles (Admin <-> Paciente):
/// - Lista administradores activos con proteccion contra auto-retiro y ultimo admin.
/// - Permite buscar cuentas activas de paciente para ascenderlas a administrador.
/// - Permite cambiar otros administradores a paciente preservando cuenta e historial.
class PantallaGestionRolesAdmin extends StatefulWidget {
  const PantallaGestionRolesAdmin({
    super.key,
    required this.idAdministradorActual,
    this.servicio = const ServicioAdministracion(),
    this.alActualizarRoles,
  });

  final String idAdministradorActual;
  final ServicioAdministracion servicio;
  final VoidCallback? alActualizarRoles;

  @override
  State<PantallaGestionRolesAdmin> createState() =>
      _PantallaGestionRolesAdminState();
}

class _PantallaGestionRolesAdminState extends State<PantallaGestionRolesAdmin> {
  final TextEditingController _controladorBusqueda = TextEditingController();
  bool _cargando = true;
  bool _procesando = false;
  String? _error;
  String _filtroRolElegible = 'todos';
  List<UsuarioAdministracion> _administradores = const [];
  List<UsuarioAdministracion> _cuentasElegibles = const [];

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  @override
  void dispose() {
    _controladorBusqueda.dispose();
    super.dispose();
  }

  Future<void> _cargarDatos() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final admins = await widget.servicio.listarAdministradores();
      final usuarios = await widget.servicio.listarUsuarios(
        busqueda: _controladorBusqueda.text.trim(),
        rol: _filtroRolElegible,
        pagina: 0,
        tamano: 50,
      );
      if (!mounted) return;
      setState(() {
        _administradores = admins;
        _cuentasElegibles = usuarios
            .where(
              (u) =>
                  u.cuentaActiva &&
                  (u.rol == 'paciente' || u.rol == 'profesional'),
            )
            .toList();
        _cargando = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _error = ServicioAdministracion.explicarError(error);
      });
    }
  }

  Future<void> _buscarCuentasElegibles() async {
    setState(() => _procesando = true);
    try {
      final usuarios = await widget.servicio.listarUsuarios(
        busqueda: _controladorBusqueda.text.trim(),
        rol: _filtroRolElegible,
        pagina: 0,
        tamano: 50,
      );
      if (!mounted) return;
      setState(() {
        _cuentasElegibles = usuarios
            .where(
              (u) =>
                  u.cuentaActiva &&
                  (u.rol == 'paciente' || u.rol == 'profesional'),
            )
            .toList();
        _procesando = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _procesando = false);
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: ServicioAdministracion.explicarError(error),
      );
    }
  }

  Future<void> _confirmarPromoverPaciente(UsuarioAdministracion usuario) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) {
        final paleta = contextoDialogo.paleta;
        return AlertDialog(
          key: const Key('dialogoConfirmarPromoverAdmin'),
          backgroundColor: paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            contextoDialogo.tr(
              '¿Ascender a administrador?',
              'Promote to administrator?',
            ),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: paleta.colorTexto,
            ),
          ),
          content: Text(
            contextoDialogo.tr(
              'La cuenta de ${usuario.nombreCompleto} (${usuario.correo}) pasará a tener privilegios de administración y la acción quedará registrada en la auditoría.',
              '${usuario.nombreCompleto} (${usuario.correo}) will gain administrator privileges and this action will be recorded in the audit log.',
            ),
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: paleta.colorTextoSecundario,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              child: Text(contextoDialogo.tr('Cancelar', 'Cancel')),
            ),
            ElevatedButton(
              key: const Key('botonConfirmarPromoverAdmin'),
              style: ElevatedButton.styleFrom(minimumSize: const Size(120, 44)),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              child: Text(
                contextoDialogo.tr('Ascender a admin', 'Promote to admin'),
              ),
            ),
          ],
        );
      },
    );

    if (confirmado != true || !mounted) return;
    setState(() => _procesando = true);
    try {
      await widget.servicio.promoverPacienteAAdministrador(usuario.id);
      if (!mounted) return;
      widget.alActualizarRoles?.call();
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: context.tr(
          '${usuario.nombreCompleto} ahora es administrador.',
          '${usuario.nombreCompleto} is now an administrator.',
        ),
      );
      await _cargarDatos();
    } catch (error) {
      if (!mounted) return;
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: ServicioAdministracion.explicarError(error),
      );
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  Future<void> _confirmarCambiarAPaciente(UsuarioAdministracion admin) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) {
        final paleta = contextoDialogo.paleta;
        return AlertDialog(
          key: const Key('dialogoConfirmarDegradarAdmin'),
          backgroundColor: paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            contextoDialogo.tr(
              '¿Cambiar administrador a paciente?',
              'Switch administrator to patient?',
            ),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: paleta.colorTexto,
            ),
          ),
          content: Text(
            contextoDialogo.tr(
              '${admin.nombreCompleto} perderá el acceso al panel de administración y pasará al rol paciente conservando su cuenta e historial. Esta acción se audita.',
              '${admin.nombreCompleto} will lose admin panel access and switch to the patient role while keeping their account and history. This action is audited.',
            ),
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: paleta.colorTextoSecundario,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              child: Text(contextoDialogo.tr('Cancelar', 'Cancel')),
            ),
            ElevatedButton(
              key: const Key('botonConfirmarDegradarAdmin'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(120, 44),
                backgroundColor: paleta.colorError,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              child: Text(
                contextoDialogo.tr('Cambiar a paciente', 'Switch to patient'),
              ),
            ),
          ],
        );
      },
    );

    if (confirmado != true || !mounted) return;
    setState(() => _procesando = true);
    try {
      await widget.servicio.cambiarAdministradorAPaciente(admin.id);
      if (!mounted) return;
      widget.alActualizarRoles?.call();
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: context.tr(
          '${admin.nombreCompleto} cambió al rol paciente.',
          '${admin.nombreCompleto} switched to patient role.',
        ),
      );
      await _cargarDatos();
    } catch (error) {
      if (!mounted) return;
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: ServicioAdministracion.explicarError(error),
      );
    } finally {
      if (mounted) setState(() => _procesando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = context.paleta;
    final adminsActivosCount = _administradores
        .where((a) => a.cuentaActiva)
        .length;

    return Scaffold(
      key: const Key('pantallaGestionRolesAdmin'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        title: Text(
          context.tr('Administradores', 'Administrators'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: ContenedorRecargaBloom(
          alRecargar: _cargarDatos,
          child: _cargando
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  children: [
                    // Banner de regla de seguridad
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: paleta.colorFondoInformacion,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: paleta.colorInformacion.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.admin_panel_settings_outlined,
                            color: paleta.colorInformacion,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              context.tr(
                                'Siempre debe permanecer al menos un administrador activo. Puedes ascender cuentas activas de paciente o profesional; no puedes cambiar tu propio rol.',
                                'At least one active administrator must always remain. You can promote active patient or specialist accounts; you cannot change your own role.',
                              ),
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.38,
                                color: paleta.colorTexto,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (_error != null) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: paleta.colorFondoError,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: paleta.colorError.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _error!,
                              style: TextStyle(
                                color: paleta.colorError,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: _cargarDatos,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: Text(
                                context.tr('Reintentar', 'Try again'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Seccion 1: Administradores vigentes
                    Text(
                      context.tr(
                        'Administradores vigentes (${_administradores.length})',
                        'Current administrators (${_administradores.length})',
                      ),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_administradores.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: paleta.colorSuperficie,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: paleta.colorBorde),
                        ),
                        child: Text(
                          context.tr(
                            'No se encontraron administradores registrados.',
                            'No registered administrators found.',
                          ),
                          style: TextStyle(color: paleta.colorTextoSecundario),
                        ),
                      )
                    else
                      ..._administradores.map((admin) {
                        final esActual =
                            admin.id == widget.idAdministradorActual;
                        final puedeDegradar =
                            !esActual && adminsActivosCount > 1 && !_procesando;
                        return Container(
                          key: Key('tarjetaAdminRol_${admin.id}'),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: paleta.colorSuperficie,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: paleta.colorBorde),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  AvatarInicialesOFotoAdmin(
                                    nombre: admin.nombreCompleto,
                                    fotoUrl: admin.fotoUrl,
                                    diametro: 44,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                admin.nombreCompleto,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14.5,
                                                  color: paleta.colorTexto,
                                                ),
                                              ),
                                            ),
                                            if (esActual) ...[
                                              const SizedBox(width: 6),
                                              EtiquetaEstadoAdministracion(
                                                texto: context.tr('Tú', 'You'),
                                                colorTexto:
                                                    paleta.colorPrincipalOscuro,
                                                colorFondo: paleta.colorLavanda,
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          admin.correo,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: paleta.colorTextoSecundario,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (!esActual) ...[
                                const SizedBox(height: 10),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: OutlinedButton.icon(
                                    key: Key('botonDegradarAdmin_${admin.id}'),
                                    onPressed: puedeDegradar
                                        ? () =>
                                              _confirmarCambiarAPaciente(admin)
                                        : null,
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 44),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                      foregroundColor: paleta.colorError,
                                      side: BorderSide(
                                        color: puedeDegradar
                                            ? paleta.colorError
                                            : paleta.colorBorde,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.person_outline_rounded,
                                      size: 18,
                                    ),
                                    label: Text(
                                      context.tr(
                                        'Cambiar a paciente',
                                        'Switch to patient',
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      }),

                    const SizedBox(height: 18),

                    // Seccion 2: Promover paciente o profesional a administrador
                    Text(
                      context.tr(
                        'Ascender usuario a administrador',
                        'Promote user to administrator',
                      ),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('campoBuscarPacientePromoverAdmin'),
                            controller: _controladorBusqueda,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _buscarCuentasElegibles(),
                            decoration: InputDecoration(
                              hintText: context.tr(
                                'Buscar paciente o profesional por nombre o correo',
                                'Search patient or specialist by name or email',
                              ),
                              prefixIcon: const Icon(Icons.search_rounded),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          key: const Key('botonBuscarPacientePromoverAdmin'),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(88, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          onPressed: _procesando
                              ? null
                              : _buscarCuentasElegibles,
                          child: Text(context.tr('Buscar', 'Search')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final opcion in [
                            ('todos', context.tr('Todos', 'All')),
                            ('paciente', context.tr('Pacientes', 'Patients')),
                            (
                              'profesional',
                              context.tr('Profesionales', 'Specialists'),
                            ),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                key: Key('filtroRolPromover_${opcion.$1}'),
                                label: Text(opcion.$2),
                                selected: _filtroRolElegible == opcion.$1,
                                selectedColor: paleta.colorPrincipal,
                                checkmarkColor: Colors.white,
                                labelStyle: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: _filtroRolElegible == opcion.$1
                                      ? Colors.white
                                      : paleta.colorTexto,
                                ),
                                onSelected: (_) {
                                  setState(
                                    () => _filtroRolElegible = opcion.$1,
                                  );
                                  _buscarCuentasElegibles();
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_cuentasElegibles.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: paleta.colorSuperficie,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: paleta.colorBorde),
                        ),
                        child: Text(
                          context.tr(
                            'No hay pacientes o profesionales activos que coincidan con la búsqueda.',
                            'No active patients or specialists match your search.',
                          ),
                          style: TextStyle(color: paleta.colorTextoSecundario),
                        ),
                      )
                    else
                      ..._cuentasElegibles.map((cuenta) {
                        final esProfesional = cuenta.rol == 'profesional';
                        return Container(
                          key: Key('tarjetaPacienteElegibleAdmin_${cuenta.id}'),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: paleta.colorSuperficie,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: paleta.colorBorde),
                          ),
                          child: Row(
                            children: [
                              AvatarInicialesOFotoAdmin(
                                nombre: cuenta.nombreCompleto,
                                fotoUrl: cuenta.fotoUrl,
                                diametro: 42,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cuenta.nombreCompleto,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: paleta.colorTexto,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      cuenta.correo,
                                      style: TextStyle(
                                        fontSize: 12.2,
                                        color: paleta.colorTextoSecundario,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    EtiquetaEstadoAdministracion(
                                      texto: esProfesional
                                          ? context.tr(
                                              'Profesional',
                                              'Specialist',
                                            )
                                          : context.tr('Paciente', 'Patient'),
                                      colorTexto: esProfesional
                                          ? paleta.colorSecundario
                                          : paleta.colorPrincipalOscuro,
                                      colorFondo: esProfesional
                                          ? paleta.colorMenta
                                          : paleta.colorLavanda,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                key: Key('botonPromoverAdmin_${cuenta.id}'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 44),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                onPressed: _procesando
                                    ? null
                                    : () => _confirmarPromoverPaciente(cuenta),
                                icon: const Icon(
                                  Icons.shield_outlined,
                                  size: 17,
                                ),
                                label: Text(context.tr('Ascender', 'Promote')),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
        ),
      ),
    );
  }
}
