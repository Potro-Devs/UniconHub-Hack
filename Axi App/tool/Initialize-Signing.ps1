param([string]$JavaHome = 'C:\Program Files\Android\Android Studio\jbr')
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$properties = Join-Path $project 'android/key.properties'
if (Test-Path -LiteralPath $properties) { Write-Output 'Ya existe una firma; se conserva.'; exit 0 }
$directory = Join-Path $project 'android/keystore'
New-Item -ItemType Directory -Force -Path $directory | Out-Null
$env:AXI_SIGNING_PASSWORD = [Guid]::NewGuid().ToString('N')
try {
 $ErrorActionPreference = 'Continue'
 & (Join-Path $JavaHome 'bin/keytool.exe') -genkeypair -keystore (Join-Path $directory 'axi-release.jks') -alias axi -keyalg RSA -keysize 3072 -validity 10000 -storepass:env AXI_SIGNING_PASSWORD -keypass:env AXI_SIGNING_PASSWORD -dname 'CN=Axi Local, OU=School, O=PotroDevs, L=Mexico, ST=Mexico, C=MX'
 $ErrorActionPreference = 'Stop'
 if ($LASTEXITCODE -ne 0) { throw 'No se pudo crear la firma.' }
 @('storeFile=keystore/axi-release.jks',"storePassword=$env:AXI_SIGNING_PASSWORD",'keyAlias=axi',"keyPassword=$env:AXI_SIGNING_PASSWORD") | Set-Content -LiteralPath $properties -Encoding ASCII
 Write-Output 'Firma creada localmente. Respalda key.properties y keystore de forma privada para futuras actualizaciones.'
} finally { Remove-Item Env:AXI_SIGNING_PASSWORD }
