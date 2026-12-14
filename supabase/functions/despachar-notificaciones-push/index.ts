// Despachador de servidor para la cola eventos_notificaciones_push mediante FCM HTTP v1.
// Debe invocarse unicamente desde pg_cron o una tarea autorizada con JWT de servidor
// en Authorization y clave de despacho en X-Dispatch-Secret (o X-Telegram-Dispatch-Secret).

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const MAXIMO_INTENTOS = 5;
const LOTE_EVENTOS = 20;
const TIEMPO_ESPERA_HTTP_MS = 10000;
const SCOPE_FCM = 'https://www.googleapis.com/auth/firebase.messaging';
const URL_TOKEN_GOOGLE = 'https://oauth2.googleapis.com/token';

type EventoPushReclamado = {
  id_evento: string;
  id_usuario_destino: string;
  rol_destino: string;
  tipo_evento: string;
  es_critico: boolean;
  titulo: string;
  cuerpo: string;
  datos_json: Record<string, unknown> | null;
  intentos: number;
  tokens_fcm: string[] | null;
  cuenta_activa: boolean;
  push_habilitado: boolean;
  recordatorios_habilitados: boolean;
  resumen_diario_habilitado: boolean;
};

type ResultadoEnvioToken = {
  ok: boolean;
  tokenInvalido: boolean;
  permanente: boolean;
  motivo?: string;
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

function codificarBase64Url(datos: Uint8Array): string {
  let binario = '';
  for (let i = 0; i < datos.length; i++) {
    binario += String.fromCharCode(datos[i]);
  }
  return btoa(binario).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function textoABase64Url(texto: string): string {
  return codificarBase64Url(new TextEncoder().encode(texto));
}

function extraerBytesPkcs8DePem(clavePemCruda: string): ArrayBuffer {
  const pemNormalizado = clavePemCruda.replace(/\\n/g, '\n');
  const base64Limpio = pemNormalizado
    .replace(/-----BEGIN PRIVATE KEY-----/g, '')
    .replace(/-----END PRIVATE KEY-----/g, '')
    .replace(/\s+/g, '');

  const binario = atob(base64Limpio);
  const bytes = new Uint8Array(binario.length);
  for (let i = 0; i < binario.length; i++) {
    bytes[i] = binario.charCodeAt(i);
  }
  return bytes.buffer;
}

async function obtenerAccessTokenFcm(
  clientEmail: string,
  privateKeyPem: string,
): Promise<string> {
  const ahoraSegundos = Math.floor(Date.now() / 1000);
  const cabecera = textoABase64Url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const carga = textoABase64Url(
    JSON.stringify({
      iss: clientEmail,
      scope: SCOPE_FCM,
      aud: URL_TOKEN_GOOGLE,
      iat: ahoraSegundos,
      exp: ahoraSegundos + 3600,
    }),
  );

  const entradaFirma = `${cabecera}.${carga}`;
  const claveCripto = await crypto.subtle.importKey(
    'pkcs8',
    extraerBytesPkcs8DePem(privateKeyPem),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );

  const firma = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    claveCripto,
    new TextEncoder().encode(entradaFirma),
  );

  const jwt = `${entradaFirma}.${codificarBase64Url(new Uint8Array(firma))}`;

  const controlador = new AbortController();
  const temporizador = setTimeout(() => controlador.abort(), TIEMPO_ESPERA_HTTP_MS);

  try {
    const respuesta = await fetch(URL_TOKEN_GOOGLE, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
        assertion: jwt,
      }),
      signal: controlador.signal,
    });

    const cuerpo = await respuesta.json().catch(() => null);
    const token = typeof cuerpo?.access_token === 'string' ? cuerpo.access_token.trim() : '';
    if (!respuesta.ok || !token) {
      throw new Error(`OAUTH_GOOGLE_HTTP_${respuesta.status}`);
    }
    return token;
  } finally {
    clearTimeout(temporizador);
  }
}

function serializarDatosFcm(
  evento: EventoPushReclamado,
): Record<string, string> {
  const salida: Record<string, string> = {
    id_evento: evento.id_evento,
    tipo_evento: evento.tipo_evento,
    rol_destino: evento.rol_destino,
  };

  if (evento.datos_json && typeof evento.datos_json === 'object') {
    for (const [clave, valor] of Object.entries(evento.datos_json)) {
      if (valor !== null && valor !== undefined) {
        salida[clave] = String(valor);
      }
    }
  }
  return salida;
}

function calcularProximoIntentoIso(intentos: number): string {
  const segundos = Math.min(60 * Math.pow(2, Math.max(0, intentos - 1)), 900);
  return new Date(Date.now() + segundos * 1000).toISOString();
}

function debeOmitirPorPreferencias(evento: EventoPushReclamado): string | null {
  if (evento.es_critico) {
    return null;
  }
  if (!evento.cuenta_activa) {
    return 'CUENTA_INACTIVA';
  }
  if (!evento.push_habilitado) {
    return 'PUSH_DESACTIVADO_POR_USUARIO';
  }
  if (
    (evento.tipo_evento === 'recordatorio_cita_24h' ||
      evento.tipo_evento === 'recordatorio_cita_1h') &&
    !evento.recordatorios_habilitados
  ) {
    return 'RECORDATORIOS_DESACTIVADOS';
  }
  if (
    evento.tipo_evento === 'resumen_diario_admin' &&
    !evento.resumen_diario_habilitado
  ) {
    return 'RESUMEN_DIARIO_DESACTIVADO';
  }
  return null;
}

function esErrorTokenFcmInvalido(cuerpo: Record<string, unknown> | null): boolean {
  const error = cuerpo?.error as Record<string, unknown> | undefined;
  const estado = String(error?.status ?? '').toUpperCase();
  if (estado === 'UNREGISTERED' || estado === 'NOT_FOUND') {
    return true;
  }
  const detalles = Array.isArray(error?.details) ? error.details : [];
  for (const detalle of detalles) {
    if (detalle && typeof detalle === 'object') {
      const codigoFcm = String(
        (detalle as Record<string, unknown>).errorCode ?? '',
      ).toUpperCase();
      if (codigoFcm === 'UNREGISTERED') {
        return true;
      }
    }
  }
  return false;
}

async function enviarMensajeFcmAToken(
  projectId: string,
  accessToken: string,
  tokenDispositivo: string,
  evento: EventoPushReclamado,
): Promise<ResultadoEnvioToken> {
  const controlador = new AbortController();
  const temporizador = setTimeout(() => controlador.abort(), TIEMPO_ESPERA_HTTP_MS);

  try {
    const respuesta = await fetch(
      `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=utf-8',
          Authorization: `Bearer ${accessToken}`,
        },
        body: JSON.stringify({
          message: {
            token: tokenDispositivo,
            notification: {
              title: evento.titulo,
              body: evento.cuerpo,
            },
            data: serializarDatosFcm(evento),
            android: {
              priority: 'HIGH',
              notification: {
                channel_id: 'psicobloom_alertas',
                sound: 'default',
              },
            },
          },
        }),
        signal: controlador.signal,
      },
    );

    if (respuesta.ok) {
      return { ok: true, tokenInvalido: false, permanente: false };
    }

    const cuerpo = (await respuesta.json().catch(() => null)) as Record<
      string,
      unknown
    > | null;
    const tokenInvalido = esErrorTokenFcmInvalido(cuerpo);
    const permanente =
      tokenInvalido || [400, 401, 403, 404].includes(respuesta.status);

    return {
      ok: false,
      tokenInvalido,
      permanente,
      motivo: tokenInvalido ? 'TOKEN_UNREGISTERED' : `FCM_HTTP_${respuesta.status}`,
    };
  } catch (error) {
    const esTimeout = error instanceof DOMException && error.name === 'AbortError';
    return {
      ok: false,
      tokenInvalido: false,
      permanente: false,
      motivo: esTimeout ? 'TIMEOUT_RED_FCM' : 'ERROR_RED_FCM',
    };
  } finally {
    clearTimeout(temporizador);
  }
}

Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') {
    return respuestaJson(405, { mensaje: 'Método no permitido.' });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const supabaseServiceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  const fcmProjectId = (Deno.env.get('FCM_PROJECT_ID') ?? '').trim();
  const fcmClientEmail = (Deno.env.get('FCM_CLIENT_EMAIL') ?? '').trim();
  const fcmPrivateKey = Deno.env.get('FCM_PRIVATE_KEY') ?? '';
  const secretoDespacho =
    Deno.env.get('FCM_DISPATCH_SECRET') ??
    Deno.env.get('TELEGRAM_DISPATCH_SECRET') ??
    '';

  if (
    !supabaseUrl ||
    !supabaseServiceKey ||
    !fcmProjectId ||
    !fcmClientEmail ||
    !fcmPrivateKey ||
    !secretoDespacho
  ) {
    return respuestaJson(500, { mensaje: 'Configuración FCM incompleta en el servidor.' });
  }

  const auth = req.headers.get('Authorization') ?? '';
  const tokenDespachoRecibido =
    req.headers.get('X-Dispatch-Secret') ??
    req.headers.get('X-Telegram-Dispatch-Secret') ??
    '';

  if (
    !auth.startsWith('Bearer ') ||
    !tokenDespachoRecibido ||
    !compararTiempoConstante(tokenDespachoRecibido, secretoDespacho)
  ) {
    return respuestaJson(401, { mensaje: 'No autorizado.' });
  }

  const clienteAdmin = createClient(supabaseUrl, supabaseServiceKey, {
    global: {
      fetch: (input: RequestInfo | URL, init?: RequestInit) =>
        fetch(input, { ...init, signal: AbortSignal.timeout(12000) }),
    },
  });

  const { data: eventos, error: errorReclamo } = await clienteAdmin.rpc(
    'reclamar_eventos_notificaciones_push',
    {
      p_limite: LOTE_EVENTOS,
      p_bloqueo_segundos: 60,
    },
  );

  if (errorReclamo) {
    return respuestaJson(500, {
      mensaje: 'No se pudo consultar la cola de notificaciones push.',
    });
  }

  const lista = Array.isArray(eventos) ? (eventos as EventoPushReclamado[]) : [];
  if (lista.length === 0) {
    return respuestaJson(200, {
      procesados: 0,
      enviados: 0,
      omitidos: 0,
      reintentos: 0,
      fallidos: 0,
      tokensDesactivados: 0,
    });
  }

  let accessTokenFcm: string;
  try {
    accessTokenFcm = await obtenerAccessTokenFcm(fcmClientEmail, fcmPrivateKey);
  } catch (error) {
    return respuestaJson(500, {
      mensaje: 'No se pudo autenticar con Google FCM.',
      detalle: error instanceof Error ? error.message : 'ERROR_OAUTH',
    });
  }

  let enviados = 0;
  let omitidos = 0;
  let reintentos = 0;
  let fallidos = 0;
  let erroresConfirmacion = 0;
  const tokensInvalidosDetectados = new Set<string>();

  async function finalizarEvento(
    evento: EventoPushReclamado,
    estado: 'enviado' | 'omitido' | 'pendiente' | 'fallido',
    ultimoError?: string,
    proximoIntentoEn?: string,
  ) {
    const { data, error } = await clienteAdmin.rpc(
      'finalizar_evento_notificacion_push',
      {
        p_id_evento: evento.id_evento,
        p_intento_esperado: evento.intentos,
        p_estado: estado,
        p_ultimo_error: ultimoError ?? null,
        p_proximo_intento_en: proximoIntentoEn ?? null,
      },
    );
    if (error || data !== true) {
      erroresConfirmacion++;
      return false;
    }
    return true;
  }

  await Promise.all(
    lista.map(async (evento) => {
      try {
        const motivoOmision = debeOmitirPorPreferencias(evento);
        if (motivoOmision) {
          if (await finalizarEvento(evento, 'omitido', motivoOmision)) omitidos++;
          return;
        }

        const tokens = Array.isArray(evento.tokens_fcm)
          ? evento.tokens_fcm.filter((t) => typeof t === 'string' && t.trim().length > 0)
          : [];

        if (tokens.length === 0) {
          if (await finalizarEvento(evento, 'omitido', 'SIN_TOKENS_FCM')) omitidos++;
          return;
        }

        const resultados = await Promise.all(
          tokens.map(async (token) => {
            const resultado = await enviarMensajeFcmAToken(
              fcmProjectId,
              accessTokenFcm,
              token,
              evento,
            );
            if (resultado.tokenInvalido) {
              tokensInvalidosDetectados.add(token);
            }
            return resultado;
          }),
        );

        const huboExito = resultados.some((r) => r.ok);
        if (huboExito) {
          if (await finalizarEvento(evento, 'enviado')) enviados++;
          return;
        }

        const todosInvalidos = resultados.every((r) => r.tokenInvalido);
        if (todosInvalidos) {
          if (await finalizarEvento(evento, 'omitido', 'SIN_TOKENS_FCM_VALIDOS')) {
            omitidos++;
          }
          return;
        }

        const hayErrorTemporal = resultados.some((r) => !r.permanente);
        const primerMotivo =
          resultados.find((r) => r.motivo)?.motivo ?? 'ERROR_DESPACHO_FCM';

        if (hayErrorTemporal && evento.intentos < MAXIMO_INTENTOS) {
          if (
            await finalizarEvento(
              evento,
              'pendiente',
              primerMotivo,
              calcularProximoIntentoIso(evento.intentos),
            )
          ) {
            reintentos++;
          }
        } else {
          if (await finalizarEvento(evento, 'fallido', primerMotivo)) fallidos++;
        }
      } catch {
        erroresConfirmacion++;
      }
    }),
  );

  let tokensDesactivados = 0;
  if (tokensInvalidosDetectados.size > 0) {
    const { data } = await clienteAdmin.rpc('desactivar_tokens_fcm_invalidos', {
      p_tokens: Array.from(tokensInvalidosDetectados),
    });
    if (typeof data === 'number') {
      tokensDesactivados = data;
    }
  }

  return respuestaJson(erroresConfirmacion > 0 ? 500 : 200, {
    erroresConfirmacion,
    procesados: lista.length,
    enviados,
    omitidos,
    reintentos,
    fallidos,
    tokensDesactivados,
  });
});
