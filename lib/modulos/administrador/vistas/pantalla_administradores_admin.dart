import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:boom/configuracion/configuracion_supabase.dart';
import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/paciente/componentes/avatar_paciente.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla de gestion de roles en Administradores:
/// - Consulta administradores vigentes (nombre, correo, rol, estado).
/// - Permite asignar rol de administrador a pacientes elegibles.
/// - Permite cambiar otros administradores a paciente conservando cuenta e historial.
class PantallaAdministradoresAdmin extends StatefulWidget {
  const PantallaAdministradoresAdmin({
    super.key,
    required this.controlador,
    this.idUsuarioActual,
    this.debeCargar = true,
  });

  final ControladorAdministracion controlador;
  final String? idUsuarioActual;
  final bool debeCargar;

  @override
  State<PantallaAdministradoresAdmin> createState() =>
      _PantallaAdministradoresAdminState();
}

class _PantallaAdministradoresAdminState
    extends State<PantallaAdministradoresAdmin> {
  final _controladorCorreo = TextEditingController();

  String get _idUsuarioActualEfectivo {
    final explicito = widget.idUsuarioActual?.trim() ?? '';
    if (explicito.isNotEmpty) return explicito;
    final delPerfil = widget.controlador.perfilPropio?.idUsuario.trim() ?? '';
    if (delPerfil.isNotEmpty) return delPerfil;
    if (ConfiguracionSupabase.estaConfigurado) {
      return Supabase.instance.client.auth.currentUser?.id.trim() ?? '';
    }
    return '';
  }

  @override
  void initState() {
    super.initState();
    widget.controlador.addListener(_alCambiar);
    if (widget.debeCargar) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.controlador.cargarAdministradores();
      });
    }
  }

  void _alCambiar() {
    if (!mounted) return;
    setState(() {});
  }

  @override
  void dispose() {
    widget.controlador.removeListener(_alCambiar);
    _controladorCorreo.dispose();
    super.dispose();
  }

  Future<void> _buscarPorCorreo() async {
    final correo = _controladorCorreo.text.trim();
    if (correo.isEmpty) {
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: context.tr(
          'Escribe un correo electrónico exacto.',
          'Enter an exact email address.',
        ),
      );
      return;
    }
    final resultado = await widget.controlador.buscarCuentaParaAdmin(correo);
    if (!mounted) return;
    if (resultado == null && widget.controlador.mensajeError != null) {
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: widget.controlador.mensajeError!,
      );
    }
  }

  Future<void> _confirmarAsignacion(CuentaCandidataAdmin candidato) async {
    final paleta = TemaPsicobloom.paleta(context);
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        title: Text(
          context.tr(
            'Asignar rol de administrador',
            'Assign administrator role',
          ),
        ),
        content: Text(
          context.tr(
            'La cuenta ${candidato.correo} dejará de ser paciente y podrá gestionar usuarios, profesionales y las funciones del panel administrativo',
            'The account ${candidato.correo} will stop being a patient and will be able to manage users, professionals, and administrative panel functions',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contextoDialogo).pop(false),
            child: Text(context.tr('Cancelar', 'Cancel')),
          ),
          ElevatedButton(
            key: const Key('botonConfirmarAsignarAdmin'),
            style: ElevatedButton.styleFrom(
              backgroundColor: paleta.colorPrincipal,
              foregroundColor: paleta.colorSobrePrincipal,
            ),
            onPressed: () => Navigator.of(contextoDialogo).pop(true),
            child: Text(context.tr('Asignar rol', 'Assign role')),
          ),
        ],
      ),
    );

    if (confirmado != true || !mounted) return;
    final ok = await widget.controlador.asignarRolAdministrador(
      candidato.idUsuario,
    );
    if (!mounted) return;
    if (ok) {
      _controladorCorreo.clear();
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: context.tr(
          'Rol de administrador asignado. La cuenta deberá iniciar sesión nuevamente.',
          'Administrator role assigned. The account must sign in again.',
        ),
      );
    } else if (widget.controlador.mensajeError != null) {
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: widget.controlador.mensajeError!,
      );
    }
  }

  Future<void> _confirmarCambioAPaciente({
    required String idUsuario,
    required String correo,
  }) async {
    final paleta = TemaPsicobloom.paleta(context);
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (contextoDialogo) => AlertDialog(
        title: Text(context.tr('Cambiar a paciente', 'Change to patient')),
        content: Text(
          context.tr(
            'La cuenta $correo perderá el acceso administrativo y conservará su correo y contraseña para ingresar como paciente',
            'The account $correo will lose administrative access and will keep its email and password to sign in as a patient',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contextoDialogo).pop(false),
            child: Text(context.tr('Cancelar', 'Cancel')),
          ),
          ElevatedButton(
            key: const Key('botonConfirmarCambiarAPaciente'),
            style: ElevatedButton.styleFrom(
              backgroundColor: paleta.colorPrincipal,
              foregroundColor: paleta.colorSobrePrincipal,
            ),
            onPressed: () => Navigator.of(contextoDialogo).pop(true),
            child: Text(context.tr('Cambiar a paciente', 'Change to patient')),
          ),
        ],
      ),
    );

    if (confirmado != true || !mounted) return;
    final ok = await widget.controlador.cambiarAdministradorAPaciente(
      idUsuario,
    );
    if (!mounted) return;
    if (ok) {
      _controladorCorreo.clear();
      AvisoTemporalBloom.mostrarExito(
        context,
        mensaje: context.tr(
          'La cuenta cambió a paciente. Deberá iniciar sesión nuevamente.',
          'The account was changed to patient. The user must sign in again.',
        ),
      );
    } else if (widget.controlador.mensajeError != null) {
      AvisoTemporalBloom.mostrarError(
        context,
        mensaje: widget.controlador.mensajeError!,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final paleta = TemaPsicobloom.paleta(context);
    final candidato = widget.controlador.candidatoAdmin;
    final administradores = widget.controlador.administradores;
    final buscando = widget.controlador.busquedaCandidatoActiva;
    final procesando = widget.controlador.ocupado;
    final idPropio = _idUsuarioActualEfectivo;

    return Scaffold(
      key: const Key('pantallaAdministradoresAdmin'),
      backgroundColor: paleta.colorFondo,
      appBar: AppBar(
        title: Text(context.tr('Administradores', 'Administrators')),
      ),
      body: FondoDecorativoBloom(
        mostrarHojas: false,
        mostrarCorazones: false,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: paleta.colorSuperficie,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: paleta.colorBorde),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      context.tr(
                        'Buscar cuenta para gestionar rol',
                        'Search account to manage role',
                      ),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: paleta.colorTexto,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.tr(
                        'Solo puedes asignar el rol administrador a una cuenta nueva de paciente sin actividad previa, con correo verificado y estado activo.',
                        'Only new verified, active patient accounts without prior activity can receive the administrator role.',
                      ),
                      style: TextStyle(
                        fontSize: 13,
                        color: paleta.colorTextoSecundario,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('campoCorreoCandidatoAdmin'),
                            controller: _controladorCorreo,
                            keyboardType: TextInputType.emailAddress,
                            decoration: InputDecoration(
                              hintText: context.tr(
                                'correo@ejemplo.com',
                                'email@example.com',
                              ),
                              labelText: context.tr(
                                'Correo exacto',
                                'Exact email',
                              ),
                              prefixIcon: const Icon(Icons.search_rounded),
                            ),
                            onSubmitted: (_) => _buscarPorCorreo(),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 108,
                          child: ElevatedButton(
                            key: const Key('botonBuscarCandidatoAdmin'),
                            onPressed: buscando || procesando
                                ? null
                                : _buscarPorCorreo,
                            child: buscando
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: paleta.colorSobrePrincipal,
                                    ),
                                  )
                                : Text(context.tr('Buscar', 'Search')),
                          ),
                        ),
                      ],
                    ),
                    if (candidato != null) ...[
                      const SizedBox(height: 14),
                      _TarjetaCandidatoAdmin(
                        candidato: candidato,
                        paleta: paleta,
                        procesando: procesando,
                        esCuentaPropia:
                            idPropio.isNotEmpty &&
                            candidato.idUsuario == idPropio,
                        alAsignar: () => _confirmarAsignacion(candidato),
                        alCambiarAPaciente: () => _confirmarCambioAPaciente(
                          idUsuario: candidato.idUsuario,
                          correo: candidato.correo,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                context.tr(
                  'Administradores registrados (${administradores.length})',
                  'Registered administrators (${administradores.length})',
                ),
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: paleta.colorTexto,
                ),
              ),
              const SizedBox(height: 10),
              if (widget.controlador.estaCargando && administradores.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (administradores.isEmpty)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: paleta.colorSuperficie,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: paleta.colorBorde),
                  ),
                  child: Text(
                    context.tr(
                      'No hay administradores para mostrar.',
                      'No administrators to display.',
                    ),
                    style: TextStyle(color: paleta.colorTextoSecundario),
                  ),
                )
              else
                ...administradores.map((admin) {
                  final esPropia =
                      idPropio.isNotEmpty && admin.idUsuario == idPropio;
                  return Container(
                    key: Key('tarjetaAdmin_${admin.idUsuario}'),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: paleta.colorSuperficie,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: paleta.colorBorde),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            AvatarPaciente(
                              nombreCompleto: admin.nombreCompleto,
                              fotoUrl: admin.fotoUrl,
                              diametro: 46,
                              colorBorde: paleta.colorPrincipal,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    admin.nombreCompleto,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: paleta.colorTexto,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    admin.correo,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: paleta.colorTextoSecundario,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      _EtiquetaEstado(
                                        texto:
                                            '${context.tr('Rol', 'Role')}: ${context.tr('Administrador', 'Administrator')}',
                                        paleta: paleta,
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              (admin.cuentaActiva
                                                      ? paleta.colorExito
                                                      : paleta.colorError)
                                                  .withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Text(
                                          admin.cuentaActiva
                                              ? context.tr('Activo', 'Active')
                                              : context.tr(
                                                  'Inactivo',
                                                  'Inactive',
                                                ),
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: admin.cuentaActiva
                                                ? paleta.colorExito
                                                : paleta.colorError,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (esPropia)
                          Container(
                            key: Key('avisoCuentaPropia_${admin.idUsuario}'),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: paleta.colorLavanda.withValues(
                                alpha: 0.45,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              context.tr(
                                'No puedes cambiar tu propio rol',
                                'You cannot change your own role',
                              ),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: paleta.colorPrincipalOscuro,
                              ),
                            ),
                          )
                        else ...[
                          Text(
                            context.tr(
                              'Retira los permisos administrativos y conserva la cuenta',
                              'Removes administrative permissions and keeps the account',
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color: paleta.colorTextoSecundario,
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            key: Key(
                              'botonCambiarAPaciente_${admin.idUsuario}',
                            ),
                            onPressed: procesando
                                ? null
                                : () => _confirmarCambioAPaciente(
                                    idUsuario: admin.idUsuario,
                                    correo: admin.correo,
                                  ),
                            icon: const Icon(Icons.switch_account_outlined),
                            label: Text(
                              context.tr(
                                'Cambiar a paciente',
                                'Change to patient',
                              ),
                            ),
                          ),
                        ],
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

class _TarjetaCandidatoAdmin extends StatelessWidget {
  const _TarjetaCandidatoAdmin({
    required this.candidato,
    required this.paleta,
    required this.procesando,
    required this.esCuentaPropia,
    required this.alAsignar,
    required this.alCambiarAPaciente,
  });

  final CuentaCandidataAdmin candidato;
  final PaletaPsicobloom paleta;
  final bool procesando;
  final bool esCuentaPropia;
  final VoidCallback alAsignar;
  final VoidCallback alCambiarAPaciente;

  @override
  Widget build(BuildContext context) {
    if (!candidato.encontrado) {
      return Container(
        key: const Key('resultadoCandidatoNoEncontrado'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: paleta.colorFondo,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: paleta.colorBorde),
        ),
        child: Text(
          candidato.motivoNoElegible ??
              context.tr(
                'No se encontró ninguna cuenta con ese correo.',
                'No account was found with that email.',
              ),
          style: TextStyle(color: paleta.colorTextoSecundario),
        ),
      );
    }

    final esAdmin = candidato.rol.trim().toLowerCase() == 'administrador';

    return Container(
      key: const Key('resultadoCandidatoEncontrado'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: paleta.colorFondo,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: candidato.esElegible ? paleta.colorExito : paleta.colorBorde,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            candidato.nombreCompleto,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: paleta.colorTexto,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            candidato.correo,
            style: TextStyle(fontSize: 13, color: paleta.colorTextoSecundario),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _EtiquetaEstado(
                texto: '${context.tr('Rol', 'Role')}: ${candidato.rol}',
                paleta: paleta,
              ),
              _EtiquetaEstado(
                texto: candidato.cuentaActiva
                    ? context.tr('Activa', 'Active')
                    : context.tr('Inactiva', 'Inactive'),
                paleta: paleta,
              ),
              _EtiquetaEstado(
                texto: candidato.correoVerificado
                    ? context.tr('Correo verificado', 'Email verified')
                    : context.tr('Correo sin verificar', 'Unverified email'),
                paleta: paleta,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (esCuentaPropia)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: paleta.colorLavanda.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                context.tr(
                  'No puedes cambiar tu propio rol',
                  'You cannot change your own role',
                ),
                style: TextStyle(
                  fontSize: 12.5,
                  color: paleta.colorPrincipalOscuro,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else if (candidato.esElegible) ...[
            Text(
              context.tr(
                'Esta cuenta tendrá acceso a la administración',
                'This account will have administrative access',
              ),
              style: TextStyle(
                fontSize: 12,
                color: paleta.colorTextoSecundario,
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              key: const Key('botonAsignarComoAdministrador'),
              onPressed: procesando ? null : alAsignar,
              icon: const Icon(Icons.admin_panel_settings_outlined),
              label: Text(
                context.tr(
                  'Asignar rol de administrador',
                  'Assign administrator role',
                ),
              ),
            ),
          ] else if (esAdmin) ...[
            Text(
              context.tr(
                'Retira los permisos administrativos y conserva la cuenta',
                'Removes administrative permissions and keeps the account',
              ),
              style: TextStyle(
                fontSize: 12,
                color: paleta.colorTextoSecundario,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('botonCambiarAPacienteCandidato'),
              onPressed: procesando ? null : alCambiarAPaciente,
              icon: const Icon(Icons.switch_account_outlined),
              label: Text(
                context.tr('Cambiar a paciente', 'Change to patient'),
              ),
            ),
          ] else
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: paleta.colorError.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                candidato.motivoNoElegible ??
                    context.tr(
                      'Esta cuenta no cumple los requisitos para ser administrador.',
                      'This account is not eligible to become an administrator.',
                    ),
                style: TextStyle(
                  fontSize: 12.5,
                  color: paleta.colorError,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EtiquetaEstado extends StatelessWidget {
  const _EtiquetaEstado({required this.texto, required this.paleta});

  final String texto;
  final PaletaPsicobloom paleta;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: paleta.colorLavanda.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: paleta.colorPrincipalOscuro,
        ),
      ),
    );
  }
}
