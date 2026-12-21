<#
.SYNOPSIS
    Prueba reproducible de Supabase Storage API para RF-11 (QR y comprobantes):
    subida con archivos ficticios, acceso del titular, denegacion a terceros,
    bloqueo de nuevos enlaces firmados tras perder acceso, expiracion de un
    enlace previamente firmado y limpieza garantizada en bloque finally (sin
    debilitar permisos RLS ni imprimir claves, tokens ni URLs firmadas).

.DESCRIPTION
    Diseñado para ejecutarse UNICAMENTE en un entorno autorizado con Supabase Storage
    operativo (nunca contra produccion ni datos reales de usuarios).
    Compatible con Windows PowerShell 5.1 y PowerShell 7+.

    Politica de limpieza sin debilitar RLS:
      Los buckets `qr-cobro-profesionales` y `comprobantes-adelantos` son inmutables
      para `authenticated` (SQL 22 y 26 no conceden DELETE a usuarios).
      Por ello:
        - Todas las rutas temporales creadas por esta ejecucion siguen el patron
          estricto `rf11_(qr|comp)_<uuid>.png` y se registran en memoria.
        - El bloque `finally` se ejecuta SIEMPRE, incluso si ocurre un error a mitad
          de la prueba, limpiando credenciales en memoria.
        - Si se pasa `-LimpiarConClaveAdminPruebas` (solo para entorno de pruebas
          autorizado), solicita por entrada oculta una clave administrativa de
          limpieza y elimina UNICAMENTE los UUID temporales creados en esta corrida.
        - Si NO se pasa `-LimpiarConClaveAdminPruebas`, conserva intacta la
          inmutabilidad RLS y reporta exactamente la lista de rutas UUID temporales
          pendientes de depuracion manual por el administrador del proyecto de pruebas.

    Variables de entorno requeridas en modo ejecucion real:
      SUPABASE_URL                URL base del proyecto de pruebas autorizado
      SUPABASE_ANON_KEY           Clave publica anon (rechaza service_role / sb_secret_*)
      CORREO_PROFESIONAL_TITULAR  Cuenta profesional de prueba (dueña del QR)
      CORREO_PACIENTE_TITULAR     Cuenta paciente de prueba con cita elegible
      CORREO_USUARIO_AJENO        Tercera cuenta de prueba sin relacion con la cita
      ID_CITA_ADELANTO            UUID de cita en estado pendiente_adelanto (para prueba activa)
      RUTA_QR_ACTIVO              Ruta relativa del QR en qr-cobro-profesionales (<uid_prof>/...)
      RUTA_QR_SIN_ACCESO          (Opcional) Ruta QR cuyo acceso ya fue revocado al paciente titular
      SEGUNDOS_TTL_FIRMA          (Opcional, defecto: 10) TTL corto para comprobar expiracion real

.PARAMETER SoloProbarLogicaLocal
    Ejecuta pruebas unitarias locales simuladas (incluida la limpieza ante error)
    sin realizar ninguna peticion HTTP externa.

.PARAMETER LimpiarConClaveAdminPruebas
    Habilita en el bloque `finally` la eliminacion automatica de los archivos
    temporales UUID creados en esta corrida usando una clave administrativa de
    entorno de pruebas introducida por entrada oculta (nunca en SUPABASE_ANON_KEY).
#>
[CmdletBinding()]
param(
    [switch]$SoloProbarLogicaLocal,
    [switch]$LimpiarConClaveAdminPruebas
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Net.Http

$script:ResultadosRf11 = New-Object System.Collections.Generic.List[object]
$script:ObjetosTemporalesCreados = New-Object System.Collections.Generic.List[object]

function Registrar-ResultadoRf11 {
    param(
        [Parameter(Mandatory = $true)][string]$Caso,
        [Parameter(Mandatory = $true)][ValidateSet('APROBADA', 'FALLIDA', 'PENDIENTE')][string]$Estado,
        [Parameter(Mandatory = $true)][string]$Detalle
    )
    $item = New-Object PSObject -Property @{
        Caso    = $Caso
        Estado  = $Estado
        Detalle = $Detalle
    }
    $script:ResultadosRf11.Add($item) | Out-Null
    Write-Output "[$Estado] $Caso -- $Detalle"
}

function Es-RutaTemporalRf11 {
    param([Parameter(Mandatory = $true)][string]$Ruta)
    $limpia = $Ruta.Trim().TrimStart('/')
    if ([string]::IsNullOrWhiteSpace($limpia) -or $limpia.Contains('..')) {
        return $false
    }
    return ($limpia -match '(^|/)rf11_(qr|comp)_[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\.png$')
}

function Registrar-ObjetoTemporalRf11 {
    param(
        [Parameter(Mandatory = $true)][string]$Bucket,
        [Parameter(Mandatory = $true)][string]$Ruta
    )
    if (-not (Es-RutaTemporalRf11 -Ruta $Ruta)) {
        throw "Seguridad: se intento registrar para limpieza una ruta que no es temporal RF-11 ($Ruta)."
    }
    $script:ObjetosTemporalesCreados.Add([PSCustomObject]@{
        Bucket = $Bucket.Trim()
        Ruta   = $Ruta.Trim().TrimStart('/')
    }) | Out-Null
}

function Validar-ClaveAnonRf11 {
    param([Parameter(Mandatory = $true)][string]$Clave)
    $limpia = $Clave.Trim()
    if ([string]::IsNullOrWhiteSpace($limpia) -or $limpia -like 'sb_secret_*') {
        throw 'Se rechazo la clave: se requiere exclusivamente SUPABASE_ANON_KEY.'
    }
    $partes = $limpia.Split('.')
    if ($partes.Length -eq 3) {
        $b64 = $partes[1].Replace('-', '+').Replace('_', '/')
        switch ($b64.Length % 4) { 2 { $b64 += '==' }; 3 { $b64 += '=' } }
        $json = [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b64)) | ConvertFrom-Json
        if ($null -ne $json -and ($json.PSObject.Properties.Name -contains 'role') -and ([string]$json.role -ine 'anon')) {
            throw "Se rechazo la clave: rol JWT '$($json.role)' no permitido (solo anon)."
        }
    }
    return $true
}

function Evaluar-ExpiracionUrlFirmada {
    param(
        [Parameter(Mandatory = $true)][int]$CodigoAntesDeExpirar,
        [Parameter(Mandatory = $true)][int]$CodigoDespuesDeExpirar
    )
    if ($CodigoAntesDeExpirar -ne 200) {
        return @{ Estado = 'FALLIDA'; Detalle = "La URL firmada no funciono antes de expirar (HTTP $CodigoAntesDeExpirar)." }
    }
    if ($CodigoDespuesDeExpirar -in @(400, 401, 403, 404)) {
        return @{
            Estado  = 'APROBADA'
            Detalle = "HTTP 200 dentro del TTL y HTTP $CodigoDespuesDeExpirar tras expirar (confirma vigencia acotada y caducidad real sin exponer URL)."
        }
    }
    return @{ Estado = 'FALLIDA'; Detalle = "La URL firmada siguio respondiendo HTTP $CodigoDespuesDeExpirar tras superar el TTL." }
}

function Evaluar-BloqueoNuevaFirmaTrasRevocar {
    param([Parameter(Mandatory = $true)][int]$CodigoNuevaFirma)
    if ($CodigoNuevaFirma -in @(400, 401, 403, 404)) {
        return @{
            Estado  = 'APROBADA'
            Detalle = "Imposible emitir nuevo enlace firmado tras perder acceso (HTTP $CodigoNuevaFirma)."
        }
    }
    return @{
        Estado  = 'FALLIDA'
        Detalle = "El servidor emitio o acepto una nueva firma inesperada tras perder acceso (HTTP $CodigoNuevaFirma)."
    }
}

function Invocar-HttpSinFugas {
    param(
        [Parameter(Mandatory = $true)][string]$Metodo,
        [Parameter(Mandatory = $true)][string]$Uri,
        [hashtable]$Cabeceras = @{},
        [byte[]]$CuerpoBytes = $null,
        [string]$CuerpoTexto = $null
    )
    $handler = New-Object System.Net.Http.HttpClientHandler
    $cliente = New-Object System.Net.Http.HttpClient($handler)
    $cliente.Timeout = [TimeSpan]::FromSeconds(25)
    try {
        $req = New-Object System.Net.Http.HttpRequestMessage((New-Object System.Net.Http.HttpMethod($Metodo)), $Uri)
        foreach ($k in $Cabeceras.Keys) {
            if ($k -ieq 'Content-Type') { continue }
            $req.Headers.TryAddWithoutValidation($k, [string]$Cabeceras[$k]) | Out-Null
        }
        if ($null -ne $CuerpoBytes) {
            $content = New-Object System.Net.Http.ByteArrayContent(,$CuerpoBytes)
            $ct = if ($Cabeceras.ContainsKey('Content-Type')) { [string]$Cabeceras['Content-Type'] } else { 'application/octet-stream' }
            $content.Headers.ContentType = [System.Net.Http.Headers.MediaTypeHeaderValue]::Parse($ct)
            $req.Content = $content
        } elseif (-not [string]::IsNullOrEmpty($CuerpoTexto)) {
            $ct = if ($Cabeceras.ContainsKey('Content-Type')) { [string]$Cabeceras['Content-Type'] } else { 'application/json' }
            $req.Content = New-Object System.Net.Http.StringContent($CuerpoTexto, [System.Text.Encoding]::UTF8, $ct)
        }
        $resp = $cliente.SendAsync($req).GetAwaiter().GetResult()
        $bytes = $resp.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
        $texto = [System.Text.Encoding]::UTF8.GetString($bytes)
        $json = $null
        if (-not [string]::IsNullOrWhiteSpace($texto)) {
            try { $json = $texto | ConvertFrom-Json } catch { $json = $null }
        }
        return @{ StatusCode = [int]$resp.StatusCode; Bytes = $bytes; Json = $json }
    } finally {
        $cliente.Dispose()
        $handler.Dispose()
    }
}

function Limpiar-ObjetosTemporalesRf11 {
    param(
        [string]$UrlBase = '',
        [string]$ClaveLimpiezaAdmin = '',
        [scriptblock]$EjecutorEliminacion = $null
    )
    $resumen = @{
        TotalRegistrados = $script:ObjetosTemporalesCreados.Count
        Limpiados        = 0
        Pendientes       = New-Object System.Collections.Generic.List[string]
        Errores          = New-Object System.Collections.Generic.List[string]
    }
    if ($script:ObjetosTemporalesCreados.Count -eq 0) {
        return $resumen
    }

    $tieneMecanismo = ($null -ne $EjecutorEliminacion) -or (-not [string]::IsNullOrWhiteSpace($ClaveLimpiezaAdmin) -and -not [string]::IsNullOrWhiteSpace($UrlBase))

    foreach ($obj in $script:ObjetosTemporalesCreados) {
        $etiqueta = "$($obj.Bucket)/$($obj.Ruta)"
        if (-not (Es-RutaTemporalRf11 -Ruta $obj.Ruta)) {
            $resumen.Errores.Add("Omitido por seguridad (ruta no temporal): $etiqueta") | Out-Null
            continue
        }
        if (-not $tieneMecanismo) {
            $resumen.Pendientes.Add($etiqueta) | Out-Null
            Write-Host "[LIMPIEZA-PENDIENTE] $etiqueta -- Buckets inmutables por RLS (sin DELETE para authenticated). Depurar manualmente en el proyecto de pruebas o reejecutar con -LimpiarConClaveAdminPruebas."
            continue
        }
        try {
            if ($null -ne $EjecutorEliminacion) {
                $ok = & $EjecutorEliminacion $obj.Bucket $obj.Ruta
                if ($ok) {
                    $resumen.Limpiados++
                    Write-Host "[LIMPIEZA-OK] $etiqueta eliminado."
                } else {
                    $resumen.Pendientes.Add($etiqueta) | Out-Null
                    Write-Host "[LIMPIEZA-PENDIENTE] $etiqueta no pudo confirmarse eliminado."
                }
            } else {
                $bodyDel = (@{ prefixes = @($obj.Ruta) } | ConvertTo-Json -Compress)
                $rDel = Invocar-HttpSinFugas -Metodo 'DELETE' -Uri "$UrlBase/storage/v1/object/$($obj.Bucket)" `
                    -Cabeceras @{ apikey = $ClaveLimpiezaAdmin; Authorization = "Bearer $ClaveLimpiezaAdmin"; 'Content-Type' = 'application/json' } `
                    -CuerpoTexto $bodyDel
                if ($rDel.StatusCode -ge 200 -and $rDel.StatusCode -lt 300) {
                    $resumen.Limpiados++
                    Write-Host "[LIMPIEZA-OK] $etiqueta eliminado (HTTP $($rDel.StatusCode))."
                } else {
                    $resumen.Pendientes.Add($etiqueta) | Out-Null
                    $resumen.Errores.Add("$etiqueta -> HTTP $($rDel.StatusCode)") | Out-Null
                    Write-Host "[LIMPIEZA-PENDIENTE] $etiqueta devolvio HTTP $($rDel.StatusCode)."
                }
            }
        } catch {
            $resumen.Pendientes.Add($etiqueta) | Out-Null
            $resumen.Errores.Add("$etiqueta -> $($_.Exception.Message)") | Out-Null
            Write-Host "[LIMPIEZA-ERROR] $etiqueta -- $($_.Exception.Message)"
        }
    }

    $script:ObjetosTemporalesCreados.Clear()
    return $resumen
}

function Leer-SecretoOculto {
    param([Parameter(Mandatory = $true)][string]$Prompt)
    $sec = Read-Host $Prompt -AsSecureString
    $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
}

function Iniciar-SesionOcultaRf11 {
    param([string]$UrlBase, [string]$AnonKey, [string]$Correo, [string]$Etiqueta)
    $clave = Leer-SecretoOculto -Prompt "Contrasena para $Etiqueta ($Correo)"
    $body = (@{ email = $Correo; password = $clave } | ConvertTo-Json -Compress)
    $clave = $null
    $res = Invocar-HttpSinFugas -Metodo 'POST' -Uri "$UrlBase/auth/v1/token?grant_type=password" `
        -Cabeceras @{ apikey = $AnonKey; 'Content-Type' = 'application/json' } -CuerpoTexto $body
    if ($res.StatusCode -ne 200 -or $null -eq $res.Json -or -not ($res.Json.PSObject.Properties.Name -contains 'access_token')) {
        throw "Fallo autenticacion de $Etiqueta (HTTP $($res.StatusCode))."
    }
    $tok = [string]$res.Json.access_token
    $usr = Invocar-HttpSinFugas -Metodo 'GET' -Uri "$UrlBase/auth/v1/user" -Cabeceras @{ apikey = $AnonKey; Authorization = "Bearer $tok" }
    if ($usr.StatusCode -ne 200 -or ([string]$usr.Json.email -ine $Correo)) {
        throw "No se pudo confirmar la identidad de $Etiqueta."
    }
    return @{ Token = $tok; Uid = [string]$usr.Json.id }
}

if ($SoloProbarLogicaLocal) {
    Write-Output '=== PRUEBAS LOCALES SIMULADAS RF-11 STORAGE (SIN HTTP EXTERNO) ==='

    # 1. Validacion estricta de SUPABASE_ANON_KEY
    $jwtAnon = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJyb2xlIjoiYW5vbiJ9.firma'
    $jwtSrv  = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJyb2xlIjoic2VydmljZV9yb2xlIn0.firma'
    if (-not (Validar-ClaveAnonRf11 -Clave $jwtAnon)) { throw 'Debio aceptar clave anon' }
    $rechazoSrv = $false
    try { Validar-ClaveAnonRf11 -Clave $jwtSrv | Out-Null } catch { $rechazoSrv = $true }
    if (-not $rechazoSrv) { throw 'Debio rechazar service_role' }
    $rechazoSb = $false
    try { Validar-ClaveAnonRf11 -Clave 'sb_secret_prueba' | Out-Null } catch { $rechazoSb = $true }
    if (-not $rechazoSb) { throw 'Debio rechazar sb_secret_*' }
    Write-Output '[OK-LOCAL] 1. Validacion de clave publica anon (rechaza service_role y sb_secret_*).'

    # 2. Expiracion y bloqueo de nueva firma
    $evExpOk = Evaluar-ExpiracionUrlFirmada -CodigoAntesDeExpirar 200 -CodigoDespuesDeExpirar 400
    if ($evExpOk.Estado -ne 'APROBADA') { throw 'Evaluar-ExpiracionUrlFirmada debio aprobar 200 -> 400' }
    $evExpFail = Evaluar-ExpiracionUrlFirmada -CodigoAntesDeExpirar 200 -CodigoDespuesDeExpirar 200
    if ($evExpFail.Estado -ne 'FALLIDA') { throw 'Evaluar-ExpiracionUrlFirmada debio fallar si sigue en 200' }
    $evRevOk = Evaluar-BloqueoNuevaFirmaTrasRevocar -CodigoNuevaFirma 403
    if ($evRevOk.Estado -ne 'APROBADA') { throw 'Evaluar-BloqueoNuevaFirmaTrasRevocar debio aprobar 403' }
    $evRevFail = Evaluar-BloqueoNuevaFirmaTrasRevocar -CodigoNuevaFirma 200
    if ($evRevFail.Estado -ne 'FALLIDA') { throw 'Evaluar-BloqueoNuevaFirmaTrasRevocar debio fallar con 200' }
    Write-Output '[OK-LOCAL] 2. Evaluacion de expiracion de URL firmada y bloqueo de nueva firma.'

    # 3. Guarda de seguridad de rutas temporales (nunca acepta rutas reales/existentes)
    $u1 = [Guid]::NewGuid().ToString()
    $u2 = [Guid]::NewGuid().ToString()
    if (-not (Es-RutaTemporalRf11 -Ruta "uid-prof/rf11_qr_$u1.png")) { throw 'Debio aceptar ruta temporal QR' }
    if (-not (Es-RutaTemporalRf11 -Ruta "cita-1/uid-pac/rf11_comp_$u2.png")) { throw 'Debio aceptar ruta temporal comprobante' }
    if (Es-RutaTemporalRf11 -Ruta 'uid-prof/qr_produccion.png') { throw 'Debio rechazar ruta no temporal' }
    if (Es-RutaTemporalRf11 -Ruta "../rf11_qr_$u1.png") { throw 'Debio rechazar traversal ..' }
    $rechazoNoTemp = $false
    try { Registrar-ObjetoTemporalRf11 -Bucket 'qr-cobro-profesionales' -Ruta 'uid-prof/qr_real.png' } catch { $rechazoNoTemp = $true }
    if (-not $rechazoNoTemp) { throw 'Registrar-ObjetoTemporalRf11 debio rechazar ruta real' }
    Write-Output '[OK-LOCAL] 3. Guarda de rutas temporales (rechaza archivos existentes y traversal).'

    # 4. Limpieza garantizada en finally incluso tras error a mitad de prueba (con mecanismo admin de pruebas)
    $eliminadosSim = New-Object System.Collections.Generic.List[string]
    $resLimpiezaConError = $null
    $errorCapturado = $false
    try {
        $script:ObjetosTemporalesCreados.Clear()
        Registrar-ObjetoTemporalRf11 -Bucket 'qr-cobro-profesionales' -Ruta "uid-prof/rf11_qr_$u1.png"
        Registrar-ObjetoTemporalRf11 -Bucket 'comprobantes-adelantos' -Ruta "cita-1/uid-pac/rf11_comp_$u2.png"
        throw 'Error simulado a mitad de prueba RF-11'
    } catch {
        $errorCapturado = $true
    } finally {
        $resLimpiezaConError = Limpiar-ObjetosTemporalesRf11 -EjecutorEliminacion {
            param($b, $r)
            $eliminadosSim.Add("$b/$r") | Out-Null
            return $true
        }
    }
    if (-not $errorCapturado -or $resLimpiezaConError.Limpiados -ne 2 -or $resLimpiezaConError.Pendientes.Count -ne 0 -or $eliminadosSim.Count -ne 2) {
        throw 'La limpieza en finally tras error no elimino los 2 archivos temporales esperados.'
    }
    Write-Output '[OK-LOCAL] 4. Bloque finally limpia los 2 objetos temporales UUID incluso tras error intermedio.'

    # 5. Limpieza en modo sin clave admin (respeta inmutabilidad RLS sin debilitar permisos y lista pendientes)
    $resInmutable = $null
    try {
        $script:ObjetosTemporalesCreados.Clear()
        Registrar-ObjetoTemporalRf11 -Bucket 'qr-cobro-profesionales' -Ruta "uid-prof/rf11_qr_$u1.png"
        throw 'Fallo simulado en modo inmutable'
    } catch {
        # esperado
    } finally {
        $resInmutable = Limpiar-ObjetosTemporalesRf11
    }
    if ($resInmutable.Limpiados -ne 0 -or $resInmutable.Pendientes.Count -ne 1 -or $resInmutable.Pendientes[0] -ne "qr-cobro-profesionales/uid-prof/rf11_qr_$u1.png") {
        throw 'En modo sin clave admin debio respetar inmutabilidad y reportar exactamente 1 objeto temporal pendiente.'
    }
    Write-Output '[OK-LOCAL] 5. Modo inmutable sin clave admin respeta RLS y reporta rutas temporales exactas.'
    Write-Output '[OK-LOCAL] verificar_storage_expiracion_y_permisos_rf11.ps1: todas las pruebas locales aprobadas (sin HTTP).'
    return
}

# --- EJECUCION CONTRA ENTORNO AUTORIZADO CON SUPABASE STORAGE OPERATIVO ---
$urlBase = ([Environment]::GetEnvironmentVariable('SUPABASE_URL')).Trim().TrimEnd('/')
$anonKey = ([Environment]::GetEnvironmentVariable('SUPABASE_ANON_KEY')).Trim()
Validar-ClaveAnonRf11 -Clave $anonKey | Out-Null

$claveLimpiezaAdmin = ''
if ($LimpiarConClaveAdminPruebas) {
    $claveLimpiezaAdmin = Leer-SecretoOculto -Prompt 'Clave administrativa de limpieza SOLO para proyecto de pruebas (no se imprimira ni guardara)'
}

$ttlSegundos = 10
$ttlEnv = [Environment]::GetEnvironmentVariable('SEGUNDOS_TTL_FIRMA')
if (-not [string]::IsNullOrWhiteSpace($ttlEnv)) { $ttlSegundos = [Math]::Max(5, [int]$ttlEnv) }

$idCitaActiva = ([Environment]::GetEnvironmentVariable('ID_CITA_ADELANTO')).Trim()
$rutaQrActivo = ([Environment]::GetEnvironmentVariable('RUTA_QR_ACTIVO')).Trim().TrimStart('/')
$rutaQrSinAcceso = [Environment]::GetEnvironmentVariable('RUTA_QR_SIN_ACCESO')

$sesProf = $null
$sesPac = $null
$sesTer = $null
$signedFull = $null

try {
    $sesProf = Iniciar-SesionOcultaRf11 -UrlBase $urlBase -AnonKey $anonKey -Correo ([Environment]::GetEnvironmentVariable('CORREO_PROFESIONAL_TITULAR')) -Etiqueta 'Profesional titular'
    $sesPac  = Iniciar-SesionOcultaRf11 -UrlBase $urlBase -AnonKey $anonKey -Correo ([Environment]::GetEnvironmentVariable('CORREO_PACIENTE_TITULAR')) -Etiqueta 'Paciente titular'
    $sesTer  = Iniciar-SesionOcultaRf11 -UrlBase $urlBase -AnonKey $anonKey -Correo ([Environment]::GetEnvironmentVariable('CORREO_USUARIO_AJENO')) -Etiqueta 'Tercero no autorizado'

    [byte[]]$pngFicticio = @(
        0x89,0x50,0x4E,0x47,0x0D,0x0A,0x1A,0x0A,0x00,0x00,0x00,0x0D,0x49,0x48,0x44,0x52,
        0x00,0x00,0x00,0x01,0x00,0x00,0x00,0x01,0x08,0x06,0x00,0x00,0x00,0x1F,0x15,0xC4,
        0x89,0x00,0x00,0x00,0x0A,0x49,0x44,0x41,0x54,0x78,0x9C,0x63,0x00,0x01,0x00,0x00,
        0x05,0x00,0x01,0x0D,0x0A,0x2D,0xB4,0x00,0x00,0x00,0x00,0x49,0x45,0x4E,0x44,0xAE,0x42,0x60,0x82
    )

    # 1. Subida ficticia desechable por profesional (QR) y paciente (comprobante)
    $rutaQrTemp = "$($sesProf.Uid)/rf11_qr_$([Guid]::NewGuid().ToString()).png"
    $rSubQr = Invocar-HttpSinFugas -Metodo 'POST' -Uri "$urlBase/storage/v1/object/qr-cobro-profesionales/$rutaQrTemp" `
        -Cabeceras @{ apikey = $anonKey; Authorization = "Bearer $($sesProf.Token)"; 'Content-Type' = 'image/png'; 'x-upsert' = 'false' } -CuerpoBytes $pngFicticio
    if ($rSubQr.StatusCode -eq 200) {
        Registrar-ObjetoTemporalRf11 -Bucket 'qr-cobro-profesionales' -Ruta $rutaQrTemp
    }
    Registrar-ResultadoRf11 -Caso 'Subida privada QR ficticio (profesional titular)' -Estado ($(if ($rSubQr.StatusCode -eq 200) { 'APROBADA' } else { 'FALLIDA' })) -Detalle "HTTP $($rSubQr.StatusCode)."

    $rutaCompTemp = "$idCitaActiva/$($sesPac.Uid)/rf11_comp_$([Guid]::NewGuid().ToString()).png"
    $rSubComp = Invocar-HttpSinFugas -Metodo 'POST' -Uri "$urlBase/storage/v1/object/comprobantes-adelantos/$rutaCompTemp" `
        -Cabeceras @{ apikey = $anonKey; Authorization = "Bearer $($sesPac.Token)"; 'Content-Type' = 'image/png'; 'x-upsert' = 'false' } -CuerpoBytes $pngFicticio
    if ($rSubComp.StatusCode -eq 200) {
        Registrar-ObjetoTemporalRf11 -Bucket 'comprobantes-adelantos' -Ruta $rutaCompTemp
    }
    Registrar-ResultadoRf11 -Caso 'Subida privada comprobante ficticio (paciente titular)' -Estado ($(if ($rSubComp.StatusCode -eq 200) { 'APROBADA' } else { 'FALLIDA' })) -Detalle "HTTP $($rSubComp.StatusCode)."

    # 2. Firma temporal de QR activo para paciente titular + acceso inmediato + espera de expiracion real
    $rSignPac = Invocar-HttpSinFugas -Metodo 'POST' -Uri "$urlBase/storage/v1/object/sign/qr-cobro-profesionales/$rutaQrActivo" `
        -Cabeceras @{ apikey = $anonKey; Authorization = "Bearer $($sesPac.Token)"; 'Content-Type' = 'application/json' } `
        -CuerpoTexto (@{ expiresIn = $ttlSegundos } | ConvertTo-Json -Compress)

    if ($rSignPac.StatusCode -eq 200 -and $null -ne $rSignPac.Json -and ($rSignPac.Json.PSObject.Properties.Name -contains 'signedURL')) {
        $signedPath = [string]$rSignPac.Json.signedURL
        $signedFull = if ($signedPath.StartsWith('http')) { $signedPath } else { "$urlBase/storage/v1$signedPath" }
        $rAntes = Invocar-HttpSinFugas -Metodo 'GET' -Uri $signedFull
        Start-Sleep -Seconds ($ttlSegundos + 3)
        $rDespues = Invocar-HttpSinFugas -Metodo 'GET' -Uri $signedFull
        $signedFull = $null
        $evExp = Evaluar-ExpiracionUrlFirmada -CodigoAntesDeExpirar $rAntes.StatusCode -CodigoDespuesDeExpirar $rDespues.StatusCode
        Registrar-ResultadoRf11 -Caso "Acceso titular y expiracion real de enlace firmado (TTL=${ttlSegundos}s)" -Estado $evExp.Estado -Detalle $evExp.Detalle
    } else {
        Registrar-ResultadoRf11 -Caso 'Firma temporal QR activo por paciente titular' -Estado 'FALLIDA' -Detalle "HTTP $($rSignPac.StatusCode)."
    }

    # 3. Denegacion a tercero (ni firma ni lectura autenticada)
    $rSignTer = Invocar-HttpSinFugas -Metodo 'POST' -Uri "$urlBase/storage/v1/object/sign/qr-cobro-profesionales/$rutaQrActivo" `
        -Cabeceras @{ apikey = $anonKey; Authorization = "Bearer $($sesTer.Token)"; 'Content-Type' = 'application/json' } `
        -CuerpoTexto (@{ expiresIn = 60 } | ConvertTo-Json -Compress)
    $rGetTerComp = Invocar-HttpSinFugas -Metodo 'GET' -Uri "$urlBase/storage/v1/object/authenticated/comprobantes-adelantos/$rutaCompTemp" `
        -Cabeceras @{ apikey = $anonKey; Authorization = "Bearer $($sesTer.Token)" }
    Registrar-ResultadoRf11 -Caso 'Denegacion a tercero sobre QR y comprobante' `
        -Estado ($(if ($rSignTer.StatusCode -in @(400,401,403,404) -and $rGetTerComp.StatusCode -in @(400,401,403,404)) { 'APROBADA' } else { 'FALLIDA' })) `
        -Detalle "QR sign HTTP $($rSignTer.StatusCode); comprobante GET HTTP $($rGetTerComp.StatusCode)."

    # 4. Imposibilidad de obtener nuevos enlaces tras perder acceso (cita confirmada/vencida/cancelada)
    if ([string]::IsNullOrWhiteSpace($rutaQrSinAcceso)) {
        Registrar-ResultadoRf11 -Caso 'Bloqueo de nuevo enlace firmado tras perder acceso' -Estado 'PENDIENTE' -Detalle 'Definir RUTA_QR_SIN_ACCESO (cita confirmada/vencida/cancelada) para comprobar revocacion.'
    } else {
        $rutaLimpiaRev = $rutaQrSinAcceso.Trim().TrimStart('/')
        $rSignRev = Invocar-HttpSinFugas -Metodo 'POST' -Uri "$urlBase/storage/v1/object/sign/qr-cobro-profesionales/$rutaLimpiaRev" `
            -Cabeceras @{ apikey = $anonKey; Authorization = "Bearer $($sesPac.Token)"; 'Content-Type' = 'application/json' } `
            -CuerpoTexto (@{ expiresIn = 60 } | ConvertTo-Json -Compress)
        $evRev = Evaluar-BloqueoNuevaFirmaTrasRevocar -CodigoNuevaFirma $rSignRev.StatusCode
        Registrar-ResultadoRf11 -Caso 'Bloqueo de nuevo enlace firmado tras perder acceso' -Estado $evRev.Estado -Detalle $evRev.Detalle
    }
} finally {
    Write-Output '--- Limpieza garantizada de archivos temporales UUID (sin debilitar RLS) ---'
    $null = Limpiar-ObjetosTemporalesRf11 -UrlBase $urlBase -ClaveLimpiezaAdmin $claveLimpiezaAdmin
    $claveLimpiezaAdmin = ''
    $signedFull = $null
    if ($null -ne $sesProf) { $sesProf.Token = '' }
    if ($null -ne $sesPac)  { $sesPac.Token  = '' }
    if ($null -ne $sesTer)  { $sesTer.Token  = '' }
}
