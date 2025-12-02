import socket
import threading
import random
import time

class DeceptionModule:
    def __init__(self):
        self.honey_ports = [21, 23, 2222, 8080] # FTP, Telnet, SSH-alt, HTTP-alt
        self.fake_banners = {
            21: b"220 ProFTPD 1.3.5 Server (Ubuntu)\r\n",
            23: b"User Access Verification\r\nPassword: ",
            2222: b"SSH-2.0-OpenSSH_7.2p2 Ubuntu-4ubuntu2.10\r\n",
            8080: b"HTTP/1.1 200 OK\r\nServer: Apache/2.4.7 (Unix)\r\n\r\n<html><body>It works!</body></html>"
        }
        self.active_listeners = []
        self.is_running = False
        self.logs = [] # Store logs in memory

    def start_honey_ports(self):
        """Start listening on honey ports to confuse scanners"""
        if self.is_running:
            return
        
        self.is_running = True
        print("🎭 Deception Module: Starting Honey Ports...")
        
        for port in self.honey_ports:
            t = threading.Thread(target=self._listen_port, args=(port,))
            t.daemon = True
            t.start()
            self.active_listeners.append(t)

    def _listen_port(self, port):
        try:
            s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            s.bind(('0.0.0.0', port))
            s.listen(5)
            # print(f"🎭 Honey Port {port} active")
            
            while self.is_running:
                try:
                    conn, addr = s.accept()
                    ip = addr[0]
                    # print(f"🎭 Deception: Connection from {ip} on port {port}")
                    
                    # Log the incident
                    self.logs.append({
                        "timestamp": time.time(),
                        "src_ip": ip,
                        "port": port,
                        "action": "Deception Banner Sent",
                        "details": "Attacker received fake OS/Service info"
                    })
                    
                    # Keep log size manageable
                    if len(self.logs) > 100:
                        self.logs.pop(0)

                    # Send fake banner (Wrong Information)
                    banner = self.fake_banners.get(port, b"Welcome\r\n")
                    conn.send(banner)
                    
                    conn.close()
                except Exception:
                    pass
        except Exception as e:
            print(f"⚠️ Could not bind honey port {port}: {e}")

deception_module = DeceptionModule()
