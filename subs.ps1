# subs.ps1 - transcript (.final.txt) + CTC timing (.ctc.tsv) -> subtitles (.srt) + table (.subs.tsv)
# No installs: Windows PowerShell 5.1 only.
# usage: powershell -ExecutionPolicy Bypass -File subs.ps1 -Final <x.final.txt> -Ctc <x.ctc.tsv> [-Out <x.srt>] [-MaxChars 18] [-NoSpeaker]
param(
  [Parameter(Mandatory=$true)][string]$Final,
  [Parameter(Mandatory=$true)][string]$Ctc,
  [string]$Out = "",
  [int]$MaxChars = 18,
  [switch]$NoSpeaker
)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
if ($Out -eq "") { $Out = [IO.Path]::ChangeExtension(($Final -replace '\.final\.txt$', '.x'), '.srt') }

function Test-Letter([char]$c) { return [char]::IsLetterOrDigit($c) }

# 1) CTC characters with start time. One frame = 40 ms. A character starts where its id first appears
#    after a different id or a blank; its time is the onset column (already corrected for model delay).
$ctcChars = New-Object System.Collections.Generic.List[object]
$prevId = -1
foreach ($line in [IO.File]::ReadAllLines($Ctc, $utf8)) {
  if ($line.StartsWith('frame')) { continue }
  $f = $line.Split("`t")
  if ($f.Length -lt 5) { continue }
  $id = [int]$f[1]; $tok = $f[2]
  if ($tok -eq '<b>') { $prevId = -1; continue }
  if ($id -eq $prevId) { continue }
  $prevId = $id
  $t = [double]$f[4] * 0.04
  foreach ($ch in $tok.ToCharArray()) {
    if (Test-Letter $ch) { $ctcChars.Add([pscustomobject]@{ c = $ch; t = $t }) }
  }
}
if ($ctcChars.Count -eq 0) { throw "no characters in $Ctc" }

# 2) Units from the final transcript: paragraphs split by "||", lines by "|", speaker tags [..N] split a line.
$raw = ([IO.File]::ReadAllText($Final, $utf8)).Trim()
$cols = $raw.Split("`t")
$text = $cols[$cols.Length - 1]
$text = $text -replace '[\x00-\x08\x0b-\x1f]', ' '   # cut marks (0x03) etc.
$units = New-Object System.Collections.Generic.List[object]
$spk = ''; $pi = -1; $paraT = New-Object System.Collections.Generic.List[double]
foreach ($para in ($text -split '\|\|')) {
  if ($para.Trim() -eq '') { continue }
  $pi++
  $mm = [regex]::Match($para, '^\s*(\d{1,3}):(\d{2})\s')
  $paraT.Add($(if ($mm.Success) { [int]$mm.Groups[1].Value * 60 + [int]$mm.Groups[2].Value } else { -1 }))
  $p = $para -replace '^\s*\d{1,3}:\d{2}\s+', ''
  foreach ($ln in ($p -split '\|')) {
    $parts = [regex]::Split($ln, '(\[[^\[\]]{1,12}\d+\])')
    foreach ($part in $parts) {
      if ($part -match '^\[[^\[\]]{1,12}\d+\]$') { $spk = $part.Trim('[', ']'); continue }
      $s = ($part -replace '\s+', ' ').Trim()
      if ($s -eq '') { continue }
      # cut long text at spaces into pieces of <= MaxChars
      $words = $s.Split(' '); $cur = ''
      foreach ($w in $words) {
        if ($cur -ne '' -and ($cur.Length + 1 + $w.Length) -gt $MaxChars) { $units.Add([pscustomobject]@{ spk = $spk; text = $cur; p = $pi }); $cur = $w }
        elseif ($cur -eq '') { $cur = $w } else { $cur = "$cur $w" }
      }
      if ($cur -ne '') { $units.Add([pscustomobject]@{ spk = $spk; text = $cur; p = $pi }) }
    }
  }
}

# 3) Align transcript letters to CTC letters, one paragraph at a time (longest common subsequence).
#    A paragraph only looks at CTC letters between its own start time - 1 s and the next paragraph's start + 2 s.
foreach ($u in $units) { $u | Add-Member t0 (-1.0); $u | Add-Member t1 (-1.0); $u | Add-Member hit 0 }
for ($p = 0; $p -le $pi; $p++) {
  $lo = if ($paraT[$p] -ge 0) { $paraT[$p] - 1.0 } else { 0.0 }
  $hi = if ($p + 1 -le $pi -and $paraT[$p + 1] -ge 0) { $paraT[$p + 1] + 2.0 } else { 1e9 }
  $C = @($ctcChars | Where-Object { $_.t -ge $lo -and $_.t -lt $hi })
  $F = New-Object System.Collections.Generic.List[object]          # transcript letters: (char, unit)
  foreach ($u in $units) { if ($u.p -ne $p) { continue }; foreach ($ch in $u.text.ToCharArray()) { if (Test-Letter $ch) { $F.Add(@($ch, $u)) } } }
  $a = $F.Count; $b = $C.Count
  if ($a -eq 0 -or $b -eq 0) { continue }
  $D = New-Object 'int[,]' ($a + 1), ($b + 1)
  for ($i = $a - 1; $i -ge 0; $i--) { $fc = $F[$i][0]
    for ($j = $b - 1; $j -ge 0; $j--) {
      if ($fc -eq $C[$j].c) { $D[$i, $j] = $D[($i + 1), ($j + 1)] + 1 }
      else { $x = $D[($i + 1), $j]; $y = $D[$i, ($j + 1)]; $D[$i, $j] = if ($x -ge $y) { $x } else { $y } } } }
  $i = 0; $j = 0
  while ($i -lt $a -and $j -lt $b) {
    if ($F[$i][0] -eq $C[$j].c) { $u = $F[$i][1]; $t = $C[$j].t
      if ($u.hit -eq 0) { $u.t0 = $t }; $u.t1 = $t; $u.hit++; $i++; $j++ }
    elseif ($D[($i + 1), $j] -ge $D[$i, ($j + 1)]) { $i++ } else { $j++ }
  }
  # a unit with no matched letter inherits the paragraph time
  foreach ($u in $units) { if ($u.p -eq $p -and $u.hit -eq 0 -and $paraT[$p] -ge 0 -and $u.t0 -lt 0) { $u.t0 = [double]$paraT[$p]; $u.t1 = $u.t0 } }
}
# units with no matched letter: place them right after the previous unit
$last = 0.0
foreach ($u in $units) { if ($u.t0 -lt 0) { $u.t0 = $last; $u.t1 = $last } ; if ($u.t0 -lt $last) { $u.t0 = $last }; if ($u.t1 -lt $u.t0) { $u.t1 = $u.t0 }; $last = $u.t0 }

function Fmt([double]$s) { $ms = [int][Math]::Round($s * 1000); $h = [int][Math]::Floor($ms / 3600000); $m = [int][Math]::Floor(($ms % 3600000) / 60000); $sec = [int][Math]::Floor(($ms % 60000) / 1000); return ('{0:00}:{1:00}:{2:00},{3:000}' -f $h, $m, $sec, ($ms % 1000)) }

$srt = New-Object System.Text.StringBuilder; $tsv = New-Object System.Text.StringBuilder
[void]$tsv.AppendLine("start`tend`tspeaker`ttext`tmatched_letters")
for ($i = 0; $i -lt $units.Count; $i++) {
  $u = $units[$i]
  $n = ($u.text.ToCharArray() | Where-Object { Test-Letter $_ }).Count
  $t1 = $u.t1
  if ($t1 - $u.t0 -gt 0.5 * $n + 1.5) { $t1 = $u.t0 + 0.25 * $n }   # a stray far match: trust the start, not the end
  $end = $t1 + 0.6                                                    # last letter start + 0.6 s
  if ($end -lt $u.t0 + 0.3) { $end = $u.t0 + 0.3 }
  if ($i + 1 -lt $units.Count -and $end -gt $units[$i + 1].t0 -and $units[$i + 1].t0 -gt $u.t0) { $end = $units[$i + 1].t0 }
  $label = if ($NoSpeaker -or $u.spk -eq '') { $u.text } else { "[$($u.spk)] $($u.text)" }
  [void]$srt.AppendLine(($i + 1)); [void]$srt.AppendLine("$(Fmt $u.t0) --> $(Fmt $end)"); [void]$srt.AppendLine($label); [void]$srt.AppendLine('')
  [void]$tsv.AppendLine(('{0:0.00}' -f $u.t0) + "`t" + ('{0:0.00}' -f $end) + "`t$($u.spk)`t$($u.text)`t$($u.hit)")
}
[IO.File]::WriteAllText($Out, $srt.ToString(), $utf8)
$tsvPath = [IO.Path]::ChangeExtension($Out, '.subs.tsv')
[IO.File]::WriteAllText($tsvPath, $tsv.ToString(), $utf8)
$letters = ($units | ForEach-Object { ($_.text.ToCharArray() | Where-Object { Test-Letter $_ }).Count } | Measure-Object -Sum).Sum
$hits = ($units | Measure-Object -Property hit -Sum).Sum
Write-Output ("subtitles: {0}  ({1} cues, letters timed {2}/{3})" -f $Out, $units.Count, $hits, $letters)
Write-Output ("table    : {0}" -f $tsvPath)
