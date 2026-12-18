# Jalankan dari PowerShell di Windows. Lihat README untuk konfigurasi Savi.
[CmdletBinding(DefaultParameterSetName = 'Release')]
param(
    [Parameter(ParameterSetName = 'Check')][switch]$CheckOnly,
    [Parameter(ParameterSetName = 'Test')][switch]$TestBuild
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Invoke-Flutter {
    Write-Host "flutter $args"
    & flutter.bat @args
    if ($LASTEXITCODE -ne 0) { throw "Flutter gagal (kode $LASTEXITCODE)." }
}

function Read-ClientConfig([string]$Path) {
    try { return Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json }
    catch { throw "Periksa format JSON di $Path." }
}

function Test-PublicKey([string]$Key) {
    if ($Key -cmatch '^sb_publishable_[A-Za-z0-9_-]+$') { return $true }
    # Anon key lama adalah JWT. Jangan kemas service_role atau secret key.
    if ($Key -cnotmatch '^[\w-]+\.([\w-]+)\.[\w-]+$') { return $false }
    try {
        $payload = $Matches[1].Replace('-', '+').Replace('_', '/')
        $payload += '=' * ((4 - $payload.Length % 4) % 4)
        $json = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($payload))
        return ($json | ConvertFrom-Json).role -ceq 'anon'
    } catch { return $false }
}

function Assert-ClientConfig {
    $missing = @('env.json', 'android/app/google-services.json' | Where-Object {
        -not (Test-Path -LiteralPath $_ -PathType Leaf)
    })
    if ($missing.Count) {
        $message = "Berkas belum tersedia: $($missing -join ', ')."
        if (-not $TestBuild) { throw "$message Lihat README untuk setup." }
        Write-Warning $message
    }
    if (Test-Path -LiteralPath env.json) {
        $config = Read-ClientConfig env.json
        foreach ($name in $config.PSObject.Properties.Name) {
            if ($name -cnotin @('SUPABASE_URL', 'SUPABASE_ANON_KEY', 'AUTHOR_NIM')) {
                throw 'env.json hanya boleh memuat SUPABASE_URL, SUPABASE_ANON_KEY, dan AUTHOR_NIM.'
            }
        }
        if ($config.SUPABASE_URL -notmatch '^https://[a-z0-9.-]+/?$' -or
            -not (Test-PublicKey $config.SUPABASE_ANON_KEY)) {
            throw 'Isi env.json dengan URL HTTPS serta publishable key atau anon key Supabase.'
        }
        Write-Host 'Konfigurasi klien Supabase ditemukan.'
    }
    if (Test-Path -LiteralPath android/app/google-services.json) {
        $firebase = Read-ClientConfig android/app/google-services.json
        $client = $firebase.client | Where-Object {
            $_.client_info.android_client_info.package_name -ceq 'com.unpam.sipeh02.savi'
        }
        if (-not ($client -and $client.client_info.mobilesdk_app_id -and
            $client.api_key.current_key -and $firebase.project_info.project_id -and
            $firebase.project_info.project_number)) {
            throw 'Unduh google-services.json untuk paket Android com.unpam.sipeh02.savi.'
        }
        Write-Host 'Paket Android Firebase cocok.'
    }
}

function Get-CertificateHash([string[]]$Lines) {
    $info = $Lines -join [Environment]::NewLine
    if ($info -match 'CN=Android Debug' -or $info -notmatch 'SHA256:\s*([0-9a-f:]{95})') {
        throw 'Sertifikat release tidak valid atau masih memakai Android Debug.'
    }
    return $Matches[1].Replace(':', '')
}

function Get-ReleaseHash {
    try { $keys = Get-Content -Raw android/key.properties | ConvertFrom-StringData }
    catch { throw 'Periksa android/key.properties untuk signing release.' }
    foreach ($field in 'storeFile', 'storePassword', 'keyAlias', 'keyPassword') {
        if (-not $keys[$field]) { throw "Isi $field di android/key.properties." }
    }
    $store = [IO.Path]::Combine($PSScriptRoot, 'android', 'app', $keys.storeFile)
    if (-not (Test-Path -LiteralPath $store -PathType Leaf)) { throw 'Keystore release tidak ditemukan.' }
    $oldPassword = $env:SAVI_STORE_PASS
    try {
        $env:SAVI_STORE_PASS = $keys.storePassword
        $cert = & $keytool '-J-Duser.language=en' -list -v -keystore $store -alias $keys.keyAlias -storepass:env SAVI_STORE_PASS
        if ($LASTEXITCODE -ne 0) { throw 'Periksa keystore, alias, dan kata sandi signing.' }
        return Get-CertificateHash $cert
    } finally { $env:SAVI_STORE_PASS = $oldPassword }
}

Push-Location -LiteralPath $PSScriptRoot
try {
    $null = Get-Command flutter.bat
    $keytool = Join-Path $env:JAVA_HOME 'bin/keytool.exe'
    $jarsigner = Join-Path $env:JAVA_HOME 'bin/jarsigner.exe'
    $apksigner = Join-Path $env:ANDROID_HOME 'build-tools/36.0.0/apksigner.bat'
    foreach ($path in $keytool, $jarsigner, $apksigner) {
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Alat belum tersedia: $path" }
    }
    $hash = Get-ReleaseHash
    Write-Host "Sertifikat release SHA-256: $hash"
    Assert-ClientConfig
    if ($CheckOnly) { Write-Host 'Pemeriksaan lokal lulus.'; return }

    $options = @('--release', '--no-pub', '--obfuscate')
    if (Test-Path -LiteralPath env.json) { $options += '--dart-define-from-file=env.json' }
    $mode = 'release'
    if ($TestBuild) {
        $mode = 'uji'
        Write-Warning 'Hasil hanya untuk uji build lokal. Jangan didistribusikan.'
    }
    if ((Get-Content -Raw pubspec.yaml) -notmatch '(?m)^version:\s*(\d+\.\d+\.\d+\+\d+)\s*$') {
        throw 'Periksa version di pubspec.yaml, misalnya 1.0.0+1.'
    }
    $name = "Savi-$mode-v$($Matches[1])"
    $run = "$name-$(Get-Date -Format yyyyMMdd-HHmmss)"
    $output = "build/$mode/$run"
    $symbols = "build/symbols/$run"

    Invoke-Flutter pub get --enforce-lockfile
    Invoke-Flutter analyze --no-pub
    Invoke-Flutter test --no-pub --reporter expanded
    Invoke-Flutter build apk @options "--split-debug-info=$symbols/apk"
    Invoke-Flutter build appbundle @options "--split-debug-info=$symbols/aab"

    $apk = 'build/app/outputs/flutter-apk/app-release.apk'
    $aab = 'build/app/outputs/bundle/release/app-release.aab'
    $apkInfo = & $apksigner verify --print-certs $apk
    if ($LASTEXITCODE -ne 0 -or ($apkInfo -join ' ') -notmatch 'certificate SHA-256 digest: ([a-f0-9]{64})' -or
        $Matches[1] -ne $hash) { throw 'Tanda tangan APK gagal diverifikasi.' }
    $verification = & $jarsigner '-J-Duser.language=en' -verify $aab
    if ($LASTEXITCODE -ne 0 -or $verification -notcontains 'jar verified.') {
        throw 'Tanda tangan AAB gagal diverifikasi.'
    }
    $aabInfo = & $keytool '-J-Duser.language=en' -printcert -jarfile $aab
    if ($LASTEXITCODE -ne 0 -or (Get-CertificateHash $aabInfo) -ne $hash) {
        throw 'Sertifikat AAB berbeda dari keystore release.'
    }
    $null = New-Item -ItemType Directory -Path $output
    Copy-Item -LiteralPath $apk -Destination "$output/$name.apk"
    Copy-Item -LiteralPath $aab -Destination "$output/$name.aab"
    Get-FileHash -Path "$output/*" -Algorithm SHA256 | ForEach-Object {
        "$($_.Hash.ToLowerInvariant())  $(Split-Path $_.Path -Leaf)"
    } | Set-Content -Encoding Ascii -Path "$output/SHA256SUMS.txt"
    Write-Host "APK dan AAB terverifikasi: $output"
    Write-Host "Simpan simbol debug secara privat: $symbols"
} finally { Pop-Location }
