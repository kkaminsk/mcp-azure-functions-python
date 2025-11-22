<#
.SYNOPSIS
    Check what process is using a specific port

.DESCRIPTION
    This diagnostic script checks which process is using a given port and provides
    information to help resolve port conflicts.

.PARAMETER Port
    The port number to check (default: 6277)
#>

param(
    [int]$Port = 6277
)

Write-Host "=" * 60
Write-Host "Port Diagnostic Tool"
Write-Host "=" * 60
Write-Host "`nChecking port: $Port`n" -ForegroundColor Cyan

# Check using Get-NetTCPConnection
$connections = Get-NetTCPConnection -LocalPort $Port -ErrorAction SilentlyContinue

if ($connections) {
    Write-Host "❌ Port $Port is IN USE" -ForegroundColor Red
    Write-Host "`nConnection Details:" -ForegroundColor Yellow
    
    foreach ($conn in $connections) {
        Write-Host "  State: $($conn.State)" -ForegroundColor Gray
        Write-Host "  Local Address: $($conn.LocalAddress):$($conn.LocalPort)" -ForegroundColor Gray
        Write-Host "  Remote Address: $($conn.RemoteAddress):$($conn.RemotePort)" -ForegroundColor Gray
        Write-Host "  PID: $($conn.OwningProcess)" -ForegroundColor Gray
        
        # Get process details
        $process = Get-Process -Id $conn.OwningProcess -ErrorAction SilentlyContinue
        if ($process) {
            Write-Host "`n  Process Information:" -ForegroundColor Yellow
            Write-Host "    Name: $($process.ProcessName)" -ForegroundColor White
            Write-Host "    Path: $($process.Path)" -ForegroundColor Gray
            Write-Host "    Start Time: $($process.StartTime)" -ForegroundColor Gray
            Write-Host "    CPU Time: $($process.TotalProcessorTime)" -ForegroundColor Gray
            Write-Host "    Memory: $([math]::Round($process.WorkingSet64 / 1MB, 2)) MB" -ForegroundColor Gray
        }
        Write-Host ""
    }
    
    # Suggest solution
    Write-Host "`nSuggested Actions:" -ForegroundColor Green
    Write-Host "1. Stop the process using the port if it's no longer needed" -ForegroundColor White
    Write-Host "2. Use a different port with the --proxy-port flag" -ForegroundColor White
    Write-Host "3. Restart the process to free up the port" -ForegroundColor White
    
    # Ask if user wants to kill the process
    if ($connections.Count -eq 1) {
        $killProcess = Read-Host "`nDo you want to terminate the process using this port? (y/N)"
        if ($killProcess -match '^[Yy]') {
            try {
                Stop-Process -Id $connections[0].OwningProcess -Force
                Write-Host "✅ Process terminated successfully" -ForegroundColor Green
                Start-Sleep -Seconds 1
                
                # Verify port is now free
                $check = Get-NetTCPConnection -LocalPort $Port -ErrorAction SilentlyContinue
                if (-not $check) {
                    Write-Host "✅ Port $Port is now available" -ForegroundColor Green
                } else {
                    Write-Host "⚠️  Port $Port is still in use" -ForegroundColor Yellow
                }
            }
            catch {
                Write-Host "❌ Failed to terminate process: $_" -ForegroundColor Red
            }
        }
    }
}
else {
    Write-Host "✅ Port $Port is AVAILABLE" -ForegroundColor Green
    
    # Try to bind to confirm
    try {
        $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $Port)
        $listener.Start()
        Write-Host "✅ Successfully bound to port $Port" -ForegroundColor Green
        $listener.Stop()
        $listener.Server.Dispose()
    }
    catch {
        Write-Host "⚠️  Port appears available but binding failed: $_" -ForegroundColor Yellow
    }
}

Write-Host "`n$("=" * 60)`n"
