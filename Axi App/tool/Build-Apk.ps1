param(
  [string]$Flutter = 'C:\src\flutter\bin\flutter.bat',
  # Servidor de la web (misma base de datos). Por defecto: la IP de esta PC en la red local.
  [string]$ApiBase = ''
)
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
function Invoke-Flutter {
  param([string[]]$CommandArguments)
  $previousPreference = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try { & $Flutter @CommandArguments; $nativeCode = $LASTEXITCODE }
  finally { $ErrorActionPreference = $previousPreference }
  if ($nativeCode -ne 0) { throw "Flutter falló con código $nativeCode." }
}
Push-Location $project
if (-not $ApiBase) {
  $ip = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -notmatch '^(127\.|169\.254\.)' -and $_.PrefixOrigin -ne 'WellKnown' -and $_.InterfaceAlias -notmatch 'vEthernet|WSL|Loopback' } |
    Select-Object -First 1 -ExpandProperty IPAddress
  $ApiBase = if ($ip) { "http://${ip}:3000/api/v1" } else { 'http://10.0.2.2:3000/api/v1' }
}
Write-Output "Servidor por defecto de la app: $ApiBase"
$serverUri = $null
if (-not [Uri]::TryCreate($ApiBase, [UriKind]::Absolute, [ref]$serverUri) -or $serverUri.Scheme -notin @('http','https') -or $serverUri.UserInfo -or $serverUri.Query -or $serverUri.Fragment) {
  throw 'ApiBase debe ser una URL HTTP o HTTPS sin credenciales, query ni fragmento.'
}
if ($serverUri.Scheme -eq 'http') {
  $address = $null
  $privateHost = $serverUri.DnsSafeHost -eq 'localhost'
  if ([Net.IPAddress]::TryParse($serverUri.DnsSafeHost, [ref]$address)) {
    $octets = $address.GetAddressBytes()
    $privateHost = [Net.IPAddress]::IsLoopback($address) -or ($octets.Length -eq 4 -and (
      $octets[0] -eq 10 -or ($octets[0] -eq 172 -and $octets[1] -ge 16 -and $octets[1] -le 31) -or
      ($octets[0] -eq 192 -and $octets[1] -eq 168)))
  }
  if (-not $privateHost) { throw 'HTTP solo se permite para localhost o una IP privada del plantel. Usa HTTPS para servidores públicos.' }
}
# Excepción de HTTP exclusivamente para el servidor elegido, sin abrir todos los dominios.
# El recurso release temporal no se versiona ni cambia el perfil de desarrollo.
$networkResource = Join-Path $project 'android/app/src/release/res/xml/network_security_config.xml'
if (Test-Path -LiteralPath $networkResource) { throw 'Ya existe un recurso de red release. Revísalo antes de compilar.' }
$define = "--dart-define=AXI_API_BASE=$ApiBase"
try {
  if (-not (Test-Path -LiteralPath 'android/key.properties')) {
    throw 'Falta la firma local. Ejecuta primero tool/Initialize-Signing.ps1.'
  }
  $domains = @('localhost','127.0.0.1','10.0.2.2')
  if ($serverUri.Scheme -eq 'http') { $domains += $serverUri.DnsSafeHost }
  $domainXml = ($domains | Select-Object -Unique | ForEach-Object { '    <domain includeSubdomains="false">' + [Security.SecurityElement]::Escape($_) + '</domain>' }) -join "`n"
  New-Item -ItemType Directory -Force -Path (Split-Path $networkResource -Parent) | Out-Null
  "<?xml version=`"1.0`" encoding=`"utf-8`"?>`n<network-security-config>`n  <base-config cleartextTrafficPermitted=`"false`" />`n  <domain-config cleartextTrafficPermitted=`"true`">`n$domainXml`n  </domain-config>`n</network-security-config>" | Set-Content -LiteralPath $networkResource -Encoding UTF8
  Invoke-Flutter -CommandArguments @('pub','get')
  if ($LASTEXITCODE -ne 0) { throw 'No se resolvieron las dependencias.' }
  Invoke-Flutter -CommandArguments @('build','apk','--release','--flavor','student','--target','lib/main_student.dart','--no-pub',$define)
  if ($LASTEXITCODE -ne 0) { throw 'No se compiló la versión alumno.' }
  New-Item -ItemType Directory -Force -Path 'dist','assets/distribution' | Out-Null
  Copy-Item -LiteralPath 'build/app/outputs/flutter-apk/app-student-release.apk' -Destination 'assets/distribution/axi-alumno.apk' -Force
  Copy-Item -LiteralPath 'build/app/outputs/flutter-apk/app-student-release.apk' -Destination 'dist/Axi-Alumno.apk' -Force
  Invoke-Flutter -CommandArguments @('build','apk','--release','--flavor','teacher','--target','lib/main.dart','--no-pub',$define)
  if ($LASTEXITCODE -ne 0) { throw 'No se compiló la versión docente.' }
  Copy-Item -LiteralPath 'build/app/outputs/flutter-apk/app-teacher-release.apk' -Destination 'dist/Axi-Docente.apk' -Force
  Get-FileHash -Algorithm SHA256 -LiteralPath 'dist/Axi-Alumno.apk','dist/Axi-Docente.apk' | ForEach-Object { "$($_.Hash.ToLower())  $([IO.Path]::GetFileName($_.Path))" } | Set-Content 'dist/SHA256SUMS.txt' -Encoding ASCII
  Write-Output 'APK firmados listos en Axi App/dist. La versión docente contiene el APK alumno.'
} finally {
  if (Test-Path -LiteralPath $networkResource) { Remove-Item -LiteralPath $networkResource }
  Pop-Location
}
