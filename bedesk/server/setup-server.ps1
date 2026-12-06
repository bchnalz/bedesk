# BeDesk server setup for an always-on Windows PC.
# Run in PowerShell as Administrator:
#   powershell -ExecutionPolicy Bypass -File setup-server.ps1
# It installs the RustDesk OSS server (hbbs + hbbr) and starts it with Windows
# using two built-in Scheduled Tasks (no extra tools), opens the firewall,
# and prints the key that the BeDesk app needs.
$ErrorActionPreference = "Stop"

$ServerVersion = "1.1.16"
$InstallDir    = "C:\Program Files\BeDesk Server"
$ServerZip     = "https://github.com/rustdesk/rustdesk-server/releases/download/$ServerVersion/rustdesk-server-windows-x86_64-unsigned.zip"

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Please run PowerShell as Administrator."
}
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# Microsoft Defender may flag remote-access server tools as "potentially
# unwanted". If it blocks this script, see bedesk/server/README.md.
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
$zip = Join-Path $InstallDir "server.zip"

Write-Host "Downloading the server from the official RustDesk GitHub release..."
Invoke-WebRequest $ServerZip -OutFile $zip

# Unpack only hbbs.exe and hbbr.exe (skips the old GUI installer in the zip).
Add-Type -AssemblyName System.IO.Compression.FileSystem
$z = [IO.Compression.ZipFile]::OpenRead($zip)
try {
    foreach ($name in @("hbbs.exe", "hbbr.exe")) {
        $e = $z.Entries | Where-Object { $_.FullName -eq "x86_64/$name" }
        if (-not $e) { throw "$name not found in the download" }
        [IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $InstallDir $name), $true)
    }
} finally { $z.Dispose() }
Remove-Item $zip -Force

Write-Host "Registering startup tasks..."
$principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
$trigger   = New-ScheduledTaskTrigger -AtStartup
$settings  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
               -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) `
               -StartWhenAvailable
foreach ($name in @("hbbr", "hbbs")) {
    $task = "BeDesk Server $name"
    if (Get-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue) {
        Stop-ScheduledTask -TaskName $task -ErrorAction SilentlyContinue
        Unregister-ScheduledTask -TaskName $task -Confirm:$false
    }
    Get-Process $name -ErrorAction SilentlyContinue | Stop-Process -Force
    $action = New-ScheduledTaskAction -Execute (Join-Path $InstallDir "$name.exe") -WorkingDirectory $InstallDir
    Register-ScheduledTask -TaskName $task -Action $action -Trigger $trigger -Principal $principal -Settings $settings | Out-Null
    Start-ScheduledTask -TaskName $task
}

Write-Host "Opening Windows Firewall ports..."
Get-NetFirewallRule -DisplayName "BeDesk Server*" -ErrorAction SilentlyContinue | Remove-NetFirewallRule
New-NetFirewallRule -DisplayName "BeDesk Server TCP" -Direction Inbound -Protocol TCP -LocalPort 21115-21119 -Action Allow | Out-Null
New-NetFirewallRule -DisplayName "BeDesk Server UDP" -Direction Inbound -Protocol UDP -LocalPort 21116 -Action Allow | Out-Null

$keyFile = Join-Path $InstallDir "id_ed25519.pub"
for ($i = 0; $i -lt 30 -and -not (Test-Path $keyFile); $i++) { Start-Sleep 1 }
if (-not (Test-Path $keyFile)) { throw "The key file was not created. Open Task Scheduler and check the 'BeDesk Server hbbs' task." }
$key = (Get-Content $keyFile -Raw).Trim()
try { $publicIp = (Invoke-RestMethod "https://api.ipify.org" -TimeoutSec 10) } catch { $publicIp = "(could not detect)" }
$localIp = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike "127.*" -and $_.IPAddress -notlike "169.254.*" } | Select-Object -First 1).IPAddress
$running = (@("hbbs", "hbbr") | Where-Object { Get-Process $_ -ErrorAction SilentlyContinue }) -join ", "

Write-Host ""
Write-Host "==================== BeDesk server is running ===================="
Write-Host "KEY        : $key"
Write-Host "Public IP  : $publicIp"
Write-Host "Local IP   : $localIp"
Write-Host "Running    : $running"
Write-Host "==================================================================="
Write-Host "Send the KEY and Public IP back. For access from outside the office,"
Write-Host "forward TCP 21115-21117 and UDP 21116 on your router to $localIp."
