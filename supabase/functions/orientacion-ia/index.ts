// Supabase Edge Function: orientacion-ia
// Analiza de forma confidencial y en memoria volatil las respuestas del cuestionario
// de salud mental mediante un modelo de lenguaje (Gemini / OpenAI / Groq)
// sin almacenar informacion clinica privada en tablas de base de datos.
// Realiza match con profesionales y centros de salud de Riobamba.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const cabecerasCors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function respuestaJson(status: number, cuerpo: Record<string, unknown>): Response {
  return new Response(JSON.stringify(cuerpo), {
    status,
    headers: {
      ...cabecerasCors,
      'Content-Type': 'application/json; charset=utf-8',
    },
  });
}

interface ProfesionalResumen {
  nombre: string;
  especialidad: string;
  descripcion: string;
  modalidad?: string;
  direccion?: string;
}

const centrosReferencialesRiobamba = [
  'Hospital General Docente de Riobamba - Área de Salud Mental',
  'Centro de Salud Tipo B Lizarzaburu (Atención psicológica ambulatoria)',
  'Centro de Salud Bellavista (Atención primaria en bienestar emocional)',
  'Centro de Salud Tipo C Santa Rosa (Salud mental comunitaria)',
  'Centro de Salud Nro. 1 (La Policlínica, Riobamba)',
];

const profesionalesCatalogoBase: ProfesionalResumen[] = [
  {
    nombre: 'Dra. Ana Demo Prueba Clínica',
    especialidad: 'Psicología Clínica',
    descripcion:
      'Especialista en psicoterapia cognitivo-conductual, depresión, estados de ánimo alterados y crisis emocionales.',
    modalidad: 'Presencial',
    direccion: 'Av. Daniel León Borja y Carlos Zambrano, Riobamba',
  },
  {
    nombre: 'Dr. Carlos Pérez',
    especialidad: 'Psicología General',
    descripcion:
      'Orientación y apoyo en manejo del estrés cotidiano, autoimagen, ansiedad leve y habilidades de afrontamiento.',
    modalidad: 'Presencial',
    direccion: 'Calle 10 de Agosto y Rocafuerte, Riobamba',
  },
  {
    nombre: 'Dra. María López',
    especialidad: 'Psicoterapia y Trauma',
    descripcion:
      'Intervención en experiencias traumáticas, duelo, estrés postraumático y contención en crisis afectivas.',
    modalidad: 'Presencial y Virtual',
    direccion: 'Av. Unidad Nacional y Carabobo, Riobamba',
  },
  {
    nombre: 'Dr. Juan Morales',
    especialidad: 'Neuropsicología y Atención',
    descripcion:
      'Evaluación neuropsicológica, dificultades de concentración, déficit de atención y rendimiento académico/laboral.',
    modalidad: 'Presencial',
    direccion: 'Av. Antonio José de Sucre y Primera Constituyente, Riobamba',
  },
];

async function obtenerProfesionalesRegistrados(
  url: string,
  key: string,
): Promise<ProfesionalResumen[]> {
  try {
    const supabase = createClient(url, key);
    const { data, error } = await supabase.rpc(
      'directorio_profesionales_completo',
    );

    if (!error && Array.isArray(data) && data.length > 0) {
      return data.map((item: any) => ({
        nombre: `${item.nombre ?? ''} ${item.apellido ?? ''}`.trim() || 'Profesional de la salud',
        especialidad: item.especialidad ?? 'Psicología General',
        descripcion: item.descripcion ?? 'Atención psicológica y acompañamiento terapéutico.',
        modalidad: item.modalidad ?? 'Presencial',
        direccion: item.direccion_consultorio ?? 'Riobamba, Ecuador',
      }));
    }
  } catch (_) {
    // Si la llamada RPC no está disponible, usamos los profesionales referenciales
  }
  return profesionalesCatalogoBase;
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: cabecerasCors });
  }

  if (req.method !== 'POST') {
    return respuestaJson(405, { error: 'Método no permitido. Utiliza POST.' });
  }

  try {
    const cuerpo = await req.json();
    const respuestas = (cuerpo?.respuestas as Record<string, unknown>) ?? {};
    const idiomaCrudo = String(cuerpo?.idioma ?? 'es').trim().toLowerCase();
    const idioma: 'es' | 'en' = idiomaCrudo.startsWith('en') ? 'en' : 'es';

    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';

    // Claves de proveedores de IA configuradas en Supabase Secrets
    const geminiKey =
      Deno.env.get('GEMINI_API_KEY') ??
      Deno.env.get('AI_API_KEY') ??
      Deno.env.get('GOOGLE_AI_API_KEY');
    const openAiKey = Deno.env.get('OPENAI_API_KEY');
    const groqKey = Deno.env.get('GROQ_API_KEY');

    const listaProfesionales = await obtenerProfesionalesRegistrados(
      supabaseUrl,
      supabaseAnonKey,
    );

    // Detección de alerta prioritaria (ideación suicida en EA_05)
    const requiereAtencionPrioritaria = respuestas['EA_05'] === 'Sí';

    // Si existe una clave configurada, intentamos obtener una respuesta de IA.
    // Si el proveedor no responde, mantenemos la contingencia basada en reglas.
    if (geminiKey) {
      const resultadoIa = await consultarGemini(
        geminiKey,
        respuestas,
        listaProfesionales,
        requiereAtencionPrioritaria,
        idioma,
      );

      if (resultadoIa) {
        return respuestaJson(200, {
          ...resultadoIa,
          requiere_atencion_prioritaria: requiereAtencionPrioritaria,
          origen: 'ia_confirmada',
          usando_ia: true,
        });
      }
    } else if (openAiKey) {
      const resultadoIa = await consultarOpenAi(
        openAiKey,
        respuestas,
        listaProfesionales,
        requiereAtencionPrioritaria,
        idioma,
      );

      if (resultadoIa) {
        return respuestaJson(200, {
          ...resultadoIa,
          requiere_atencion_prioritaria: requiereAtencionPrioritaria,
          origen: 'ia_confirmada',
          usando_ia: true,
        });
      }
    } else if (groqKey) {
      const resultadoIa = await consultarGroq(
        groqKey,
        respuestas,
        listaProfesionales,
        requiereAtencionPrioritaria,
        idioma,
      );

      if (resultadoIa) {
        return respuestaJson(200, {
          ...resultadoIa,
          requiere_atencion_prioritaria: requiereAtencionPrioritaria,
          origen: 'ia_confirmada',
          usando_ia: true,
        });
      }
    }

    // Respaldo: orientación local si no hay proveedor o si su respuesta falló.
    const resultadoContingencia = generarOrientacionContingencia(
      respuestas,
      listaProfesionales,
      requiereAtencionPrioritaria,
      idioma,
    );

    return respuestaJson(200, {
      ...resultadoContingencia,
      origen: 'contingencia_local',
      usando_ia: false,
    });
  } catch (error) {
    return respuestaJson(500, {
      error: 'Error interno al procesar la orientación.',
      detalle: error instanceof Error ? error.message : String(error),
    });
  }
});

function construirPromptOrientacion(
  respuestas: Record<string, unknown>,
  profesionales: ProfesionalResumen[],
  requiereAtencionPrioritaria: boolean,
  idioma: 'es' | 'en',
): string {
  const instruccionIdioma =
    idioma === 'en'
      ? 'LANGUAGE RULE (MANDATORY): Write ALL JSON string values ("especialidad_recomendada", "descripcion", "categorias_detectadas", "profesional_sugerido", "razon_match") in natural, empathetic English. Keep JSON keys in Spanish exactly as specified and keep proper names of people and Riobamba health centers unchanged.'
      : 'REGLA DE IDIOMA (OBLIGATORIA): Redacta todos los textos del JSON en español natural, empático y con ortografía correcta.';

  return `Actúa como PsicoBloom IA, un sistema de triage y orientación psicológica preventiva para la ciudad de Riobamba, Ecuador.
Tu tarea es analizar las respuestas a un cuestionario de cribado de salud mental y sugerir el camino de apoyo profesional más adecuado.

${instruccionIdioma}

REGLAS OBLIGATORIAS:
1. NO emitas diagnósticos médicos o psiquiátricos definitivos. Habla de síntomas observados, patrones de afectación y focos de atención prioritarios.
2. Explica de forma clara, empática y comprensible qué puede estar experimentando la persona en su día a día (feedback detallado).
3. Revisa la lista de profesionales y centros disponibles y selecciona el que tenga mayor afinidad o "match" con el cuadro del paciente, justificando la elección en "razon_match".
4. Si requiere atención prioritaria (${requiereAtencionPrioritaria ? 'SÍ, SE DETECTÓ RIESGO' : 'No'}), resáltalo con delicadeza recordando la línea 171 (Opción 6) y ECU 911.
5. Devuelve ÚNICAMENTE un objeto JSON sin markdown exterior con el siguiente formato exacto:

{
  "especialidad_recomendada": "Nombre de la especialidad (ej. Psicología Clínica, Neuropsicología, etc.)",
  "descripcion": "Feedback empático y comprensible explicando lo que puede estar ocurriendo y recomendaciones iniciales.",
  "categorias_detectadas": ["Área 1", "Área 2"],
  "profesional_sugerido": "Nombre y especialidad del profesional más afín",
  "razon_match": "Justificación concisa de por qué este profesional o centro se adapta a su caso según su descripción y especialidad.",
  "centros_recomendados": ["Centro 1", "Centro 2"],
  "requiere_atencion_prioritaria": ${requiereAtencionPrioritaria}
}

RESPUESTAS DEL CUESTIONARIO DEL PACIENTE:
${JSON.stringify(respuestas, null, 2)}

PROFESIONALES Y CENTROS DISPONIBLES:
${JSON.stringify(profesionales, null, 2)}

CENTROS DE SALUD PÚBLICOS EN RIOBAMBA:
${JSON.stringify(centrosReferencialesRiobamba, null, 2)}`;
}

// Una respuesta solo se declara generada por IA si tiene los campos
// mínimos que necesita la pantalla para presentar una orientación.
function esOrientacionValida(valor: unknown): valor is Record<string, unknown> {
  if (typeof valor !== 'object' || valor === null || Array.isArray(valor)) {
    return false;
  }
  const datos = valor as Record<string, unknown>;
  return (
    typeof datos.especialidad_recomendada === 'string' &&
    datos.especialidad_recomendada.trim().length > 0 &&
    typeof datos.descripcion === 'string' &&
    datos.descripcion.trim().length > 0 &&
    Array.isArray(datos.categorias_detectadas) &&
    datos.categorias_detectadas.every((categoria) => typeof categoria === 'string')
  );
}

async function consultarGemini(
  apiKey: string,
  respuestas: Record<string, unknown>,
  profesionales: ProfesionalResumen[],
  requiereAtencionPrioritaria: boolean,
  idioma: 'es' | 'en',
): Promise<Record<string, unknown> | null> {
  try {
    const prompt = construirPromptOrientacion(
      respuestas,
      profesionales,
      requiereAtencionPrioritaria,
      idioma,
    );
    const modelo = 'gemini-3.5-flash-lite';
    const url =
      `https://generativelanguage.googleapis.com/v1beta/models/${modelo}:generateContent`;

    const respuesta = await fetch(url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': apiKey,
      },
      body: JSON.stringify({
        contents: [{ parts: [{ text: prompt }] }],
        generationConfig: {
          responseMimeType: 'application/json',
          temperature: 0.3,
        },
      }),
    });

    if (!respuesta.ok) return null;
    const datos = await respuesta.json();
    const textoRespuesta =
      datos?.candidates?.[0]?.content?.parts?.[0]?.text;

    if (textoRespuesta) {
      const datosIa: unknown = JSON.parse(textoRespuesta);
      if (esOrientacionValida(datosIa)) return datosIa;
    }
  } catch (_) {}
  return null;
}

async function consultarOpenAi(
  apiKey: string,
  respuestas: Record<string, unknown>,
  profesionales: ProfesionalResumen[],
  requiereAtencionPrioritaria: boolean,
  idioma: 'es' | 'en',
): Promise<Record<string, unknown> | null> {
  try {
    const prompt = construirPromptOrientacion(
      respuestas,
      profesionales,
      requiereAtencionPrioritaria,
      idioma,
    );
    const respuesta = await fetch(
      'https://api.openai.com/v1/chat/completions',
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${apiKey}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          model: 'gpt-4o-mini',
          messages: [
            {
              role: 'system',
              content:
                'Eres PsicoBloom IA, asistente de orientación psicológica en Riobamba. Responde únicamente en JSON válido.',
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
    const contenido = datos?.choices?.[0]?.message?.content;
    if (contenido) {
      const datosIa: unknown = JSON.parse(contenido);
      if (esOrientacionValida(datosIa)) return datosIa;
    }
  } catch (_) {}
  return null;
}

async function consultarGroq(
  apiKey: string,
  respuestas: Record<string, unknown>,
  profesionales: ProfesionalResumen[],
  requiereAtencionPrioritaria: boolean,
  idioma: 'es' | 'en',
): Promise<Record<string, unknown> | null> {
  try {
    const prompt = construirPromptOrientacion(
      respuestas,
      profesionales,
      requiereAtencionPrioritaria,
      idioma,
    );
    const respuesta = await fetch(
      'https://api.groq.com/openai/v1/chat/completions',
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${apiKey}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          model: 'llama-3.3-70b-versatile',
          messages: [
            {
              role: 'system',
              content:
                'Eres PsicoBloom IA, asistente de orientación psicológica en Riobamba. Responde únicamente en JSON válido.',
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
    const contenido = datos?.choices?.[0]?.message?.content;
    if (contenido) {
      const datosIa: unknown = JSON.parse(contenido);
      if (esOrientacionValida(datosIa)) return datosIa;
    }
  } catch (_) {}
  return null;
}

function generarOrientacionContingencia(
  respuestas: Record<string, unknown>,
  profesionales: ProfesionalResumen[],
  requiereAtencionPrioritaria: boolean,
  idioma: 'es' | 'en',
): Record<string, unknown> {
  const en = idioma === 'en';
  const categorias: string[] = [];
  let sintomasAnimo = 0;
  let sintomasAnsiedad = 0;
  let sintomasTrauma = respuestas['ET_01'] === 'Sí';
  let sintomasAtencion = 0;

  for (let i = 1; i <= 10; i++) {
    const k = `EA_${String(i).padStart(2, '0')}`;
    if (respuestas[k] === 'Sí') sintomasAnimo++;
  }
  for (let i = 1; i <= 12; i++) {
    const k = `AN_${String(i).padStart(2, '0')}`;
    if (respuestas[k] === 'Sí') sintomasAnsiedad++;
  }
  for (let i = 1; i <= 5; i++) {
    const k = `AT_${String(i).padStart(2, '0')}`;
    if (respuestas[k] === 'Sí') sintomasAtencion++;
  }

  if (sintomasAnimo >= 3) {
    categorias.push(en ? 'Mood & Emotional Balance' : 'Estado de Ánimo y Afectividad');
  }
  if (sintomasAnsiedad >= 3) {
    categorias.push(en ? 'Stress & Anxiety Management' : 'Manejo del Estrés y Ansiedad');
  }
  if (sintomasTrauma) {
    categorias.push(en ? 'Trauma Support' : 'Abordaje de Experiencias Traumáticas');
  }
  if (sintomasAtencion >= 3) {
    categorias.push(en ? 'Focus & Attention' : 'Concentración y Atención');
  }

  let especialidad = en ? 'Clinical Psychology' : 'Psicología Clínica';
  let profesionalElegido = profesionales[0];

  if (sintomasTrauma) {
    especialidad = en ? 'Psychotherapy & Trauma' : 'Psicoterapia y Trauma';
    profesionalElegido =
      profesionales.find((p) => p.especialidad.toLowerCase().includes('trauma')) ??
      profesionales[0];
  } else if (sintomasAtencion >= 3 && sintomasAnimo < 3) {
    especialidad = en ? 'Neuropsychology' : 'Neuropsicología';
    profesionalElegido =
      profesionales.find((p) =>
        p.especialidad.toLowerCase().includes('neuro') ||
        p.especialidad.toLowerCase().includes('atención'),
      ) ?? profesionales[0];
  } else if (sintomasAnsiedad > sintomasAnimo) {
    especialidad = en
      ? 'General Psychology & Stress Management'
      : 'Psicología General y Manejo de Estrés';
    profesionalElegido =
      profesionales.find((p) => p.especialidad.toLowerCase().includes('general')) ??
      profesionales[0];
  }

  return {
    especialidad_recomendada: especialidad,
    descripcion: en
      ? 'Your answers reflect an emotional load that could benefit from professional psychological support to help manage daily thoughts and emotions.'
      : 'Tus respuestas reflejan una carga emocional que podría beneficiarse de acompañamiento psicológico profesional para el manejo de tus pensamientos y emociones cotidianas.',
    categorias_detectadas:
      categorias.length > 0
        ? categorias
        : [en ? 'General Emotional Well-being' : 'Bienestar Emocional General'],
    profesional_sugerido: `${profesionalElegido.nombre} (${profesionalElegido.especialidad})`,
    razon_match: en
      ? `Their profile and clinical experience align closely with the priority areas detected in your responses.`
      : `Su perfil y experiencia en ${profesionalElegido.descripcion} se alinean estrechamente con las áreas prioritarias detectadas.`,
    centros_recomendados: centrosReferencialesRiobamba.slice(0, 3),
    requiere_atencion_prioritaria: requiereAtencionPrioritaria,
  };
}
