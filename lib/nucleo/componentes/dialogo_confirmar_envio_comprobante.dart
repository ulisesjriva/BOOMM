import 'package:flutter/material.dart';

import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';
import 'package:boom/nucleo/tema/tema_psicobloom.dart';

/// Ventana flotante de confirmacion previa antes de subir y registrar en
/// servidor el archivo de un comprobante de transferencia (adelanto o pago completo).
class DialogoConfirmarEnvioComprobante {
  const DialogoConfirmarEnvioComprobante._();

  /// Muestra el dialogo de advertencia y devuelve `true` unicamente si el
  /// paciente pulsa "Confirmar y enviar".
  static Future<bool> mostrar(BuildContext context) async {
    final resultado = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (contextoDialogo) {
        final paleta = contextoDialogo.paleta;
        return AlertDialog(
          key: const Key('dialogoConfirmarEnvioComprobante'),
          backgroundColor: paleta.colorSuperficie,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: paleta.colorLavanda,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.warning_amber_rounded,
                  size: 19,
                  color: paleta.colorPrincipal,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  contextoDialogo.tr(
                    '¿Enviar comprobante de transferencia?',
                    'Send transfer receipt?',
                  ),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: paleta.colorTexto,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Text(
              contextoDialogo.tr(
                'Verifica que la imagen sea correcta. Una vez cargado y enviado el comprobante, no podrás cambiarlo ni eliminarlo.',
                'Please verify that the image is correct. Once uploaded and sent, you will not be able to change or delete it.',
              ),
              style: TextStyle(
                fontSize: 13.8,
                color: paleta.colorTextoSecundario,
                height: 1.4,
              ),
            ),
          ),
          actions: [
            TextButton(
              key: const Key('botonCancelarEnvioComprobante'),
              onPressed: () => Navigator.of(contextoDialogo).pop(false),
              style: TextButton.styleFrom(
                foregroundColor: paleta.colorTextoSecundario,
                minimumSize: const Size(88, 42),
              ),
              child: Text(
                contextoDialogo.tr('Cancelar', 'Cancel'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            ElevatedButton(
              key: const Key('botonConfirmarEnvioComprobante'),
              onPressed: () => Navigator.of(contextoDialogo).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: paleta.colorPrincipal,
                foregroundColor: paleta.colorSobrePrincipal,
                minimumSize: const Size(148, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                contextoDialogo.tr('Confirmar y enviar', 'Confirm and send'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        );
      },
    );
    return resultado == true;
  }
}
