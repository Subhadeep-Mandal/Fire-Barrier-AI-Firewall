import json
import os

class SignatureDetector:
    def __init__(self):
        self.signatures = {
            "ips": set(),
            "payloads": [],
            "ports": set()
        }
        self.load_signatures()

    def load_signatures(self):
        """Load signatures from file or use defaults"""
        # Default signatures
        self.signatures["ips"] = {
            "1.1.1.1", # Example (Cloudflare is safe, but for testing)
            "192.168.1.100" # Example
        }
        self.signatures["ports"] = {
            23, 2323, 3389, 4444, 6667, 1337, 31337
        }
        self.signatures["payloads"] = [
            (b"eval(", "Remote Code Execution"),
            (b"UNION SELECT", "SQL Injection"),
            (b"/etc/passwd", "Path Traversal"),
            (b"<script>", "XSS"),
            (b"cmd.exe", "Command Injection"),
            (b"powershell", "PowerShell Injection")
        ]
        print("📜 Signature Database Loaded")

    def check_packet(self, packet_info):
        """Check packet against signatures"""
        try:
            # Check IP
            if packet_info.get('src_ip') in self.signatures["ips"]:
                return True, "Known Malicious IP", "HIGH"
            
            # Check Port
            if packet_info.get('dst_port') in self.signatures["ports"]:
                return True, f"Suspicious Port {packet_info.get('dst_port')}", "MEDIUM"
            
            # Check Payload
            payload = packet_info.get('payload', b'')
            if payload:
                for sig, name in self.signatures["payloads"]:
                    if sig in payload:
                        return True, f"Signature Match: {name}", "CRITICAL"
            
            return False, None, "LOW"
        except Exception as e:
            print(f"⚠️ Signature check error: {e}")
            return False, None, "LOW"

# Global instance
signature_detector = SignatureDetector()
