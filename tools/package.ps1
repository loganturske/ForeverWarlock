[CmdletBinding()]
param(
    [string]$OutputDirectory
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$addonRoot = Join-Path $projectRoot 'ForeverWarlock'
if (-not $OutputDirectory) {
    $OutputDirectory = Join-Path $projectRoot 'dist'
}
$destination = [System.IO.Path]::GetFullPath($OutputDirectory)
New-Item -ItemType Directory -Path $destination -Force | Out-Null

$tocPath = Join-Path $addonRoot 'ForeverWarlock.toc'
$toc = Get-Content -LiteralPath $tocPath -Raw
$versionMatch = [regex]::Match($toc, '(?m)^## Version: ([0-9]+\.[0-9]+\.[0-9]+)\s*$')
if (-not $versionMatch.Success) {
    throw 'The addon TOC must contain a semantic release version.'
}
$version = $versionMatch.Groups[1].Value
$files = @(Get-ChildItem -LiteralPath $addonRoot -File | Where-Object { $_.Extension -in '.lua', '.toc' })
$declaredFiles = @($toc -split '\r?\n' | Where-Object { $_ -match '^[^#\s].*\.lua$' })
foreach ($declared in $declaredFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $addonRoot $declared) -PathType Leaf)) {
        throw "Missing TOC entry: $declared"
    }
}
if ($declaredFiles.Count -ne @($files | Where-Object { $_.Extension -eq '.lua' }).Count) {
    throw 'Every runtime Lua file must be declared in the TOC.'
}

Add-Type -AssemblyName System.IO.Compression
$zipPath = Join-Path $destination "ForeverWarlock-$version.zip"
$stream = [System.IO.File]::Open($zipPath, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write)
$archive = [System.IO.Compression.ZipArchive]::new($stream, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    $packageFiles = @{}
    foreach ($file in $files) {
        $packageFiles[$file.Name] = $file.FullName
    }
    $packageFiles['LICENSE'] = Join-Path $projectRoot 'LICENSE'
    $packageFiles['README.md'] = Join-Path $projectRoot 'README.md'
    $packageFiles['docs/TESTING.md'] = Join-Path $projectRoot 'docs/TESTING.md'
    $packageFiles['docs/API_COMPATIBILITY.md'] = Join-Path $projectRoot 'docs/API_COMPATIBILITY.md'
    foreach ($name in ($packageFiles.Keys | Sort-Object)) {
        $entry = $archive.CreateEntry("ForeverWarlock/$name", [System.IO.Compression.CompressionLevel]::Optimal)
        $entry.LastWriteTime = [DateTimeOffset]::new(2026, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
        $source = [System.IO.File]::OpenRead($packageFiles[$name])
        $target = $entry.Open()
        try {
            $source.CopyTo($target)
        } finally {
            $target.Dispose()
            $source.Dispose()
        }
    }
} finally {
    $archive.Dispose()
    $stream.Dispose()
}
$hash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
$hashPath = "$zipPath.sha256"
[System.IO.File]::WriteAllText($hashPath, "$hash  $([System.IO.Path]::GetFileName($zipPath))`n")
Write-Output "Packaged $zipPath"
Write-Output "SHA256 $hash"
