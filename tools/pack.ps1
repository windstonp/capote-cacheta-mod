# Empacota o mod para outro PC: dist/Cacheta-mod.zip, para extrair na pasta Win64 do jogo.
# Leva o UE4SS deste PC (dwmapi.dll, UE4SS.dll e o .ini), um mods.txt só com a Cacheta, o mod
# (Scripts e assets) e o Cacheta-LEIA-ME.txt (docs/LEIA-ME.txt). Uso: powershell -NoProfile -File tools/pack.ps1
# Com -Dev: dist/Cacheta-mod-dev.zip, com "CachetaDev : 1" no mods.txt (o PC que cria a sala recebe o log dos
# outros). Só a linha: a pasta do console de desenvolvimento (Mods/CachetaDev) não vai no pacote.
param([switch]$Dev)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$mod = Split-Path -Parent $PSScriptRoot                     # ...\Win64\ue4ss\Mods\Cacheta
$ue4ss = Split-Path -Parent (Split-Path -Parent $mod)       # ...\Win64\ue4ss
$win64 = Split-Path -Parent $ue4ss                          # ...\Win64
$dist = Join-Path $mod 'dist'
$zipPath = Join-Path $dist $(if ($Dev) { 'Cacheta-mod-dev.zip' } else { 'Cacheta-mod.zip' })

New-Item -ItemType Directory -Force $dist | Out-Null
if (Test-Path $zipPath) { Remove-Item -LiteralPath $zipPath -Force }

$zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    function Add-File([string]$path, [string]$entry) {
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $path, $entry) | Out-Null
    }
    Add-File (Join-Path $win64 'dwmapi.dll') 'dwmapi.dll'
    Add-File (Join-Path $ue4ss 'UE4SS.dll') 'ue4ss/UE4SS.dll'
    Add-File (Join-Path $ue4ss 'UE4SS-settings.ini') 'ue4ss/UE4SS-settings.ini'
    Add-File (Join-Path $ue4ss 'LICENSE') 'ue4ss/LICENSE'                          # a licença MIT do UE4SS, que vai junto

    $e = $zip.CreateEntry('ue4ss/Mods/mods.txt')
    $w = New-Object System.IO.StreamWriter($e.Open(), (New-Object System.Text.UTF8Encoding($false)))
    $w.Write("Cacheta : 1`r`n")
    if ($Dev) { $w.Write("CachetaDev : 1`r`n") }
    $w.Close()

    # As instruções para quem recebe o zip: com BOM e CRLF, para o Bloco de Notas mostrar os acentos.
    $readme = [System.IO.File]::ReadAllText((Join-Path $mod 'docs/LEIA-ME.txt'), [System.Text.Encoding]::UTF8)
    $e = $zip.CreateEntry('Cacheta-LEIA-ME.txt')
    $w = New-Object System.IO.StreamWriter($e.Open(), (New-Object System.Text.UTF8Encoding($true)))
    $w.Write(($readme -replace "`r?`n", "`r`n"))
    $w.Close()

    foreach ($dir in 'Scripts', 'assets') {
        $root = Join-Path $mod $dir
        Get-ChildItem -LiteralPath $root -Recurse -File | ForEach-Object {
            $rel = $_.FullName.Substring($mod.Length + 1).Replace('\', '/')
            Add-File $_.FullName ('ue4ss/Mods/Cacheta/' + $rel)
        }
    }
} finally {
    $zip.Dispose()
}
Write-Output "pacote: $zipPath"
