# Writes the texts in character-texts.json into each character's pet.ini:
# name, category and tags under [pet], and the [lines], [reminders] and
# [personality] sections. Fields an entry leaves out are left as they are.
#
# With -Language en the texts come from character-texts.en.json and go into
# the English entries: name.en, category.en, tags.en, [lines.en] and
# [reminders.en].
param(
  [string]$Characters = (Join-Path $PSScriptRoot '..\assets\characters'),
  [string]$Language = '',
  [string]$Texts = ''
)
$suffix = ''
if ($Language -and $Language -ne 'tr') { $suffix = ".$Language" }
if (-not $Texts) { $Texts = Join-Path $PSScriptRoot "character-texts$suffix.json" }
$ErrorActionPreference = 'Stop'
$utf8 = New-Object Text.UTF8Encoding $false

function Set-Key([Collections.Generic.List[string]]$lines, [string]$section, [string]$key, [string]$value, [string]$after) {
  $start = $lines.FindIndex([Predicate[string]] { param($l) $l.Trim() -eq "[$section]" })
  if ($start -lt 0) { throw "no [$section] section" }
  $end = $start + 1
  while ($end -lt $lines.Count -and -not $lines[$end].TrimStart().StartsWith('[')) { $end++ }
  $at = -1; $anchor = -1
  for ($i = $start + 1; $i -lt $end; $i++) {
    if ($lines[$i] -match "^\s*$([regex]::Escape($key))\s*=") { $at = $i }
    if ($after -and $lines[$i] -match "^\s*$([regex]::Escape($after))\s*=") { $anchor = $i }
  }
  if ($at -ge 0) { $lines[$at] = "$key=$value" }
  elseif ($anchor -ge 0) { $lines.Insert($anchor + 1, "$key=$value") }
  else { $lines.Insert($start + 1, "$key=$value") }
}

function Set-Section([Collections.Generic.List[string]]$lines, [string]$section, [string[]]$body) {
  $start = $lines.FindIndex([Predicate[string]] { param($l) $l.Trim() -eq "[$section]" })
  if ($start -ge 0) {
    $end = $start + 1
    while ($end -lt $lines.Count -and -not $lines[$end].TrimStart().StartsWith('[')) { $end++ }
    $lines.RemoveRange($start, $end - $start)
  } else {
    while ($lines.Count -gt 0 -and $lines[$lines.Count - 1].Trim() -eq '') { $lines.RemoveAt($lines.Count - 1) }
    $lines.Add('')
    $start = $lines.Count
  }
  $block = @("[$section]") + $body + @('')
  $lines.InsertRange($start, [string[]]$block)
}

$data = [IO.File]::ReadAllText($Texts, $utf8) | ConvertFrom-Json
$done = 0
foreach ($entry in $data.PSObject.Properties) {
  $ini = Join-Path $Characters "$($entry.Name)\pet.ini"
  if (-not (Test-Path $ini)) { Write-Warning "no pet.ini for $($entry.Name)"; continue }
  $t = $entry.Value
  $bytes = [IO.File]::ReadAllBytes($ini)
  $bom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
  $text = [IO.File]::ReadAllText($ini, $utf8)
  $lines = New-Object 'Collections.Generic.List[string]'
  $lines.AddRange([string[]]($text -split "\r?\n"))

  if ($suffix) {
    # Kept together under the entries they translate.
    if ($t.tags) { Set-Key $lines 'pet' "tags$suffix" $t.tags 'tags' }
    if ($t.category) { Set-Key $lines 'pet' "category$suffix" $t.category 'category' }
    if ($t.name) { Set-Key $lines 'pet' "name$suffix" $t.name 'name' }
    $t.PSObject.Properties.Remove('tags'); $t.PSObject.Properties.Remove('personality')
  } else {
  if ($t.name) { Set-Key $lines 'pet' 'name' $t.name '' }
  if ($t.category) { Set-Key $lines 'pet' 'category' $t.category 'name' }
  }
  if ($t.tags) {
    $anchor = 'name'
    if ($lines | Where-Object { $_ -match '^\s*category\s*=' }) { $anchor = 'category' }
    Set-Key $lines 'pet' 'tags' $t.tags $anchor
  }
  if ($t.lines) {
    $n = 0
    Set-Section $lines "lines$suffix" ([string[]]($t.lines | ForEach-Object { $n++; "$n=$_" }))
  }
  if ($t.clock) { Set-Section $lines "reminders$suffix" @("clock=$($t.clock)", "break=$($t.break)", "water=$($t.water)") }
  if ($t.personality) { Set-Section $lines 'personality' @("description=$($t.personality)") }

  while ($lines.Count -gt 0 -and $lines[$lines.Count - 1].Trim() -eq '') { $lines.RemoveAt($lines.Count - 1) }
  [IO.File]::WriteAllText($ini, ($lines -join "`r`n") + "`r`n", (New-Object Text.UTF8Encoding $bom))
  $done++
}
"updated $done pet.ini files"
