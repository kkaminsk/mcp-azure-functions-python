<#
.SYNOPSIS
    Clean up all MCP Inspector processes and free ports

.DESCRIPTION
    This script forcefully stops all Node.js processes using common inspector ports
#>

Write-Host "=" * 60 -ForegroundColor Cyan
Write-Host "MCP Inspector Cleanup Tool" -ForegroundColor Cyan
Write-Host "=" * 60 -ForegroundColor Cyan
Write-Host ""

# Common inspector ports
$inspectorPorts = @(5173, 6274, 6275, 6276, 6277, 6278, 7001, 7002)

$killedProcesses = @{}

foreach ($port in $inspectorPorts) {
    $connections = Get-NetTCPConnection -LocalPort $port -ErrorAction SilentlyContinue | 
                   Where-Object { $_.State -eq 'Listen' }
    
    if ($connections) {
        foreach ($conn in $connections) {
            $proc = Get-Process -Id $conn.OwningProcess -ErrorAction SilentlyContinue
            
            if ($proc -and $proc.ProcessName -eq 'node') {
                if (-not $killedProcesses.ContainsKey($proc.Id)) {
                    Write-Host "🔍 Found Node.js on port $port (PID: $($proc.Id))" -ForegroundColor Yellow
                    
                    try {
                        Stop-Process -Id $proc.Id -Force
                        $killedProcesses[$proc.Id] = $port
                        Write-Host "   ✅ Stopped process $($proc.Id)" -ForegroundColor Green
                    }
                    catch {
                        Write-Host "   ❌ Failed to stop: $_" -ForegroundColor Red
                    }
                }
            }
        }
    }
}

if ($killedProcesses.Count -eq 0) {
    Write-Host "✅ No MCP Inspector processes found on common ports" -ForegroundColor Green
}
else {
    Write-Host "`n✅ Cleanup complete! Stopped $($killedProcesses.Count) process(es)" -ForegroundColor Green
    
    # Wait a moment and verify
    Start-Sleep -Seconds 1
    
    Write-Host "`nVerifying ports are free..." -ForegroundColor Cyan
    $stillInUse = @()
    
    foreach ($port in $inspectorPorts) {
        $check = Get-NetTCPConnection -LocalPort $port -ErrorAction SilentlyContinue | 
                 Where-Object { $_.State -eq 'Listen' }
        if ($check) {
            $stillInUse += $port
        }
    }
    
    if ($stillInUse.Count -eq 0) {
        Write-Host "✅ All ports are now free!" -ForegroundColor Green
    }
    else {
        Write-Host "⚠️  Some ports still in use: $($stillInUse -join ', ')" -ForegroundColor Yellow
    }
}

Write-Host "`n$("=" * 60)`n" -ForegroundColor Cyan
