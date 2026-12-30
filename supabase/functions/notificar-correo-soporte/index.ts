// Edge Function para enviar un aviso por correo (via Resend) cuando se registra
// un nuevo reporte en psicobloom_interno.reportes_soporte.
// Debe invocarse unicamente desde el trigger de servidor (pg_net) con JWT de
// servidor en Authorization y clave de despacho en X-Dispatch-Secret.
// Por privacidad, NO incluye la descripcion completa ni URLs de evidencias.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const TIEMPO_ESPERA_HTTP_MS = 10000;
const URL_API_RESEND = 'https://api.resend.com/emails';
const PATRON_UUID =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

type MetadatosReporteCorreo = {
  id_reporte: string;
  rol: string;
  asunto: string;
  tipo_inconveniente: string;
  creado_en: string;
  correo_destino: string | null;
};

const ETIQUETAS_TIPO_INCONVENIENTE: Record<string, string> = {
  cuenta: 'Problemas con mi cuenta',
  cita: 'Problemas con una cita',
  pago: 'Problemas con pagos o comprobantes',
  error_app: 'Error de la aplicación',
  comportamiento: 'Comportamiento inapropiado',
  otro: 'Otro inconveniente',
};

function compararTiempoConstante(a: string, b: string): boolean {
  const bytesA = new TextEncoder().encode(a);
  const bytesB = new TextEncoder().encode(b);
  if (bytesA.length !== bytesB.length) {
    return false;
  }
  let diferencia = 0;
  for (let i = 0; i < bytesA.length; i++) {
    diferencia |= bytesA[i] ^ bytesB[i];
  }
  return diferencia === 0;
}

function respuestaJson(status: number, cuerpo: Record<string, unknown>) {
  return new Response(JSON.stringify(cuerpo), {
    status,
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
}

function escaparHtml(texto: string): string {
  return texto
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function sanitizarLinea(texto: string, maximo: number): string {
  return texto
    .replace(/[\r\n]+/g, ' ')
    .replace(/\s+/g, ' ')
    .trim()
    .slice(0, maximo);
}

function obtenerEtiquetaRol(rol: string): string {
  switch (rol.trim().toLowerCase()) {
    case 'paciente':
      return 'Paciente';
    case 'profesional':
      return 'Profesional';
    default:
      return sanitizarLinea(rol || 'Usuario', 40);
  }
}

function obtenerEtiquetaTipo(tipo: string): string {
  const clave = tipo.trim().toLowerCase();
  return ETIQUETAS_TIPO_INCONVENIENTE[clave] ?? 'Otro inconveniente';
}

function formatearFechaEcuador(fechaIso: string): string {
  const fecha = new Date(fechaIso);
  if (Number.isNaN(fecha.getTime())) {
    return 'Fecha no disponible';
  }
  return new Intl.DateTimeFormat('es-EC', {
    timeZone: 'America/Guayaquil',
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  }).format(fecha);
}

function construirCorreoHtml(datos: {
  idReporte: string;
  rolLegible: string;
  tipoLegible: string;
  asuntoReporte: string;
  fechaEcuador: string;
}): string {
  const idCorto = escaparHtml(datos.idReporte.slice(0, 8));
  const rol = escaparHtml(datos.rolLegible);
  const tipo = escaparHtml(datos.tipoLegible);
  const asunto = escaparHtml(datos.asuntoReporte);
  const fecha = escaparHtml(datos.fechaEcuador);

  return [
    '<!doctype html>',
    '<html lang="es">',
    '<body style="font-family: Arial, Helvetica, sans-serif; color: #2d2640; background: #f6f4fb; margin: 0; padding: 24px;">',
    '  <div style="max-width: 560px; margin: 0 auto; background: #ffffff; border: 1px solid #e4dcf5; border-radius: 14px; padding: 24px;">',
    '    <h2 style="margin: 0 0 8px 0; color: #5e3fb3; font-size: 20px;">Nuevo reporte de soporte</h2>',
    '    <p style="margin: 0 0 18px 0; color: #5a5270; font-size: 14px;">',
    '      Se registró una nueva solicitud de ayuda en PsicoBloom.',
    '    </p>',
    '    <table style="width: 100%; border-collapse: collapse; font-size: 14px; margin-bottom: 18px;">',
    `      <tr><td style="padding: 8px 0; color: #6c6482; width: 42%;"><strong>Referencia:</strong></td><td style="padding: 8px 0;">#${idCorto}</td></tr>`,
    `      <tr><td style="padding: 8px 0; color: #6c6482;"><strong>Rol del usuario:</strong></td><td style="padding: 8px 0;">${rol}</td></tr>`,
    `      <tr><td style="padding: 8px 0; color: #6c6482;"><strong>Categoría:</strong></td><td style="padding: 8px 0;">${tipo}</td></tr>`,
    `      <tr><td style="padding: 8px 0; color: #6c6482;"><strong>Asunto del reporte:</strong></td><td style="padding: 8px 0;">${asunto}</td></tr>`,
    `      <tr><td style="padding: 8px 0; color: #6c6482;"><strong>Fecha (Ecuador):</strong></td><td style="padding: 8px 0;">${fecha}</td></tr>`,
    '    </table>',
    '    <div style="background: #f2edfb; border-radius: 10px; padding: 14px; font-size: 13.5px; line-height: 1.5; color: #3d2c6e;">',
    '      Por privacidad, este correo no incluye la descripción completa ni archivos adjuntos. ',
    '      Revisa el detalle y responde al usuario desde la bandeja <strong>Reportes y soporte</strong> dentro de la app PsicoBloom.',
    '    </div>',
    '  </div>',
    '</body>',
    '</html>',
  ].join('\n');
}

function construirCorreoTexto(datos: {
  idReporte: string;
  rolLegible: string;
  tipoLegible: string;
  asuntoReporte: string;
  fechaEcuador: string;
}): string {
  return [
    'Nuevo reporte de soporte en PsicoBloom',
    '',
    `Referencia: #${datos.idReporte.slice(0, 8)}`,
    `Rol del usuario: ${datos.rolLegible}`,
    `Categoría: ${datos.tipoLegible}`,
    `Asunto del reporte: ${datos.asuntoReporte}`,
    `Fecha (America/Guayaquil): ${datos.fechaEcuador}`,
    '',
    'Por privacidad, este correo no incluye la descripción completa ni archivos adjuntos.',
    'Revisa el detalle y responde desde la bandeja "Reportes y soporte" dentro de la app PsicoBloom.',
  ].join('\n');
}

Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') {
    return respuestaJson(405, { mensaje: 'Método no permitido.' });
  }

  const supabaseUrl = (Deno.env.get('SUPABASE_URL') ?? '').trim();
  const supabaseServiceKey = (
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
  ).trim();
  const secretoDespacho =
    Deno.env.get('SOPORTE_EMAIL_DISPATCH_SECRET') ??
    Deno.env.get('FCM_DISPATCH_SECRET') ??
    Deno.env.get('TELEGRAM_DISPATCH_SECRET') ??
    '';

  if (!supabaseUrl || !supabaseServiceKey || !secretoDespacho) {
    return respuestaJson(500, {
      enviado: false,
      mensaje: 'Configuración base incompleta en el servidor.',
    });
  }

  const auth = req.headers.get('Authorization') ?? '';
  const secretoRecibido =
    req.headers.get('X-Dispatch-Secret') ??
    req.headers.get('X-Telegram-Dispatch-Secret') ??
    '';

  if (
    !auth.startsWith('Bearer ') ||
    !secretoRecibido ||
    !compararTiempoConstante(secretoRecibido, secretoDespacho)
  ) {
    return respuestaJson(401, { mensaje: 'No autorizado.' });
  }

  const cuerpoPeticion = (await req.json().catch(() => null)) as Record<
    string,
    unknown
  > | null;
  const idReporte =
    typeof cuerpoPeticion?.id_reporte === 'string'
      ? cuerpoPeticion.id_reporte.trim()
      : '';

  if (!PATRON_UUID.test(idReporte)) {
    return respuestaJson(400, {
      enviado: false,
      mensaje: 'Identificador de reporte no válido.',
    });
  }

  // Modo tolerante: si aun no se configuran secretos de Resend, no falla ni rompe el reporte.
  const apiKeyResend = (Deno.env.get('RESEND_API_KEY') ?? '').trim();
  const correoRemitente = (Deno.env.get('RESEND_FROM_EMAIL') ?? '').trim();
  if (!apiKeyResend || !correoRemitente) {
    return respuestaJson(200, {
      enviado: false,
      omitido: true,
      motivo: 'CONFIGURACION_RESEND_PENDIENTE',
    });
  }

  const clienteAdmin = createClient(supabaseUrl, supabaseServiceKey, {
    global: {
      fetch: (input: RequestInfo | URL, init?: RequestInit) =>
        fetch(input, { ...init, signal: AbortSignal.timeout(8000) }),
    },
  });

  const { data: filas, error: errorConsulta } = await clienteAdmin.rpc(
    'obtener_metadatos_correo_reporte_soporte',
    { p_id_reporte: idReporte },
  );

  if (errorConsulta) {
    return respuestaJson(200, {
      enviado: false,
      omitido: true,
      motivo: 'ERROR_CONSULTA_METADATOS',
    });
  }

  const registro = (
    Array.isArray(filas) ? filas[0] : filas
  ) as MetadatosReporteCorreo | null | undefined;

  if (!registro || !registro.id_reporte) {
    return respuestaJson(404, {
      enviado: false,
      mensaje: 'Reporte no encontrado.',
    });
  }

  const correoDestino = (registro.correo_destino ?? '').trim();
  if (!correoDestino || !correoDestino.includes('@')) {
    return respuestaJson(200, {
      enviado: false,
      omitido: true,
      motivo: 'CORREO_SOPORTE_NO_CONFIGURADO',
    });
  }

  const rolLegible = obtenerEtiquetaRol(registro.rol);
  const tipoLegible = obtenerEtiquetaTipo(registro.tipo_inconveniente);
  const asuntoReporte = sanitizarLinea(registro.asunto, 140);
  const fechaEcuador = formatearFechaEcuador(registro.creado_en);
  const asuntoCorreo = sanitizarLinea(
    `[PsicoBloom Soporte] Nuevo reporte: ${tipoLegible}`,
    160,
  );

  const controlador = new AbortController();
  const temporizador = setTimeout(
    () => controlador.abort(),
    TIEMPO_ESPERA_HTTP_MS,
  );

  try {
    const respuestaResend = await fetch(URL_API_RESEND, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${apiKeyResend}`,
        'Content-Type': 'application/json; charset=utf-8',
        'Idempotency-Key': `soporte-correo-${registro.id_reporte}`,
      },
      body: JSON.stringify({
        from: correoRemitente,
        to: [correoDestino],
        subject: asuntoCorreo,
        html: construirCorreoHtml({
          idReporte: registro.id_reporte,
          rolLegible,
          tipoLegible,
          asuntoReporte,
          fechaEcuador,
        }),
        text: construirCorreoTexto({
          idReporte: registro.id_reporte,
          rolLegible,
          tipoLegible,
          asuntoReporte,
          fechaEcuador,
        }),
      }),
      signal: controlador.signal,
    });

    if (!respuestaResend.ok) {
      return respuestaJson(200, {
        enviado: false,
        omitido: false,
        motivo: `RESEND_HTTP_${respuestaResend.status}`,
      });
    }

    const datosResend = (await respuestaResend.json().catch(() => null)) as {
      id?: string;
    } | null;

    return respuestaJson(200, {
      enviado: true,
      id_correo: datosResend?.id ?? null,
    });
  } catch (error) {
    const esTimeout = error instanceof DOMException && error.name === 'AbortError';
    return respuestaJson(200, {
      enviado: false,
      omitido: false,
      motivo: esTimeout ? 'TIMEOUT_RESEND' : 'ERROR_RED_RESEND',
    });
  } finally {
    clearTimeout(temporizador);
  }
});
