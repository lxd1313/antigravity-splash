param(
    [ValidateSet('bind', 'restore', 'status')]
    [string]$Action = 'status'
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$appDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$launcherExe = Join-Path $appDir 'AntigravityLauncher.exe'
$fallbackIco = Join-Path $appDir 'antigravity.ico'
$officialExe = Join-Path $env:LOCALAPPDATA 'Programs\Antigravity\Antigravity.exe'
$desktopDir = [Environment]::GetFolderPath('Desktop')
$desktopLnk = Join-Path $desktopDir 'Antigravity.lnk'
$extraSplashLnk = Join-Path $desktopDir 'Antigravity 启动动画.lnk'
$backupDir = Join-Path $appDir 'backup'
$backupLnk = Join-Path $backupDir 'Antigravity.desktop.original.lnk'

$ws = New-Object -ComObject WScript.Shell

function Show-Status {
    Write-Host ''
    Write-Host '=== Antigravity 桌面图标状态 ===' -ForegroundColor Cyan
    if (Test-Path -LiteralPath $desktopLnk) {
        $sc = $ws.CreateShortcut($desktopLnk)
        $isBound = ([string]::Equals($sc.TargetPath, $launcherExe, [System.StringComparison]::OrdinalIgnoreCase))
        if ($isBound) {
            Write-Host '当前状态：已绑定启动动画（双击桌面 Antigravity 将播放动画并打开客户端）' -ForegroundColor Green
        } else {
            Write-Host '当前状态：未绑定启动动画（直接启动官方本体）' -ForegroundColor Yellow
        }
        Write-Host ("桌面快捷方式：$desktopLnk")
        Write-Host ("目标路径：$($sc.TargetPath)")
        Write-Host ("启动参数：$($sc.Arguments)")
        Write-Host ("图标来源：$($sc.IconLocation)")
    } else {
        Write-Host "桌面未找到快捷方式：$desktopLnk" -ForegroundColor Yellow
    }

    if (Test-Path -LiteralPath $backupLnk) {
        Write-Host ("原始备份：已保留 ($backupLnk)") -ForegroundColor DarkGray
    } else {
        Write-Host '原始备份：尚未生成' -ForegroundColor DarkGray
    }
    Write-Host ''
}

if ($Action -eq 'status') {
    Show-Status
    exit 0
}

if ($Action -eq 'bind') {
    if (-not (Test-Path -LiteralPath $launcherExe)) {
        Write-Host "错误：未找到启动动画程序 $launcherExe" -ForegroundColor Red
        exit 1
    }

    if (-not (Test-Path -LiteralPath $backupDir)) {
        New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
    }

    # 仅在首次绑定且原快捷方式不是本启动器时写入备份，避免重复绑定覆盖原始备份
    if ((Test-Path -LiteralPath $desktopLnk) -and -not (Test-Path -LiteralPath $backupLnk)) {
        $existing = $ws.CreateShortcut($desktopLnk)
        if (-not [string]::Equals($existing.TargetPath, $launcherExe, [System.StringComparison]::OrdinalIgnoreCase)) {
            Copy-Item -LiteralPath $desktopLnk -Destination $backupLnk -Force
            Write-Host "已备份原始桌面快捷方式 -> $backupLnk" -ForegroundColor Cyan
        }
    }

    $sc = $ws.CreateShortcut($desktopLnk)
    $sc.TargetPath = $launcherExe
    $sc.Arguments = ''
    $sc.WorkingDirectory = $appDir
    if (Test-Path -LiteralPath $officialExe) {
        $sc.IconLocation = "$officialExe,0"
    } elseif (Test-Path -LiteralPath $fallbackIco) {
        $sc.IconLocation = "$fallbackIco,0"
    }
    $sc.Description = 'Antigravity'
    $sc.Save()

    # 顺手清理桌面上多余的“Antigravity 启动动画”快捷方式
    if (Test-Path -LiteralPath $extraSplashLnk) {
        Remove-Item -LiteralPath $extraSplashLnk -Force
        Write-Host "已清理桌面多余图标：$extraSplashLnk" -ForegroundColor Cyan
    }

    Write-Host '绑定成功！现在双击桌面 Antigravity 图标即可播放启动动画并进入客户端。' -ForegroundColor Green
    Show-Status
    exit 0
}

if ($Action -eq 'restore') {
    if (Test-Path -LiteralPath $backupLnk) {
        Copy-Item -LiteralPath $backupLnk -Destination $desktopLnk -Force
        Write-Host '已从原始备份一键还原桌面 Antigravity 图标！' -ForegroundColor Green
    } else {
        if (-not (Test-Path -LiteralPath $officialExe)) {
            Write-Host "错误：未找到备份文件，且未找到官方程序 $officialExe" -ForegroundColor Red
            exit 1
        }
        $sc = $ws.CreateShortcut($desktopLnk)
        $sc.TargetPath = $officialExe
        $sc.Arguments = '--remote-debugging-port=0'
        $sc.WorkingDirectory = Split-Path -Parent $officialExe
        $sc.IconLocation = "$officialExe,0"
        $sc.Description = 'Antigravity'
        $sc.Save()
        Write-Host '未找到历史备份，已重新生成直开官方 Antigravity 的桌面图标（保留 --remote-debugging-port=0）。' -ForegroundColor Yellow
    }

    Show-Status
    exit 0
}
