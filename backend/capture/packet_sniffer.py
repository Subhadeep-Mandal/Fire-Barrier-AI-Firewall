from scapy.all import sniff, IP, TCP, UDP, Raw, conf, get_working_if, get_if_list, get_if_addr
import threading
import time
from models.anomaly_detector import ml_detector
from security.ip_blocker import ip_blocker
from models.advanced_threats import advanced_detector
from models.lstm_detector import lstm_detector  # NEW
from models.signature_detector import signature_detector # NEW
from models import tls_metadata
from api import websocket as ws_broadcast
from capture.flow_extractor import flow_tracker
from models.cnn_classifier import cnn_classifier
from response.auto_blocker import auto_responder # NEW
from models.zero_trust import zt_engine # NEW
from security.dos_protection import dos_detector # NEW
from security.phishing_detector import phishing_detector # NEW
from utils.mitre_mapping import mitre_mapper # NEW
from models.rl_optimizer import rl_optimizer # NEW
from database.db import SessionLocal
from database.models import ThreatLog

# Use Layer 3 socket for Windows
conf.L3socket = conf.L3socket


def simple_threat_check(packet_info):
    """Check if packet looks suspicious (Rule-based)"""
    suspicious_ports = {4444, 1337, 6667, 23, 2323}
    
    if packet_info.get('src_port') in suspicious_ports or packet_info.get('dst_port') in suspicious_ports:
        return True
    
    # Removed aggressive size check to reduce false positives
    # if packet_info.get('size', 100) > 1200 or packet_info.get('size', 100) < 30:
    #     return True
    
    return False


class PacketCapture:
    def __init__(self):
        self.total_packets = 0
        self.packet_list = []
        self.threat_list = []
        self.total_threats = 0
        self.ml_threats = 0
        self.lstm_threats = 0  # NEW
        self.is_running = False
        self.training_done = False
        self.auto_block_enabled = True
        self.threat_threshold = 10
        self.ip_threat_count = {}
        
        # NEW: Threat statistics by category
        self.threat_stats = {
            'ddos': 0,
            'port_scan': 0,
            'malware': 0,
            'sql_injection': 0,
            'xss': 0,
            'command_injection': 0,
            'directory_traversal': 0
        }
        
    def is_private_ip(self, ip):
        """Check if IP is private or loopback"""
        if ip == '127.0.0.1' or ip == 'localhost': return True
        if ip.startswith("127."): return True
        if ip.startswith("10."): return True
        if ip.startswith("192.168."): return True
        if ip.startswith("172."):
            try:
                second = int(ip.split('.')[1])
                if 16 <= second <= 31: return True
            except:
                pass
        return False

    def packet_callback(self, packet):
        """Process each captured packet"""
        # Focus on Internet Traffic: Must have IP layer
        if not packet.haslayer(IP):
            return

        src_ip = packet[IP].src
        dst_ip = packet[IP].dst

        # Filter out local-to-local traffic (LAN/Loopback)
        if self.is_private_ip(src_ip) and self.is_private_ip(dst_ip):
            return

        self.total_packets += 1
        
        # Extract basic info
        packet_info = {
            'id': self.total_packets,
            'timestamp': time.time(),
            'size': len(packet),
            'src_ip': src_ip,
            'dst_ip': dst_ip,
            'protocol': packet[IP].proto
        }

        # Zero Trust Pre-Check
        try:
            allowed, reason = zt_engine.evaluate_connection(packet_info['src_ip'], packet_info)
            if not allowed:
                # If engine says NO, ensure it's blocked
                if not ip_blocker.is_blocked(packet_info['src_ip']):
                    ip_blocker.block_ip(packet_info['src_ip'])
        except Exception:
            pass
        
        # Get port info and payload
        if packet.haslayer(TCP):
            packet_info['src_port'] = packet[TCP].sport
            packet_info['dst_port'] = packet[TCP].dport
            packet_info['type'] = 'TCP'
            if packet.haslayer(Raw):
                packet_info['payload'] = bytes(packet[Raw].load)
        elif packet.haslayer(UDP):
            packet_info['src_port'] = packet[UDP].sport
            packet_info['dst_port'] = packet[UDP].dport
            packet_info['type'] = 'UDP'
            if packet.haslayer(Raw):
                packet_info['payload'] = bytes(packet[Raw].load)
        else:
            packet_info['type'] = 'OTHER'
        
        # Rule-based detection
        rule_threat = simple_threat_check(packet_info)

        # Signature-based detection
        sig_threat = False
        sig_name = None
        sig_severity = 'LOW'
        try:
            sig_threat, sig_name, sig_severity = signature_detector.check_packet(packet_info)
        except Exception as e:
            print(f"Error in signature detection: {e}")
        
        # ML-based detection (Isolation Forest)
        ml_threat = False
        try:
            if self.training_done and ml_detector.is_trained:
                ml_threat = ml_detector.is_anomaly(packet_info)
                if ml_threat:
                    self.ml_threats += 1
        except Exception as e:
            print(f"Error in ML detection: {e}")
        
        # Advanced threat detection
        advanced_threat = False
        advanced_result = {}
        try:
            advanced_result = advanced_detector.analyze_packet(packet_info)
            advanced_threat = advanced_result.get('is_threat', False)
        except Exception as e:
            print(f"Error in advanced detection: {e}")
        
        # NEW: LSTM Sequential Detection
        lstm_threat = False
        try:
            if lstm_detector.is_trained:
                lstm_threat = lstm_detector.predict_threat(packet_info)
                if lstm_threat:
                    self.lstm_threats += 1
        except Exception as e:
            print(f"Error in LSTM detection: {e}")
        
        # Combine all detection methods
        is_threat = rule_threat or ml_threat or advanced_threat or lstm_threat or sig_threat
        
        # Determine detection method and severity
        detection_methods = []
        threat_details = []
        severity = 'LOW'
        
        # NEW: DoS Protection Check
        dos_threat, dos_msg, dos_severity = dos_detector.check_packet(packet_info)
        if dos_threat:
            is_threat = True
            detection_methods.append('DoS-Protection')
            threat_details.append(dos_msg)
            severity = dos_severity

        # NEW: Phishing Protection Check
        phishing_threat, phishing_msg, phishing_severity = phishing_detector.check_packet(packet_info)
        if phishing_threat:
            is_threat = True
            detection_methods.append('Phishing-Protection')
            threat_details.append(phishing_msg)
            severity = phishing_severity

        if rule_threat:
            detection_methods.append('Rule')
        if sig_threat:
            detection_methods.append('Signature')
            threat_details.append(sig_name)
            if sig_severity == 'CRITICAL':
                severity = 'CRITICAL'
            elif sig_severity == 'HIGH' and severity != 'CRITICAL':
                severity = 'HIGH'
        if ml_threat:
            detection_methods.append('ML')
        if advanced_threat:
            detection_methods.append('Advanced')
            adv_severity = advanced_result.get('severity', 'MEDIUM')
            if adv_severity == 'CRITICAL':
                severity = 'CRITICAL'
            elif adv_severity == 'HIGH' and severity != 'CRITICAL':
                severity = 'HIGH'

            for threat in advanced_result.get('threats', []):
                threat_details.append(threat['type'])
                category = threat.get('category', 'unknown')
                if category in self.threat_stats:
                    self.threat_stats[category] += 1
        if lstm_threat:
            detection_methods.append('LSTM')
            threat_details.append('Sequential Pattern')
            if severity == 'LOW':
                severity = 'HIGH'
        
        # NEW: Feed packet to LSTM for learning
        lstm_detector.add_packet_sequence(packet_info, is_threat=is_threat)
        
        # NEW: Extract TLS metadata (JA3/SNI) if present
        try:
            tls_meta = tls_metadata.extract_tls_metadata(packet)
            if tls_meta:
                packet_info['tls'] = tls_meta
        except Exception as e:
            # non-fatal
            packet_info['tls_error'] = str(e)

        # NEW: Add packet to flow tracker
        try:
            flow_tracker.add_packet(packet_info)
        except Exception:
            pass

        # NEW: CNN flow classification & Training
        try:
            seq = flow_tracker.get_flow_sequence(packet_info, length=cnn_classifier.sequence_length)
            if seq:
                # extract numeric features from sequence for CNN (pooled from packet fields)
                features = []
                for p in seq:
                    features.append([
                        float(p.get('size', 0)),
                        float(p.get('src_port', 0) or 0),
                        float(p.get('dst_port', 0) or 0),
                        float(p.get('protocol', 0) or 0),
                        1.0 if p.get('type') == 'TCP' else 0.0,
                        1.0 if p.get('type') == 'UDP' else 0.0,
                        float(len(p.get('payload', b''))) if p.get('payload') else 0.0,
                        float(p.get('timestamp', 0) % 86400)
                    ])
                
                # Add to training buffer (Auto-trains at 200 samples)
                cnn_classifier.add_flow_sequence(features, is_threat=is_threat)

                if cnn_classifier.is_trained:
                    try:
                        is_threat_cnn, conf = cnn_classifier.predict_flow(features)
                        if is_threat_cnn:
                            is_threat = True
                            detection_methods.append('CNN')
                            threat_details.append('CNN Pattern')
                            severity = 'HIGH'
                    except Exception:
                        pass
        except Exception:
            pass

        packet_info['threat'] = bool(is_threat)
        packet_info['detection_method'] = '+'.join(detection_methods) if detection_methods else 'Safe'
        packet_info['threat_types'] = threat_details if threat_details else []
        packet_info['severity'] = severity
        packet_info['blocked'] = False
        
        if packet_info['threat']:
            self.total_threats += 1
            src_ip = packet_info.get('src_ip')
            
            # Track threats per IP
            if src_ip and src_ip not in ['127.0.0.1', 'localhost']:
                self.ip_threat_count[src_ip] = self.ip_threat_count.get(src_ip, 0) + 1
                
                # Zero Trust & Auto Response
                try:
                    # Update Zero Trust Score
                    zt_engine.report_incident(src_ip, severity)
                    
                    # Trigger Auto Response Playbook
                    auto_responder.process_threat(packet_info)
                    
                    # Check if blocked by playbook
                    if ip_blocker.is_blocked(src_ip):
                        packet_info['blocked'] = True
                except Exception as e:
                    print(f"Error in auto response: {e}")
            
            threat_info = f" ({', '.join(threat_details)})" if threat_details else ""
            
            # MITRE ATT&CK Mapping
            mitre_info = {}
            if threat_details:
                mitre_info = mitre_mapper.get_mitre_info(threat_details[0])
                print(f"🛡️ MITRE Tactic: {mitre_info['tactic']} | Technique: {mitre_info['name']} ({mitre_info['id']})")

            print(f"🚨 THREAT #{self.total_threats} [{packet_info['detection_method']}] {severity}: {src_ip} -> {packet_info.get('dst_ip')} Port: {packet_info.get('dst_port')}{threat_info}")
            
            # RL Feedback Loop (Reward = -1 for threat)
            try:
                state = rl_optimizer.get_state(packet_info)
                # Assume action 1 (Block) was taken if blocked, else 2 (Alert)
                action = 1 if packet_info['blocked'] else 2
                rl_optimizer.update(state, action, -1, state) # Negative reward for threat
            except Exception:
                pass

            # Save to Database
            try:
                db = SessionLocal()
                threat_log = ThreatLog(
                    src_ip=src_ip,
                    dst_ip=packet_info.get('dst_ip'),
                    src_port=packet_info.get('src_port'),
                    dst_port=packet_info.get('dst_port'),
                    protocol=str(packet_info.get('protocol')),
                    detection_method=packet_info['detection_method'],
                    severity=severity,
                    details=str(threat_details) + f" [MITRE: {mitre_info.get('id', '')}]",
                    blocked=packet_info['blocked']
                )
                db.add(threat_log)
                db.commit()
                db.close()
            except Exception as e:
                print(f"❌ DB Error: {e}")

            self.threat_list.append(packet_info)
            if len(self.threat_list) > 10:
                self.threat_list.pop(0)
        
        self.packet_list.append(packet_info)
        if len(self.packet_list) > 100:
            self.packet_list.pop(0)
        
        # Auto-train ML model
        if self.total_packets == 50 and not self.training_done:
            print("🧠 Auto-training ML model...")
            if ml_detector.train(self.packet_list):
                self.training_done = True
        
        # NEW: Auto-train LSTM model
        if self.total_packets % 100 == 0:
            lstm_stats = lstm_detector.get_stats()
            if not lstm_detector.is_trained and lstm_stats['sequences_needed'] == 0:
                print("🧠 Auto-training LSTM model...")
                lstm_detector.train()
        
        # Periodic cleanup
        if self.total_packets % 100 == 0:
            advanced_detector.clear_old_data()
        
        if self.total_packets % 10 == 0:
            blocked_count = len(ip_blocker.get_blocked_ips())
            print(f"📦 Packets: {self.total_packets} | Threats: {self.total_threats} | ML: {self.ml_threats} | LSTM: {self.lstm_threats} | Blocked: {blocked_count}")
    
        # Broadcast event to connected websocket clients (non-blocking)
        try:
            event = {
                'type': 'threat' if packet_info['threat'] else 'packet',
                'data': {
                    'id': packet_info.get('id'),
                    'src_ip': packet_info.get('src_ip'),
                    'dst_ip': packet_info.get('dst_ip'),
                    'src_port': packet_info.get('src_port'),
                    'dst_port': packet_info.get('dst_port'),
                    'threat': packet_info.get('threat'),
                    'severity': packet_info.get('severity'),
                    'detection_method': packet_info.get('detection_method'),
                    'tls': packet_info.get('tls', {})
                }
            }
            ws_broadcast.push_event(event)
        except Exception:
            pass
    
    def start_capture(self):
        """Start capturing packets in background"""
        self.is_running = True
        
        def capture():
            print("🔍 Starting packet capture with LSTM detection...")
            
            try:
                print("📋 Scanning Network Interfaces (Windows Mode):")
                
                # Use Scapy's advanced interface list
                best_iface = None
                
                # Iterate over all available interfaces
                for iface in conf.ifaces.values():
                    # We only care about interfaces with an IPv4 address
                    if iface.ip and iface.ip != "0.0.0.0" and iface.ip != "127.0.0.1":
                        print(f"   - {iface.name} | {iface.description} [IP: {iface.ip}]")
                        
                        # Logic to pick the best one
                        # 1. Prefer Wi-Fi
                        if "Wi-Fi" in iface.name or "Wireless" in iface.description:
                            best_iface = iface
                        # 2. Prefer Ethernet if no Wi-Fi yet
                        elif "Ethernet" in iface.name and (best_iface is None or "Wi-Fi" not in best_iface.name):
                            best_iface = iface
                        # 3. Take anything else if nothing found yet
                        elif best_iface is None:
                            best_iface = iface

                if best_iface:
                    print(f"📡 Auto-Selected Interface: {best_iface.name} [IP: {best_iface.ip}]")
                    # Pass the interface OBJECT, not just the name
                    sniff(iface=best_iface, filter="ip", prn=self.packet_callback, store=False)
                else:
                    print("⚠️ No active interface found with IP. Trying default...")
                    sniff(filter="ip", prn=self.packet_callback, store=False)

            except Exception as e:
                print(f"❌ Smart select failed: {e}")
                print("⚠️ Falling back to default sniffing...")
                try:
                    sniff(filter="ip", prn=self.packet_callback, store=False)
                except Exception as e2:
                    print(f"❌ Fallback failed: {e2}")
        
        thread = threading.Thread(target=capture, daemon=True)
        thread.start()
        print("✅ Packet capture started!")
    
    def get_stats(self):
        """Return current statistics"""
        lstm_stats = lstm_detector.get_stats()
        
        return {
            'total_packets': self.total_packets,
            'threats_detected': self.total_threats,
            'ml_threats': self.ml_threats,
            'lstm_threats': self.lstm_threats,  # NEW
            'lstm_stats': lstm_stats,  # NEW
            'ml_trained': self.training_done,
            'cnn_trained': cnn_classifier.is_trained, # NEW
            'threat_stats': self.threat_stats,
            'recent_packets': self.packet_list[-10:] if self.packet_list else []
        }


packet_capture = PacketCapture()
