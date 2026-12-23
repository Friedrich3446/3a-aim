# 3a-aim installer / updater  (Windows PowerShell 5.1+)
#
# One-line install (always gets the latest version):
#   irm https://Friedrich3446.github.io/3a-aim/install.ps1 | iex
#
# Save this file locally to use options:
#   powershell -ExecutionPolicy Bypass -File .\install.ps1
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Check
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -AutoUpdate
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -RemoveAutoUpdate
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target D:\my\skills
#
# NOTE: keep this file pure ASCII. `irm ... | iex` can mis-decode UTF-8 bytes
# when the response has no charset, which breaks parsing. All messages are English.
#
# Downloads go through api.github.com (not github.com / raw.githubusercontent.com),
# because those are unreachable on some networks. The zip is checked against SHA256.

param(
  [string]$Target = (Join-Path $env:USERPROFILE ".dsh\skills"),
  [switch]$Check,
  [switch]$Uninstall,
  [switch]$AutoUpdate,
  [switch]$RemoveAutoUpdate,
  [string]$Repo = "Friedrich3446/3a-aim"
)

$ErrorActionPreference = "Stop"
$SkillName = "3a-aim"
$dest = Join-Path $Target $SkillName
$taskName = "3a-aim-update"
$api = "https://api.github.com/repos/$Repo"
$ua = "3a-aim-installer"
$pages = "https://Friedrich3446.github.io/3a-aim"

try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }

function Get-InstalledVersion {
  $vf = Join-Path $dest "VERSION"
  if (Test-Path -LiteralPath $vf) {
    return ((Get-Content -LiteralPath $vf -Raw -Encoding UTF8).Trim())
  }
  return $null
}

function Get-ReleaseInfo {
  $h = @{ "User-Agent" = $ua; "Accept" = "application/vnd.github+json" }
  $r = Invoke-RestMethod -Uri "$api/releases/latest" -Headers $h -TimeoutSec 30
  if ($null -eq $r -or -not $r.tag_name) { throw "GitHub API did not return a release." }
  $ver = ([string]$r.tag_name).TrimStart("v", "V")
  $zip = $null
  $sums = $null
  foreach ($a in @($r.assets)) {
    if ($a.name -eq "3a-aim.zip") { $zip = $a }
    if ($a.name -eq "SHA256SUMS.txt") { $sums = $a }
  }
  if ($null -eq $zip) { throw "latest release has no 3a-aim.zip asset" }
  $sumsUrl = $null
  if ($null -ne $sums) { $sumsUrl = [string]$sums.url }
  return [pscustomobject]@{
    Version = $ver
    ZipUrl  = [string]$zip.url
    SumsUrl = $sumsUrl
    HtmlUrl = [string]$r.html_url
  }
}

function Save-Asset {
  param([string]$AssetUrl, [string]$Path)
  $h = @{ "User-Agent" = $ua; "Accept" = "application/octet-stream" }
  Invoke-WebRequest -Uri $AssetUrl -Headers $h -OutFile $Path -UseBasicParsing -TimeoutSec 180
}

function Register-AutoUpdate {
  $dir = Join-Path $env:LOCALAPPDATA "3a-aim"
  New-Item -ItemType Directory -Path $dir -Force | Out-Null
  $runner = Join-Path $dir "auto-update.ps1"
  $code = "irm '$pages/install.ps1' | iex"
  Set-Content -LiteralPath $runner -Value $code -Encoding ASCII
  $tr = "powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$runner`""
  & schtasks.exe /Create /TN $taskName /SC DAILY /ST 09:00 /TR $tr /F | Out-Null
  if ($LASTEXITCODE -ne 0) {
    Write-Host "Could not register the scheduled task (schtasks exit $LASTEXITCODE)."
  } else {
    Write-Host "Daily auto-update registered: scheduled task $taskName (09:00, installs when a newer version exists)."
  }
}

function Remove-AutoUpdate {
  & schtasks.exe /Delete /TN $taskName /F 2>$null | Out-Null
  $runner = Join-Path (Join-Path $env:LOCALAPPDATA "3a-aim") "auto-update.ps1"
  if (Test-Path -LiteralPath $runner) { Remove-Item -LiteralPath $runner -Force }
  Write-Host "Daily auto-update removed (ignore if it was never enabled)."
}

if ($RemoveAutoUpdate) { Remove-AutoUpdate; return }

if ($Uninstall) {
  if (Test-Path -LiteralPath $dest) {
    Remove-Item -LiteralPath $dest -Recurse -Force
    Write-Host "Uninstalled: $dest"
  } else {
    Write-Host "Not installed: $dest"
  }
  return
}

try {
  $rel = Get-ReleaseInfo
} catch {
  throw "Could not read the latest release ($api/releases/latest): $($_.Exception.Message)"
}
$latest = $rel.Version
$installed = Get-InstalledVersion

if ($Check) {
  if ($installed) {
    Write-Host "Installed: $installed   ($dest)"
    Write-Host "Latest:    $latest"
    if ($installed -eq $latest) { Write-Host "Up to date." } else { Write-Host "Update available - run the install command again." }
  } elseif (Test-Path -LiteralPath $dest) {
    Write-Host "Installed (older copy, no VERSION file): $dest"
    Write-Host "Latest: $latest - run the install command to update."
  } else {
    Write-Host "Not installed. Latest: $latest"
  }
  return
}

Write-Host "Downloading 3a-aim $latest ..."
$tmp = Join-Path $env:TEMP ("3a-aim-install-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmp -Force | Out-Null
try {
  $zip = Join-Path $tmp "3a-aim.zip"
  Save-Asset -AssetUrl $rel.ZipUrl -Path $zip

  # SHA256 (verify when the checksum file is available; otherwise skip)
  if ($rel.SumsUrl) {
    try {
      $sumsFile = Join-Path $tmp "SHA256SUMS.txt"
      Save-Asset -AssetUrl $rel.SumsUrl -Path $sumsFile
      $sums = [System.IO.File]::ReadAllText($sumsFile)
      $line = @($sums -split "`r?`n" | Where-Object { $_ -match "3a-aim\.zip" }) | Select-Object -First 1
      if ($line) {
        $want = ($line -split "\s+")[0].Trim().ToLowerInvariant()
        $got = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($want -ne $got) { throw "SHA256 mismatch (expected $want, got $got)" }
        Write-Host "SHA256 verified."
      }
    } catch {
      if ($_.Exception.Message -like "SHA256 mismatch*") { throw }
      Write-Host "(checksum file unavailable - skipped)"
    }
  }

  Expand-Archive -LiteralPath $zip -DestinationPath $tmp -Force
  $src = Join-Path $tmp $SkillName
  if (-not (Test-Path -LiteralPath (Join-Path $src "SKILL.md"))) {
    $f = Get-ChildItem -LiteralPath $tmp -Recurse -Filter "SKILL.md" | Select-Object -First 1
    if ($null -eq $f) { throw "The downloaded zip has no SKILL.md" }
    $src = $f.Directory.FullName
  }

  if (-not (Test-Path -LiteralPath $Target)) { New-Item -ItemType Directory -Path $Target -Force | Out-Null }
  if (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest -Recurse -Force }
  Copy-Item -LiteralPath $src -Destination $dest -Recurse -Force
  Set-Content -LiteralPath (Join-Path $dest "VERSION") -Value $latest -Encoding ASCII

  $n = (Get-ChildItem -LiteralPath $dest -Recurse -File).Count
  Write-Host ""
  Write-Host "Installed 3a-aim $latest -> $dest ($n files)"
  if ($installed) { Write-Host "(was $installed)" }
  Write-Host "Open a new chat and say: I want to build something that matters."
} finally {
  Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

if ($AutoUpdate) {
  Register-AutoUpdate
} else {
  Write-Host "To auto-check daily: save install.ps1 and run  .\install.ps1 -AutoUpdate"
}
