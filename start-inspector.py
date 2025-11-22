"""
MCP Inspector Launcher with Port Availability Check

This script checks if the required ports are available and prompts 
the user for alternatives if they're in use.
"""

import socket
import subprocess
import sys
import time
import platform


def is_port_in_use(port: int) -> bool:
    """Check if a port is in use."""
    # First check with socket binding
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        try:
            s.bind(("127.0.0.1", port))
            # Add a brief sleep to ensure port is truly available
            time.sleep(0.1)
            return False
        except OSError:
            return True


def get_port_details(port: int) -> str:
    """Get details about what process is using a port (Windows only)."""
    if platform.system() != "Windows":
        return None
    
    try:
        result = subprocess.run(
            ["netstat", "-ano"],
            capture_output=True,
            text=True,
            timeout=5
        )
        
        for line in result.stdout.splitlines():
            if f":{port}" in line and "LISTENING" in line:
                parts = line.split()
                if len(parts) >= 5:
                    pid = parts[-1]
                    # Try to get process name
                    try:
                        tasklist = subprocess.run(
                            ["tasklist", "/FI", f"PID eq {pid}", "/FO", "CSV", "/NH"],
                            capture_output=True,
                            text=True,
                            timeout=5
                        )
                        if tasklist.stdout:
                            process_name = tasklist.stdout.split(',')[0].strip('"')
                            return f"Port {port} is used by: {process_name} (PID: {pid})"
                    except:
                        pass
                    return f"Port {port} is in use (PID: {pid})"
    except:
        pass
    
    return None


def get_available_port(starting_port: int) -> int:
    """Find an available port starting from the given port."""
    port = starting_port
    while port < 65535:
        if not is_port_in_use(port):
            return port
        port += 1
    raise RuntimeError("No available ports found")


def prompt_for_port(default_port: int, port_name: str) -> int:
    """Prompt user for a port number with a default value."""
    while True:
        try:
            user_input = input(
                f"{port_name} (default: {default_port}): "
            ).strip()
            
            if not user_input:
                return default_port
            
            port = int(user_input)
            if 1024 <= port <= 65535:
                if is_port_in_use(port):
                    print(f"❌ Port {port} is already in use. Please choose another port.")
                    continue
                return port
            else:
                print("❌ Port must be between 1024 and 65535.")
        except ValueError:
            print("❌ Please enter a valid port number.")


def main():
    """Main function to launch MCP inspector with port checks."""
    print("=" * 60)
    print("MCP Inspector Launcher")
    print("=" * 60)
    
    # Default ports
    default_inspector_port = 7001
    default_proxy_port = 6277
    
    # Check inspector port
    print(f"\nChecking inspector port {default_inspector_port}...")
    if is_port_in_use(default_inspector_port):
        print(f"⚠️  Port {default_inspector_port} is in use!")
        port_details = get_port_details(default_inspector_port)
        if port_details:
            print(f"   {port_details}")
        suggested_port = get_available_port(default_inspector_port + 1)
        print(f"💡 Suggested available port: {suggested_port}")
        inspector_port = prompt_for_port(suggested_port, "Enter inspector port")
    else:
        print(f"✅ Port {default_inspector_port} is available")
        use_default = input(f"Use default port {default_inspector_port}? (Y/n): ").strip().lower()
        if use_default in ('', 'y', 'yes'):
            inspector_port = default_inspector_port
        else:
            inspector_port = prompt_for_port(default_inspector_port, "Enter inspector port")
    
    # Check proxy port
    print(f"\nChecking proxy server port {default_proxy_port}...")
    if is_port_in_use(default_proxy_port):
        print(f"⚠️  Port {default_proxy_port} is in use!")
        port_details = get_port_details(default_proxy_port)
        if port_details:
            print(f"   {port_details}")
        suggested_port = get_available_port(default_proxy_port + 1)
        print(f"💡 Suggested available port: {suggested_port}")
        proxy_port = prompt_for_port(suggested_port, "Enter proxy server port")
    else:
        print(f"✅ Port {default_proxy_port} is available")
        use_default = input(f"Use default port {default_proxy_port}? (Y/n): ").strip().lower()
        if use_default in ('', 'y', 'yes'):
            proxy_port = default_proxy_port
        else:
            proxy_port = prompt_for_port(default_proxy_port, "Enter proxy server port")
    
    # Launch the inspector
    print("\n" + "=" * 60)
    print(f"Starting MCP Inspector on port {inspector_port}")
    print(f"Proxy server will use port {proxy_port}")
    print("=" * 60 + "\n")
    
    cmd = [
        "npx",
        "@modelcontextprotocol/inspector",
        "--port", str(inspector_port),
        "--proxy-port", str(proxy_port)
    ]
    
    try:
        subprocess.run(cmd, check=True)
    except subprocess.CalledProcessError as e:
        print(f"\n❌ Error running MCP inspector: {e}")
        sys.exit(1)
    except KeyboardInterrupt:
        print("\n\n✅ MCP Inspector stopped by user")
        sys.exit(0)


if __name__ == "__main__":
    main()
