<#
.SYNOPSIS
    MCP Inspector Launcher with Port Availability Check

.DESCRIPTION
    This script checks if the required ports are available and prompts 
    the user for alternatives if they're in use.
#>

function Test-PortInUse {
    param (
        [int]$Port
    )
    
    # Check using Get-NetTCPConnection (more reliable)
    $connections = Get-NetTCPConnection -LocalPort $Port -ErrorAction SilentlyContinue
    if ($connections) {
        return $true
    }
    
    # Double-check by trying to bind to the port
    try {
        $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $Port)
        $listener.Start()
        Start-Sleep -Milliseconds 100  # Brief pause to ensure port is truly available
        $listener.Stop()
        $listener.Server.Dispose()
        return $false
    }
    catch {
        return $true
    }
}

function Get-PortDetails {
    param (
        [int]$Port
    )
    
    $connections = Get-NetTCPConnection -LocalPort $Port -ErrorAction SilentlyContinue
    if ($connections) {
        $connection = $connections | Select-Object -First 1
        $process = Get-Process -Id $connection.OwningProcess -ErrorAction SilentlyContinue
        if ($process) {
            return "Port $Port is used by: $($process.ProcessName) (PID: $($process.Id))"
        }
        return "Port $Port is in use (PID: $($connection.OwningProcess))"
    }
    return $null
}

function Get-AvailablePort {
    param (
        [int]$StartingPort
    )
    
    $port = $StartingPort
    while ($port -lt 65535) {
        if (-not (Test-PortInUse -Port $port)) {
            return $port
        }
        $port++
    }
    
    throw "No available ports found"
}

function Get-UserPort {
    param (
        [int]$DefaultPort,
        [string]$PortName
    )
    
    while ($true) {
        $userInput = Read-Host "$PortName (default: $DefaultPort)"
        
        if ([string]::IsNullOrWhiteSpace($userInput)) {
            return $DefaultPort
        }
        
        $port = 0
        if ([int]::TryParse($userInput, [ref]$port)) {
            if ($port -ge 1024 -and $port -le 65535) {
                if (Test-PortInUse -Port $port) {
                    Write-Host "❌ Port $port is already in use. Please choose another port." -ForegroundColor Red
                    continue
                }
                return $port
            }
            else {
                Write-Host "❌ Port must be between 1024 and 65535." -ForegroundColor Red
            }
        }
        else {
            Write-Host "❌ Please enter a valid port number." -ForegroundColor Red
        }
    }
}

# Main script
Write-Host ("=" * 60)
Write-Host "MCP Inspector Launcher"
Write-Host ("=" * 60)

# Check for orphaned inspector processes on known ports
Write-Host "`nChecking for orphaned MCP inspector processes..." -ForegroundColor Cyan
$orphanedProcesses = @()

# Check common inspector ports for node processes (proxy, inspector frontend, vite dev server)
foreach ($port in @(5173, 6274, 6275, 6276, 6277, 7001, 7002)) {
    $conn = Get-NetTCPConnection -LocalPort $port -ErrorAction SilentlyContinue | 
            Where-Object { $_.State -eq 'Listen' }
    
    if ($conn) {
        $proc = Get-Process -Id $conn.OwningProcess -ErrorAction SilentlyContinue
        if ($proc -and $proc.ProcessName -eq 'node') {
            $orphanedProcesses += $proc
        }
    }
}

if ($orphanedProcesses) {
    $uniqueProcesses = $orphanedProcesses | Select-Object -Unique Id, ProcessName, StartTime
    Write-Host "⚠️  Found $($uniqueProcesses.Count) node process(es) on inspector ports" -ForegroundColor Yellow
    foreach ($proc in $uniqueProcesses) {
        Write-Host "   PID: $($proc.Id), Running since: $($proc.StartTime)" -ForegroundColor Gray
    }
    
    $cleanup = Read-Host "Do you want to stop these processes before continuing? (Y/n)"
    if ($cleanup -eq '' -or $cleanup -match '^[Yy]') {
        foreach ($proc in $uniqueProcesses) {
            try {
                Stop-Process -Id $proc.Id -Force
                Write-Host "✅ Stopped process $($proc.Id)" -ForegroundColor Green
            }
            catch {
                Write-Host "❌ Failed to stop process $($proc.Id): $_" -ForegroundColor Red
            }
        }
        Start-Sleep -Seconds 1
    }
}

# Default ports
$defaultInspectorPort = 7001
$defaultProxyPort = 6277

# Check inspector port
Write-Host "`nChecking inspector port $defaultInspectorPort..." -ForegroundColor Cyan
if (Test-PortInUse -Port $defaultInspectorPort) {
    Write-Host "⚠️  Port $defaultInspectorPort is in use!" -ForegroundColor Yellow
    $portDetails = Get-PortDetails -Port $defaultInspectorPort
    if ($portDetails) {
        Write-Host "   $portDetails" -ForegroundColor Gray
    }
    $suggestedPort = Get-AvailablePort -StartingPort ($defaultInspectorPort + 1)
    Write-Host "💡 Suggested available port: $suggestedPort" -ForegroundColor Green
    $inspectorPort = Get-UserPort -DefaultPort $suggestedPort -PortName "Enter inspector port"
}
else {
    Write-Host "✅ Port $defaultInspectorPort is available" -ForegroundColor Green
    $useDefault = Read-Host "Use default port ${defaultInspectorPort}? (Y/n)"
    if ($useDefault -eq '' -or $useDefault -match '^[Yy]') {
        $inspectorPort = $defaultInspectorPort
    }
    else {
        $inspectorPort = Get-UserPort -DefaultPort $defaultInspectorPort -PortName "Enter inspector port"
    }
}

# Check proxy port
Write-Host "`nChecking proxy server port $defaultProxyPort..." -ForegroundColor Cyan
if (Test-PortInUse -Port $defaultProxyPort) {
    Write-Host "⚠️  Port $defaultProxyPort is in use!" -ForegroundColor Yellow
    $portDetails = Get-PortDetails -Port $defaultProxyPort
    if ($portDetails) {
        Write-Host "   $portDetails" -ForegroundColor Gray
    }
    $suggestedPort = Get-AvailablePort -StartingPort ($defaultProxyPort + 1)
    Write-Host "💡 Suggested available port: $suggestedPort" -ForegroundColor Green
    $proxyPort = Get-UserPort -DefaultPort $suggestedPort -PortName "Enter proxy server port"
}
else {
    Write-Host "✅ Port $defaultProxyPort is available" -ForegroundColor Green
    $useDefault = Read-Host "Use default port ${defaultProxyPort}? (Y/n)"
    if ($useDefault -eq '' -or $useDefault -match '^[Yy]') {
        $proxyPort = $defaultProxyPort
    }
    else {
        $proxyPort = Get-UserPort -DefaultPort $defaultProxyPort -PortName "Enter proxy server port"
    }
}

# Launch the inspector
Write-Host "`n$("=" * 60)"
Write-Host "Starting MCP Inspector on port $inspectorPort" -ForegroundColor Green
Write-Host "Proxy server will use port $proxyPort" -ForegroundColor Green
Write-Host ("=" * 60 + "`n")

try {
    $args = @("@modelcontextprotocol/inspector", "--port", $inspectorPort, "--proxy-port", $proxyPort)
    Start-Process -FilePath "npx" -ArgumentList $args -Wait -NoNewWindow
}
catch {
    Write-Host "`n❌ Error running MCP inspector: $_" -ForegroundColor Red
    exit 1
}
