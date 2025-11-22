# MCP Inspector Port Management Guide

## Problem
When running the MCP Inspector, you may encounter errors like:
```
❌  Proxy Server PORT IS IN USE at port 6277
```

## Solution
This project now includes automated port checking scripts that will:
1. Check if default ports (7001 for inspector, 6277 for proxy) are available
2. Suggest alternative ports if defaults are occupied
3. Prompt you to select ports interactively
4. Launch the inspector with the chosen ports

## Usage

### Step 1: Clean Up Orphaned Processes (Recommended)

If you've run the inspector before and it didn't shut down cleanly, run the cleanup script first:

```powershell
.\cleanup-inspector.ps1
```

This will automatically find and stop any Node.js processes using common inspector ports.

### Step 2: Launch the Inspector

**Windows (PowerShell) - Recommended:**
```powershell
.\start-inspector.ps1
```

**Cross-Platform (Python):**
```shell
python start-inspector.py
```

## Example Session

```
============================================================
MCP Inspector Launcher
============================================================

Checking inspector port 7001...
✅ Port 7001 is available
Use default port 7001? (Y/n): y

Checking proxy server port 6277...
⚠️  Port 6277 is in use!
💡 Suggested available port: 6278
Enter proxy server port (default: 6278): 

============================================================
Starting MCP Inspector on port 7001
Proxy server will use port 6278
============================================================
```

## Manual Port Specification

If you prefer to manually specify ports, you can use:

```shell
npx @modelcontextprotocol/inspector --port <inspector-port> --proxy-port <proxy-port>
```

For example:
```shell
npx @modelcontextprotocol/inspector --port 7001 --proxy-port 6278
```

## Troubleshooting

### Port Range
- Valid ports range from 1024 to 65535
- Ports below 1024 typically require administrator privileges

### Finding What's Using a Port

Use the included diagnostic tool:
```powershell
.\check-port.ps1 -Port 6277
```

Or manually check with **PowerShell:**
```powershell
Get-NetTCPConnection -LocalPort 6277 | Select-Object LocalAddress, LocalPort, State, OwningProcess
Get-Process -Id <OwningProcess>
```

**Command Prompt:**
```cmd
netstat -ano | findstr :6277
```

### Killing Orphaned Processes

If you find a stuck Node.js process:
```powershell
Stop-Process -Id <PID> -Force
```

The launcher script now automatically detects and offers to clean up orphaned inspector processes.

### Common Port Conflicts
- Other development servers (Vite, webpack-dev-server, etc.)
- Previous inspector instances that didn't close properly
- Other applications using the same default ports
- Multiple inspector instances running simultaneously

### Inspector Uses Multiple Ports

The MCP Inspector actually uses several ports:
- **Proxy port** (--proxy-port): Default 6277 - The MCP proxy server
- **Inspector frontend**: Default varies (5173, 6274, etc.) - The web UI
- **Inspector port** (--port): The port you specify

If one port is free but another is in use, you may still see errors.

## Quick Tips

1. **Always cleanup first**: Run `.\cleanup-inspector.ps1` before starting a new inspector session
2. **Use the scripts**: They save time and prevent errors
3. **Close previous instances**: Press Ctrl+C properly to stop the inspector (don't just close the terminal)
4. **Note your ports**: If using non-default ports, remember them for your client connections
5. **Check diagnostics**: Use `.\check-port.ps1 -Port <port>` to investigate specific port conflicts
