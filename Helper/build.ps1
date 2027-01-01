# Build the standalone Windows companion separately from the addon archive.
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$out = Join-Path $repo 'release-local\helper'
$null = New-Item -ItemType Directory -Force -Path $out
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (!(Test-Path -LiteralPath $csc)) { $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe' }
$exe = Join-Path $out 'ZuberHelper.exe'
$icon = Join-Path $out 'Zuber.ico'
$mark = Join-Path $out 'Header.png'

# Package the existing project icon at the sizes used by Windows Explorer.
Add-Type -AssemblyName System.Drawing
$logo = [Drawing.Image]::FromFile((Join-Path $repo 'CurseForge\Zuber.png'))
$sizes = @(16,32,48,64,128,256)
$bytes = [Collections.Generic.List[byte[]]]::new()
try {
    foreach ($size in $sizes) {
        $img = [Drawing.Bitmap]::new($logo,$size,$size)
        $stream = [IO.MemoryStream]::new()
        try {
            $img.Save($stream,[Drawing.Imaging.ImageFormat]::Png)
            $bytes.Add($stream.ToArray())
        } finally { $img.Dispose(); $stream.Dispose() }
    }
} finally { $logo.Dispose() }
[IO.File]::WriteAllBytes($mark, $bytes[$sizes.IndexOf(128)])
$writer = [IO.BinaryWriter]::new([IO.File]::Create($icon))
try {
    $writer.Write([uint16]0)
    $writer.Write([uint16]1)
    $writer.Write([uint16]$sizes.Count)
    $offset = 6 + 16 * $sizes.Count
    for ($i=0; $i -lt $sizes.Count; $i++) {
        $writer.Write([byte]($sizes[$i] % 256))
        $writer.Write([byte]($sizes[$i] % 256))
        $writer.Write([uint16]0)
        $writer.Write([uint16]1)
        $writer.Write([uint16]32)
        $writer.Write([int]$bytes[$i].Length)
        $writer.Write([int]$offset)
        $offset += $bytes[$i].Length
    }
    foreach ($item in $bytes) { $writer.Write($item) }
} finally { $writer.Dispose() }
$src = @('Program','Dashboard','Reader','Feed','Sync') | ForEach-Object { Join-Path $PSScriptRoot "$_.cs" }
& $csc /nologo /codepage:65001 /target:winexe /optimize+ /warnaserror /r:System.Web.Extensions.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll "/win32icon:$icon" "/resource:$mark,Header.png" "/out:$exe" $src
if ($LASTEXITCODE -ne 0) { throw 'Helper build failed.' }
$zip = Join-Path $repo 'ZuberHelper-1.0.1-Windows.zip'
Compress-Archive -LiteralPath $exe,(Join-Path $PSScriptRoot 'README.md') -DestinationPath $zip -Force
Write-Output $exe
Get-FileHash -LiteralPath $zip -Algorithm SHA256
