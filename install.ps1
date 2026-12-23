# 3a-aim installer / updater  (Windows PowerShell 5.1+)
#
# 一行安装（永远取最新版）：
#   irm https://Friedrich3446.github.io/3a-aim/install.ps1 | iex
#
# 把本文件另存到本地后，可带参数运行：
#   powershell -ExecutionPolicy Bypass -File .\install.ps1
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Check
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -AutoUpdate
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -RemoveAutoUpdate
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target D:\my\skills
#
# 走的是 api.github.com（不是 github.com / raw.githubusercontent.com），
# 因为后者在部分网络下访问不了。下载的压缩包会校验 SHA256。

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
  if ($null -eq $r -or -not $r.tag_name) { throw "GitHub API 没有返回 release。" }
  $ver = ([string]$r.tag_name).TrimStart("v", "V")
  $zip = $null
  $sums = $null
  foreach ($a in @($r.assets)) {
    if ($a.name -eq "3a-aim.zip") { $zip = $a }
    if ($a.name -eq "SHA256SUMS.txt") { $sums = $a }
  }
  if ($null -eq $zip) { throw "latest release 里找不到 3a-aim.zip" }
  $sumsUrl = $null
  if ($null -ne $sums) { $sumsUrl = [string]$sums.url }
  return [pscustomobject]@{
    Version  = $ver
    ZipUrl   = [string]$zip.url
    SumsUrl  = $sumsUrl
    HtmlUrl  = [string]$r.html_url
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
    Write-Host "计划任务注册失败（schtasks 返回 $LASTEXITCODE）。"
  } else {
    Write-Host "已注册每日自动更新：计划任务 $taskName（每天 09:00 检查，有新版就装）。"
  }
}

function Remove-AutoUpdate {
  & schtasks.exe /Delete /TN $taskName /F 2>$null | Out-Null
  $runner = Join-Path (Join-Path $env:LOCALAPPDATA "3a-aim") "auto-update.ps1"
  if (Test-Path -LiteralPath $runner) { Remove-Item -LiteralPath $runner -Force }
  Write-Host "已取消每日自动更新（若本来没开过，忽略即可）。"
}

if ($RemoveAutoUpdate) { Remove-AutoUpdate; return }

if ($Uninstall) {
  if (Test-Path -LiteralPath $dest) {
    Remove-Item -LiteralPath $dest -Recurse -Force
    Write-Host "已卸载：$dest"
  } else {
    Write-Host "未安装：$dest"
  }
  return
}

try {
  $rel = Get-ReleaseInfo
} catch {
  throw "取不到 latest release（$api/releases/latest）：$($_.Exception.Message)"
}
$latest = $rel.Version
$installed = Get-InstalledVersion

if ($Check) {
  if ($installed) {
    Write-Host "已安装：$installed   （$dest）"
    Write-Host "最新版本：$latest"
    if ($installed -eq $latest) { Write-Host "已是最新。" } else { Write-Host "有新版本——重新运行安装命令即可升级。" }
  } else {
    Write-Host "尚未安装。最新版本：$latest"
  }
  return
}

Write-Host "下载 3a-aim $latest ..."
$tmp = Join-Path $env:TEMP ("3a-aim-install-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmp -Force | Out-Null
try {
  $zip = Join-Path $tmp "3a-aim.zip"
  Save-Asset -AssetUrl $rel.ZipUrl -Path $zip

  # SHA256（能取到校验文件就校验，取不到就跳过）
  if ($rel.SumsUrl) {
    try {
      $sumsFile = Join-Path $tmp "SHA256SUMS.txt"
      Save-Asset -AssetUrl $rel.SumsUrl -Path $sumsFile
      $sums = [System.IO.File]::ReadAllText($sumsFile)
      $line = @($sums -split "`r?`n" | Where-Object { $_ -match "3a-aim\.zip" }) | Select-Object -First 1
      if ($line) {
        $want = ($line -split "\s+")[0].Trim().ToLowerInvariant()
        $got = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($want -ne $got) { throw "SHA256 不一致（期望 $want，实际 $got）" }
        Write-Host "SHA256 校验通过。"
      }
    } catch {
      if ($_.Exception.Message -like "SHA256 不一致*") { throw }
      Write-Host "（没取到校验文件，跳过校验）"
    }
  }

  Expand-Archive -LiteralPath $zip -DestinationPath $tmp -Force
  $src = Join-Path $tmp $SkillName
  if (-not (Test-Path -LiteralPath (Join-Path $src "SKILL.md"))) {
    $f = Get-ChildItem -LiteralPath $tmp -Recurse -Filter "SKILL.md" | Select-Object -First 1
    if ($null -eq $f) { throw "下载包里没有 SKILL.md" }
    $src = $f.Directory.FullName
  }

  if (-not (Test-Path -LiteralPath $Target)) { New-Item -ItemType Directory -Path $Target -Force | Out-Null }
  if (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest -Recurse -Force }
  Copy-Item -LiteralPath $src -Destination $dest -Recurse -Force
  Set-Content -LiteralPath (Join-Path $dest "VERSION") -Value $latest -Encoding ASCII

  $n = (Get-ChildItem -LiteralPath $dest -Recurse -File).Count
  Write-Host ""
  Write-Host "已安装 3a-aim $latest → $dest（$n 个文件）"
  if ($installed) { Write-Host "（之前是 $installed）" }
  Write-Host "开一个新会话，说一句「我想做一个……」，看它是不是只问你一个问题。"
} finally {
  Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

if ($AutoUpdate) {
  Register-AutoUpdate
} else {
  Write-Host "想每天自动检查更新：把 install.ps1 另存后运行  .\install.ps1 -AutoUpdate"
}
