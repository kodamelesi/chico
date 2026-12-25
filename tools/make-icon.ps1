# Makes res\Chico.ico, the application's icon, from the first idle frame of a
# character:
#   powershell -File tools\make-icon.ps1 [-Character cat]
# The icon holds the sizes Windows asks for, from 16 to 256 pixels.
# With -Png the largest one is stored compressed; the resource compiler the
# build uses (brcc32) cannot read that, so it is off unless asked for.
param([string]$Character = 'cat', [switch]$Png)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
$folder = Join-Path $root "assets\characters\$Character"
$ini = Get-Content (Join-Path $folder 'pet.ini') -Encoding UTF8
function Value($key, $default) {
  $line = $ini | Where-Object { $_ -match "^\s*$key\s*=" } | Select-Object -First 1
  if ($line) { ($line -split '=', 2)[1].Trim() } else { $default }
}
$cellW = [int](Value 'frameWidth' 96); $cellH = [int](Value 'frameHeight' 96)
$idleRow = [int]((Value 'idle' '0,4,3') -split ',')[0]
$sheet = New-Object Drawing.Bitmap (Join-Path $folder 'sheet.png')

# The part of the frame that is not see-through.
$left = $cellW; $top = $cellH; $right = -1; $bottom = -1
for ($y = 0; $y -lt $cellH; $y++) { for ($x = 0; $x -lt $cellW; $x++) {
  if ($sheet.GetPixel($x, $idleRow * $cellH + $y).A -gt 8) {
    if ($x -lt $left) { $left = $x }; if ($x -gt $right) { $right = $x }
    if ($y -lt $top) { $top = $y }; if ($y -gt $bottom) { $bottom = $y } } } }
if ($right -lt 0) { throw "the first idle frame of $Character is empty" }
$w = $right - $left + 1; $h = $bottom - $top + 1; $side = [Math]::Max($w, $h)

function Render($size) {
  $bmp = New-Object Drawing.Bitmap $size, $size, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [Drawing.Graphics]::FromImage($bmp)
  $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'; $g.CompositingQuality = 'HighQuality'
  # A thin margin, so the picture does not touch the edge.
  $room = $size * 0.94; $scale = $room / $side
  $dw = $w * $scale; $dh = $h * $scale
  $dest = New-Object Drawing.RectangleF (($size - $dw) / 2), (($size - $dh) / 2), $dw, $dh
  $src = New-Object Drawing.RectangleF $left, ($idleRow * $cellH + $top), $w, $h
  $g.DrawImage($sheet, $dest, $src, [Drawing.GraphicsUnit]::Pixel)
  $g.Dispose(); $bmp
}

# One entry per size, each a plain 32-bit bitmap.
$sizes = 16, 20, 24, 32, 40, 48, 64, 128, 256
$images = foreach ($size in $sizes) {
  $bmp = Render $size
  $ms = New-Object IO.MemoryStream
  if ($Png -and $size -eq 256) { $bmp.Save($ms, [Drawing.Imaging.ImageFormat]::Png) }
  else {
    $bw = New-Object IO.BinaryWriter $ms
    $maskRow = [int]([Math]::Ceiling($size / 32.0) * 4)
    $bw.Write([int]40); $bw.Write([int]$size); $bw.Write([int]($size * 2)); $bw.Write([int16]1); $bw.Write([int16]32)
    $bw.Write([int]0); $bw.Write([int]($size * $size * 4 + $maskRow * $size)); $bw.Write([int]0); $bw.Write([int]0); $bw.Write([int]0); $bw.Write([int]0)
    for ($y = $size - 1; $y -ge 0; $y--) { for ($x = 0; $x -lt $size; $x++) { $bw.Write([int]$bmp.GetPixel($x, $y).ToArgb()) } }
    $bw.Write((New-Object byte[] ($maskRow * $size)))
    $bw.Flush()
  }
  $bmp.Dispose()
  , $ms.ToArray()
}
$sheet.Dispose()

$target = Join-Path $root 'res\Chico.ico'
$out = New-Object IO.BinaryWriter ([IO.File]::Create($target))
$out.Write([int16]0); $out.Write([int16]1); $out.Write([int16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
  $out.Write([byte]($sizes[$i] % 256)); $out.Write([byte]($sizes[$i] % 256)); $out.Write([byte]0); $out.Write([byte]0)
  $out.Write([int16]1); $out.Write([int16]32); $out.Write([int]$images[$i].Length); $out.Write([int]$offset)
  $offset += $images[$i].Length
}
foreach ($image in $images) { $out.Write($image) }
$out.Close()
"${target}: $($sizes -join ', ') px from $Character"
