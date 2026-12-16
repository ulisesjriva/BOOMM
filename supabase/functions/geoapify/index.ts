import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.8';

const cabecerasCors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Expose-Headers': 'Retry-After',
};
function respuestaJson(estado: number, codigo: string, mensaje: string) {
  return new Response(JSON.stringify({ codigo, mensaje }), {
    status: estado,
    headers: { ...cabecerasCors, 'Content-Type': 'application/json', 'Cache-Control': 'no-store',
      ...(estado === 429 ? { 'Retry-After': '5' } : {}) },
  });
}
// Sin URL, estilo, pais ni formato arbitrarios aportados por el cliente.
function entero(valor: string | null): number | null {
  return valor !== null && /^\d{1,8}$/.test(valor) ? Number(valor) : null;
}
function textoPlano(valor: unknown): string {
  return typeof valor === 'string' ? valor.trim() : '';
}
function cuentaAlfanumericos(texto: string): number {
  return (texto.match(/[\p{L}\p{N}]/gu) ?? []).length;
}

Deno.serve(async (peticion: Request) => {
  if (peticion.method === 'OPTIONS') return new Response('ok', { headers: cabecerasCors });
  if (!['GET','POST'].includes(peticion.method)) return respuestaJson(405,'METODO','Método no permitido.');
  const urlSupabase = Deno.env.get('SUPABASE_URL');
  const claveServidor = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  const claveGeoapify = Deno.env.get('GEOAPIFY_API_KEY');
  if (!urlSupabase || !claveServidor || !claveGeoapify) return respuestaJson(503,'CONFIGURACION','El mapa todavía no está disponible.');
  const autorizacion = peticion.headers.get('Authorization') ?? '';
  if (!/^Bearer \S+$/.test(autorizacion)) return respuestaJson(401,'SESION','Inicia sesión nuevamente.');
  try {
    const servidor = createClient(urlSupabase, claveServidor, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { fetch: (entrada, opciones) => fetch(entrada, { ...opciones, signal: AbortSignal.timeout(10000) }) },
    });
    const { data: sesion, error: errorSesion } = await servidor.auth.getUser(autorizacion.slice(7));
    if (errorSesion || !sesion.user) return respuestaJson(401,'SESION','Inicia sesión nuevamente.');
    let destino: URL;
    let operacion: string;
    if (peticion.method === 'GET') {
      const parametros = new URL(peticion.url).searchParams;
      const nivel = entero(parametros.get('z'));
      const columna = entero(parametros.get('x'));
      const fila = entero(parametros.get('y'));
      if (nivel === null || nivel < 0 || nivel > 19 || columna === null || fila === null ||
          columna >= 2 ** nivel || fila >= 2 ** nivel) {
        return respuestaJson(400,'COORDENADAS','Coordenadas del mapa no válidas.');
      }
      destino = new URL(`https://maps.geoapify.com/v1/tile/osm-carto/${nivel}/${columna}/${fila}.png`);
      operacion = 'tesela';
    } else {
      if (Number(peticion.headers.get('Content-Length') ?? 0) > 2048) return respuestaJson(413,'TAMANO','La dirección es demasiado larga.');
      const textoCuerpo = await peticion.text();
      if (textoCuerpo.length > 2048) return respuestaJson(413,'TAMANO','La dirección es demasiado larga.');
      let cuerpo;
      try { cuerpo = JSON.parse(textoCuerpo); } catch { return respuestaJson(400,'DIRECCION','Escribe una dirección válida.'); }
      const texto = textoPlano(cuerpo?.texto);
      const modoCrudo = cuerpo?.modo;
      if (modoCrudo !== undefined && modoCrudo !== 'buscar' && modoCrudo !== 'autocompletar') {
        return respuestaJson(400,'MODO','Modo de consulta no válido.');
      }
      const esAutocompletado = modoCrudo === 'autocompletar';
      if (esAutocompletado) {
        if (texto.length < 3 || texto.length > 180 || cuentaAlfanumericos(texto) < 3) {
          return respuestaJson(400,'DIRECCION','Escribe al menos 3 letras o números (máximo 180 caracteres).');
        }
      } else if (texto.length < 4 || texto.length > 180) {
        return respuestaJson(400,'DIRECCION','Escribe una dirección de entre 4 y 180 caracteres.');
      }
      destino = new URL(
        esAutocompletado
          ? 'https://api.geoapify.com/v1/geocode/autocomplete'
          : 'https://api.geoapify.com/v1/geocode/search',
      );
      destino.searchParams.set('text', texto);
      // Restriccion geografica estricta a Ecuador y al rectangulo de Riobamba;
      // se omite `type` para no excluir barrios, instituciones, parques ni calles reales.
      destino.searchParams.set('filter','countrycode:ec|rect:-78.85,-1.90,-78.45,-1.45');
      destino.searchParams.set('bias','proximity:-78.64712,-1.67098');
      destino.searchParams.set('format','json');
      destino.searchParams.set('lang','es');
      destino.searchParams.set('limit','8');
      operacion = 'buscar';
    }
    const { data: reserva, error: errorReserva } = await servidor.rpc('reservar_consumo_geoapify', {
      p_id_usuario: sesion.user.id, p_operacion: operacion,
    });
    if (errorReserva) return respuestaJson(503,'LIMITE_NO_DISPONIBLE','El mapa todavía no está disponible.');
    if (reserva === 'cuenta_no_activa') return respuestaJson(403,'CUENTA','Tu cuenta no tiene acceso al mapa.');
    if (reserva !== 'ok') return respuestaJson(429, reserva === 'cuota_global' ? 'CUOTA_MAPA' : 'ESPERA',
      reserva === 'cuota_global' ? 'Se alcanzó el límite gratuito del mapa. Inténtalo más tarde.' : 'Espera unos segundos antes de volver a consultar el mapa.');
    destino.searchParams.set('apiKey', claveGeoapify);
    const respuesta = await fetch(destino, { signal: AbortSignal.timeout(18000), redirect: 'error' });
    if (!respuesta.ok) return respuestaJson(respuesta.status === 429 ? 429 : 502,'PROVEEDOR','No se pudo cargar el mapa o la dirección. Inténtalo más tarde.');
    if (operacion === 'tesela') {
      if (!(respuesta.headers.get('Content-Type') ?? '').startsWith('image/png')) return respuestaJson(502,'FORMATO','No se pudo cargar el mapa.');
      return new Response(await respuesta.arrayBuffer(), { headers: {
        ...cabecerasCors, 'Content-Type':'image/png', 'Cache-Control':'private, max-age=86400',
      } });
    }
    const contenido = await respuesta.json();
    if (!Array.isArray(contenido.results)) return respuestaJson(502,'FORMATO','No se pudo consultar la dirección.');
    const resultados = contenido.results
      .filter((lugar: Record<string,unknown>) => {
        if (typeof lugar.lat !== 'number' || typeof lugar.lon !== 'number' ||
            !Number.isFinite(lugar.lat) || !Number.isFinite(lugar.lon) ||
            lugar.lat < -1.90 || lugar.lat > -1.45 || lugar.lon < -78.85 || lugar.lon > -78.45) {
          return false;
        }
        const codigoPais = textoPlano(lugar.country_code).toLowerCase();
        if (codigoPais !== '' && codigoPais !== 'ec') {
          return false;
        }
        const nombre = textoPlano(lugar.name) || textoPlano(lugar.address_line1);
        const direccion = textoPlano(lugar.formatted) ||
          [textoPlano(lugar.address_line1), textoPlano(lugar.address_line2)].filter(Boolean).join(', ');
        return nombre.length > 0 || direccion.length > 0;
      })
      .slice(0,5)
      .map((lugar: Record<string,unknown>) => {
        const nombre = (textoPlano(lugar.name) || textoPlano(lugar.address_line1)).slice(0,140);
        const direccionCompuesta = (
          textoPlano(lugar.formatted) ||
          [textoPlano(lugar.address_line1), textoPlano(lugar.address_line2)].filter(Boolean).join(', ') ||
          nombre
        ).slice(0,300);
        return {
          nombre,
          direccion: direccionCompuesta,
          latitud: lugar.lat,
          longitud: lugar.lon,
        };
      });
    return new Response(JSON.stringify({ resultados }), { headers: {
      ...cabecerasCors, 'Content-Type':'application/json', 'Cache-Control':'no-store',
    } });
  } catch {
    // No registrar URLs del proveedor, tokens ni direcciones de los usuarios.
    return respuestaJson(502,'CONEXION','No se pudo conectar con el mapa. Comprueba tu conexión e inténtalo nuevamente.');
  }
});
