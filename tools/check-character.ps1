# Checks characters before they are sent in or published: the folder, pet.ini,
# the sprite sheet and the line packs. Reads only; changes nothing.
#
#   powershell -File tools\check-character.ps1 my_character
#   powershell -File tools\check-character.ps1 -All
#
# A name is looked up under assets\characters; a path to a folder works too.
# ERROR: the application or the catalog would refuse it, or it would look or
# sound broken. warning: allowed, but probably not what was meant.
# The exit code is 1 when there is at least one error.
param(
  [Parameter(ValueFromRemainingArguments = $true)][string[]]$Character,
  [switch]$All
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Join-Path (Split-Path $PSScriptRoot) 'assets\characters'
$strict = New-Object Text.UTF8Encoding $false, $true
$invariant = [Globalization.CultureInfo]::InvariantCulture

# The limits of src\Chico.Characters.Store.pas and src\Chico.AI.LineGenerator.pas.
$maxSheetBytes = 8MB
$maxIniBytes = 64KB
$maxLinesBytes = 256KB
$maxLineLength = 90
$lineTags = 'any', 'morning', 'afternoon', 'evening', 'night', 'weekend', 'longwork', 'break', 'water'
$published = 'pet.ini', 'sheet.png', 'thumb.png', 'lines.json', 'lines.en.json'
$localOnly = 'sheet1.png', 'sheet.96.png' # ignored by git

if (-not ('FrameScan' -as [type])) {
  Add-Type -TypeDefinition @'
public static class FrameScan
{
    // Left, top, right, bottom (exclusive) and count of the visible pixels
    // of one frame. Alpha below 40 counts as empty, as in the importer.
    public static int[] Measure(int[] px, int sheetWidth, int x0, int y0, int w, int h)
    {
        int l = w, t = h, r = 0, b = 0, n = 0;
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                if (((px[(y0 + y) * sheetWidth + x0 + x] >> 24) & 255) < 40) continue;
                n++;
                if (x < l) l = x; if (x + 1 > r) r = x + 1;
                if (y < t) t = y; if (y + 1 > b) b = y + 1;
            }
        return new[] { l, t, r, b, n };
    }
}
'@
}

function Add-Problem([string]$Text) { $script:problems += $Text }
function Add-Warning([string]$Text) { $script:warnings += $Text }

# section -> key -> value, both without regard to case, as the application reads it.
function Read-Ini([string]$Text) {
  $ini = @{}; $section = $null
  foreach ($line in $Text -split "`r?`n") {
    $line = $line.Trim()
    if ($line -eq '' -or $line.StartsWith(';')) { continue }
    if ($line -match '^\[(.+)\]$') {
      $section = $Matches[1]
      if ($ini.ContainsKey($section)) { Add-Problem "pet.ini: section [$section] is there twice" } else { $ini[$section] = @{} }
      continue
    }
    $cut = $line.IndexOf('=')
    if ($cut -lt 1 -or $null -eq $section) { Add-Problem "pet.ini: cannot make sense of the line '$line'"; continue }
    $key = $line.Substring(0, $cut).Trim()
    if ($ini[$section].ContainsKey($key)) { Add-Problem "pet.ini: $key is there twice in [$section]; only the first is used" }
    else { $ini[$section][$key] = $line.Substring($cut + 1).Trim() }
  }
  return $ini
}

function Get-Value($Ini, [string]$Section, [string]$Key, [string]$Default = '') {
  if ($Ini.ContainsKey($Section) -and $Ini[$Section].ContainsKey($Key)) { return $Ini[$Section][$Key] }
  return $Default
}

function ConvertTo-Whole([string]$Text, [string]$What) {
  $number = 0
  if ([int]::TryParse($Text, [Globalization.NumberStyles]::AllowLeadingSign, $invariant, [ref]$number)) { return $number }
  Add-Problem "pet.ini: $What must be a whole number, not '$Text' (notes go on a line of their own)"
  return $null
}

function ConvertTo-Number([string]$Text, [string]$What) {
  $number = 0.0
  if ([double]::TryParse($Text, [Globalization.NumberStyles]::Float, $invariant, [ref]$number)) { return $number }
  Add-Problem "pet.ini: $What must be a number with a dot, like 0.325, not '$Text' (notes go on a line of their own)"
  return $null
}

function Test-Line([string]$Text, [string]$Where) {
  if ($Text.Length -gt $maxLineLength) { Add-Problem "$Where is $($Text.Length) characters long; the bubble takes $maxLineLength" }
  if ($Text.StartsWith('{name}')) { Add-Problem "$Where starts with {name}, which may be empty; put it later in the line" }
  foreach ($found in [regex]::Matches($Text, '\{[^}]*\}?')) {
    if ($found.Value -cnotin '{name}', '{pet}', '{time}', '{minutes}') { Add-Problem "$Where has an unknown placeholder $($found.Value)" }
  }
  if ($Text -match '[\uD800-\uDFFF\u2600-\u27BF]') { Add-Warning "$Where has an emoji or symbol the bubble may not draw" }
}

function Test-Sheet([string]$File, [int]$FrameWidth, [int]$FrameHeight, $FootOffset, $Animations) {
  try { $source = [Drawing.Image]::FromFile($File) }
  catch { Add-Problem 'sheet.png cannot be read as a picture'; return }
  try {
    if ($source.RawFormat.Guid -ne [Drawing.Imaging.ImageFormat]::Png.Guid) { Add-Problem 'sheet.png is not a PNG file' }
    $width = $source.Width; $height = $source.Height
    if ($width % $FrameWidth -ne 0 -or $height % $FrameHeight -ne 0) {
      Add-Problem "sheet.png is $width x $height, which does not divide into frames of $FrameWidth x $FrameHeight"
      return
    }
    if ($width -gt 4096 -or $height -gt 4096) { Add-Warning "sheet.png is $width x $height; frames of about 320 pixels are plenty" }
    $bounds = New-Object Drawing.Rectangle 0, 0, $width, $height
    $data = $source.LockBits($bounds, [Drawing.Imaging.ImageLockMode]::ReadOnly, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $pixels = New-Object 'int[]' ($width * $height)
    [Runtime.InteropServices.Marshal]::Copy($data.Scan0, $pixels, 0, $pixels.Length)
    $source.UnlockBits($data)
  } finally { $source.Dispose() }

  $columns = $width / $FrameWidth; $rows = $height / $FrameHeight
  foreach ($name in $Animations.Keys) {
    $row = $Animations[$name].Row; $frames = $Animations[$name].Frames
    $edge = $false; $foot = $false # each said once per animation
    if ($row -ge $rows) { Add-Problem "$name uses row $row, but sheet.png has rows 0 to $($rows - 1)"; continue }
    if ($frames -gt $columns) { Add-Problem "$name has $frames frames, but a row of sheet.png holds $columns"; continue }
    for ($i = 0; $i -lt $frames; $i++) {
      $where = "$name, frame $($i + 1)"
      $left, $top, $right, $bottom, $count = [FrameScan]::Measure($pixels, $width, $i * $FrameWidth, $row * $FrameHeight, $FrameWidth, $FrameHeight)
      if ($count -eq 0) { Add-Problem "$where is empty"; continue }
      if ($count -gt 0.95 * $FrameWidth * $FrameHeight) { Add-Problem "$where is filled to the edges; the background must be transparent"; continue }
      if (-not $edge -and ($left -eq 0 -or $top -eq 0 -or $right -eq $FrameWidth)) { $edge = $true; Add-Warning "$where touches the edge of its frame and may be cut off" }
      if (-not $foot -and $name -in 'idle', 'walk', 'sit', 'sleep' -and $null -ne $FootOffset) {
        $below = $FrameHeight - $bottom
        if ([Math]::Abs($below - $FootOffset) -gt [Math]::Max(3, 0.02 * $FrameHeight)) {
          $foot = $true
          Add-Warning "$where has $below empty rows under the feet, footOffset says $FootOffset; it will float or sink"
        }
      }
    }
  }
}

function Test-LinePack([string]$File) {
  $name = Split-Path $File -Leaf
  if ((Get-Item -LiteralPath $File).Length -gt $maxLinesBytes) { Add-Problem "$name is larger than $($maxLinesBytes / 1KB) KB"; return }
  try { $pack = $strict.GetString([IO.File]::ReadAllBytes($File)).TrimStart([char]0xFEFF) | ConvertFrom-Json }
  catch { Add-Problem "$name is not valid JSON in UTF-8"; return }
  if ($pack -isnot [array] -and $pack.PSObject.Properties['lines']) { $pack = $pack.lines }
  $lines = @($pack)
  $number = 0; $seen = @{}
  foreach ($line in $lines) {
    $number++
    $text = "$($line.text)".Trim()
    if ("$($line.tag)" -cnotin $lineTags) { Add-Problem "$name, line ${number}: unknown tag '$($line.tag)' (use $($lineTags -join ', '))" }
    if ($text -eq '') { Add-Problem "$name, line ${number}: no text"; continue }
    Test-Line $text "$name, line $number"
    if ($seen.ContainsKey($text)) { Add-Warning "$name, line $number says the same as line $($seen[$text])" } else { $seen[$text] = $number }
  }
}

function Test-Character([string]$Folder, $Others) {
  $id = Split-Path $Folder -Leaf
  if ($id -cnotmatch '^[a-z0-9_-]{1,40}$') { Add-Problem "the folder name '$id' may only have lower-case English letters, digits, - and _ (40 at most)" }
  foreach ($item in Get-ChildItem -LiteralPath $Folder -Force) {
    if ($item.PSIsContainer -or $item.Name -cnotin ($published + $localOnly)) { Add-Problem "$($item.Name) does not belong in the folder" }
  }

  foreach ($pack in 'lines.json', 'lines.en.json') {
    $file = Join-Path $Folder $pack
    if (Test-Path -LiteralPath $file) { Test-LinePack $file }
  }

  $sheet = Join-Path $Folder 'sheet.png'
  $hasSheet = Test-Path -LiteralPath $sheet
  if (-not $hasSheet) {
    if (Test-Path -LiteralPath (Join-Path $Folder 'sheet1.png')) { Add-Problem 'sheet.png is missing; make it from sheet1.png with tools\pack-sheets.ps1' }
    else { Add-Problem 'sheet.png is missing' }
  }
  elseif ((Get-Item -LiteralPath $sheet).Length -gt $maxSheetBytes) { Add-Problem "sheet.png is larger than $($maxSheetBytes / 1MB) MB" }

  $file = Join-Path $Folder 'pet.ini'
  if (-not (Test-Path -LiteralPath $file)) { Add-Problem 'pet.ini is missing; start from templates\character\pet.ini'; return }
  if ((Get-Item -LiteralPath $file).Length -gt $maxIniBytes) { Add-Problem "pet.ini is larger than $($maxIniBytes / 1KB) KB"; return }
  try { $text = $strict.GetString([IO.File]::ReadAllBytes($file)).TrimStart([char]0xFEFF) }
  catch { Add-Problem 'pet.ini is not saved as UTF-8'; return }
  $ini = Read-Ini $text
  foreach ($section in $ini.Keys) {
    foreach ($key in $ini[$section].Keys) {
      if ($ini[$section][$key] -cmatch '\bTODO\b') { Add-Problem "pet.ini: $key in [$section] is still the template's TODO" }
    }
  }

  # Who it is.
  if ((Get-Value $ini 'pet' 'name') -eq '') { Add-Problem 'pet.ini: name is missing' }
  foreach ($key in 'name.en', 'category', 'category.en', 'tags', 'tags.en') {
    if ((Get-Value $ini 'pet' $key) -eq '') { Add-Warning "pet.ini: $key is missing" }
  }
  if ((Get-Value $ini 'personality' 'description') -eq '') { Add-Warning 'pet.ini: description in [personality] is missing' }
  $category = Get-Value $ini 'pet' 'category'; $english = Get-Value $ini 'pet' 'category.en'
  $pairs = @{}
  foreach ($other in $Others) {
    if ($other.Id -eq $id) { continue }
    if ($other.Category) { $pairs[$other.Category] = $other.CategoryEn }
    foreach ($key in 'name', 'name.en') {
      $mine = Get-Value $ini 'pet' $key
      if ($mine -ne '' -and $mine -eq $other[$key]) { Add-Warning "pet.ini: $($other.Id) already has the $key '$mine'" }
    }
  }
  if ($category -ne '' -and $pairs.Count -gt 0) {
    if (-not $pairs.ContainsKey($category)) { Add-Warning "pet.ini: '$category' would be a new category; there are $(($pairs.Keys | Sort-Object) -join ', ')" }
    elseif ($english -ne '' -and $pairs[$category] -and $english -cne $pairs[$category]) { Add-Problem "pet.ini: category.en of '$category' is '$($pairs[$category])', not '$english'" }
  }

  # What it looks like and how it moves.
  if ((Get-Value $ini 'pet' 'sheet' 'sheet.png') -cne 'sheet.png') { Add-Problem 'pet.ini: sheet must be sheet.png' }
  if ((Get-Value $ini 'pet' 'facing' 'right') -notin 'left', 'right') { Add-Problem 'pet.ini: facing must be left or right' }
  if ((Get-Value $ini 'pet' 'pixelArt' '0') -notin '0', '1') { Add-Problem 'pet.ini: pixelArt must be 0 or 1' }
  $frameWidth = ConvertTo-Whole (Get-Value $ini 'pet' 'frameWidth') 'frameWidth'
  $frameHeight = ConvertTo-Whole (Get-Value $ini 'pet' 'frameHeight') 'frameHeight'
  $footOffset = ConvertTo-Whole (Get-Value $ini 'pet' 'footOffset' '0') 'footOffset'
  $scale = ConvertTo-Number (Get-Value $ini 'pet' 'scale' '1') 'scale'
  $speed = ConvertTo-Number (Get-Value $ini 'pet' 'walkSpeed' '60') 'walkSpeed'
  if ($null -ne $scale -and $scale -le 0) { Add-Problem 'pet.ini: scale must be more than 0' }
  if ($null -ne $speed) {
    if ($speed -le 0) { Add-Problem 'pet.ini: walkSpeed must be more than 0' }
    elseif ($speed -lt 20 -or $speed -gt 200) { Add-Warning "pet.ini: walkSpeed is $speed; most characters walk at 70" }
  }
  $sized = $true
  foreach ($size in $frameWidth, $frameHeight) {
    if ($null -eq $size) { $sized = $false } elseif ($size -lt 1) { Add-Problem 'pet.ini: frameWidth and frameHeight must be more than 0'; $sized = $false }
  }
  if ($sized -and $scale -gt 0) {
    $shown = $frameHeight * $scale
    if ($shown -lt 64 -or $shown -gt 160) { Add-Warning ("a frame is {0:0} pixels high on screen (frameHeight x scale); the others are about 90 to 104" -f $shown) }
    if ($scale -gt 0.7 -and (Get-Value $ini 'pet' 'pixelArt' '0') -ne '1') { Add-Warning 'the drawings are not much larger than on screen and will be blurred at 200%; draw larger and lower scale' }
  }

  $animations = [ordered]@{}
  foreach ($name in 'idle', 'walk', 'sit', 'sleep', 'drag', 'fall') {
    $value = Get-Value $ini 'animations' $name
    if ($value -eq '') {
      if ($name -in 'idle', 'walk') { Add-Problem "pet.ini: $name is missing in [animations]" }
      else { Add-Warning "pet.ini: $name is missing in [animations]; idle is shown instead" }
      continue
    }
    $parts = $value -split ','
    if ($parts.Count -ne 3) { Add-Problem "pet.ini: $name must be row,frames,frames per second, like 0,4,3"; continue }
    $row = ConvertTo-Whole $parts[0].Trim() "the row of $name"
    $frames = ConvertTo-Whole $parts[1].Trim() "the number of frames of $name"
    $fps = ConvertTo-Number $parts[2].Trim() "the speed of $name"
    if ($null -eq $row -or $null -eq $frames -or $null -eq $fps) { continue }
    if ($row -lt 0 -or $frames -lt 1) { Add-Problem "pet.ini: $name needs a row from 0 up and at least one frame"; continue }
    if ($fps -le 0 -and $frames -gt 1) { Add-Problem "pet.ini: $name does not move; its speed must be more than 0" }
    $animations[$name] = @{ Row = $row; Frames = $frames }
  }
  if ($sized -and $hasSheet) { Test-Sheet $sheet $frameWidth $frameHeight $footOffset $animations }

  # What it says.
  foreach ($section in 'lines', 'lines.en') {
    $count = 0
    if ($ini.ContainsKey($section)) {
      foreach ($key in $ini[$section].Keys) {
        if ($ini[$section][$key] -eq '') { continue }
        $count++
        Test-Line $ini[$section][$key] "pet.ini: line $key in [$section]"
      }
    }
    if ($count -lt 6) { Add-Warning "pet.ini: [$section] has $count lines; six are usual" }
  }
  foreach ($section in 'reminders', 'reminders.en') {
    foreach ($pair in @('clock', '{time}'), @('break', '{minutes}'), @('water', '')) {
      $value = Get-Value $ini $section $pair[0]
      if ($value -eq '') { Add-Warning "pet.ini: $($pair[0]) is missing in [$section]"; continue }
      Test-Line $value "pet.ini: $($pair[0]) in [$section]"
      if ($pair[1] -and -not $value.Contains($pair[1])) { Add-Warning "pet.ini: $($pair[0]) in [$section] does not mention $($pair[1])" }
    }
  }
}

$folders = @()
if ($All) { $folders += Get-ChildItem -LiteralPath $root -Directory | ForEach-Object { $_.FullName } }
foreach ($name in $Character) {
  $folder = Join-Path $root $name
  if ($name -match '[\\/:]' -or -not (Test-Path -LiteralPath $folder -PathType Container)) { $folder = $name }
  if (-not (Test-Path -LiteralPath $folder -PathType Container)) { Write-Host "There is no character folder '$name'."; exit 1 }
  $folders += (Resolve-Path -LiteralPath $folder).ProviderPath.TrimEnd('\')
}
if ($folders.Count -eq 0) { Write-Host 'Usage: powershell -File tools\check-character.ps1 <character> [...] | -All'; exit 1 }

# The names and categories in use, to compare with.
$problems = @(); $warnings = @()
$others = foreach ($dir in Get-ChildItem -LiteralPath $root -Directory) {
  $file = Join-Path $dir.FullName 'pet.ini'
  if (Test-Path -LiteralPath $file) {
    $ini = Read-Ini ([IO.File]::ReadAllText($file))
    @{ Id = $dir.Name; Category = (Get-Value $ini 'pet' 'category'); CategoryEn = (Get-Value $ini 'pet' 'category.en')
      'name' = (Get-Value $ini 'pet' 'name'); 'name.en' = (Get-Value $ini 'pet' 'name.en') }
  }
}

$failed = 0
foreach ($folder in $folders) {
  $problems = @(); $warnings = @()
  Test-Character $folder $others
  $result = 'ok'
  if ($problems.Count) { $failed++; $result = "$($problems.Count) error(s)" }
  if ($warnings.Count) { $result += ", $($warnings.Count) warning(s)" }
  Write-Host "$(Split-Path $folder -Leaf): $result"
  foreach ($text in $problems) { Write-Host "  ERROR    $text" }
  foreach ($text in $warnings) { Write-Host "  warning  $text" }
}
if ($failed) { Write-Host "$failed of $($folders.Count) cannot be accepted yet."; exit 1 }
Write-Host "$($folders.Count) checked, no errors."
exit 0
