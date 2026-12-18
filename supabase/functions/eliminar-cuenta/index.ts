import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const cabecerasCors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const CAMPOS_PROHIBIDOS = [
  'idUsuario',
  'id_usuario',
  'userId',
  'user_id',
  'rol',
  'role',
];

function respuestaJson(status: number, cuerpo: Record<string, unknown>) {
  return new Response(JSON.stringify(cuerpo), {
    status,
    headers: {
      ...cabecerasCors,
      'Content-Type': 'application/json; charset=utf-8',
    },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: cabecerasCors });
  }

  if (req.method !== 'POST') {
    return respuestaJson(405, {
      codigo: 'METODO_NO_PERMITIDO',
      mensaje: 'Método no permitido.',
    });
  }

  try {
    const supabaseUrl = (Deno.env.get('SUPABASE_URL') ?? '').trim();
    const supabaseAnonKey = (Deno.env.get('SUPABASE_ANON_KEY') ?? '').trim();
    const supabaseServiceRoleKey = (
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
    ).trim();

    if (!supabaseUrl || !supabaseAnonKey || !supabaseServiceRoleKey) {
      return respuestaJson(500, {
        codigo: 'CONFIGURACION_INCOMPLETA',
        mensaje: 'El servicio de eliminación de cuenta no está disponible en este momento.',
      });
    }

    const encabezadoAuth = req.headers.get('Authorization') ?? '';
    if (!encabezadoAuth.startsWith('Bearer ')) {
      return respuestaJson(401, {
        codigo: 'NO_AUTENTICADO',
        mensaje: 'Debes iniciar sesión para eliminar tu cuenta.',
      });
    }

    const tokenJwt = encabezadoAuth.slice('Bearer '.length).trim();
    if (!tokenJwt) {
      return respuestaJson(401, {
        codigo: 'NO_AUTENTICADO',
        mensaje: 'Debes iniciar sesión para eliminar tu cuenta.',
      });
    }

    let motivoUsuario: string | null = null;
    const textoCuerpo = await req.text();
    if (textoCuerpo.trim().length > 0) {
      let cuerpo: Record<string, unknown>;
      try {
        const parseado = JSON.parse(textoCuerpo);
        if (!parseado || typeof parseado !== 'object' || Array.isArray(parseado)) {
          return respuestaJson(400, {
            codigo: 'JSON_INVALIDO',
            mensaje: 'La solicitud enviada no es válida.',
          });
        }
        cuerpo = parseado as Record<string, unknown>;
      } catch {
        return respuestaJson(400, {
          codigo: 'JSON_INVALIDO',
          mensaje: 'La solicitud enviada no es válida.',
        });
      }

      for (const campo of CAMPOS_PROHIBIDOS) {
        if (cuerpo[campo] !== undefined && cuerpo[campo] !== null) {
          return respuestaJson(400, {
            codigo: 'PARAMETRO_NO_PERMITIDO',
            mensaje: 'La solicitud contiene parámetros no permitidos.',
          });
        }
      }

      if (typeof cuerpo.motivo === 'string' && cuerpo.motivo.trim().length > 0) {
        motivoUsuario = cuerpo.motivo.trim().slice(0, 250);
      }
    }

    // 1. Validar identidad exclusivamente mediante JWT autenticado.
    const clienteUsuario = createClient(supabaseUrl, supabaseAnonKey, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { headers: { Authorization: `Bearer ${tokenJwt}` } },
    });

    const {
      data: { user: usuario },
      error: errorUsuario,
    } = await clienteUsuario.auth.getUser(tokenJwt);

    if (errorUsuario || !usuario) {
      return respuestaJson(401, {
        codigo: 'SESION_INVALIDA',
        mensaje: 'Tu sesión expiró o no es válida. Inicia sesión nuevamente.',
      });
    }

    const { data: filasPerfil, error: errorPerfil } =
      await clienteUsuario.rpc('perfil_del_usuario_actual');
    const perfilActual = Array.isArray(filasPerfil) ? filasPerfil[0] : null;

    if (errorPerfil || !perfilActual || perfilActual.id !== usuario.id) {
      return respuestaJson(403, {
        codigo: 'PERFIL_NO_ENCONTRADO',
        mensaje: 'No se pudo comprobar tu perfil de usuario.',
      });
    }

    if (perfilActual.cuenta_activa !== true) {
      return respuestaJson(403, {
        codigo: 'CUENTA_INACTIVA',
        mensaje: 'Tu cuenta no se encuentra activa.',
      });
    }

    if (
      perfilActual.rol !== 'paciente' &&
      perfilActual.rol !== 'profesional'
    ) {
      return respuestaJson(403, {
        codigo: 'ROL_NO_PERMITIDO',
        mensaje:
          'Las cuentas administrativas no pueden eliminarse desde la aplicación.',
      });
    }

    // 2. Ejecutar validaciones de bloqueo y preparacion atomica con service_role.
    const clienteAdmin = createClient(supabaseUrl, supabaseServiceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { data: resultadoBaja, error: errorBaja } = await clienteAdmin.rpc(
      'ejecutar_baja_segura_cuenta_servidor',
      {
        p_id_usuario: usuario.id,
        p_motivo: motivoUsuario,
      },
    );

    if (errorBaja) {
      const esBloqueoRegla = errorBaja.code === '23P01';
      return respuestaJson(esBloqueoRegla ? 409 : 500, {
        codigo: esBloqueoRegla
          ? 'ELIMINACION_BLOQUEADA_PENDIENTES'
          : 'ERROR_BAJA_CUENTA',
        mensaje: esBloqueoRegla
          ? errorBaja.message
          : 'No se pudo completar la eliminación de tu cuenta en este momento.',
      });
    }

    const modoBaja =
      typeof resultadoBaja?.modo_baja === 'string'
        ? resultadoBaja.modo_baja
        : 'anonimizacion_bloqueo';

    // 3. Finalizar en Supabase Auth sin romper llaves foraneas.
    if (modoBaja === 'eliminacion_total') {
      const { error: errorEliminarAuth } =
        await clienteAdmin.auth.admin.deleteUser(usuario.id);
      if (errorEliminarAuth) {
        // Respaldo seguro: si alguna FK externa impidio el borrado fisico,
        // bloquea permanentemente la credencial y cierra sesiones.
        await clienteAdmin.auth.admin.updateUserById(usuario.id, {
          ban_duration: '876000h',
          email: `baja_${usuario.id}@eliminado.psicobloom.local`,
          email_confirm: true,
          user_metadata: { cuenta_eliminada: true },
        });
      }
    } else {
      const { error: errorBloqueoAuth } =
        await clienteAdmin.auth.admin.updateUserById(usuario.id, {
          ban_duration: '876000h',
          email: `baja_${usuario.id}@eliminado.psicobloom.local`,
          email_confirm: true,
          user_metadata: { cuenta_eliminada: true },
        });

      if (errorBloqueoAuth) {
        return respuestaJson(500, {
          codigo: 'ERROR_REVOCACION_ACCESO',
          mensaje:
            'Se desactivó tu perfil, pero no se pudo revocar el acceso en el servidor. Inténtalo nuevamente.',
        });
      }
    }

    // Revoca sesiones activas del usuario.
    try {
      await clienteAdmin.auth.admin.signOut(tokenJwt, 'global');
    } catch {
      // Si el usuario ya fue eliminado, el JWT queda invalido automaticamente.
    }

    return respuestaJson(200, {
      eliminada: true,
      modoBaja,
      mensaje:
        modoBaja === 'eliminacion_total'
          ? 'Tu cuenta fue eliminada definitivamente.'
          : 'Tu cuenta fue eliminada y tus datos personales fueron anonimizados conservando únicamente los comprobantes históricos requeridos.',
    });
  } catch {
    return respuestaJson(500, {
      codigo: 'ERROR_INTERNO',
      mensaje: 'Ocurrió un problema inesperado al eliminar tu cuenta.',
    });
  }
});
