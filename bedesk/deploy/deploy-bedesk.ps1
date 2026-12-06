# BeDesk mass deployment for PCs without a domain or management tool.
#
# Put these files in one folder (USB drive or shared folder):
#   deploy-bedesk.bat, deploy-bedesk.ps1, bedesk-<version>-x86_64.msi
# On each PC, double-click deploy-bedesk.bat and accept the admin prompt.
# It installs BeDesk silently, sets a permanent password, and appends the PC's
# name, BeDesk ID and password to bedesk-devices.csv in the same folder.
#
# Keep bedesk-devices.csv safe: anyone with it can connect to these PCs.

# Leave empty to give every PC its own random password (recommended).
$FixedPassword = ""

$ErrorActionPreference = "Stop"
$here   = Split-Path -Parent $MyInvocation.MyCommand.Path
$csv    = Join-Path $here "bedesk-devices.csv"
$exe    = "C:\Program Files\BeDesk\BeDesk.exe"

function Fail($msg) { Write-Host "`nGAGAL: $msg" -ForegroundColor Red; Read-Host "Tekan Enter untuk menutup"; exit 1 }

if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Fail "jalankan lewat deploy-bedesk.bat (perlu hak Administrator)."
}

# 1. Install (skip if BeDesk is already installed)
if (Test-Path $exe) {
    Write-Host "BeDesk sudah terpasang, lewati instalasi."
} else {
    $msi = Get-ChildItem -Path $here -Filter "bedesk-*x86_64.msi" | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $msi) { Fail "file bedesk-*-x86_64.msi tidak ada di folder $here" }
    Write-Host "Memasang $($msi.Name) ..."
    $log = Join-Path $env:TEMP "bedesk-install.log"
    $p = Start-Process msiexec.exe -Wait -PassThru -ArgumentList @(
        "/i", "`"$($msi.FullName)`"", "/qn", "/norestart", "/l*v", "`"$log`"",
        "CREATEDESKTOPSHORTCUTS=Y", "CREATESTARTMENUSHORTCUTS=Y", "INSTALLPRINTER=N")
    if ($p.ExitCode -ne 0 -and $p.ExitCode -ne 3010) {
        Fail "instalasi MSI gagal (kode $($p.ExitCode)). Log: $log"
    }
    if (-not (Test-Path $exe)) { Fail "BeDesk.exe tidak ditemukan setelah instalasi. Log: $log" }
}

# 2. Wait for the service to come up and get the ID
Write-Host "Menunggu BeDesk siap..."
$id = ""
for ($i = 0; $i -lt 60 -and -not $id; $i++) {
    Start-Sleep -Seconds 2
    $id = ((& $exe --get-id | Out-String).Trim() -split "`r?`n" | Select-Object -Last 1).Trim()
    if ($id -notmatch '^\d{6,}$') { $id = "" }
}
if (-not $id) { Fail "tidak bisa membaca ID BeDesk. Coba buka BeDesk sekali lalu jalankan ulang script ini." }

# 3. Set the permanent password
if ($FixedPassword) {
    $pw = $FixedPassword
} else {
    $chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789".ToCharArray()
    $pw = -join (1..10 | ForEach-Object { $chars | Get-Random })
}
$res = (& $exe --password $pw | Out-String).Trim()
if ($res -notmatch "Done") { Fail "gagal mengatur password: $res" }

# 4. Record
$row = [pscustomobject]@{
    Tanggal  = (Get-Date -Format "yyyy-MM-dd HH:mm")
    NamaPC   = $env:COMPUTERNAME
    User     = (Get-CimInstance Win32_ComputerSystem).UserName
    BeDeskID = $id
    Password = $pw
}
try {
    $row | Export-Csv -Path $csv -Append -NoTypeInformation -Encoding UTF8
} catch {
    $fallback = Join-Path $env:PUBLIC "bedesk-$($env:COMPUTERNAME).csv"
    $row | Export-Csv -Path $fallback -NoTypeInformation -Encoding UTF8
    Write-Host "Folder tidak bisa ditulisi, data disimpan di $fallback" -ForegroundColor Yellow
}

Write-Host ""
Write-Host "================ BeDesk siap ================" -ForegroundColor Green
Write-Host "Nama PC  : $($env:COMPUTERNAME)"
Write-Host "ID       : $id"
Write-Host "Password : $pw"
Write-Host "Tercatat : $csv"
Write-Host "============================================="
Read-Host "Tekan Enter untuk menutup"
