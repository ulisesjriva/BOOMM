// Supabase Edge Function: orientacion-ia
// Analiza de forma confidencial, anonima y en memoria volatil las respuestas del
// cuestionario de orientacion de PsicoBloom mediante Gemini API (con soporte
// opcional de OpenAI/Groq y respaldo heuristico bilingue ES/EN).
//
// Garantias de seguridad y privacidad:
// - Exige JWT valido del usuario autenticado (verify_jwt = true + auth.getUser).
// - Filtra estrictamente las claves permitidas del cuestionario (cero PII).
// - No persiste respuestas clinicas en base de datos ni las registra en logs.
// - Envia la API key de Gemini mediante cabecera HTTP `x-goog-api-key`.
// - Confirma explicitamente `origen: "ia"` y `usando_ia: true` solo cuando el
//   proveedor responde con un JSON valido y completo.

import {
  createClient,
  type SupabaseClient,
} from 'https://esm.sh/@supabase/supabase-js@2';

const TIEMPO_ESPERA_IA_MS = 20000;
const PATRON_CLAVE_CUESTIONARIO = /^(EA|AN|ET|AT|IC|CP|AS|OA)_[0-9]{2}$/;
const MODELOS_GEMINI_RESPALDO = [
  'gemini-4-hydrogen',
  'gemini-3.5-flash-lite',
  'gemini-3.8-flash',
  'gemini-3.7-flash',
  'gemini-3.6-flash',
  'gemini-2.5-flash',
];

const cabecerasCors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function respuestaJson(
  status: number,
  cuerpo: Record<string, unknown>,
): Response {
  return new Response(JSON.stringify(cuerpo), {
    status,
    headers: {
      ...cabecerasCors,
      'Content-Type': 'application/json; charset=utf-8',
    },
  });
}

interface ProfesionalResumen {
  especialidad: string;
  descripcion: string;
  modalidad?: string;
}

const centrosReferencialesRiobamba = [
  'Hospital General Docente de Riobamba - Área de Salud Mental',
  'Centro de Salud Tipo C Espoch - Lizarzaburu (Riobamba)',
  'Centro de Salud Nro. 1 (Sector La Policlínica, Riobamba)',
];

/**
 * Filtra el mapa recibido para conservar unicamente respuestas anonimas del
 * cuestionario y descartar cualquier campo personal o inesperado.
 */
function sanitizarRespuestas(crudo: unknown): Record<string, string | string[]> {
  if (!crudo || typeof crudo !== 'object' || Array.isArray(crudo)) {
    return {};
  }
  const limpio: Record<string, string | string[]> = {};
  for (const [clave, valor] of Object.entries(crudo as Record<string, unknown>)) {
    const claveLimpia = clave.trim();
    if (!PATRON_CLAVE_CUESTIONARIO.test(claveLimpia)) {
      continue;
    }
    if (typeof valor === 'string') {
      const texto = valor.trim().slice(0, 120);
      if (texto.length > 0) {
        limpio[claveLimpia] = texto;
      }
    } else if (Array.isArray(valor)) {
      const lista = valor
        .filter((item): item is string => typeof item === 'string')
        .map((item) => item.trim().slice(0, 120))
        .filter((item) => item.length > 0)
        .slice(0, 15);
      if (lista.length > 0) {
        limpio[claveLimpia] = lista;
      }
    }
  }
  return limpio;
}

/**
 * Consulta especialidades reales publicadas en el directorio usando el JWT del
 * paciente, sin incluir datos personales ni inventar profesionales demo.
 */
async function obtenerResumenEspecialidadesReales(
  supabase: SupabaseClient,
): Promise<ProfesionalResumen[]> {
  try {
    const { data, error } = await supabase.rpc(
      'directorio_profesionales_completo',
    );
    if (!error && Array.isArray(data) && data.length > 0) {
      return data
        .slice(0, 20)
        .map((item: Record<string, unknown>) => ({
          especialidad: String(item.especialidad ?? 'Psicología General').trim(),
          descripcion: String(
            item.descripcion ?? 'Acompañamiento psicológico general.',
          )
            .trim()
            .slice(0, 180),
          modalidad: String(item.modalidad ?? 'Presencial').trim(),
        }));
    }
  } catch (_) {
    // Si la RPC no esta disponible, continua sin inventar profesionales demo.
  }
  return [];
}

function extraerJsonLimpio(texto: string): Record<string, unknown> | null {
  const limpio = texto
    .trim()
    .replace(/^```(?:json)?\s*/i, '')
    .replace(/\s*```$/i, '')
    .trim();
  const inicio = limpio.indexOf('{');
  const fin = limpio.lastIndexOf('}');
  if (inicio === -1 || fin === -1 || fin <= inicio) {
    return null;
  }
  try {
    const objeto = JSON.parse(limpio.slice(inicio, fin + 1));
    if (objeto && typeof objeto === 'object' && !Array.isArray(objeto)) {
      return objeto as Record<string, unknown>;
    }
  } catch (_) {}
  return null;
}

function normalizarRespuestaIa(
  crudo: Record<string, unknown>,
  requiereAtencionPrioritaria: boolean,
  idioma: 'es' | 'en',
  proveedor: string,
  modelo: string,
): Record<string, unknown> | null {
  const especialidad = String(crudo.especialidad_recomendada ?? '').trim();
  const descripcion = String(crudo.descripcion ?? '').trim();
  if (!especialidad || !descripcion) {
    return null;
  }

  const especialidadBusquedaEs =
    String(crudo.especialidad_busqueda_es ?? '').trim() || especialidad;

  const categorias = Array.isArray(crudo.categorias_detectadas)
    ? crudo.categorias_detectadas
        .map((item) => String(item ?? '').trim())
        .filter((item) => item.length > 0)
        .slice(0, 6)
    : [];

  const centros = Array.isArray(crudo.centros_recomendados)
    ? crudo.centros_recomendados
        .map((item) => String(item ?? '').trim())
        .filter((item) => item.length > 0)
        .slice(0, 4)
    : centrosReferencialesRiobamba;

  return {
    origen: 'ia',
    usando_ia: true,
    proveedor,
    modelo,
    especialidad_recomendada: especialidad,
    especialidad_busqueda_es: especialidadBusquedaEs,
    descripcion,
    categorias_detectadas:
      categorias.length > 0
        ? categorias
        : [idioma === 'en' ? 'General Emotional Well-being' : 'Orientación General'],
    centros_recomendados:
      centros.length > 0 ? centros : centrosReferencialesRiobamba,
    // La alerta prioritaria se garantiza de forma deterministica en servidor.
    requiere_atencion_prioritaria:
      requiereAtencionPrioritaria || crudo.requiere_atencion_prioritaria === true,
  };
}

function construirPromptOrientacion(
  respuestas: Record<string, string | string[]>,
  especialidadesDisponibles: ProfesionalResumen[],
  requiereAtencionPrioritaria: boolean,
  idioma: 'es' | 'en',
): string {
  const instruccionIdioma =
    idioma === 'en'
      ? 'LANGUAGE RULE (MANDATORY): Write "especialidad_recomendada", "descripcion", and "categorias_detectadas" in warm, clear, empathetic English. Keep JSON keys in Spanish and always fill "especialidad_busqueda_es" with the canonical Spanish psychology specialty name (e.g., "Psicología Clínica", "Psicoterapia Cognitiva", "Neuropsicología", "Psicología General"). Keep Riobamba public health center names unchanged.'
      : 'REGLA DE IDIOMA (OBLIGATORIA): Redacta "especialidad_recomendada", "descripcion", "especialidad_busqueda_es" y "categorias_detectadas" en español claro, empático y con ortografía correcta.';

  return `Actúa como PsicoBloom IA, un asistente de orientación psicológica preventiva para la ciudad de Riobamba, Ecuador.
Tu tarea es analizar respuestas anónimas de un cuestionario preliminar de bienestar emocional y ofrecer una orientación inicial comprensible.

${instruccionIdioma}

REGLAS OBLIGATORIAS:
1. NO emitas diagnósticos médicos ni psiquiátricos definitivos. Habla de inquietudes reportadas, patrones observados y posibles áreas de acompañamiento profesional.
2. NO inventes nombres de profesionales ni prometas resultados clínicos.
3. Redacta una descripción empática, breve (3 a 5 oraciones) y orientada a dar el primer paso hacia apoyo profesional.
4. Si requiere atención prioritaria (${requiereAtencionPrioritaria ? 'SÍ, SE DETECTÓ MALESTAR INTENSO' : 'No'}), incluye con calma y respeto el recordatorio de las líneas gratuitas de apoyo en Ecuador: línea 171 (Opción 6) y ECU 911.
5. Devuelve ÚNICAMENTE un objeto JSON válido (sin markdown ni texto adicional) con esta estructura exacta:

{
  "especialidad_recomendada": "Especialidad sugerida en el idioma del usuario",
  "especialidad_busqueda_es": "Especialidad equivalente en español para filtrar el directorio (ej. Psicología Clínica, Psicoterapia Cognitiva, Neuropsicología, Psicología General)",
  "descripcion": "Explicación empática y clara de lo observado y recomendación inicial sin emitir diagnóstico clínico.",
  "categorias_detectadas": ["Área prioritaria 1", "Área prioritaria 2"],
  "centros_recomendados": ["Centro público 1", "Centro público 2"],
  "requiere_atencion_prioritaria": ${requiereAtencionPrioritaria}
}

RESPUESTAS ANÓNIMAS DEL CUESTIONARIO:
${JSON.stringify(respuestas)}

ESPECIALIDADES REALES DISPONIBLES EN EL DIRECTORIO:
${JSON.stringify(especialidadesDisponibles)}

CENTROS DE SALUD PÚBLICOS EN RIOBAMBA:
${JSON.stringify(centrosReferencialesRiobamba)}`;
}

async function fetchConTiempoEspera(
  url: string,
  opciones: RequestInit,
  tiempoMs = TIEMPO_ESPERA_IA_MS,
): Promise<Response> {
  const controlador = new AbortController();
  const temporizador = setTimeout(() => controlador.abort(), tiempoMs);
  try {
    return await fetch(url, { ...opciones, signal: controlador.signal });
  } finally {
    clearTimeout(temporizador);
  }
}

function obtenerCandidatosModeloGemini(): string[] {
  const configurado = (Deno.env.get('GEMINI_MODEL') ?? '').trim();
  const lista = configurado
    ? [configurado, ...MODELOS_GEMINI_RESPALDO]
    : [...MODELOS_GEMINI_RESPALDO];
  return Array.from(new Set(lista.filter((m) => m.length > 0)));
}

function extraerTextoDesdeInteractions(datos: Record<string, unknown>): string {
  if (typeof datos.output_text === 'string' && datos.output_text.trim()) {
    return datos.output_text.trim();
  }

  const fragmentos: string[] = [];

  // Formato `steps`: [{ type: "model_output", content: [{ type: "text", text: "..." }] }]
  if (Array.isArray(datos.steps)) {
    for (const paso of datos.steps) {
      if (!paso || typeof paso !== 'object') continue;
      const objPaso = paso as Record<string, unknown>;
      if (objPaso.type === 'thought') continue;
      if (typeof objPaso.text === 'string' && objPaso.text.trim()) {
        fragmentos.push(objPaso.text);
      }
      if (Array.isArray(objPaso.content)) {
        for (const bloque of objPaso.content) {
          if (
            bloque &&
            typeof bloque === 'object' &&
            typeof (bloque as Record<string, unknown>).text === 'string'
          ) {
            fragmentos.push(String((bloque as Record<string, unknown>).text));
          }
        }
      }
    }
  }

  // Formato alternativo `outputs`: [{ type: "text", text: "..." }]
  if (fragmentos.length === 0 && Array.isArray(datos.outputs)) {
    for (const salida of datos.outputs) {
      if (!salida || typeof salida !== 'object') continue;
      const objSalida = salida as Record<string, unknown>;
      if (objSalida.type === 'thought') continue;
      if (typeof objSalida.text === 'string' && objSalida.text.trim()) {
        fragmentos.push(objSalida.text);
      } else if (Array.isArray(objSalida.content)) {
        for (const bloque of objSalida.content) {
          if (
            bloque &&
            typeof bloque === 'object' &&
            typeof (bloque as Record<string, unknown>).text === 'string'
          ) {
            fragmentos.push(String((bloque as Record<string, unknown>).text));
          }
        }
      }
    }
  }

  return fragmentos.join('').trim();
}

async function consultarGeminiInteractions(
  apiKey: string,
  modelo: string,
  prompt: string,
): Promise<{ texto?: string; codigoHttp?: number; continuarFallback: boolean }> {
  const respuesta = await fetchConTiempoEspera(
    'https://generativelanguage.googleapis.com/v1beta/interactions',
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': apiKey,
      },
      body: JSON.stringify({
        model: modelo,
        input: prompt,
      }),
    },
  );

  if (!respuesta.ok) {
    const codigo = respuesta.status;
    console.warn(
      `[orientacion-ia] Gemini Interactions (${modelo}) respondió HTTP ${codigo}.`,
    );
    return {
      codigoHttp: codigo,
      continuarFallback: codigo === 404 || codigo === 400,
    };
  }

  const datos = (await respuesta.json()) as Record<string, unknown>;
  const texto = extraerTextoDesdeInteractions(datos);
  return { texto, codigoHttp: 200, continuarFallback: !texto };
}

async function consultarGeminiGenerateContent(
  apiKey: string,
  modelo: string,
  prompt: string,
): Promise<{ texto?: string; codigoHttp?: number; continuarFallback: boolean }> {
  const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(modelo)}:generateContent`;
  const respuesta = await fetchConTiempoEspera(url, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'x-goog-api-key': apiKey,
    },
    body: JSON.stringify({
      contents: [{ role: 'user', parts: [{ text: prompt }] }],
      generationConfig: {
        responseMimeType: 'application/json',
        temperature: 0.3,
        maxOutputTokens: 700,
      },
    }),
  });

  if (!respuesta.ok) {
    const codigo = respuesta.status;
    console.warn(
      `[orientacion-ia] Gemini generateContent (${modelo}) respondió HTTP ${codigo}.`,
    );
    return {
      codigoHttp: codigo,
      continuarFallback: codigo === 404 || codigo === 400,
    };
  }

  const datos = await respuesta.json();
  const candidato = datos?.candidates?.[0];
  const razonFin = String(candidato?.finishReason ?? '');
  if (razonFin === 'SAFETY' || razonFin === 'RECITATION') {
    console.warn(
      `[orientacion-ia] Gemini (${modelo}) detuvo respuesta por ${razonFin}.`,
    );
    return { codigoHttp: 200, continuarFallback: false };
  }

  const partes = Array.isArray(candidato?.content?.parts)
    ? candidato.content.parts
    : [];
  const texto = partes
    .map((p: Record<string, unknown>) => String(p?.text ?? ''))
    .join('')
    .trim();

  return { texto, codigoHttp: 200, continuarFallback: !texto };
}

async function consultarGemini(
  apiKey: string,
  respuestas: Record<string, string | string[]>,
  especialidadesDisponibles: ProfesionalResumen[],
  requiereAtencionPrioritaria: boolean,
  idioma: 'es' | 'en',
): Promise<Record<string, unknown> | null> {
  const prompt = construirPromptOrientacion(
    respuestas,
    especialidadesDisponibles,
    requiereAtencionPrioritaria,
    idioma,
  );
  const modelos = obtenerCandidatosModeloGemini();

  for (const modelo of modelos) {
    try {
      // 1. Intenta el endpoint actual /v1beta/interactions (compatible con gemini-4-hydrogen).
      let resultado = await consultarGeminiInteractions(apiKey, modelo, prompt);

      // Si devolvio 401/403 (clave invalida) o 429 (cuota), detenemos sin bucle.
      if (
        resultado.codigoHttp === 401 ||
        resultado.codigoHttp === 403 ||
        resultado.codigoHttp === 429
      ) {
        return null;
      }

      // 2. Si el modelo no admite /interactions, intenta :generateContent.
      if (!resultado.texto && resultado.continuarFallback) {
        resultado = await consultarGeminiGenerateContent(
          apiKey,
          modelo,
          prompt,
        );
        if (
          resultado.codigoHttp === 401 ||
          resultado.codigoHttp === 403 ||
          resultado.codigoHttp === 429
        ) {
          return null;
        }
      }

      const textoRespuesta = (resultado.texto ?? '').trim();
      if (!textoRespuesta) {
        continue;
      }

      const objeto = extraerJsonLimpio(textoRespuesta);
      if (!objeto) {
        console.warn(
          `[orientacion-ia] Gemini (${modelo}) devolvió JSON no interpretable.`,
        );
        continue;
      }

      const normalizado = normalizarRespuestaIa(
        objeto,
        requiereAtencionPrioritaria,
        idioma,
        'gemini',
        modelo,
      );
      if (normalizado) {
        return normalizado;
      }
    } catch (error) {
      const nombreError =
        error instanceof Error ? error.name : 'ErrorDesconocido';
      console.warn(
        `[orientacion-ia] Fallo de red/tiempo con Gemini (${modelo}): ${nombreError}.`,
      );
    }
  }

  return null;
}

async function consultarOpenAi(
  apiKey: string,
  respuestas: Record<string, string | string[]>,
  especialidadesDisponibles: ProfesionalResumen[],
  requiereAtencionPrioritaria: boolean,
  idioma: 'es' | 'en',
): Promise<Record<string, unknown> | null> {
  try {
    const modelo = (Deno.env.get('OPENAI_MODEL') ?? 'gpt-4o-mini').trim();
    const prompt = construirPromptOrientacion(
      respuestas,
      especialidadesDisponibles,
      requiereAtencionPrioritaria,
      idioma,
    );
    const respuesta = await fetchConTiempoEspera(
      'https://api.openai.com/v1/chat/completions',
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${apiKey}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          model: modelo,
          messages: [
            {
              role: 'system',
              content:
                'Eres PsicoBloom IA, asistente de orientación psicológica preventiva en Riobamba. Responde únicamente con un objeto JSON válido.',
            },
            { role: 'user', content: prompt },
          ],
          response_format: { type: 'json_object' },
          temperature: 0.3,
        }),
      },
    );

    if (!respuesta.ok) return null;
    const datos = await respuesta.json();
    const contenido = String(datos?.choices?.[0]?.message?.content ?? '').trim();
    const objeto = contenido ? extraerJsonLimpio(contenido) : null;
    if (!objeto) return null;
    return normalizarRespuestaIa(
      objeto,
      requiereAtencionPrioritaria,
      idioma,
      'openai',
      modelo,
    );
  } catch (_) {
    return null;
  }
}

async function consultarGroq(
  apiKey: string,
  respuestas: Record<string, string | string[]>,
  especialidadesDisponibles: ProfesionalResumen[],
  requiereAtencionPrioritaria: boolean,
  idioma: 'es' | 'en',
): Promise<Record<string, unknown> | null> {
  try {
    const modelo = (
      Deno.env.get('GROQ_MODEL') ?? 'llama-3.3-70b-versatile'
    ).trim();
    const prompt = construirPromptOrientacion(
      respuestas,
      especialidadesDisponibles,
      requiereAtencionPrioritaria,
      idioma,
    );
    const respuesta = await fetchConTiempoEspera(
      'https://api.groq.com/openai/v1/chat/completions',
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${apiKey}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          model: modelo,
          messages: [
            {
              role: 'system',
              content:
                'Eres PsicoBloom IA, asistente de orientación psicológica preventiva en Riobamba. Responde únicamente con un objeto JSON válido.',
            },
            { role: 'user', content: prompt },
          ],
          response_format: { type: 'json_object' },
          temperature: 0.3,
        }),
      },
    );

    if (!respuesta.ok) return null;
    const datos = await respuesta.json();
    const contenido = String(datos?.choices?.[0]?.message?.content ?? '').trim();
    const objeto = contenido ? extraerJsonLimpio(contenido) : null;
    if (!objeto) return null;
    return normalizarRespuestaIa(
      objeto,
      requiereAtencionPrioritaria,
      idioma,
      'groq',
      modelo,
    );
  } catch (_) {
    return null;
  }
}

function generarOrientacionContingencia(
  respuestas: Record<string, string | string[]>,
  requiereAtencionPrioritaria: boolean,
  idioma: 'es' | 'en',
): Record<string, unknown> {
  const en = idioma === 'en';
  const categorias: string[] = [];
  let sintomasAnimo = 0;
  let sintomasAnsiedad = 0;
  const sintomasTrauma = respuestas['ET_01'] === 'Sí';
  let sintomasAtencion = 0;
  let sintomasComida = 0;
  let sintomasSustancias = 0;

  if (requiereAtencionPrioritaria) {
    categorias.push(
      en ? 'Priority Support & Care' : 'Atención y Acompañamiento Prioritario',
    );
  }

  for (let i = 1; i <= 10; i++) {
    if (respuestas[`EA_${String(i).padStart(2, '0')}`] === 'Sí') sintomasAnimo++;
  }
  for (let i = 1; i <= 12; i++) {
    if (respuestas[`AN_${String(i).padStart(2, '0')}`] === 'Sí') sintomasAnsiedad++;
  }
  for (let i = 1; i <= 5; i++) {
    if (respuestas[`AT_${String(i).padStart(2, '0')}`] === 'Sí') sintomasAtencion++;
  }
  for (let i = 1; i <= 6; i++) {
    if (respuestas[`IC_${String(i).padStart(2, '0')}`] === 'Sí') sintomasComida++;
  }
  for (let i = 1; i <= 8; i++) {
    if (respuestas[`AS_${String(i).padStart(2, '0')}`] === 'Sí') sintomasSustancias++;
  }

  if (sintomasAnimo >= 3) {
    categorias.push(
      en ? 'Mood & Emotional Balance' : 'Estado de Ánimo y Afectividad',
    );
  }
  if (sintomasAnsiedad >= 3) {
    categorias.push(
      en ? 'Stress & Anxiety Management' : 'Manejo del Estrés y Ansiedad',
    );
  }
  if (sintomasTrauma) {
    categorias.push(
      en ? 'Trauma Support' : 'Abordaje de Experiencias Traumáticas',
    );
  }
  if (sintomasAtencion >= 3) {
    categorias.push(en ? 'Focus & Attention' : 'Concentración y Atención');
  }
  if (sintomasComida >= 2) {
    categorias.push(
      en
        ? 'Eating Behavior & Self-Image'
        : 'Conducta Alimentaria y Autoimagen',
    );
  }
  if (sintomasSustancias >= 2) {
    categorias.push(
      en ? 'Substance Use & Prevention' : 'Uso de Sustancias y Prevención',
    );
  }

  let especialidad = en ? 'Clinical Psychology' : 'Psicología Clínica';
  let especialidadBusquedaEs = 'Psicología Clínica';
  let descripcion = en
    ? 'Your answers reflect emotional concerns that could benefit from an initial guidance session with a mental health professional. This summary is informational and does not constitute a clinical diagnosis.'
    : 'Tus respuestas reflejan inquietudes emocionales que podrían beneficiarse de una sesión inicial de orientación psicológica profesional. Este resultado es informativo y no sustituye un diagnóstico clínico.';

  if (sintomasTrauma) {
    especialidad = en ? 'Psychotherapy & Trauma' : 'Psicoterapia y Trauma';
    especialidadBusquedaEs = 'Psicoterapia';
  } else if (sintomasAtencion >= 3 && sintomasAnimo < 3) {
    especialidad = en
      ? 'Educational Psychology / Neuropsychology'
      : 'Psicología Educativa / Neuropsicología';
    especialidadBusquedaEs = 'Psicología Educativa Neuropsicología';
  } else if (sintomasComida >= 2 && sintomasAnimo < 3) {
    especialidad = en
      ? 'Eating & Self-Image Psychology'
      : 'Psicología de la Alimentación y Autoimagen';
    especialidadBusquedaEs = 'Psicología Clínica';
  } else if (sintomasAnsiedad >= 3 && sintomasAnimo < 3) {
    especialidad = en ? 'Cognitive Psychotherapy' : 'Psicoterapia Cognitiva';
    especialidadBusquedaEs = 'Psicoterapia';
  } else if (sintomasAnimo < 3 && sintomasAnsiedad < 3) {
    especialidad = en
      ? 'General Psychology & Well-being'
      : 'Psicología General y Bienestar';
    especialidadBusquedaEs = 'Psicología General';
    descripcion = en
      ? 'This questionnaire serves as an informational starting point. An initial session with an accredited specialist can help you explore your goals and daily well-being.'
      : 'Este cuestionario sirve como punto de partida informativo. Una sesión de orientación inicial con un profesional acreditado te permitirá profundizar en tus inquietudes.';
  }

  return {
    origen: 'contingencia_local',
    usando_ia: false,
    especialidad_recomendada: especialidad,
    especialidad_busqueda_es: especialidadBusquedaEs,
    descripcion,
    categorias_detectadas:
      categorias.length > 0
        ? categorias
        : [en ? 'General Guidance' : 'Orientación General'],
    centros_recomendados: centrosReferencialesRiobamba,
    requiere_atencion_prioritaria: requiereAtencionPrioritaria,
  };
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: cabecerasCors });
  }

  if (req.method !== 'POST') {
    return respuestaJson(405, { error: 'Método no permitido. Utiliza POST.' });
  }

  const authHeader = req.headers.get('Authorization') ?? '';
  if (!authHeader.toLowerCase().startsWith('bearer ')) {
    return respuestaJson(401, {
      error: 'Debes iniciar sesión para utilizar la orientación.',
    });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
  if (!supabaseUrl || !supabaseAnonKey) {
    return respuestaJson(500, {
      error: 'Configuración incompleta del servidor.',
    });
  }

  const supabaseUsuario = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authHeader } },
  });

  const { data: datosUsuario, error: errorAuth } =
    await supabaseUsuario.auth.getUser();
  if (errorAuth || !datosUsuario?.user) {
    return respuestaJson(401, {
      error: 'Sesión inválida o expirada. Vuelve a iniciar sesión.',
    });
  }

  try {
    const cuerpo = await req.json();
    const respuestas = sanitizarRespuestas(cuerpo?.respuestas);
    const idiomaCrudo = String(cuerpo?.idioma ?? 'es').trim().toLowerCase();
    const idioma: 'es' | 'en' = idiomaCrudo.startsWith('en') ? 'en' : 'es';

    const geminiKey = (
      Deno.env.get('GEMINI_API_KEY') ??
      Deno.env.get('AI_API_KEY') ??
      Deno.env.get('GOOGLE_AI_API_KEY') ??
      ''
    ).trim();
    const openAiKey = (Deno.env.get('OPENAI_API_KEY') ?? '').trim();
    const groqKey = (Deno.env.get('GROQ_API_KEY') ?? '').trim();

    const especialidadesDisponibles = await obtenerResumenEspecialidadesReales(
      supabaseUsuario,
    );

    // Deteccion deterministica de alerta prioritaria (EA_05)
    const requiereAtencionPrioritaria = respuestas['EA_05'] === 'Sí';

    if (geminiKey) {
      const resultadoIa = await consultarGemini(
        geminiKey,
        respuestas,
        especialidadesDisponibles,
        requiereAtencionPrioritaria,
        idioma,
      );
      if (resultadoIa) return respuestaJson(200, resultadoIa);
    }

    if (openAiKey) {
      const resultadoIa = await consultarOpenAi(
        openAiKey,
        respuestas,
        especialidadesDisponibles,
        requiereAtencionPrioritaria,
        idioma,
      );
      if (resultadoIa) return respuestaJson(200, resultadoIa);
    }

    if (groqKey) {
      const resultadoIa = await consultarGroq(
        groqKey,
        respuestas,
        especialidadesDisponibles,
        requiereAtencionPrioritaria,
        idioma,
      );
      if (resultadoIa) return respuestaJson(200, resultadoIa);
    }

    const resultadoContingencia = generarOrientacionContingencia(
      respuestas,
      requiereAtencionPrioritaria,
      idioma,
    );
    return respuestaJson(200, resultadoContingencia);
  } catch (error) {
    const tipoError = error instanceof Error ? error.name : 'ErrorInterno';
    console.error(`[orientacion-ia] Error interno (${tipoError}).`);
    return respuestaJson(500, {
      error: 'No se pudo procesar la orientación en este momento.',
    });
  }
});
