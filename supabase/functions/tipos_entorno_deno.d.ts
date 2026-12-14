// Declaraciones ambientales de soporte para que VS Code reconozca el entorno Deno
// de las Edge Functions sin afectar su ejecución real en los servidores de Supabase.

declare namespace Deno {
  namespace env {
    function get(clave: string): string | undefined;
    function toObject(): Record<string, string>;
  }

  function serve(
    manejador: (peticion: Request) => Response | Promise<Response>,
  ): unknown;
  function serve(
    opciones: Record<string, unknown>,
    manejador: (peticion: Request) => Response | Promise<Response>,
  ): unknown;
}

declare module 'https://esm.sh/@supabase/supabase-js@2' {
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  export type SupabaseClient = any;

  export function createClient(
    urlSupabase: string,
    claveSupabase: string,
    opciones?: Record<string, unknown>,
  ): SupabaseClient;
}

declare module 'https://esm.sh/@supabase/supabase-js@2.49.8' {
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  export type SupabaseClient = any;

  export function createClient(
    urlSupabase: string,
    claveSupabase: string,
    opciones?: Record<string, unknown>,
  ): SupabaseClient;
}
