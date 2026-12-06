# BeDesk server setup for an always-on Windows PC.
# Run in PowerShell as Administrator:
#   powershell -ExecutionPolicy Bypass -File setup-server.ps1
# It installs the RustDesk OSS server (hbbs + hbbr) as two Windows services
# that start with Windows, opens the firewall, and prints the key that the
# BeDesk app needs.
$ErrorActionPreference = "Stop"

$ServerVersion = "1.1.16"
$InstallDir    = "C:\Program Files\BeDesk Server"
$NssmDir       = "C:\Program Files\NSSM"
$ServerZip     = "https://github.com/rustdesk/rustdesk-server/releases/download/$ServerVersion/rustdesk-server-windows-x86_64-unsigned.zip"
$NssmZip       = "https://github.com/dkxce/NSSM/releases/download/v2.25/NSSM_v2.25.zip"

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw "Please run PowerShell as Administrator."
}
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$tmp = Join-Path $env:TEMP "bedesk-setup"
New-Item -ItemType Directory -Force -Path $tmp | Out-Null

Write-Host "Downloading server files..."
Invoke-WebRequest $ServerZip -OutFile "$tmp\server.zip"
Invoke-WebRequest $NssmZip   -OutFile "$tmp\nssm.zip"
Expand-Archive "$tmp\server.zip" "$tmp\server" -Force
Expand-Archive "$tmp\nssm.zip"   "$tmp\nssm"   -Force

New-Item -ItemType Directory -Force -Path $InstallDir, $NssmDir | Out-Null
Copy-Item "$tmp\nssm\win64\nssm.exe" $NssmDir -Force
Copy-Item "$tmp\server\x86_64\hbbs.exe", "$tmp\server\x86_64\hbbr.exe" $InstallDir -Force
$nssm = Join-Path $NssmDir "nssm.exe"

foreach ($svc in @("BeDesk-hbbr", "BeDesk-hbbs")) {
    if (Get-Service $svc -ErrorAction SilentlyContinue) {
        & $nssm stop $svc | Out-Null
        & $nssm remove $svc confirm | Out-Null
    }
}
Write-Host "Installing services..."
& $nssm install "BeDesk-hbbr" "$InstallDir\hbbr.exe" | Out-Null
& $nssm set "BeDesk-hbbr" AppDirectory $InstallDir | Out-Null
& $nssm install "BeDesk-hbbs" "$InstallDir\hbbs.exe" | Out-Null
& $nssm set "BeDesk-hbbs" AppDirectory $InstallDir | Out-Null
& $nssm start "BeDesk-hbbr" | Out-Null
& $nssm start "BeDesk-hbbs" | Out-Null

Write-Host "Opening Windows Firewall ports..."
Get-NetFirewallRule -DisplayName "BeDesk Server*" -ErrorAction SilentlyContinue | Remove-NetFirewallRule
New-NetFirewallRule -DisplayName "BeDesk Server TCP" -Direction Inbound -Protocol TCP -LocalPort 21115-21119 -Action Allow | Out-Null
New-NetFirewallRule -DisplayName "BeDesk Server UDP" -Direction Inbound -Protocol UDP -LocalPort 21116 -Action Allow | Out-Null

$keyFile = Join-Path $InstallDir "id_ed25519.pub"
for ($i = 0; $i -lt 30 -and -not (Test-Path $keyFile); $i++) { Start-Sleep 1 }
if (-not (Test-Path $keyFile)) { throw "The key file was not created. Check the BeDesk-hbbs service in services.msc." }
$key = (Get-Content $keyFile -Raw).Trim()
try { $publicIp = (Invoke-RestMethod "https://api.ipify.org" -TimeoutSec 10) } catch { $publicIp = "(could not detect)" }
$localIp = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike "127.*" -and $_.IPAddress -notlike "169.254.*" } | Select-Object -First 1).IPAddress

Write-Host ""
Write-Host "==================== BeDesk server is running ===================="
Write-Host "KEY        : $key"
Write-Host "Public IP  : $publicIp"
Write-Host "Local IP   : $localIp"
Write-Host "Services   : $((Get-Service BeDesk-hbbs).Status) / $((Get-Service BeDesk-hbbr).Status)"
Write-Host "==================================================================="
Write-Host "Send the KEY and Public IP back. For access from outside the office,"
Write-Host "forward TCP 21115-21117 and UDP 21116 on your router to $localIp."
