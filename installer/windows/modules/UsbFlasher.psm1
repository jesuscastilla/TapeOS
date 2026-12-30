#Requires -Version 5.1
<#
.SYNOPSIS
    Modulo de grabacion directa en pendrives USB para TapeOS (solo espanol).
.DESCRIPTION
    Detecta dispositivos USB de forma segura (excluye discos internos y del sistema)
    y graba la imagen TapeOS sector a sector con progreso, velocidad y reintentos.
#>

if (-not ("TapeOSWin32.NativeMethods" -as [type])) {
    Add-Type -MemberDefinition @"
[DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
public static extern IntPtr CreateFile(string lpFileName, uint dwDesiredAccess, uint dwShareMode, IntPtr lpSecurityAttributes, uint dwCreationDisposition, uint dwFlagsAndAttributes, IntPtr hTemplateFile);
[DllImport("kernel32.dll", SetLastError = true)]
public static extern bool WriteFile(IntPtr hFile, [In] byte[] lpBuffer, uint nNumberOfBytesToWrite, out uint lpNumberOfBytesWritten, IntPtr lpOverlapped);
[DllImport("kernel32.dll", SetLastError = true)]
public static extern bool FlushFileBuffers(IntPtr hFile);
[DllImport("kernel32.dll", SetLastError = true)]
public static extern bool CloseHandle(IntPtr hObject);
"@ -Name NativeMethods -Namespace TapeOSWin32
}

function Get-TapeOSUsbDrives {
    [CmdletBinding()]
    param()

    $usbNumbers = @()

    # Fuente 1: BusType USB (Get-Disk, modulo Storage)
    try {
        $usbNumbers += @(Get-Disk | Where-Object { $_.BusType -eq 'USB' } | Select-Object -ExpandProperty Number)
    } catch {
        Write-Verbose "Fuente 1 (BusType USB) no disponible: $_"
    }

    # Fuente 2: MediaType External (adaptadores USB-SATA/NVMe con UASP se
    #           reportan como SCSI con medio externo, no como USB)
    try {
        $usbNumbers += @(Get-CimInstance Win32_DiskDrive | Where-Object { $_.MediaType -match 'External' } | ForEach-Object { [int]$_.Index })
    } catch {
        Write-Verbose "Fuente 2 (MediaType External) no disponible: $_"
    }

    # Fuente 3: recorrer el arbol PnP hasta encontrar una raiz USB
    #           (cubre puentes USB-SATA/NVMe reportados como SCSI o NVMe)
    try {
        $pnpDisks = Get-PnpDevice -Class DiskDrive -PresentOnly -ErrorAction SilentlyContinue
        foreach ($dev in $pnpDisks) {
            $cur = $dev
            for ($i = 0; $i -lt 8 -and $cur; $i++) {
                if ($cur.InstanceId -match '^USB') {
                    $d = Get-CimInstance Win32_DiskDrive -ErrorAction SilentlyContinue | Where-Object { $_.PNPDeviceID -eq $dev.InstanceId }
                    if ($d) { $usbNumbers += [int]$d.Index }
                    break
                }
                $parent = (Get-PnpDeviceProperty -InstanceId $cur.InstanceId -KeyName 'DEVPKEY_Device_Parent' -ErrorAction SilentlyContinue).Data
                if (-not $parent) { break }
                $cur = Get-PnpDevice -InstanceId $parent -ErrorAction SilentlyContinue
            }
        }
    } catch {
        Write-Verbose "Fuente 3 (arbol PnP) no disponible: $_"
    }

    $usbNumbers = @($usbNumbers | Sort-Object -Unique)

    $drives = @()
    foreach ($number in $usbNumbers) {
        try {
            $disk = Get-Disk -Number $number -ErrorAction SilentlyContinue
            if (-not $disk) { continue }
            # Seguridad: nunca ofrecer discos del sistema o de arranque
            if ($disk.IsSystem -or $disk.IsBoot) { continue }

            $partitions = Get-Partition -DiskNumber $number -ErrorAction SilentlyContinue
            $letters = ($partitions | Where-Object { $_.DriveLetter } | ForEach-Object { "$($_.DriveLetter):" }) -join ", "
            if (-not $letters) { $letters = "Sin particion asignada" }

            $drives += [PSCustomObject]@{
                DiskNumber   = $number
                DeviceID     = "\\.\PhysicalDrive$number"
                FriendlyName = $disk.FriendlyName
                SizeGB       = [math]::Round(($disk.Size / 1GB), 2)
                DriveLetters = $letters
                DisplayName  = "Disco $number : $($disk.FriendlyName) ($([math]::Round(($disk.Size / 1GB), 1)) GB) [$letters]"
            }
        } catch {
            Write-Verbose "No se pudo leer el disco $number : $_"
        }
    }

    return $drives
}
function Start-TapeOSUsbFlash {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$ImageFilePath,

        [Parameter(Mandatory = $true)]
        [string]$PhysicalDriveId,   # Ej. \\.\PhysicalDrive1

        [scriptblock]$ProgressCallback = $null
    )

    if (-not (Test-Path -LiteralPath $ImageFilePath)) {
        throw "El archivo de imagen no existe: $ImageFilePath"
    }

    # Seguridad 1: nunca flashear un disco del sistema operativo y verificar capacidad
    $sourceFileInfo = New-Object System.IO.FileInfo($ImageFilePath)
    $totalBytes = $sourceFileInfo.Length
    if ($totalBytes -le 0) {
        throw "El archivo de imagen esta vacio: $ImageFilePath"
    }

    $targetNumber = [regex]::Match($PhysicalDriveId, '\d+$').Value
    $checkDisk = $null
    if ($targetNumber) {
        $checkDisk = Get-Disk -Number $targetNumber -ErrorAction SilentlyContinue
        if ($checkDisk -and ($checkDisk.IsSystem -or $checkDisk.IsBoot)) {
            throw "SEGURIDAD: el disco seleccionado ($PhysicalDriveId) es un disco del sistema Windows. Operacion cancelada."
        }
        if ($checkDisk -and $checkDisk.Size -gt 0 -and $checkDisk.Size -lt $totalBytes) {
            $needGB = [math]::Round($totalBytes / 1GB, 2)
            $haveGB = [math]::Round($checkDisk.Size / 1GB, 2)
            throw "Capacidad insuficiente en ${PhysicalDriveId}: la imagen requiere $needGB GB y el dispositivo tiene $haveGB GB."
        }
    }

    # Seguridad 2: el destino debe estar en la lista de dispositivos USB detectados
    $allowedTargets = @(Get-TapeOSUsbDrives | Select-Object -ExpandProperty DeviceID)
    if ($allowedTargets -notcontains $PhysicalDriveId) {
        throw "SEGURIDAD: el destino $PhysicalDriveId no esta en la lista de dispositivos USB detectados. Operacion cancelada."
    }

    Write-Host "[TapeOS] Preparando escritura en $PhysicalDriveId ..." -ForegroundColor Cyan

    function Invoke-TapeOSDismountAndClean {
        param([string]$DiskNum)
        try {
            $parts = Get-Partition -DiskNumber $DiskNum -ErrorAction SilentlyContinue
            foreach ($p in $parts) {
                foreach ($ap in @($p.AccessPaths)) {
                    if ($ap -like '\\?\Volume{*}\') {
                        Write-Verbose "Desmontando el volumen $ap ..."
                        $null = & mountvol.exe "$ap" /p 2>&1
                    }
                }
            }
        } catch {
            Write-Warning "No se pudieron desmontar los volumenes: $_"
        }
        Start-Sleep -Milliseconds 500

        $dpScript = Join-Path $env:TEMP ("tapeos-diskpart-" + $DiskNum + ".txt")
        try {
            Set-Content -Path $dpScript -Value ("select disk $DiskNum`r`nclean") -Encoding ASCII
            $dpOut = (& diskpart.exe /s $dpScript 2>&1 | Out-String)
            $dpExitCode = $LASTEXITCODE
            Write-Verbose ("diskpart clean (exit=$dpExitCode): " + ($dpOut.Trim() -replace "`r`n", "; "))
            if ($dpExitCode -ne 0 -or
                $dpOut -match '(?im)^\s*(error|virtual disk service error|diskpart has encountered|error del servicio de disco virtual)') {
                throw "DiskPart no pudo limpiar el disco $DiskNum (codigo $dpExitCode): $($dpOut.Trim())"
            }
        } catch {
            throw "No se pudo preparar de forma segura el disco $DiskNum. Se cancela el flasheo: $_"
        } finally {
            Remove-Item -LiteralPath $dpScript -Force -ErrorAction SilentlyContinue
        }
        Start-Sleep -Milliseconds 800
    }

    Invoke-TapeOSDismountAndClean -DiskNum $targetNumber

    $bufferSize = 1MB
    $buffer = New-Object byte[] $bufferSize

    Write-Host "[TapeOS] Grabando $([math]::Round($totalBytes / 1GB, 2)) GB en $PhysicalDriveId ..." -ForegroundColor Yellow

    $maxAttempts = 2
    $attempt = 0
    $done = $false

    while (-not $done) {
        $attempt++
        $hFile = [IntPtr]::Zero
        $sourceStream = $null

        try {
            $hFile = [TapeOSWin32.NativeMethods]::CreateFile($PhysicalDriveId, [uint32]3221225472, [uint32]3, [IntPtr]::Zero, [uint32]3, [uint32]0, [IntPtr]::Zero)
            if ($hFile -eq [IntPtr]::Zero -or $hFile -eq [IntPtr]::MinusOne) {
                $errCode = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
                throw "No se pudo abrir el dispositivo fisico $PhysicalDriveId (error Win32: $errCode)."
            }

            $sourceStream = [System.IO.File]::OpenRead($ImageFilePath)
            $bytesWritten = 0L
            $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
            $lastReportTime = 0

            while (($read = $sourceStream.Read($buffer, 0, $buffer.Length)) -gt 0) {
                $toWrite = $read
                if (($toWrite % 4096) -ne 0) {
                    $aligned = [int]([math]::Ceiling($toWrite / 4096.0) * 4096)
                    if ($aligned -le $buffer.Length) {
                        [System.Array]::Clear($buffer, $toWrite, ($aligned - $toWrite))
                        $toWrite = $aligned
                    }
                }
                $written = [uint32]0
                $ok = [TapeOSWin32.NativeMethods]::WriteFile($hFile, $buffer, [uint32]$toWrite, [ref]$written, [IntPtr]::Zero)
                if (-not $ok -or $written -ne [uint32]$toWrite) {
                    $err = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
                    throw "WriteFile fallo (error Win32 $err): se escribieron $written de $toWrite bytes."
                }
                $bytesWritten += $read
                if ($bytesWritten -gt $totalBytes) { $bytesWritten = $totalBytes }

                $elapsedSec = $stopwatch.Elapsed.TotalSeconds
                if ($elapsedSec - $lastReportTime -ge 0.5 -or $bytesWritten -ge $totalBytes) {
                    $lastReportTime = $elapsedSec
                    $percent = [math]::Round(($bytesWritten / $totalBytes) * 100, 1)
                    $speedMBs = if ($elapsedSec -gt 0) { [math]::Round(($bytesWritten / 1MB) / $elapsedSec, 1) } else { 0 }
                    if ($ProgressCallback) {
                        & $ProgressCallback $percent $speedMBs $bytesWritten $totalBytes
                    }
                }
            }

            $flushed = [TapeOSWin32.NativeMethods]::FlushFileBuffers($hFile)
            if (-not $flushed) {
                $flushError = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
                throw "FlushFileBuffers fallo (error Win32 $flushError). No se puede confirmar la escritura."
            }
            $stopwatch.Stop()
            $done = $true
            Write-Host "[TapeOS] Grabacion finalizada en $([math]::Round($stopwatch.Elapsed.TotalSeconds, 1)) segundos." -ForegroundColor Green
            return $true
        } catch {
            $errMsg = $_.Exception.Message
            if ($attempt -lt $maxAttempts) {
                Write-Host "[TapeOS] Intento $attempt fallido ($errMsg). Limpiando el disco y reintentando ..." -ForegroundColor Yellow
                Invoke-TapeOSDismountAndClean -DiskNum $targetNumber
                continue
            }
            throw "Error al escribir en el disco fisico: $errMsg"
        } finally {
            if ($sourceStream) { $sourceStream.Close() }
            if ($hFile -ne [IntPtr]::Zero -and $hFile -ne [IntPtr]::MinusOne) {
                try { $null = [TapeOSWin32.NativeMethods]::CloseHandle($hFile) } catch { }
            }
        }
    }
}

Export-ModuleMember -Function Get-TapeOSUsbDrives, Start-TapeOSUsbFlash


