# Builds the catalog of downloadable characters: writes thumb.png into every
# character folder and index.json beside them. Run it after adding or
# changing a character, then publish the folder.
#
#   powershell -File tools\make-store-index.ps1
#
# A character folder that git ignores (.gitignore or .git\info\exclude) is
# left out of the catalog.
#
# The application reads index.json from the address in
# src\Chico.Characters.Store.pas (DefaultStoreIndex) or, for trying things
# out, from the [store] index= entry of %APPDATA%\Chico\settings.ini.
param(
  [string]$Root = (Join-Path $PSScriptRoot '..\assets\characters'),
  [int]$ThumbSize = 128
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$Root = (Resolve-Path $Root).Path
$utf8 = New-Object Text.UTF8Encoding $false

function Read-PetValue([string]$Text, [string]$Section, [string]$Key, [string]$Default) {
  $inside = $false
  foreach ($line in $Text -split "`r?`n") {
    $line = $line.Trim()
    if ($line -match '^\[(.+)\]$') { $inside = ($Matches[1] -eq $Section); continue }
    if ($inside -and $line -match "^$Key\s*=\s*(.*)$") { return $Matches[1].Trim() }
  }
  return $Default
}

function Get-Sha256([string]$File) {
  $sha = [Security.Cryptography.SHA256]::Create()
  try { return (($sha.ComputeHash([IO.File]::ReadAllBytes($File)) | ForEach-Object { $_.ToString('x2') }) -join '') }
  finally { $sha.Dispose() }
}

$characters = @()
foreach ($dir in Get-ChildItem $Root -Directory | Sort-Object Name) {
  $ini = Join-Path $dir.FullName 'pet.ini'
  $sheet = Join-Path $dir.FullName 'sheet.png'
  if (-not (Test-Path $ini) -or -not (Test-Path $sheet)) { Write-Host "skipped $($dir.Name): pet.ini or sheet.png missing"; continue }
  # A folder git ignores is kept on this computer only and is not offered to others.
  & git -C $Root check-ignore -q $dir.FullName 2>$null
  if ($LASTEXITCODE -eq 0) { Write-Host "skipped $($dir.Name): not part of the repository"; continue }
  if ($dir.Name -cnotmatch '^[a-z0-9_-]{1,40}$') { Write-Host "skipped $($dir.Name): folder name must be lower-case letters, digits, - or _"; continue }

  $text = [IO.File]::ReadAllText($ini, $utf8)
  $name = Read-PetValue $text 'pet' 'name' $dir.Name
  $category = Read-PetValue $text 'pet' 'category' ''
  $tags = Read-PetValue $text 'pet' 'tags' ''
  $description = Read-PetValue $text 'personality' 'description' ''
  $fw = [int](Read-PetValue $text 'pet' 'frameWidth' '0')
  $fh = [int](Read-PetValue $text 'pet' 'frameHeight' '0')
  $idleRow = [int]((Read-PetValue $text 'animations' 'idle' '0,1') -split ',')[0]
  if ($fw -lt 1 -or $fh -lt 1) { Write-Host "skipped $($dir.Name): frame size missing"; continue }

  # The small picture: the first idle frame, fitted into a square.
  $source = [Drawing.Bitmap]::FromFile($sheet)
  try {
    $thumb = New-Object Drawing.Bitmap $ThumbSize, $ThumbSize, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($thumb)
    $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $scale = [Math]::Min($ThumbSize / $fw, $ThumbSize / $fh)
    $w = [int]($fw * $scale); $h = [int]($fh * $scale)
    $dest = New-Object Drawing.Rectangle ([int](($ThumbSize - $w) / 2)), ($ThumbSize - $h), $w, $h
    $g.DrawImage($source, $dest, 0, ($idleRow * $fh), $fw, $fh, [Drawing.GraphicsUnit]::Pixel)
    $g.Dispose()
    $thumb.Save((Join-Path $dir.FullName 'thumb.png'), [Drawing.Imaging.ImageFormat]::Png)
    $thumb.Dispose()
  } finally { $source.Dispose() }

  $files = @(
    [ordered]@{ name = 'sheet.png'; path = "$($dir.Name)/sheet.png"; sha256 = (Get-Sha256 $sheet) },
    [ordered]@{ name = 'pet.ini'; path = "$($dir.Name)/pet.ini"; sha256 = (Get-Sha256 $ini) }
  )
  # The ready-made lines, when the character has them.
  foreach ($pack in 'lines.json', 'lines.en.json') {
    $lines = Join-Path $dir.FullName $pack
    if (Test-Path $lines) { $files += [ordered]@{ name = $pack; path = "$($dir.Name)/$pack"; sha256 = (Get-Sha256 $lines) } }
  }

  $characters += [ordered]@{
    id = $dir.Name
    name = $name
    category = $category
    tags = $tags
    name_en = (Read-PetValue $text 'pet' 'name\.en' '')
    category_en = (Read-PetValue $text 'pet' 'category\.en' '')
    tags_en = (Read-PetValue $text 'pet' 'tags\.en' '')
    description = $description
    thumbnail = "$($dir.Name)/thumb.png"
    files = $files
  }
  Write-Host "added $($dir.Name) ($name)"
}

$json = [ordered]@{ version = 1; characters = $characters } | ConvertTo-Json -Depth 6
[IO.File]::WriteAllText((Join-Path $Root 'index.json'), $json, $utf8)
Write-Host "wrote index.json with $($characters.Count) characters"
