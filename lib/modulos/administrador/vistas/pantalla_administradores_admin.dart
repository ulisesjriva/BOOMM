import 'package:flutter/material.dart';

import 'package:boom/modulos/administrador/controladores/controlador_administracion.dart';
import 'package:boom/modulos/administrador/modelos/modelos_administracion.dart';
import 'package:boom/modulos/paciente/componentes/avatar_paciente.dart';
import 'package:boom/nucleo/componentes/aviso_temporal_bloom.dart';
import 'package:boom/nucleo/componentes/fondo_decorativo_bloom.dart';
import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Pantalla de gestion de administradores: consulta administradores actuales
/// y permite asignar el rol administrador por correo exacto a cuentas elegibles.
class PantallaAdministradoresAdmin extends StatefulWidget {
  const PantallaAdministradoresAdmin({
    super.key,
    required this.controlador,
    this.debeCargar = true,
  });

  final ControladorAdministracion controlador;
  final bool debeCargar;

  @override
  State<PantallaAdministradoresAdmin> createState() =>
      _PantallaAdministradoresAdminState();
}

class _PantallaAdministradoresAdminState
    extends State<PantallaAdministradoresAdmin> {
  final _controladorCorreo = TextEditingController();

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
          context.tr('Asignar como administrador', 'Assign as administrator'),
        ),
        content: Text(
          context.tr(
            '¿Deseas convertir la cuenta ${candidato.correo} en administrador? '
                'Deberá cerrar sesión e iniciar sesión nuevamente para acceder al panel administrativo.',
            'Do you want to grant administrator role to ${candidato.correo}? '
                'The user must sign out and sign in again to access the admin panel.',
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
            child: Text(
              context.tr('Confirmar asignación', 'Confirm assignment'),
            ),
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
          'Rol de administrador asignado correctamente.',
          'Administrator role assigned successfully.',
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
                        'Asignar nuevo administrador',
                        'Assign new administrator',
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
                        'Solo puedes asignar una cuenta nueva de paciente sin actividad previa, con correo verificado y estado activo.',
                        'Only new verified, active patient accounts without prior activity are eligible.',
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
                        alAsignar: () => _confirmarAsignacion(candidato),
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
                ...administradores.map(
                  (admin) => Container(
                    key: Key('tarjetaAdmin_${admin.idUsuario}'),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: paleta.colorSuperficie,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: paleta.colorBorde),
                    ),
                    child: Row(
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
                            ],
                          ),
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
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            admin.cuentaActiva
                                ? context.tr('Activo', 'Active')
                                : context.tr('Inactivo', 'Inactive'),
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
                  ),
                ),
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
    required this.alAsignar,
  });

  final CuentaCandidataAdmin candidato;
  final PaletaPsicobloom paleta;
  final bool procesando;
  final VoidCallback alAsignar;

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
          if (candidato.esElegible)
            ElevatedButton.icon(
              key: const Key('botonAsignarComoAdministrador'),
              onPressed: procesando ? null : alAsignar,
              icon: const Icon(Icons.admin_panel_settings_outlined),
              label: Text(
                context.tr(
                  'Asignar como administrador',
                  'Assign as administrator',
                ),
              ),
            )
          else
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
