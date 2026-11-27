#Requires -Version 5.1
<#
.SYNOPSIS
    All-in-One Windows IT Support Toolkit v2.0 (Categorized Helpdesk / AnyDesk Edition)
.DESCRIPTION
    Categorized interactive menu for Windows IT support: Diagnostics, Network,
    Printers/Devices, Windows Repair, Office/Outlook/Browsers, Domain/AD/Shares,
    and Winget Software Management. Compatible with Windows PowerShell 5.1.
#>

$Host.UI.RawUI.WindowTitle = "IT Support Toolkit v2.0"

# ==============================================================================
# HELPER FUNCTIONS
# ==============================================================================
function Test-IsAdmin {
    $identity  = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Pause-Toolkit {
    Write-Host ""
    Read-Host "Press Enter to continue" | Out-Null
}

function Write-Section($title) {
    Write-Host ""
    Write-Host ("=" * 64) -ForegroundColor Cyan
    Write-Host "  $title" -ForegroundColor Yellow
    Write-Host ("=" * 64) -ForegroundColor Cyan
}

function Write-MenuHeader($title) {
    Clear-Host
    Write-Host ("=" * 64) -ForegroundColor Cyan
    Write-Host ("  $title") -ForegroundColor Yellow
    Write-Host ("=" * 64) -ForegroundColor Cyan
    Write-Host "  PC: $env:COMPUTERNAME | User: $env:USERNAME | Domain: $env:USERDOMAIN | Admin: $(Test-IsAdmin)" -ForegroundColor Gray
    Write-Host ("-" * 64) -ForegroundColor DarkGray
}

function Confirm-Action($message) {
    $ans = Read-Host "$message (Y/N)"
    return ($ans -match "^[Yy]$")
}

# ==============================================================================
# CATEGORY 1: DIAGNOSTICS & REPORTING
# ==============================================================================
function Invoke-DiagnosticReport {
    Write-Section "Full System Diagnostic Report"
    $pcName     = $env:COMPUTERNAME
    $timestamp  = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
    $desktop    = [Environment]::GetFolderPath("Desktop")
    $reportPath = Join-Path $desktop "IT-Report_${pcName}_${timestamp}.txt"

    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("================ IT DIAGNOSTIC REPORT ================")
    [void]$sb.AppendLine("Generated : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
    [void]$sb.AppendLine("Computer  : $pcName | User: $env:USERNAME | Domain: $env:USERDOMAIN")
    [void]$sb.AppendLine("")

    Write-Host "[*] Checking OS, Uptime & RAM..." -ForegroundColor Gray
    $os = Get-CimInstance Win32_OperatingSystem
    $uptime = (Get-Date) - $os.LastBootUpTime
    $totalRamGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
    $freeRamGB  = [math]::Round($os.FreePhysicalMemory / 1MB, 2)
    $usedPct    = [math]::Round((($totalRamGB - $freeRamGB) / $totalRamGB) * 100, 1)
    [void]$sb.AppendLine("--- [OS & UPTIME] ---")
    [void]$sb.AppendLine("OS       : $($os.Caption) (Build $($os.BuildNumber)) $($os.OSArchitecture)")
    [void]$sb.AppendLine("LastBoot : $($os.LastBootUpTime) (Uptime: $($uptime.Days)d $($uptime.Hours)h $($uptime.Minutes)m)")
    [void]$sb.AppendLine("RAM      : $freeRamGB GB free / $totalRamGB GB total ($usedPct% used)")
    [void]$sb.AppendLine("")

    Write-Host "[*] Checking Disks..." -ForegroundColor Gray
    [void]$sb.AppendLine("--- [DISK SPACE] ---")
    foreach ($d in (Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3")) {
        $sizeGB  = [math]::Round($d.Size / 1GB, 1)
        $freeGB  = [math]::Round($d.FreeSpace / 1GB, 1)
        $freePct = if ($d.Size -gt 0) { [math]::Round(($d.FreeSpace / $d.Size) * 100, 1) } else { 0 }
        [void]$sb.AppendLine("Drive $($d.DeviceID) ($($d.VolumeName)) : $freeGB GB free / $sizeGB GB ($freePct% free)")
    }
    [void]$sb.AppendLine("")

    Write-Host "[*] Checking Top Processes..." -ForegroundColor Gray
    [void]$sb.AppendLine("--- [TOP 8 PROCESSES BY MEMORY] ---")
    foreach ($p in (Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 8)) {
        $mb = [math]::Round($p.WorkingSet64 / 1MB, 1)
        [void]$sb.AppendLine(("{0,-25} PID:{1,-7} RAM:{2,7} MB" -f $p.ProcessName, $p.Id, $mb))
    }
    [void]$sb.AppendLine("")

    Write-Host "[*] Checking Network..." -ForegroundColor Gray
    [void]$sb.AppendLine("--- [NETWORK CONFIG] ---")
    foreach ($a in (Get-NetIPConfiguration | Where-Object { $_.IPv4Address -ne $null })) {
        $ip  = ($a.IPv4Address.IPAddress) -join ", "
        $gw  = ($a.IPv4DefaultGateway.NextHop) -join ", "
        $dns = ($a.DNSServer | Where-Object { $_.AddressFamily -eq 2 }).ServerAddresses -join ", "
        [void]$sb.AppendLine("Adapter : $($a.InterfaceAlias) | IPv4: $ip | GW: $gw | DNS: $dns")
    }
    $pingIP  = Test-Connection -ComputerName 8.8.8.8 -Count 1 -Quiet -ErrorAction SilentlyContinue
    $pingDNS = Test-Connection -ComputerName google.com -Count 1 -Quiet -ErrorAction SilentlyContinue
    [void]$sb.AppendLine("Ping 8.8.8.8: $(if ($pingIP) {'OK'} else {'FAILED'}) | Ping google.com: $(if ($pingDNS) {'OK'} else {'FAILED'})")
    [void]$sb.AppendLine("")

    Write-Host "[*] Checking Printers..." -ForegroundColor Gray
    [void]$sb.AppendLine("--- [PRINTERS] ---")
    $printers = Get-Printer -ErrorAction SilentlyContinue
    if ($printers) {
        foreach ($pr in $printers) {
            [void]$sb.AppendLine("$($pr.Name) | Status: $($pr.PrinterStatus) | Port: $($pr.PortName)")
        }
    } else {
        [void]$sb.AppendLine("No printers found or Print Spooler stopped.")
    }
    [void]$sb.AppendLine("")

    Write-Host "[*] Reading Last 15 System/Application Errors..." -ForegroundColor Gray
    [void]$sb.AppendLine("--- [LAST 15 SYSTEM/APPLICATION ERRORS] ---")
    $events = Get-WinEvent -FilterHashtable @{ LogName = 'System', 'Application'; Level = 1, 2 } -MaxEvents 15 -ErrorAction SilentlyContinue
    if ($events) {
        foreach ($e in $events) {
            $msg = ($e.Message -replace "`r`n|`n", " ")
            if ($msg.Length -gt 180) { $msg = $msg.Substring(0, 180) + "..." }
            [void]$sb.AppendLine("[$($e.TimeCreated.ToString('MM-dd HH:mm'))] [$($e.LogName)] ID:$($e.Id) ($($e.ProviderName)) - $msg")
        }
    } else {
        [void]$sb.AppendLine("No recent critical/error events found.")
    }

    $reportText = $sb.ToString()
    Set-Content -Path $reportPath -Value $reportText -Encoding UTF8
    try {
        Set-Clipboard -Value $reportText
        Write-Host "`n[SUCCESS] Report saved to Desktop AND copied to clipboard!" -ForegroundColor Green
    } catch {
        Write-Host "`n[SUCCESS] Report saved to Desktop!" -ForegroundColor Green
    }
    Write-Host "File: $reportPath" -ForegroundColor Cyan
    Start-Process notepad.exe $reportPath
    Pause-Toolkit
}

function Invoke-HardwareCheck {
    Write-Section "Hardware, Disk Health & Battery Report"
    $cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
    $cs   = Get-CimInstance Win32_ComputerSystem
    $bios = Get-CimInstance Win32_BIOS

    Write-Host "Model        : $($cs.Manufacturer) $($cs.Model)" -ForegroundColor White
    Write-Host "Serial No.   : $($bios.SerialNumber)" -ForegroundColor White
    Write-Host "BIOS Version : $($bios.SMBIOSBIOSVersion)" -ForegroundColor White
    Write-Host "CPU          : $($cpu.Name)" -ForegroundColor White
    Write-Host "Total RAM    : $([math]::Round($cs.TotalPhysicalMemory / 1GB, 1)) GB" -ForegroundColor White

    Write-Host "`n--- Physical Disks ---" -ForegroundColor Cyan
    Get-PhysicalDisk -ErrorAction SilentlyContinue |
        Format-Table FriendlyName, MediaType, HealthStatus, OperationalStatus, @{N="Size(GB)";E={[math]::Round($_.Size/1GB,0)}} -AutoSize

    $battery = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue
    if ($battery) {
        $batPath = Join-Path ([Environment]::GetFolderPath("Desktop")) "battery-report.html"
        Write-Host "[*] Generating laptop battery report..." -ForegroundColor Gray
        powercfg /batteryreport /output "$batPath" | Out-Null
        Write-Host "[DONE] Battery report saved to: $batPath" -ForegroundColor Green
    } else {
        Write-Host "[INFO] Desktop PC detected (no battery)." -ForegroundColor Gray
    }
    Pause-Toolkit
}

function Invoke-RecentEventErrors {
    Write-Section "Last 20 Critical/Error Event Logs"
    $events = Get-WinEvent -FilterHashtable @{ LogName = 'System', 'Application'; Level = 1, 2 } -MaxEvents 20 -ErrorAction SilentlyContinue
    if ($events) {
        foreach ($e in $events) {
            $msg = ($e.Message -replace "`r`n|`n", " ")
            if ($msg.Length -gt 140) { $msg = $msg.Substring(0, 140) + "..." }
            Write-Host "[$($e.TimeCreated.ToString('MM-dd HH:mm'))] " -NoNewline -ForegroundColor Gray
            Write-Host "[$($e.LogName) ID:$($e.Id)] " -NoNewline -ForegroundColor Red
            Write-Host "$($e.ProviderName): $msg" -ForegroundColor White
        }
    } else {
        Write-Host "[INFO] No recent Critical/Error events found." -ForegroundColor Green
    }
    Pause-Toolkit
}

function Invoke-StartupAndProcesses {
    Write-Section "Startup Items & Top Resource Consumers"
    Write-Host "--- Top 10 Processes by RAM ---" -ForegroundColor Cyan
    Get-Process | Sort-Object WorkingSet64 -Descending | Select-Object -First 10 |
        Format-Table ProcessName, Id, @{N="RAM(MB)";E={[math]::Round($_.WorkingSet64/1MB,1)}}, @{N="CPU(s)";E={[math]::Round($_.CPU,1)}} -AutoSize

    Write-Host "--- Startup Commands ---" -ForegroundColor Cyan
    Get-CimInstance Win32_StartupCommand -ErrorAction SilentlyContinue |
        Format-Table Name, User, Location -AutoSize
    Pause-Toolkit
}

function Invoke-ActivationStatus {
    Write-Section "Windows Activation & License Status"
    cscript //Nologo "$env:SystemRoot\System32\slmgr.vbs" /xpr
    cscript //Nologo "$env:SystemRoot\System32\slmgr.vbs" /dli
    Pause-Toolkit
}

# ==============================================================================
# CATEGORY 2: NETWORK & CONNECTIVITY
# ==============================================================================
function Invoke-NetworkRepair {
    Write-Section "Full Network & Internet Repair"
    Write-Host "[*] Flushing DNS cache..." -ForegroundColor Gray
    ipconfig /flushdns | Out-Null
    Write-Host "[*] Releasing and renewing IP..." -ForegroundColor Gray
    ipconfig /release | Out-Null
    ipconfig /renew | Out-Null
    Write-Host "[*] Resetting Winsock & TCP/IP stack..." -ForegroundColor Gray
    netsh winsock reset | Out-Null
    netsh int ip reset | Out-Null

    $pingIP  = Test-Connection -ComputerName 8.8.8.8 -Count 2 -Quiet -ErrorAction SilentlyContinue
    $pingDNS = Test-Connection -ComputerName google.com -Count 2 -Quiet -ErrorAction SilentlyContinue
    Write-Host ""
    Write-Host "Ping 8.8.8.8    : $(if ($pingIP) {'ONLINE'} else {'OFFLINE'})" -ForegroundColor $(if ($pingIP) {'Green'} else {'Red'})
    Write-Host "Ping google.com : $(if ($pingDNS) {'ONLINE'} else {'OFFLINE'})" -ForegroundColor $(if ($pingDNS) {'Green'} else {'Red'})
    Write-Host "`n[NOTE] Restart PC if Winsock/IP reset requires a reboot." -ForegroundColor Yellow
    Pause-Toolkit
}

function Invoke-NetworkInfo {
    Write-Section "Quick Network Info"
    foreach ($a in (Get-NetIPConfiguration | Where-Object { $_.IPv4Address -ne $null })) {
        $ip  = ($a.IPv4Address.IPAddress) -join ", "
        $gw  = ($a.IPv4DefaultGateway.NextHop) -join ", "
        $dns = ($a.DNSServer | Where-Object { $_.AddressFamily -eq 2 }).ServerAddresses -join ", "
        $mac = (Get-NetAdapter -Name $a.InterfaceAlias -ErrorAction SilentlyContinue).MacAddress
        Write-Host "Adapter : $($a.InterfaceAlias) (MAC: $mac)" -ForegroundColor Cyan
        Write-Host "  IPv4  : $ip" -ForegroundColor White
        Write-Host "  GW    : $gw" -ForegroundColor White
        Write-Host "  DNS   : $dns" -ForegroundColor White
    }
    Write-Host "`n[*] Checking Public IP..." -ForegroundColor Gray
    try {
        $pubIP = (Invoke-RestMethod -Uri "https://api.ipify.org" -TimeoutSec 5)
        Write-Host "Public IP : $pubIP" -ForegroundColor Green
    } catch {
        Write-Host "Public IP : Unable to reach api.ipify.org" -ForegroundColor Red
    }
    Pause-Toolkit
}

function Invoke-ConnectivityTester {
    Write-Section "Connectivity & Port Tester"
    $target = Read-Host "Enter hostname or IP (leave empty for google.com)"
    if ([string]::IsNullOrWhiteSpace($target)) { $target = "google.com" }
    $port = Read-Host "Enter TCP port to test (leave empty for ICMP Ping only)"

    if ([string]::IsNullOrWhiteSpace($port)) {
        Test-Connection -ComputerName $target -Count 4
    } else {
        Test-NetConnection -ComputerName $target -Port ([int]$port)
    }
    Pause-Toolkit
}

function Invoke-ShowWifiPasswords {
    Write-Section "Saved Wi-Fi Profiles & Passwords"
    $profiles = netsh wlan show profiles | Select-String "All User Profile" | ForEach-Object { ($_ -split ":")[1].Trim() }
    if (-not $profiles) {
        Write-Host "[INFO] No Wi-Fi profiles found (or no Wi-Fi adapter)." -ForegroundColor Yellow
        Pause-Toolkit
        return
    }
    foreach ($p in $profiles) {
        $detail = netsh wlan show profile name="$p" key=clear
        $key = ($detail | Select-String "Key Content") -replace ".*:\s*", ""
        if (-not $key) { $key = "<Open / Enterprise>" }
        Write-Host ("{0,-30} : {1}" -f $p, $key) -ForegroundColor White
    }
    Pause-Toolkit
}

function Invoke-ResetProxy {
    Write-Section "Proxy Reset & Firewall Status"
    Write-Host "[*] Current WinHTTP Proxy:" -ForegroundColor Gray
    netsh winhttp show proxy
    if (Confirm-Action "Reset WinHTTP and Windows User Proxy settings?") {
        netsh winhttp reset proxy | Out-Null
        Set-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings" -Name ProxyEnable -Value 0 -ErrorAction SilentlyContinue
        Write-Host "[DONE] Proxy disabled & reset." -ForegroundColor Green
    }
    Write-Host "`n--- Windows Firewall Profiles ---" -ForegroundColor Cyan
    Get-NetFirewallProfile -ErrorAction SilentlyContinue | Format-Table Name, Enabled -AutoSize
    Pause-Toolkit
}

# ==============================================================================
# CATEGORY 3: PRINTERS, AUDIO & DEVICES
# ==============================================================================
function Invoke-PrinterFix {
    Write-Section "Printer Spooler & Stuck Queue Fix"
    Write-Host "[*] Stopping Print Spooler..." -ForegroundColor Gray
    Stop-Service -Name Spooler -Force -ErrorAction SilentlyContinue
    $spoolFolder = "$env:SystemRoot\System32\spool\PRINTERS"
    $count = (Get-ChildItem -Path $spoolFolder -Force -ErrorAction SilentlyContinue | Measure-Object).Count
    Remove-Item -Path "$spoolFolder\*" -Force -Recurse -ErrorAction SilentlyContinue
    Write-Host "[*] Starting Print Spooler..." -ForegroundColor Gray
    Start-Service -Name Spooler -ErrorAction SilentlyContinue
    Write-Host "`n[DONE] Cleared $count stuck job(s). Status: $((Get-Service Spooler).Status)" -ForegroundColor Green
    Get-Printer -ErrorAction SilentlyContinue | Format-Table Name, PrinterStatus, PortName -AutoSize
    Pause-Toolkit
}

function Invoke-ListAndTestPrinter {
    Write-Section "Installed Printers & Test Page"
    $printers = Get-Printer -ErrorAction SilentlyContinue
    if (-not $printers) {
        Write-Host "[INFO] No printers found." -ForegroundColor Yellow
        Pause-Toolkit
        return
    }
    $i = 1
    foreach ($pr in $printers) {
        Write-Host "  [$i] $($pr.Name) | Status: $($pr.PrinterStatus) | Port: $($pr.PortName)"
        $i++
    }
    Write-Host ""
    $sel = Read-Host "Enter printer number to send a Test Page (or Enter to skip)"
    if ($sel -match "^\d+$" -and [int]$sel -ge 1 -and [int]$sel -le $printers.Count) {
        $chosen = $printers[[int]$sel - 1].Name
        Write-Host "[*] Sending test page to '$chosen'..." -ForegroundColor Cyan
        rundll32 printui.dll,PrintUIEntry /k /n "$chosen"
        Write-Host "[DONE] Test page command sent." -ForegroundColor Green
    }
    Pause-Toolkit
}

function Invoke-AudioFix {
    Write-Section "Restart Windows Audio Services"
    $svcs = @("Audiosrv", "AudioEndpointBuilder")
    foreach ($s in $svcs) {
        Write-Host "[*] Restarting $s..." -ForegroundColor Gray
        Restart-Service -Name $s -Force -ErrorAction SilentlyContinue
    }
    Get-Service -Name $svcs -ErrorAction SilentlyContinue | Format-Table Name, Status, StartType -AutoSize
    Write-Host "[DONE] Audio services restarted." -ForegroundColor Green
    Pause-Toolkit
}

function Invoke-DeviceProblems {
    Write-Section "Problem Devices & Hardware Scan"
    Write-Host "[*] Scanning for hardware changes..." -ForegroundColor Gray
    pnputil /scan-devices | Out-Null
    Write-Host "`n--- Devices with Errors (ConfigManagerErrorCode != 0) ---" -ForegroundColor Cyan
    $bad = Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 }
    if ($bad) {
        $bad | Format-Table Name, ConfigManagerErrorCode, Status -AutoSize
    } else {
        Write-Host "[OK] All devices are working properly (no driver errors)." -ForegroundColor Green
    }
    Pause-Toolkit
}

function Invoke-RestartExplorer {
    Write-Section "Restart Windows Explorer"
    Write-Host "[*] Restarting explorer.exe (Taskbar / Start Menu)..." -ForegroundColor Gray
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 1
    if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
        Start-Process explorer.exe
    }
    Write-Host "[DONE] Windows Explorer restarted." -ForegroundColor Green
    Pause-Toolkit
}

function Invoke-PrinterDriverManager {
    Write-Section "Printer Driver Manager"
    Write-Host "  [1] List Installed Printer Drivers"
    Write-Host "  [2] Install Printer Driver from Folder (.inf via pnputil)"
    Write-Host "  [3] Open Print Server Driver Properties (Add/Remove Drivers)"
    Write-Host "  [4] Open Add Printer Wizard (Network / Local)"
    Write-Host "  [0] Back" -ForegroundColor DarkGray
    $c = Read-Host "`nSelect option"
    switch ($c) {
        "1" {
            Get-PrinterDriver -ErrorAction SilentlyContinue |
                Format-Table Name, PrinterEnvironment, DriverVersion, Manufacturer -AutoSize
        }
        "2" {
            $folder = Read-Host "Enter full path to extracted driver folder (containing .inf files)"
            if (-not [string]::IsNullOrWhiteSpace($folder) -and (Test-Path $folder)) {
                Write-Host "[*] Installing .inf drivers from '$folder'..." -ForegroundColor Cyan
                pnputil /add-driver "$folder\*.inf" /subdirs /install
                Write-Host "[DONE] Driver install command finished." -ForegroundColor Green
            } else {
                Write-Host "[ERROR] Folder not found." -ForegroundColor Red
            }
        }
        "3" {
            Start-Process rundll32.exe -ArgumentList "printui.dll,PrintUIEntry /s /t2"
            Write-Host "[DONE] Opened Print Server Driver Properties." -ForegroundColor Green
        }
        "4" {
            Start-Process rundll32.exe -ArgumentList "printui.dll,PrintUIEntry /il"
            Write-Host "[DONE] Opened Add Printer Wizard." -ForegroundColor Green
        }
    }
    Pause-Toolkit
}

# ==============================================================================
# CATEGORY 4: WINDOWS REPAIR & PERFORMANCE
# ==============================================================================
function Invoke-DeepCleanup {
    Write-Section "Temp, Cache & Recycle Bin Cleanup"
    $cBefore = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").FreeSpace
    foreach ($t in @("$env:TEMP\*", "$env:SystemRoot\Temp\*", "$env:SystemRoot\Prefetch\*")) {
        Write-Host "[*] Cleaning $t ..." -ForegroundColor Gray
        Remove-Item -Path $t -Recurse -Force -ErrorAction SilentlyContinue
    }
    Write-Host "[*] Emptying Recycle Bin..." -ForegroundColor Gray
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
    $cAfter = (Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").FreeSpace
    $freedMB = [math]::Max(0, [math]::Round(($cAfter - $cBefore) / 1MB, 1))
    Write-Host "`n[DONE] Cleanup complete. Freed on C: ~$freedMB MB" -ForegroundColor Green
    Pause-Toolkit
}

function Invoke-WindowsRepair {
    Write-Section "Windows System File Repair (DISM + SFC)"
    Write-Host "[!] This may take 5-15 minutes." -ForegroundColor Yellow
    if (-not (Confirm-Action "Run DISM and SFC now?")) { return }
    Write-Host "[*] Running DISM /Online /Cleanup-Image /RestoreHealth ..." -ForegroundColor Cyan
    DISM /Online /Cleanup-Image /RestoreHealth
    Write-Host "`n[*] Running sfc /scannow ..." -ForegroundColor Cyan
    sfc /scannow
    Write-Host "`n[DONE] System repair finished." -ForegroundColor Green
    Pause-Toolkit
}

function Invoke-WindowsUpdateReset {
    Write-Section "Windows Update Reset"
    $services = @("wuauserv", "cryptSvc", "bits", "msiserver")
    Write-Host "[*] Stopping Windows Update services..." -ForegroundColor Gray
    foreach ($s in $services) { Stop-Service -Name $s -Force -ErrorAction SilentlyContinue }

    $stamp = Get-Date -Format "yyyyMMddHHmmss"
    if (Test-Path "$env:SystemRoot\SoftwareDistribution") {
        Rename-Item "$env:SystemRoot\SoftwareDistribution" "SoftwareDistribution.bak_$stamp" -ErrorAction SilentlyContinue
    }
    if (Test-Path "$env:SystemRoot\System32\catroot2") {
        Rename-Item "$env:SystemRoot\System32\catroot2" "catroot2.bak_$stamp" -ErrorAction SilentlyContinue
    }

    Write-Host "[*] Restarting Windows Update services..." -ForegroundColor Gray
    foreach ($s in $services) { Start-Service -Name $s -ErrorAction SilentlyContinue }
    Write-Host "`n[DONE] Windows Update cache reset." -ForegroundColor Green
    Pause-Toolkit
}

function Invoke-ScheduleChkdsk {
    Write-Section "Schedule Check Disk (CHKDSK on C:)"
    Write-Host "[!] This schedules a disk check on C: at the next Windows restart." -ForegroundColor Yellow
    if (Confirm-Action "Schedule CHKDSK /f /r on C: for next reboot?") {
        cmd /c "echo Y | chkdsk C: /f /r"
        Write-Host "[DONE] CHKDSK scheduled for next reboot." -ForegroundColor Green
    }
    Pause-Toolkit
}

function Invoke-ResetCaches {
    Write-Section "Reset Store, Icon & Thumbnail Cache"
    Write-Host "[*] Resetting Microsoft Store cache (wsreset)..." -ForegroundColor Gray
    Start-Process wsreset.exe -WindowStyle Hidden -ErrorAction SilentlyContinue
    Write-Host "[*] Clearing Explorer icon/thumbnail cache..." -ForegroundColor Gray
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 1
    Remove-Item "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\iconcache*" -Force -ErrorAction SilentlyContinue
    Remove-Item "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\thumbcache*" -Force -ErrorAction SilentlyContinue
    Start-Process explorer.exe
    Write-Host "[DONE] Caches cleared and Explorer restarted." -ForegroundColor Green
    Pause-Toolkit
}

# ==============================================================================
# CATEGORY 5: OFFICE, OUTLOOK & BROWSERS
# ==============================================================================
function Invoke-OfficeRepair {
    Write-Section "Microsoft Office Repair"
    $c2r = "$env:ProgramFiles\Common Files\Microsoft Shared\ClickToRun\OfficeClickToRun.exe"
    if (-not (Test-Path $c2r)) {
        $c2r = "${env:ProgramFiles(x86)}\Common Files\Microsoft Shared\ClickToRun\OfficeClickToRun.exe"
    }
    if (-not (Test-Path $c2r)) {
        Write-Host "[ERROR] Click-to-Run Office installation not found." -ForegroundColor Red
        Pause-Toolkit
        return
    }
    Write-Host "  [1] Quick Repair (Fast, Offline)"
    Write-Host "  [2] Online Repair (Thorough, Needs Internet)"
    Write-Host "  [0] Cancel"
    $mode = Read-Host "Select repair mode"
    if ($mode -eq "1") {
        Start-Process $c2r -ArgumentList "scenario=Repair platform=x64 culture=en-us RepairType=QuickRepair DisplayLevel=True"
        Write-Host "[DONE] Office Quick Repair launched." -ForegroundColor Green
    } elseif ($mode -eq "2") {
        Start-Process $c2r -ArgumentList "scenario=Repair platform=x64 culture=en-us RepairType=FullRepair DisplayLevel=True"
        Write-Host "[DONE] Office Online Repair launched." -ForegroundColor Green
    }
    Pause-Toolkit
}

function Invoke-OutlookFix {
    Write-Section "Outlook Quick Fixes"
    Write-Host "  [1] Force-Close Hung Outlook & Relaunch Normally"
    Write-Host "  [2] Force-Close & Launch Outlook in Safe Mode (Disable Add-ins)"
    Write-Host "  [3] Clear Outlook RoamCache / Temp Files"
    Write-Host "  [0] Back"
    $c = Read-Host "Select option"
    switch ($c) {
        "1" {
            Stop-Process -Name OUTLOOK -Force -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 2
            Start-Process outlook.exe -ErrorAction SilentlyContinue
            Write-Host "[DONE] Outlook restarted." -ForegroundColor Green
        }
        "2" {
            Stop-Process -Name OUTLOOK -Force -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 2
            Start-Process outlook.exe -ArgumentList "/safe" -ErrorAction SilentlyContinue
            Write-Host "[DONE] Outlook launched in Safe Mode." -ForegroundColor Green
        }
        "3" {
            Stop-Process -Name OUTLOOK -Force -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 2
            Remove-Item "$env:LOCALAPPDATA\Microsoft\Outlook\RoamCache\*" -Force -Recurse -ErrorAction SilentlyContinue
            Write-Host "[DONE] Outlook RoamCache cleared." -ForegroundColor Green
        }
    }
    Pause-Toolkit
}

function Invoke-TeamsCacheClear {
    Write-Section "Clear Microsoft Teams Cache (Classic & New)"
    if (-not (Confirm-Action "This will close Microsoft Teams and clear its cache. Continue?")) { return }
    Stop-Process -Name Teams, ms-teams -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2

    # Classic Teams
    $classic = "$env:APPDATA\Microsoft\Teams"
    if (Test-Path $classic) {
        foreach ($sub in @("Cache", "blob_storage", "databases", "GPUCache", "IndexedDB", "Local Storage", "tmp")) {
            Remove-Item (Join-Path $classic $sub) -Recurse -Force -ErrorAction SilentlyContinue
        }
        Write-Host "[*] Classic Teams cache cleared." -ForegroundColor Gray
    }
    # New Teams
    $newTeams = "$env:LOCALAPPDATA\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams"
    if (Test-Path $newTeams) {
        Remove-Item "$newTeams\*" -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "[*] New Teams cache cleared." -ForegroundColor Gray
    }
    Write-Host "[DONE] Teams cache cleared. You can reopen Teams now." -ForegroundColor Green
    Pause-Toolkit
}

function Invoke-BrowserCacheClear {
    Write-Section "Clear Chrome & Edge Cache (Safe - Keeps Passwords/Bookmarks)"
    if (-not (Confirm-Action "This will close Chrome and Edge to clear cache. Continue?")) { return }
    Stop-Process -Name chrome, msedge -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2

    $paths = @(
        "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Cache\*",
        "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Code Cache\*",
        "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Cache\*",
        "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Code Cache\*"
    )
    foreach ($p in $paths) {
        Remove-Item -Path $p -Recurse -Force -ErrorAction SilentlyContinue
    }
    Write-Host "[DONE] Chrome & Edge cache cleared." -ForegroundColor Green
    Pause-Toolkit
}

function Invoke-OfficeActivationManager {
    Write-Section "Microsoft Office License & Activation (Official)"
    $osppPaths = @(
        "$env:ProgramFiles\Microsoft Office\Office16\OSPP.VBS",
        "${env:ProgramFiles(x86)}\Microsoft Office\Office16\OSPP.VBS",
        "$env:ProgramFiles\Microsoft Office\Office15\OSPP.VBS",
        "${env:ProgramFiles(x86)}\Microsoft Office\Office15\OSPP.VBS"
    )
    $ospp = $osppPaths | Where-Object { Test-Path $_ } | Select-Object -First 1

    Write-Host "  [1] Check Office License / Activation Status (ospp.vbs /dstatus)"
    Write-Host "  [2] Enter Official Product Key & Activate"
    Write-Host "  [3] Trigger Online Activation Retry (ospp.vbs /act)"
    Write-Host "  [4] Reset Microsoft 365 Sign-In / Identity Cache (Fix Unlicensed Loop)"
    Write-Host "  [0] Back" -ForegroundColor DarkGray
    $c = Read-Host "`nSelect option"

    switch ($c) {
        "1" {
            if ($ospp) { cscript //Nologo "$ospp" /dstatus }
            else { Write-Host "[ERROR] OSPP.VBS not found. Is Office installed?" -ForegroundColor Red }
        }
        "2" {
            if (-not $ospp) {
                Write-Host "[ERROR] OSPP.VBS not found." -ForegroundColor Red
            } else {
                $key = Read-Host "Enter 25-character official Office Product Key (XXXXX-XXXXX-XXXXX-XXXXX-XXXXX)"
                if (-not [string]::IsNullOrWhiteSpace($key)) {
                    cscript //Nologo "$ospp" /inpkey:$key
                    cscript //Nologo "$ospp" /act
                }
            }
        }
        "3" {
            if ($ospp) { cscript //Nologo "$ospp" /act }
            else { Write-Host "[ERROR] OSPP.VBS not found." -ForegroundColor Red }
        }
        "4" {
            if (Confirm-Action "Close Office apps and clear M365 Identity/Token cache? User will need to sign in again.") {
                Stop-Process -Name WINWORD, EXCEL, POWERPNT, OUTLOOK, ONENOTE -Force -ErrorAction SilentlyContinue
                Start-Sleep -Seconds 2
                Remove-Item "$env:LOCALAPPDATA\Microsoft\IdentityCache" -Recurse -Force -ErrorAction SilentlyContinue
                Remove-Item "$env:LOCALAPPDATA\Microsoft\OneAuth" -Recurse -Force -ErrorAction SilentlyContinue
                Remove-Item "HKCU:\Software\Microsoft\Office\16.0\Common\Identity\Identities" -Recurse -Force -ErrorAction SilentlyContinue
                Write-Host "[DONE] M365 sign-in cache cleared. Open any Office app and sign in." -ForegroundColor Green
            }
        }
    }
    Pause-Toolkit
}

# ==============================================================================
# CATEGORY 6: ACTIVE DIRECTORY, DOMAIN & SHARES
# ==============================================================================
function Invoke-DomainAndGpo {
    Write-Section "Domain Status & Force Group Policy Update"
    $cs = Get-CimInstance Win32_ComputerSystem
    Write-Host "Part of Domain : $($cs.PartOfDomain)" -ForegroundColor White
    Write-Host "Domain/Workgrp : $($cs.Domain)" -ForegroundColor White
    Write-Host "`n[*] Running gpupdate /force ..." -ForegroundColor Cyan
    gpupdate /force
    Pause-Toolkit
}

function Invoke-DomainTrustAndTime {
    Write-Section "Domain Trust Verification & Time Sync"
    $cs = Get-CimInstance Win32_ComputerSystem
    if ($cs.PartOfDomain) {
        Write-Host "[*] Testing Secure Channel with Domain ($($cs.Domain))..." -ForegroundColor Cyan
        nltest /sc_verify:$($cs.Domain)
    } else {
        Write-Host "[INFO] PC is not joined to an Active Directory domain." -ForegroundColor Yellow
    }
    Write-Host "`n[*] Resyncing Windows Time (w32tm)..." -ForegroundColor Cyan
    Start-Service w32time -ErrorAction SilentlyContinue
    w32tm /resync /force
    Pause-Toolkit
}

function Invoke-NetworkDrivesCheck {
    Write-Section "Mapped Network Drives & SMB Connections"
    Write-Host "--- Current Mapped Drives (net use) ---" -ForegroundColor Cyan
    net use
    Write-Host ""
    if (Confirm-Action "Clear all cached/stale SMB connections (net use * /delete /y)?") {
        net use * /delete /y
        Write-Host "[DONE] Cleared all mapped network connections." -ForegroundColor Green
    }
    Pause-Toolkit
}

function Invoke-LocalAdminsCheck {
    Write-Section "Local Administrators Group Members"
    Get-LocalGroupMember -Group "Administrators" -ErrorAction SilentlyContinue |
        Format-Table Name, ObjectClass, PrincipalSource -AutoSize
    Pause-Toolkit
}

# ==============================================================================
# CATEGORY 7: SOFTWARE INSTALLER & UPDATES (WINGET)
# ==============================================================================
function Invoke-InstallBundle {
    Write-Section "Install Essentials Bundle (Chrome + 7-Zip + Adobe Reader + VLC)"
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host "[ERROR] winget is not available on this machine." -ForegroundColor Red
        Pause-Toolkit
        return
    }
    foreach ($id in @("Google.Chrome", "7zip.7zip", "Adobe.Acrobat.Reader.64-bit", "VideoLAN.VLC")) {
        Write-Host "[*] Installing $id ..." -ForegroundColor Cyan
        winget install --id $id -e --silent --accept-package-agreements --accept-source-agreements
    }
    Write-Host "`n[DONE] Essentials bundle finished." -ForegroundColor Green
    Pause-Toolkit
}

function Invoke-PickAppInstall {
    Write-Section "Install Individual App (Winget)"
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host "[ERROR] winget is not available on this machine." -ForegroundColor Red
        Pause-Toolkit
        return
    }
    $apps = @(
        @{ Key = "1"; Name = "Google Chrome";             Id = "Google.Chrome" },
        @{ Key = "2"; Name = "Mozilla Firefox";           Id = "Mozilla.Firefox" },
        @{ Key = "3"; Name = "7-Zip";                     Id = "7zip.7zip" },
        @{ Key = "4"; Name = "Adobe Acrobat Reader 64";   Id = "Adobe.Acrobat.Reader.64-bit" },
        @{ Key = "5"; Name = "VLC Media Player";          Id = "VideoLAN.VLC" },
        @{ Key = "6"; Name = "AnyDesk";                   Id = "AnyDesk.AnyDesk" },
        @{ Key = "7"; Name = "Zoom Workplace";            Id = "Zoom.Zoom" },
        @{ Key = "8"; Name = "Notepad++";                 Id = "Notepad++.Notepad++" },
        @{ Key = "9"; Name = "VC++ Redistributable x64";  Id = "Microsoft.VCRedist.2015+.x64" }
    )
    foreach ($a in $apps) { Write-Host "  [$($a.Key)] $($a.Name)" }
    Write-Host "  [0] Back" -ForegroundColor Gray
    $sel = Read-Host "`nSelect app"
    $picked = $apps | Where-Object { $_.Key -eq $sel }
    if ($picked) {
        Write-Host "[*] Installing $($picked.Name)..." -ForegroundColor Cyan
        winget install --id $picked.Id -e --silent --accept-package-agreements --accept-source-agreements
        Pause-Toolkit
    }
}

function Invoke-UpgradeAllApps {
    Write-Section "Upgrade All Installed Apps (Winget)"
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host "[ERROR] winget is not available on this machine." -ForegroundColor Red
        Pause-Toolkit
        return
    }
    if (Confirm-Action "Upgrade all winget-supported apps silently?") {
        winget upgrade --all --silent --accept-package-agreements --accept-source-agreements
        Write-Host "`n[DONE] Upgrade pass complete." -ForegroundColor Green
    }
    Pause-Toolkit
}

function Invoke-ExportInstalledApps {
    Write-Section "Export Installed Programs List"
    $out = Join-Path ([Environment]::GetFolderPath("Desktop")) "Installed-Apps_$($env:COMPUTERNAME).txt"
    $regPaths = @(
        "HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*"
    )
    $list = Get-ItemProperty $regPaths -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName } |
        Select-Object DisplayName, DisplayVersion, Publisher |
        Sort-Object DisplayName -Unique

    $list | Format-Table -AutoSize | Out-String -Width 200 | Set-Content -Path $out -Encoding UTF8
    Write-Host "[DONE] Exported $($list.Count) programs to: $out" -ForegroundColor Green
    Start-Process notepad.exe $out
    Pause-Toolkit
}

# ==============================================================================
# CATEGORY 8: ADMIN, BACKUP & QUICK UTILITIES
# ==============================================================================
function Invoke-BitLockerCheck {
    Write-Section "BitLocker Status & Recovery Key"
    manage-bde -status
    Write-Host ""
    if (Confirm-Action "Display BitLocker Recovery Key for C: (if encrypted)?") {
        manage-bde -protectors -get C:
    }
    Pause-Toolkit
}

function Invoke-UserProfileBackup {
    Write-Section "Fast User Profile Backup (Robocopy)"
    Write-Host "Backs up: Desktop, Documents, Downloads, Pictures, Favorites" -ForegroundColor Gray
    $dest = Read-Host "Enter destination backup folder (e.g. D:\Backup_$env:USERNAME)"
    if ([string]::IsNullOrWhiteSpace($dest)) { return }

    $folders = @("Desktop", "Documents", "Downloads", "Pictures", "Favorites")
    foreach ($f in $folders) {
        $src = Join-Path $env:USERPROFILE $f
        $dst = Join-Path $dest $f
        if (Test-Path $src) {
            Write-Host "[*] Backing up $f ..." -ForegroundColor Cyan
            robocopy "$src" "$dst" /E /R:1 /W:1 /NP /NFL /NDL | Out-Null
        }
    }
    Write-Host "`n[DONE] User profile backup saved to: $dest" -ForegroundColor Green
    Pause-Toolkit
}

function Invoke-LocalUsersManager {
    Write-Section "Local Users Overview"
    Get-LocalUser -ErrorAction SilentlyContinue |
        Format-Table Name, Enabled, PasswordLastSet, LastLogon -AutoSize
    Write-Host "  [1] Enable / Unlock a Local User"
    Write-Host "  [0] Back" -ForegroundColor DarkGray
    $c = Read-Host "`nSelect option"
    if ($c -eq "1") {
        $u = Read-Host "Enter exact local username"
        if (-not [string]::IsNullOrWhiteSpace($u)) {
            Enable-LocalUser -Name $u -ErrorAction SilentlyContinue
            Write-Host "[DONE] Enabled user '$u' (if it existed)." -ForegroundColor Green
        }
    }
    Pause-Toolkit
}

function Invoke-QuickAdminLaunchers {
    Write-Section "Quick Windows Admin Tools Launcher"
    Write-Host "  [1] Device Manager (devmgmt.msc)"
    Write-Host "  [2] Disk Management (diskmgmt.msc)"
    Write-Host "  [3] Services (services.msc)"
    Write-Host "  [4] Event Viewer (eventvwr.msc)"
    Write-Host "  [5] Network Connections (ncpa.cpl)"
    Write-Host "  [6] Programs & Features (appwiz.cpl)"
    Write-Host "  [7] System Properties / Domain Join (sysdm.cpl)"
    Write-Host "  [0] Back" -ForegroundColor DarkGray
    $c = Read-Host "`nLaunch tool"
    switch ($c) {
        "1" { Start-Process devmgmt.msc }
        "2" { Start-Process diskmgmt.msc }
        "3" { Start-Process services.msc }
        "4" { Start-Process eventvwr.msc }
        "5" { Start-Process ncpa.cpl }
        "6" { Start-Process appwiz.cpl }
        "7" { Start-Process sysdm.cpl }
    }
}

# ==============================================================================
# CATEGORY 9: USED LAPTOP / PC BUYER INSPECTION SUITE
# ==============================================================================
function Invoke-UsedPCFullReport {
    Write-Section "Used Laptop / PC Full Buyer Inspection Report"
    $cs   = Get-CimInstance Win32_ComputerSystem
    $bios = Get-CimInstance Win32_BIOS
    $cpu  = Get-CimInstance Win32_Processor | Select-Object -First 1
    $os   = Get-CimInstance Win32_OperatingSystem
    $safeModel = ($cs.Model -replace '[^a-zA-Z0-9_-]', '_')
    $desktop = [Environment]::GetFolderPath("Desktop")
    $reportPath = Join-Path $desktop "BuyerCheck_${safeModel}_$(Get-Date -Format 'yyyyMMdd_HHmm').txt"

    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("============ USED LAPTOP / PC BUYER INSPECTION ============")
    [void]$sb.AppendLine("Date     : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')")
    [void]$sb.AppendLine("Model    : $($cs.Manufacturer) $($cs.Model)")
    [void]$sb.AppendLine("Serial   : $($bios.SerialNumber) | BIOS: $($bios.SMBIOSBIOSVersion) ($($bios.ReleaseDate))")
    [void]$sb.AppendLine("OS       : $($os.Caption) (Build $($os.BuildNumber))")
    [void]$sb.AppendLine("")

    # CPU
    Write-Host "[*] Inspecting CPU & RAM slots..." -ForegroundColor Gray
    [void]$sb.AppendLine("--- [CPU] ---")
    [void]$sb.AppendLine("Processor : $($cpu.Name)")
    [void]$sb.AppendLine("Cores     : $($cpu.NumberOfCores) Physical / $($cpu.NumberOfLogicalProcessors) Logical | MaxClock: $($cpu.MaxClockSpeed) MHz")
    [void]$sb.AppendLine("")

    # RAM (Per-Stick + Total Slots)
    $ramArray = Get-CimInstance Win32_PhysicalMemoryArray -ErrorAction SilentlyContinue | Select-Object -First 1
    $ramSticks = Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue
    $totalRamGB = [math]::Round(($ramSticks | Measure-Object -Property Capacity -Sum).Sum / 1GB, 1)
    [void]$sb.AppendLine("--- [RAM ($totalRamGB GB Total | Used: $($ramSticks.Count) / $($ramArray.MemoryDevices) Slots)] ---")
    foreach ($r in $ramSticks) {
        $gb = [math]::Round($r.Capacity / 1GB, 1)
        [void]$sb.AppendLine("Slot: $($r.DeviceLocator) | $gb GB | $($r.Speed) MHz | $($r.Manufacturer) | $($r.PartNumber)")
    }
    [void]$sb.AppendLine("")

    # GPUs (Accurate 64-bit VRAM from Registry + WMI)
    Write-Host "[*] Inspecting GPU(s)..." -ForegroundColor Gray
    [void]$sb.AppendLine("--- [GRAPHICS / GPU] ---")
    $gpuReg = Get-ItemProperty "HKLM:\SYSTEM\ControlSet001\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*" -ErrorAction SilentlyContinue |
              Where-Object { $_.DriverDesc }
    if ($gpuReg) {
        foreach ($g in $gpuReg) {
            $vramBytes = $g.'HardwareInformation.qwMemorySize'
            if (-not $vramBytes) { $vramBytes = $g.'HardwareInformation.MemorySize' }
            $vramStr = if ($vramBytes -and ($vramBytes -is [int64] -or $vramBytes -is [int32])) {
                "$([math]::Round($vramBytes / 1GB, 2)) GB VRAM"
            } else { "Shared/Unknown VRAM" }
            [void]$sb.AppendLine("GPU : $($g.DriverDesc) | $vramStr | Driver: $($g.DriverVersion)")
        }
    } else {
        foreach ($g in (Get-CimInstance Win32_VideoController)) {
            [void]$sb.AppendLine("GPU : $($g.Name) | Driver: $($g.DriverVersion)")
        }
    }
    [void]$sb.AppendLine("")

    # Storage & Wear/Health
    Write-Host "[*] Inspecting Storage Health & Wear..." -ForegroundColor Gray
    [void]$sb.AppendLine("--- [STORAGE & SSD/HDD HEALTH] ---")
    foreach ($disk in (Get-PhysicalDisk -ErrorAction SilentlyContinue)) {
        $sizeGB = [math]::Round($disk.Size / 1GB, 0)
        $rel = $disk | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue
        $extra = ""
        if ($rel) {
            if ($null -ne $rel.Wear) { $extra += " | Wear: $($rel.Wear)%" }
            if ($null -ne $rel.PowerOnHours) { $extra += " | Hours: $($rel.PowerOnHours)h" }
            if ($null -ne $rel.Temperature) { $extra += " | Temp: $($rel.Temperature)C" }
            if ($null -ne $rel.ReadErrorsTotal) { $extra += " | ReadErr: $($rel.ReadErrorsTotal)" }
        }
        [void]$sb.AppendLine("$($disk.FriendlyName) ($($disk.MediaType), $sizeGB GB) | Health: $($disk.HealthStatus)$extra")
    }
    [void]$sb.AppendLine("")

    # Battery Health %
    Write-Host "[*] Inspecting Battery Health & Cycle Count..." -ForegroundColor Gray
    [void]$sb.AppendLine("--- [BATTERY HEALTH] ---")
    $batStatic = Get-CimInstance -Namespace root\wmi -ClassName BatteryStaticData -ErrorAction SilentlyContinue | Select-Object -First 1
    $batFull   = Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity -ErrorAction SilentlyContinue | Select-Object -First 1
    $batCycle  = Get-CimInstance -Namespace root\wmi -ClassName BatteryCycleCount -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($batStatic -and $batFull -and $batStatic.DesignedCapacity -gt 0) {
        $healthPct = [math]::Round(($batFull.FullChargedCapacity / $batStatic.DesignedCapacity) * 100, 1)
        $verdict = if ($healthPct -ge 80) { "GOOD" } elseif ($healthPct -ge 60) { "FAIR" } else { "WEAK - REPLACE SOON" }
        [void]$sb.AppendLine("Designed Capacity : $($batStatic.DesignedCapacity) mWh")
        [void]$sb.AppendLine("Full Charge Cap.  : $($batFull.FullChargedCapacity) mWh")
        [void]$sb.AppendLine("Battery Health    : $healthPct% ($verdict)")
        if ($batCycle) { [void]$sb.AppendLine("Cycle Count       : $($batCycle.CycleCount)") }
        $batHtml = Join-Path $desktop "battery-report.html"
        powercfg /batteryreport /output "$batHtml" | Out-Null
        [void]$sb.AppendLine("Detailed HTML     : $batHtml")
    } else {
        [void]$sb.AppendLine("No laptop battery detected (or battery info unavailable).")
    }
    [void]$sb.AppendLine("")

    # Security / Company Lock Check (MDM / Autopilot / Domain / TPM)
    Write-Host "[*] Checking Company Lock (MDM/AzureAD/Domain), TPM & Drivers..." -ForegroundColor Gray
    [void]$sb.AppendLine("--- [COMPANY LOCK / MDM / SECURITY CHECK] ---")
    [void]$sb.AppendLine("Domain Joined : $($cs.PartOfDomain) ($($cs.Domain))")
    $dsreg = dsregcmd /status 2>$null | Select-String "AzureAdJoined|EnterpriseJoined|DomainJoined|TenantName|MdmUrl"
    if ($dsreg) {
        foreach ($line in $dsreg) { [void]$sb.AppendLine($line.ToString().Trim()) }
    }
    $tpm = Get-Tpm -ErrorAction SilentlyContinue
    if ($tpm) {
        [void]$sb.AppendLine("TPM Present   : $($tpm.TpmPresent) | Ready: $($tpm.TpmReady)")
    }
    [void]$sb.AppendLine("")

    # Device Manager Problem Devices
    [void]$sb.AppendLine("--- [DEVICE MANAGER ERRORS] ---")
    $badDevs = Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -ne 0 }
    if ($badDevs) {
        foreach ($bd in $badDevs) {
            [void]$sb.AppendLine("[ERROR $($bd.ConfigManagerErrorCode)] $($bd.Name)")
        }
    } else {
        [void]$sb.AppendLine("OK - All hardware devices have working drivers.")
    }

    $reportText = $sb.ToString()
    Set-Content -Path $reportPath -Value $reportText -Encoding UTF8
    Write-Host ""
    Write-Host $reportText -ForegroundColor White
    Write-Host "[SUCCESS] Buyer Inspection Report saved to: $reportPath" -ForegroundColor Green
    Pause-Toolkit
}

function Invoke-DeadPixelTest {
    Write-Section "Fullscreen Dead Pixel & Screen Test"
    Write-Host "[*] Instructions:" -ForegroundColor Yellow
    Write-Host "    - Click mouse or press SPACE/ENTER to cycle colors (Red, Green, Blue, White, Black, Gray)." -ForegroundColor White
    Write-Host "    - Look closely for dead/stuck pixels, bright spots, or backlight bleed." -ForegroundColor White
    Write-Host "    - Press ESC at any time to exit." -ForegroundColor Cyan
    Pause-Toolkit

    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    $colors = @(
        [System.Drawing.Color]::Red,
        [System.Drawing.Color]::Lime,
        [System.Drawing.Color]::Blue,
        [System.Drawing.Color]::White,
        [System.Drawing.Color]::Black,
        [System.Drawing.Color]::Gray
    )
    $script:colorIdx = 0

    $form = New-Object System.Windows.Forms.Form
    $form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $form.WindowState     = [System.Windows.Forms.FormWindowState]::Maximized
    $form.TopMost         = $true
    $form.BackColor       = $colors[0]
    $form.KeyPreview      = $true

    $nextColor = {
        $script:colorIdx = ($script:colorIdx + 1) % $colors.Count
        $form.BackColor = $colors[$script:colorIdx]
    }

    $form.Add_Click($nextColor)
    $form.Add_KeyDown({
        param($sender, $e)
        if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Escape) {
            $form.Close()
        } else {
            & $nextColor
        }
    })

    [void]$form.ShowDialog()
    $form.Dispose()
}

function Invoke-KeyboardTester {
    Write-Section "Interactive Keyboard Tester"
    Write-Host "[*] Opening Keyboard Tester window. Press every key to verify it registers." -ForegroundColor Cyan

    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    $form = New-Object System.Windows.Forms.Form
    $form.Text = "Keyboard Tester (Press ESC twice or click X to close)"
    $form.Size = New-Object System.Drawing.Size(640, 420)
    $form.StartPosition = "CenterScreen"
    $form.TopMost = $true
    $form.KeyPreview = $true

    $lblCurrent = New-Object System.Windows.Forms.Label
    $lblCurrent.Text = "Press any key..."
    $lblCurrent.Font = New-Object System.Drawing.Font("Segoe UI", 24, [System.Drawing.FontStyle]::Bold)
    $lblCurrent.ForeColor = [System.Drawing.Color]::DarkBlue
    $lblCurrent.Location = New-Object System.Drawing.Point(20, 15)
    $lblCurrent.Size = New-Object System.Drawing.Size(580, 55)

    $lblCount = New-Object System.Windows.Forms.Label
    $lblCount.Text = "Unique keys tested: 0"
    $lblCount.Font = New-Object System.Drawing.Font("Segoe UI", 11)
    $lblCount.Location = New-Object System.Drawing.Point(20, 75)
    $lblCount.Size = New-Object System.Drawing.Size(400, 25)

    $txtLog = New-Object System.Windows.Forms.TextBox
    $txtLog.Multiline = $true
    $txtLog.ReadOnly = $true
    $txtLog.ScrollBars = "Vertical"
    $txtLog.Font = New-Object System.Drawing.Font("Consolas", 11)
    $txtLog.Location = New-Object System.Drawing.Point(20, 110)
    $txtLog.Size = New-Object System.Drawing.Size(585, 220)

    $btnClear = New-Object System.Windows.Forms.Button
    $btnClear.Text = "Clear"
    $btnClear.Location = New-Object System.Drawing.Point(20, 340)
    $btnClear.Size = New-Object System.Drawing.Size(100, 30)

    $tested = New-Object System.Collections.Generic.HashSet[string]

    $btnClear.Add_Click({
        $tested.Clear()
        $txtLog.Text = ""
        $lblCurrent.Text = "Press any key..."
        $lblCount.Text = "Unique keys tested: 0"
    })

    $form.Add_KeyDown({
        param($sender, $e)
        $k = $e.KeyCode.ToString()
        $lblCurrent.Text = "Key: $k (Code: $($e.KeyValue))"
        [void]$tested.Add($k)
        $lblCount.Text = "Unique keys tested: $($tested.Count)"
        $txtLog.Text = ($tested -join "  |  ")
        $e.SuppressKeyPress = $true
    })

    $form.Controls.AddRange(@($lblCurrent, $lblCount, $txtLog, $btnClear))
    [void]$form.ShowDialog()
    $form.Dispose()
}

function Invoke-AudioCameraTest {
    Write-Section "Speakers, Microphone & Webcam Quick Test"
    Write-Host "[*] Playing test tones on speakers..." -ForegroundColor Cyan
    [Console]::Beep(600, 300)
    Start-Sleep -Milliseconds 150
    [Console]::Beep(900, 300)
    Start-Sleep -Milliseconds 150
    [Console]::Beep(1200, 400)

    Write-Host "[*] Opening Windows Sound Settings (check Speakers & Mic meter)..." -ForegroundColor Gray
    Start-Process "ms-settings:sound"
    Write-Host "[*] Opening Windows Camera app (check Webcam)..." -ForegroundColor Gray
    Start-Process "microsoft.windows.camera:" -ErrorAction SilentlyContinue

    Write-Host "`n[DONE] Verify speakers, mic bar, and webcam preview in the opened windows." -ForegroundColor Green
    Pause-Toolkit
}

function Invoke-CpuDiskStressTest {
    Write-Section "Quick CPU Stress (20s) & Disk Speed Benchmark"
    Write-Host "  [1] Run 20-Second Multi-Core CPU Stress Test (Test Cooling/Fan/Stability)"
    Write-Host "  [2] Run Disk Read/Write Speed Benchmark (winsat disk -drive C)"
    Write-Host "  [0] Back" -ForegroundColor DarkGray
    $c = Read-Host "`nSelect test"

    if ($c -eq "1") {
        $cores = [Environment]::ProcessorCount
        Write-Host "[*] Loading all $cores logical CPU threads for 20 seconds..." -ForegroundColor Yellow
        Write-Host "    Listen for fan noise/rattling and check chassis heat." -ForegroundColor Gray
        $jobs = @()
        for ($i = 0; $i -lt $cores; $i++) {
            $jobs += Start-Job -ScriptBlock {
                $end = (Get-Date).AddSeconds(20)
                $x = 1.0
                while ((Get-Date) -lt $end) { $x = [math]::Sqrt($x + 12345.6789) }
            }
        }
        for ($s = 20; $s -gt 0; $s -= 5) {
            $tempInfo = ""
            $tz = Get-CimInstance -Namespace root\wmi -ClassName MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($tz) {
                $tempC = [math]::Round(($tz.CurrentTemperature - 2732) / 10, 1)
                $tempInfo = " | ACPI Temp: ${tempC}C"
            }
            Write-Host "    Running... ${s}s remaining$tempInfo" -ForegroundColor Cyan
            Start-Sleep -Seconds 5
        }
        $jobs | Wait-Job | Remove-Job -Force
        Write-Host "[DONE] 20-second CPU stress test completed without crash." -ForegroundColor Green
    } elseif ($c -eq "2") {
        Write-Host "[*] Benchmarking Drive C: sequential & random read/write speed..." -ForegroundColor Cyan
        winsat disk -drive C
    }
    Pause-Toolkit
}

function Invoke-PortsAndWirelessCheck {
    Write-Section "USB Ports, Wi-Fi & Bluetooth Check"
    Write-Host "--- Wi-Fi Adapter & Nearby Networks ---" -ForegroundColor Cyan
    netsh wlan show interfaces
    Write-Host "`n--- Bluetooth Devices / Radios ---" -ForegroundColor Cyan
    $bt = Get-PnpDevice -Class Bluetooth -ErrorAction SilentlyContinue
    if ($bt) {
        $bt | Format-Table FriendlyName, Status -AutoSize
    } else {
        Write-Host "[WARNING] No Bluetooth adapter detected!" -ForegroundColor Yellow
    }

    Write-Host "--- Currently Connected USB Storage / Input Devices ---" -ForegroundColor Cyan
    Get-PnpDevice -PresentOnly | Where-Object { $_.InstanceId -match "^USB\\" } |
        Select-Object FriendlyName, Status | Format-Table -AutoSize
    Write-Host "[TIP] Plug a USB flash drive into each USB port one by one to verify all ports work." -ForegroundColor Gray
    Pause-Toolkit
}

# ==============================================================================
# SUBMENUS
# ==============================================================================
function Show-DiagnosticsMenu {
    do {
        Write-MenuHeader "CATEGORY 1: DIAGNOSTICS & REPORTING"
        Write-Host "  [1] Full System Diagnostic Report (Auto-Copy for AI)" -ForegroundColor Green
        Write-Host "  [2] Hardware, Disk Health (SMART) & Battery Report"
        Write-Host "  [3] Last 20 Critical/Error Event Logs"
        Write-Host "  [4] Startup Programs & Top Resource Processes"
        Write-Host "  [5] Windows Activation & License Status"
        Write-Host "  [0] Back to Main Menu" -ForegroundColor DarkGray
        $c = Read-Host "`nChoose [0-5]"
        switch ($c) {
            "1" { Invoke-DiagnosticReport }
            "2" { Invoke-HardwareCheck }
            "3" { Invoke-RecentEventErrors }
            "4" { Invoke-StartupAndProcesses }
            "5" { Invoke-ActivationStatus }
        }
    } while ($c -ne "0")
}

function Show-NetworkMenu {
    do {
        Write-MenuHeader "CATEGORY 2: NETWORK & CONNECTIVITY"
        Write-Host "  [1] Full Network Repair (Flush DNS / Renew IP / Winsock)" -ForegroundColor Green
        Write-Host "  [2] Quick Network Info (Local IP, Gateway, DNS, Public IP)"
        Write-Host "  [3] Connectivity & TCP Port Tester"
        Write-Host "  [4] Show Saved Wi-Fi Passwords"
        Write-Host "  [5] Reset Proxy & Check Firewall Status"
        Write-Host "  [0] Back to Main Menu" -ForegroundColor DarkGray
        $c = Read-Host "`nChoose [0-5]"
        switch ($c) {
            "1" { Invoke-NetworkRepair }
            "2" { Invoke-NetworkInfo }
            "3" { Invoke-ConnectivityTester }
            "4" { Invoke-ShowWifiPasswords }
            "5" { Invoke-ResetProxy }
        }
    } while ($c -ne "0")
}

function Show-DevicesMenu {
    do {
        Write-MenuHeader "CATEGORY 3: PRINTERS, AUDIO & DEVICES"
        Write-Host "  [1] Printer Spooler Fix (Clear Stuck Queue)" -ForegroundColor Green
        Write-Host "  [2] List Printers & Send Test Page"
        Write-Host "  [3] Restart Audio Services (Fix No Sound)"
        Write-Host "  [4] Scan Hardware & List Driver Errors"
        Write-Host "  [5] Restart Windows Explorer (Fix Frozen Taskbar)"
        Write-Host "  [6] Printer Driver Manager (List / Install .inf / Wizard)" -ForegroundColor Cyan
        Write-Host "  [0] Back to Main Menu" -ForegroundColor DarkGray
        $c = Read-Host "`nChoose [0-6]"
        switch ($c) {
            "1" { Invoke-PrinterFix }
            "2" { Invoke-ListAndTestPrinter }
            "3" { Invoke-AudioFix }
            "4" { Invoke-DeviceProblems }
            "5" { Invoke-RestartExplorer }
            "6" { Invoke-PrinterDriverManager }
        }
    } while ($c -ne "0")
}

function Show-RepairMenu {
    do {
        Write-MenuHeader "CATEGORY 4: WINDOWS REPAIR & PERFORMANCE"
        Write-Host "  [1] Temp, Cache & Recycle Bin Deep Cleanup" -ForegroundColor Green
        Write-Host "  [2] Windows System File Repair (DISM + SFC)"
        Write-Host "  [3] Windows Update Reset (SoftwareDistribution / catroot2)"
        Write-Host "  [4] Schedule Check Disk (CHKDSK /f /r on C:)"
        Write-Host "  [5] Reset Store, Icon & Thumbnail Cache"
        Write-Host "  [0] Back to Main Menu" -ForegroundColor DarkGray
        $c = Read-Host "`nChoose [0-5]"
        switch ($c) {
            "1" { Invoke-DeepCleanup }
            "2" { Invoke-WindowsRepair }
            "3" { Invoke-WindowsUpdateReset }
            "4" { Invoke-ScheduleChkdsk }
            "5" { Invoke-ResetCaches }
        }
    } while ($c -ne "0")
}

function Show-OfficeBrowsersMenu {
    do {
        Write-MenuHeader "CATEGORY 5: OFFICE, OUTLOOK & BROWSERS"
        Write-Host "  [1] Launch Microsoft Office Quick / Online Repair"
        Write-Host "  [2] Outlook Quick Fixes (Force Close / Safe Mode / RoamCache)"
        Write-Host "  [3] Clear Microsoft Teams Cache (Classic & New)"
        Write-Host "  [4] Clear Chrome & Edge Cache (Keeps Passwords/Bookmarks)"
        Write-Host "  [5] Office License & Activation Manager (Official / M365 Fix)" -ForegroundColor Cyan
        Write-Host "  [0] Back to Main Menu" -ForegroundColor DarkGray
        $c = Read-Host "`nChoose [0-5]"
        switch ($c) {
            "1" { Invoke-OfficeRepair }
            "2" { Invoke-OutlookFix }
            "3" { Invoke-TeamsCacheClear }
            "4" { Invoke-BrowserCacheClear }
            "5" { Invoke-OfficeActivationManager }
        }
    } while ($c -ne "0")
}

function Show-DomainMenu {
    do {
        Write-MenuHeader "CATEGORY 6: ACTIVE DIRECTORY, DOMAIN & SHARES"
        Write-Host "  [1] Domain Status & Force Group Policy Update (gpupdate)"
        Write-Host "  [2] Verify Domain Trust & Sync Windows Time"
        Write-Host "  [3] Check / Clear Mapped Network Drives (net use)"
        Write-Host "  [4] Check Local Administrators Group Members"
        Write-Host "  [0] Back to Main Menu" -ForegroundColor DarkGray
        $c = Read-Host "`nChoose [0-4]"
        switch ($c) {
            "1" { Invoke-DomainAndGpo }
            "2" { Invoke-DomainTrustAndTime }
            "3" { Invoke-NetworkDrivesCheck }
            "4" { Invoke-LocalAdminsCheck }
        }
    } while ($c -ne "0")
}

function Show-SoftwareMenu {
    do {
        Write-MenuHeader "CATEGORY 7: SOFTWARE INSTALLER & UPDATES"
        Write-Host "  [1] Install Essentials Bundle (Chrome + 7-Zip + Adobe + VLC)" -ForegroundColor Green
        Write-Host "  [2] Pick Individual App to Install (Winget)"
        Write-Host "  [3] Upgrade All Installed Apps (winget upgrade --all)"
        Write-Host "  [4] Export List of Installed Programs to Desktop"
        Write-Host "  [0] Back to Main Menu" -ForegroundColor DarkGray
        $c = Read-Host "`nChoose [0-4]"
        switch ($c) {
            "1" { Invoke-InstallBundle }
            "2" { Invoke-PickAppInstall }
            "3" { Invoke-UpgradeAllApps }
            "4" { Invoke-ExportInstalledApps }
        }
    } while ($c -ne "0")
}

function Show-AdminToolsMenu {
    do {
        Write-MenuHeader "CATEGORY 8: ADMIN, BACKUP & QUICK UTILITIES"
        Write-Host "  [1] BitLocker Status & Recovery Key Viewer" -ForegroundColor Cyan
        Write-Host "  [2] Fast User Profile Backup (Desktop/Docs/Downloads/Pics)" -ForegroundColor Green
        Write-Host "  [3] Local Users Overview & Unlock"
        Write-Host "  [4] Quick Admin Tools Launcher (Device/Disk/Services/ncpa)"
        Write-Host "  [0] Back to Main Menu" -ForegroundColor DarkGray
        $c = Read-Host "`nChoose [0-4]"
        switch ($c) {
            "1" { Invoke-BitLockerCheck }
            "2" { Invoke-UserProfileBackup }
            "3" { Invoke-LocalUsersManager }
            "4" { Invoke-QuickAdminLaunchers }
        }
    } while ($c -ne "0")
}

function Show-UsedPCMenu {
    do {
        Write-MenuHeader "CATEGORY 9: USED LAPTOP / PC BUYER INSPECTION"
        Write-Host "  [1] Full Buyer Inspection Report (Specs, Battery %, SSD Wear, MDM Lock)" -ForegroundColor Green
        Write-Host "  [2] Fullscreen Dead Pixel & Screen Color Test" -ForegroundColor Cyan
        Write-Host "  [3] Interactive Keyboard Key Tester" -ForegroundColor Cyan
        Write-Host "  [4] Speakers, Microphone & Webcam Quick Test"
        Write-Host "  [5] CPU 20s Stress Test & SSD/HDD Speed Benchmark"
        Write-Host "  [6] USB Ports, Wi-Fi & Bluetooth Check"
        Write-Host "  [0] Back to Main Menu" -ForegroundColor DarkGray
        $c = Read-Host "`nChoose [0-6]"
        switch ($c) {
            "1" { Invoke-UsedPCFullReport }
            "2" { Invoke-DeadPixelTest }
            "3" { Invoke-KeyboardTester }
            "4" { Invoke-AudioCameraTest }
            "5" { Invoke-CpuDiskStressTest }
            "6" { Invoke-PortsAndWirelessCheck }
        }
    } while ($c -ne "0")
}

# ==============================================================================
# MAIN MENU LOOP
# ==============================================================================
if (-not (Test-IsAdmin)) {
    Write-Host "[WARNING] Not running as Administrator. Some tools may fail." -ForegroundColor Red
    Start-Sleep -Seconds 2
}

do {
    Write-MenuHeader "IT SUPPORT TOOLKIT v2.2 (MAIN MENU)"
    Write-Host "  [Q] Quick Full Diagnostic Report (Copy & Paste to AI)" -ForegroundColor Green
    Write-Host ("-" * 64) -ForegroundColor DarkGray
    Write-Host "  [1] Diagnostics & Reporting        (Report, Disk/Battery, Logs)" -ForegroundColor White
    Write-Host "  [2] Network & Connectivity         (Repair, IP, Port, Wi-Fi, Proxy)" -ForegroundColor White
    Write-Host "  [3] Printers, Audio & Devices      (Spooler, Drivers, Sound, Explorer)" -ForegroundColor White
    Write-Host "  [4] Windows Repair & Performance   (Cleanup, DISM/SFC, Update, CHKDSK)" -ForegroundColor White
    Write-Host "  [5] Office, Outlook & Browsers     (Repair, License, Outlook, Teams)" -ForegroundColor White
    Write-Host "  [6] Active Directory & Shares      (GPO, Trust/Time, Drives, Admins)" -ForegroundColor White
    Write-Host "  [7] Software Installer & Updates   (Winget Bundle, Apps, Export)" -ForegroundColor White
    Write-Host "  [8] Admin, Backup & Utilities      (BitLocker, Backup, Users, MSC)" -ForegroundColor White
    Write-Host "  [9] Used Laptop / PC Buyer Test    (Screen, Keys, Battery%, SSD, MDM)" -ForegroundColor Yellow
    Write-Host "  [0] Exit" -ForegroundColor DarkGray
    Write-Host ("=" * 64) -ForegroundColor Cyan

    $choice = Read-Host "`nSelect category [Q, 1-9, 0]"
    switch ($choice.ToUpper()) {
        "Q" { Invoke-DiagnosticReport }
        "1" { Show-DiagnosticsMenu }
        "2" { Show-NetworkMenu }
        "3" { Show-DevicesMenu }
        "4" { Show-RepairMenu }
        "5" { Show-OfficeBrowsersMenu }
        "6" { Show-DomainMenu }
        "7" { Show-SoftwareMenu }
        "8" { Show-AdminToolsMenu }
        "9" { Show-UsedPCMenu }
        "0" { Write-Host "Exiting IT Toolkit..." -ForegroundColor Gray }
        default { Write-Host "Invalid choice." -ForegroundColor Red; Start-Sleep -Seconds 1 }
    }
} while ($choice -ne "0")
