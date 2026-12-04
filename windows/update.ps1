# SURE Walk Texts for Windows: updates from GitHub Releases (leeisaac991/surewalk-texts-windows).
#   update.ps1          check, and if there's a newer release: download it, check its SHA-256, install it in place
#   update.ps1 -Check   used at start: quietly check; if newer, ask in a popup (no answer in 30 s = not now)
#   update.ps1 -Check -Yes   the dashboard's "Update now": the same, without asking (the dashboard already asked)
# Only published releases are offered, never work in progress. Settings and the message log are never touched.
param([switch]$Check, [switch]$Yes)
$ErrorActionPreference = 'Stop'
# No progress bars: the dashboard starts this with no console window, and Windows PowerShell's progress bar throws
# without one ("The handle is invalid"), so Update now quietly did nothing (2026-12-03). Downloads are faster too.
$ProgressPreference = 'SilentlyContinue'
# What happened goes to update.log; for the dashboard's Update now (-Yes) also update-status.json, which the
# dashboard shows (before: a failure looked like nothing happened).
$Data = Join-Path $env:LOCALAPPDATA 'surewalk-texts'
$null = New-Item -ItemType Directory -Force -Path $Data -ErrorAction SilentlyContinue
function Say([string]$m) { $m; try { Add-Content -LiteralPath (Join-Path $Data 'update.log') -Value ((Get-Date -Format 's') + '  ' + $m) -Encoding UTF8 } catch {} }
function Done([bool]$ok, [string]$m, [int]$code) {
  Say $m
  if ($Yes) { try { [IO.File]::WriteAllText((Join-Path $Data 'update-status.json'), (ConvertTo-Json -Compress @{ at = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds(); ok = $ok; msg = $m })) } catch {} }
  exit $code
}
trap { Done $false ('The update failed: ' + $_.Exception.Message + ' - nothing was changed unless it says otherwise above.') 1 }
$Repo = 'leeisaac991/surewalk-texts-windows'
$Asset = 'SURE-Walk-Texts-Windows.zip'
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path.TrimEnd('\')
$cur = '0'; try { $cur = (Get-Content -Raw (Join-Path $Root 'VERSION')).Trim() } catch {}
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$hdr = @{ 'User-Agent' = 'surewalk-texts-updater'; 'Accept' = 'application/vnd.github+json' }

function Newer([string]$a, [string]$b) {   # is version a newer than b? (2026.11.18 / 2026.11.18.2)
  $x = @($a.Split('.') | ForEach-Object { [int]("0" + ($_ -replace '\D', '')) }); $y = @($b.Split('.') | ForEach-Object { [int]("0" + ($_ -replace '\D', '')) })
  for ($i = 0; $i -lt [Math]::Max($x.Count, $y.Count); $i++) {
    $p = 0; if ($i -lt $x.Count) { $p = $x[$i] }; $q = 0; if ($i -lt $y.Count) { $q = $y[$i] }
    if ($p -ne $q) { return $p -gt $q }
  }
  return $false
}

try { $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers $hdr -TimeoutSec 15 -UseBasicParsing }
catch { if ($Check -and -not $Yes) { exit 0 }; Done $false "Could not reach GitHub to check for updates: $($_.Exception.Message)" 1 }
$new = ([string]$rel.tag_name) -replace '^v', ''
if (-not (Newer $new $cur)) { if ($Check -and -not $Yes) { exit 0 }; Done $true "You have the latest version ($cur)." 0 }

if ($Check -and -not $Yes) {
  $sh = New-Object -ComObject WScript.Shell
  $ans = $sh.Popup("SURE Walk Texts $new is available (you have $cur).`n`nInstall it now? Texting restarts for a few seconds.", 30, 'SURE Walk Texts update', 4 + 32)
  if ($ans -ne 6) { exit 0 }
}
Say "Updating SURE Walk Texts $cur -> $new ..."
$zip = $rel.assets | Where-Object { $_.name -eq $Asset } | Select-Object -First 1
$sum = $rel.assets | Where-Object { $_.name -eq "$Asset.sha256" } | Select-Object -First 1
if (-not $zip -or -not $sum) { Done $false 'That release is missing its files - try again later.' 1 }
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("surewalk-update-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
$null = New-Item -ItemType Directory -Path $tmp
try {
  $zf = Join-Path $tmp $Asset
  $sf = Join-Path $tmp "$Asset.sha256"
  Invoke-WebRequest -Uri $zip.browser_download_url -OutFile $zf -Headers @{ 'User-Agent' = 'surewalk-texts-updater' } -UseBasicParsing
  Invoke-WebRequest -Uri $sum.browser_download_url -OutFile $sf -Headers @{ 'User-Agent' = 'surewalk-texts-updater' } -UseBasicParsing
  $want = ((Get-Content -Raw $sf) -split '\s+')[0].Trim().ToLower()
  $got = (Get-FileHash -Algorithm SHA256 $zf).Hash.ToLower()
  if ($want -ne $got) { Done $false "The download did not match its checksum (expected $want, got $got) - nothing was changed." 1 }
  tar -xf $zf -C $tmp
  if ($LASTEXITCODE) { Done $false 'Could not unpack the update - nothing was changed.' 1 }
  $inst = Join-Path $tmp 'SURE-Walk-Texts-Windows\app\windows\install.ps1'
  & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $inst -Quiet -Dest $Root
  if ($LASTEXITCODE) { Done $false 'The update did not finish. Open "SURE Walk Texts" from the Start menu to start texting again, then try "Check for updates" there.' 1 }
  if ($Check -and -not $Yes) { (New-Object -ComObject WScript.Shell).Popup("SURE Walk Texts $new is installed.", 10, 'SURE Walk Texts update', 64) | Out-Null }
} finally { Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $tmp }
Done $true "Installed SURE Walk Texts $new." 0
