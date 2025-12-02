import time
from collections import defaultdict
from security.ip_blocker import ip_blocker

class DoSProtection:
    def __init__(self):
        self.packet_counts = defaultdict(int)
        self.syn_counts = defaultdict(int)
        self.start_time = time.time()
        self.window_size = 10  # seconds
        self.threshold_pps = 100  # Packets per second threshold
        self.threshold_syn = 20   # SYN packets per second threshold (SYN Flood)
        self.blocked_ips = set()

    def check_packet(self, packet_info):
        """
        Check for DoS/DDoS patterns.
        Returns: (is_attack, message, severity)
        """
        current_time = time.time()
        
        # Reset window if time passed
        if current_time - self.start_time > self.window_size:
            self.packet_counts.clear()
            self.syn_counts.clear()
            self.start_time = current_time

        src_ip = packet_info.get('src_ip')
        if not src_ip or src_ip in self.blocked_ips:
            return False, None, None

        # 1. Volumetric DoS Detection
        self.packet_counts[src_ip] += 1
        pps = self.packet_counts[src_ip] / (current_time - self.start_time + 0.1)
        
        if pps > self.threshold_pps:
            self.blocked_ips.add(src_ip)
            ip_blocker.block_ip(src_ip)
            return True, f"DoS Attack Detected (High Traffic: {int(pps)} pps)", "CRITICAL"

        # 2. SYN Flood Detection
        if packet_info.get('protocol') == 'TCP' and packet_info.get('flags') == 'S': # 'S' is SYN
            self.syn_counts[src_ip] += 1
            syn_rate = self.syn_counts[src_ip] / (current_time - self.start_time + 0.1)
            
            if syn_rate > self.threshold_syn:
                self.blocked_ips.add(src_ip)
                ip_blocker.block_ip(src_ip)
                return True, f"SYN Flood Detected ({int(syn_rate)} syn/s)", "CRITICAL"

        return False, None, None

dos_detector = DoSProtection()
