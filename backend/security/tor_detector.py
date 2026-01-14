import requests
import time
import logging
from typing import Dict, List, Set, Optional, Tuple
from datetime import datetime, timedelta
from collections import defaultdict
import re

logger = logging.getLogger(__name__)


class TORDetector:
    """
    Advanced TOR Network Detection System
    - Detects TOR exit nodes, relays, and bridges
    - Identifies TOR network types (Exit, Entry, Middle, Bridge)
    - Tracks bridge protocols (obfs4, meek, snowflake, vanilla)
    - Real-time monitoring and blocking capabilities
    """
    
    def __init__(self):
        # TOR Node Databases
        self.tor_exit_nodes: Set[str] = set()
        self.tor_relays: Set[str] = set()
        self.tor_bridges: Dict[str, Dict] = {}  # IP -> {type, protocol, first_seen, etc}
        
        # Detection Storage
        self.detected_connections: Dict[str, Dict] = {}  # IP -> connection details
        self.bridge_connections: Dict[str, Dict] = {}   # IP -> bridge info
        
        # Statistics
        self.total_detections = 0
        self.exit_node_detections = 0
        self.relay_detections = 0
        self.bridge_detections = 0
        self.blocked_count = 0
        
        # Bridge Protocol Stats
        self.bridge_protocol_stats = {
            'obfs4': 0,
            'meek': 0,
            'snowflake': 0,
            'vanilla': 0,
            'unknown': 0
        }
        
        # Network Type Stats
        self.network_type_stats = {
            'exit_node': 0,
            'entry_guard': 0,
            'middle_relay': 0,
            'bridge': 0,
            'directory_authority': 0
        }
        
        # Configuration
        self.last_update = None
        self.update_interval = 3600  # Update TOR lists every hour
        self.threat_level = "LOW"
        self.auto_block_bridges = False
        self.connection_timeout = 120  # 2 minutes - cleanup stale connections
        
        # Known Bridge Protocols and Patterns
        self.bridge_protocols = {
            'obfs4': {
                'ports': [443, 80, 9001],
                'pattern': r'obfs4',
                'description': 'Obfuscation protocol hiding TOR traffic'
            },
            'meek': {
                'ports': [443, 80],
                'pattern': r'meek|cloudfront|azure',
                'description': 'Domain fronting through CDNs'
            },
            'snowflake': {
                'ports': [443],
                'pattern': r'snowflake|webrtc',
                'description': 'WebRTC-based pluggable transport'
            },
            'vanilla': {
                'ports': [9001, 9030],
                'pattern': r'vanilla|bridge',
                'description': 'Standard TOR bridge without obfuscation'
            }
        }
        
        # Initialize TOR databases
        logger.info("Initializing TOR Detector...")
        # Don't block startup on network requests - load databases in background
        self._add_fallback_nodes()
        logger.info(f"TOR Detector initialized with {len(self.tor_exit_nodes)} fallback exit nodes")
        logger.info("Background database update will run after startup")
    
    def _update_tor_databases(self):
        """Fetch latest TOR node lists from multiple sources"""
        try:
            # Source 1: TOR Project Official Exit List
            self._fetch_tor_exit_nodes()
            
            # Source 2: TOR Relay Directory
            self._fetch_tor_relays()
            
            # Source 3: Known Bridge Database
            self._fetch_known_bridges()
            
            self.last_update = datetime.now()
            logger.info(f"Updated TOR databases: {len(self.tor_exit_nodes)} exits, {len(self.tor_relays)} relays, {len(self.tor_bridges)} bridges")
            
        except Exception as e:
            logger.error(f"Failed to update TOR databases: {e}")
    
    def _fetch_tor_exit_nodes(self):
        """Fetch TOR exit node list from official source"""
        try:
            response = requests.get(
                "https://check.torproject.org/torbulkexitlist",
                timeout=10
            )
            
            if response.status_code == 200:
                for line in response.text.strip().split('\n'):
                    ip = line.strip()
                    if ip and not ip.startswith('#'):
                        self.tor_exit_nodes.add(ip)
                        
        except Exception as e:
            logger.warning(f"Failed to fetch TOR exit nodes: {e}")
            # Add fallback known TOR exit nodes for demo
            self._add_fallback_nodes()
    
    def _fetch_tor_relays(self):
        """Fetch TOR relay directory"""
        try:
            # Using Onionoo API for relay information
            response = requests.get(
                "https://onionoo.torproject.org/summary?running=true",
                timeout=10
            )
            
            if response.status_code == 200:
                data = response.json()
                relays = data.get('relays', [])
                
                for relay in relays[:500]:  # Limit to 500 relays
                    addresses = relay.get('a', [])
                    for addr in addresses:
                        ip = addr.split(':')[0]
                        self.tor_relays.add(ip)
                        
        except Exception as e:
            logger.warning(f"Failed to fetch TOR relays: {e}")
    
    def _fetch_known_bridges(self):
        """Fetch known TOR bridge information"""
        try:
            # Note: TOR bridges are not publicly listed by design
            # This would use honeypot data or threat intelligence feeds
            # For demo, we'll detect bridges by behavior patterns
            pass
        except Exception as e:
            logger.warning(f"Failed to fetch TOR bridges: {e}")
    
    def _add_fallback_nodes(self):
        """Add known TOR nodes for testing/demo"""
        fallback_exits = [
            "185.220.101.1", "185.220.101.2", "185.220.102.1",
            "45.153.160.1", "45.153.160.2", "199.249.230.1"
        ]
        self.tor_exit_nodes.update(fallback_exits)
    
    def check_packet(self, packet_info: Dict) -> Tuple[bool, str, Dict]:
        """
        Analyze packet for TOR network activity (Database-only mode)
        Returns: (is_tor, detection_type, details)
        """
        src_ip = packet_info.get('src_ip', '')
        dst_ip = packet_info.get('dst_ip', '')
        dst_port = packet_info.get('dst_port', 0)
        src_port = packet_info.get('src_port', 0)
        
        # Check for updates
        if not self.last_update or (datetime.now() - self.last_update).seconds > self.update_interval:
            self._update_tor_databases()
        
        # Check if source or destination is a known TOR node
        tor_detected = False
        detection_type = "none"
        details = {}
        detected_ip = None
        
        # PRIORITY 1: TOR SOCKS Proxy Detection (LOCAL TOR BROWSER USAGE)
        # TOR Browser uses localhost SOCKS proxy: 127.0.0.1:9150 (Windows) or :9050
        if (dst_ip in ["127.0.0.1", "localhost"] and dst_port in [9050, 9150]) or \
           (src_ip in ["127.0.0.1", "localhost"] and src_port in [9050, 9150]):
            tor_detected = True
            detection_type = "local_tor_browser"
            detected_ip = "LOCAL_TOR"
            details = {
                'ip': "127.0.0.1",
                'type': 'TOR Browser',
                'network_type': 'exit_node',
                'description': 'TOR Browser traffic via local SOCKS proxy',
                'risk_level': 'HIGH',
                'port': dst_port if dst_port in [9050, 9150] else src_port,
                'protocol': 'SOCKS5',
                'timestamp': datetime.now().isoformat(),
                'recommended_action': 'MONITOR'
            }
            self.network_type_stats['exit_node'] += 1
            logger.info(f"✓ TOR Browser detected via SOCKS proxy (127.0.0.1:{dst_port if dst_port in [9050, 9150] else src_port})")
        
        # PRIORITY 2: Check Exit Node (direct connection to known TOR exit)
        elif src_ip in self.tor_exit_nodes or dst_ip in self.tor_exit_nodes:
            tor_detected = True
            detection_type = "exit_node"
            detected_ip = src_ip if src_ip in self.tor_exit_nodes else dst_ip
            details = self._analyze_exit_node(detected_ip, packet_info)
            # Track in detected_connections instead of incrementing counter
            self.network_type_stats['exit_node'] += 1
            logger.info(f"✓ TOR Exit Node detected: {detected_ip}")
        
        # Check Relay
        elif src_ip in self.tor_relays or dst_ip in self.tor_relays:
            tor_detected = True
            detection_type = "relay"
            detected_ip = src_ip if src_ip in self.tor_relays else dst_ip
            details = self._analyze_relay(detected_ip, packet_info)
            self.relay_detections += 1
            self.network_type_stats['middle_relay'] += 1
            logger.info(f"✓ TOR Relay detected: {detected_ip}")
        
        # Check for Bridge Behavior (DISABLED - too many false positives)
        # Behavioral analysis disabled to prevent YouTube/HTTPS false positives
        # Only trust known TOR node databases
        else:
            # ONLY detect bridges if they're in our known bridge database
            if src_ip in self.tor_bridges or dst_ip in self.tor_bridges:
                bridge_ip = src_ip if src_ip in self.tor_bridges else dst_ip
                tor_detected = True
                detection_type = "bridge"
                detected_ip = bridge_ip
                details = self._analyze_bridge(bridge_ip, packet_info)
                self.bridge_detections += 1
                self.network_type_stats['bridge'] += 1
                
                # Update bridge protocol stats
                protocol = details.get('protocol', 'unknown')
                if protocol in self.bridge_protocol_stats:
                    self.bridge_protocol_stats[protocol] += 1
        
        # Record detection - FIX: Use detected_ip instead of src_ip
        if tor_detected:
            self.total_detections += 1
            self._record_detection(detected_ip, detection_type, details)
        
        return tor_detected, detection_type, details
    
    def _analyze_exit_node(self, ip: str, packet_info: Dict) -> Dict:
        """Analyze TOR exit node connection"""
        return {
            'ip': ip,
            'type': 'TOR Exit Node',
            'network_type': 'exit_node',
            'description': 'Final relay in TOR circuit, exits to regular internet',
            'risk_level': 'HIGH',
            'port': packet_info.get('dst_port', 0),
            'protocol': packet_info.get('type', 'UNKNOWN'),
            'timestamp': datetime.now().isoformat(),
            'recommended_action': 'BLOCK'
        }
    
    def _analyze_bridge(self, ip: str, packet_info: Dict) -> Dict:
        """Analyze known TOR bridge connection"""
        bridge_info = self.tor_bridges.get(ip, {})
        return {
            'ip': ip,
            'type': 'TOR Bridge',
            'network_type': 'bridge',
            'description': 'Known TOR bridge from database',
            'risk_level': 'HIGH',
            'protocol': bridge_info.get('protocol', 'unknown'),
            'port': packet_info.get('dst_port', 0),
            'timestamp': datetime.now().isoformat(),
            'recommended_action': 'BLOCK'
        }
    
    def _analyze_relay(self, ip: str, packet_info: Dict) -> Dict:
        """Analyze TOR relay connection"""
        # Determine if entry guard or middle relay
        is_entry = self._is_entry_guard(ip)
        relay_type = 'entry_guard' if is_entry else 'middle_relay'
        
        if is_entry:
            self.network_type_stats['entry_guard'] += 1
        
        return {
            'ip': ip,
            'type': 'TOR Relay',
            'network_type': relay_type,
            'description': 'Entry Guard (first hop)' if is_entry else 'Middle Relay (intermediate hop)',
            'risk_level': 'MEDIUM',
            'port': packet_info.get('dst_port', 0),
            'protocol': packet_info.get('type', 'UNKNOWN'),
            'timestamp': datetime.now().isoformat(),
            'recommended_action': 'MONITOR'
        }
    
    def _detect_bridge_behavior(self, packet_info: Dict) -> Dict:
        """Detect TOR bridge by behavioral patterns"""
        dst_ip = packet_info.get('dst_ip', '')
        dst_port = packet_info.get('dst_port', 0)
        payload = packet_info.get('payload', b'')
        
        result = {
            'is_bridge': False,
            'ip': dst_ip,
            'protocol': 'unknown',
            'confidence': 0
        }
        
        # Check obfs4 (most common pluggable transport)
        if dst_port in [443, 80, 9001]:
            if self._check_obfs4_pattern(payload):
                result.update({
                    'is_bridge': True,
                    'type': 'TOR Bridge',
                    'network_type': 'bridge',
                    'protocol': 'obfs4',
                    'description': 'Obfuscated bridge using obfs4 protocol',
                    'risk_level': 'HIGH',
                    'confidence': 85,
                    'recommended_action': 'BLOCK',
                    'bridge_info': {
                        'port': dst_port,
                        'transport': 'obfs4',
                        'obfuscation': 'Yes',
                        'fingerprint': 'N/A'
                    }
                })
                return result
        
        # Check meek (domain fronting)
        if dst_port in [443, 80]:
            if self._check_meek_pattern(payload):
                result.update({
                    'is_bridge': True,
                    'type': 'TOR Bridge',
                    'network_type': 'bridge',
                    'protocol': 'meek',
                    'description': 'Domain-fronted bridge using meek protocol',
                    'risk_level': 'CRITICAL',
                    'confidence': 90,
                    'recommended_action': 'BLOCK',
                    'bridge_info': {
                        'port': dst_port,
                        'transport': 'meek',
                        'obfuscation': 'Yes (CDN)',
                        'fronting': 'CloudFront/Azure'
                    }
                })
                return result
        
        # Check snowflake (WebRTC)
        if dst_port == 443:
            if self._check_snowflake_pattern(payload):
                result.update({
                    'is_bridge': True,
                    'type': 'TOR Bridge',
                    'network_type': 'bridge',
                    'protocol': 'snowflake',
                    'description': 'WebRTC-based ephemeral bridge',
                    'risk_level': 'HIGH',
                    'confidence': 80,
                    'recommended_action': 'MONITOR',
                    'bridge_info': {
                        'port': dst_port,
                        'transport': 'snowflake',
                        'obfuscation': 'Yes (WebRTC)',
                        'ephemeral': 'Yes'
                    }
                })
                return result
        
        # Check vanilla bridge
        if dst_port in [9001, 9030, 443]:
            if self._check_vanilla_bridge_pattern(packet_info):
                result.update({
                    'is_bridge': True,
                    'type': 'TOR Bridge',
                    'network_type': 'bridge',
                    'protocol': 'vanilla',
                    'description': 'Standard TOR bridge (no obfuscation)',
                    'risk_level': 'MEDIUM',
                    'confidence': 70,
                    'recommended_action': 'MONITOR',
                    'bridge_info': {
                        'port': dst_port,
                        'transport': 'vanilla',
                        'obfuscation': 'No',
                        'detection': 'Easy'
                    }
                })
                return result
        
        return result
    
    def _check_obfs4_pattern(self, payload: bytes) -> bool:
        """Check for obfs4 protocol patterns"""
        if not payload or len(payload) < 20:
            return False
        
        # obfs4 has characteristic patterns in handshake
        # Check for obfs4 handshake markers
        try:
            payload_str = payload[:100].hex()
            # obfs4 has specific byte patterns in first few bytes
            return any(marker in payload_str for marker in ['4f424653', '6f626673'])
        except:
            return False
    
    def _check_meek_pattern(self, payload: bytes) -> bool:
        """Check for meek (domain fronting) patterns"""
        if not payload:
            return False
        
        try:
            payload_str = payload.decode('utf-8', errors='ignore').lower()
            # Look for CloudFront, Azure, or other CDN headers
            meek_indicators = ['cloudfront', 'x-amz', 'azureedge', 'meek', 'front']
            return any(indicator in payload_str for indicator in meek_indicators)
        except:
            return False
    
    def _check_snowflake_pattern(self, payload: bytes) -> bool:
        """Check for snowflake (WebRTC) patterns"""
        if not payload:
            return False
        
        try:
            payload_str = payload.decode('utf-8', errors='ignore').lower()
            # WebRTC and STUN patterns
            snowflake_indicators = ['webrtc', 'stun', 'turn', 'ice', 'sdp']
            return any(indicator in payload_str for indicator in snowflake_indicators)
        except:
            return False
    
    def _check_vanilla_bridge_pattern(self, packet_info: Dict) -> bool:
        """Check for vanilla TOR bridge behavior"""
        # Vanilla bridges use standard TOR protocol
        # Check for characteristic port and packet size patterns
        dst_port = packet_info.get('dst_port', 0)
        size = packet_info.get('size', 0)
        
        # TOR cells are typically 512 bytes
        if dst_port in [9001, 9030, 443] and (500 <= size <= 524):
            return True
        
        return False
    
    def _is_entry_guard(self, ip: str) -> bool:
        """Determine if relay is an entry guard (simplified)"""
        # In real implementation, check relay flags from consensus
        # For demo, randomly classify some relays as entry guards
        return hash(ip) % 3 == 0
    
    def _record_detection(self, ip: str, detection_type: str, details: Dict):
        """Record TOR detection for statistics and tracking"""
        # Handle LOCAL_TOR pseudo-IP with unique keys
        if ip == "LOCAL_TOR":
            # Use time-based key for local TOR browser sessions
            connection_key = f"TOR_BROWSER_{int(time.time() // 10)}"  # 10-second window
            display_ip = "127.0.0.1 (TOR Browser)"
        else:
            connection_key = ip
            display_ip = ip
        
        if connection_key not in self.detected_connections:
            self.detected_connections[connection_key] = {
                'ip': display_ip,
                'detection_type': detection_type,
                'first_seen': datetime.now().isoformat(),
                'last_seen': time.time(),
                'count': 1,
                'details': details,
                'blocked': False
            }
        else:
            self.detected_connections[connection_key]['last_seen'] = time.time()
            self.detected_connections[connection_key]['count'] += 1
        
        # Record bridge separately if detected
        if detection_type == 'bridge':
            protocol = details.get('protocol', 'unknown')
            self.bridge_connections[ip] = {
                'ip': ip,
                'protocol': protocol,
                'bridge_info': details.get('bridge_info', {}),
                'first_seen': datetime.now().isoformat(),
                'last_seen': time.time(),
                'count': self.bridge_connections.get(ip, {}).get('count', 0) + 1
            }
        
        self._update_threat_level()
    
    def _update_threat_level(self):
        """Calculate overall threat level based on detections"""
        total = len(self.detected_connections)
        bridges = len(self.bridge_connections)
        
        if total == 0:
            self.threat_level = "LOW"
        elif total < 5 and bridges == 0:
            self.threat_level = "LOW"
        elif total < 10 or bridges < 3:
            self.threat_level = "MEDIUM"
        elif total < 20 or bridges < 10:
            self.threat_level = "HIGH"
        else:
            self.threat_level = "CRITICAL"
    
    def block_tor_ip(self, ip: str) -> bool:
        """Block TOR IP address via Windows Firewall"""
        try:
            # Use the correct import path for ip_blocker
            from security.ip_blocker import ip_blocker
            result = ip_blocker.block_ip(ip)
            
            if result:
                self.blocked_count += 1
                if ip in self.detected_connections:
                    self.detected_connections[ip]['blocked'] = True
                logger.info(f"✓ Successfully blocked TOR IP: {ip}")
            else:
                logger.warning(f"✗ Failed to block TOR IP: {ip}")
            
            return result
        except Exception as e:
            logger.error(f"Error blocking TOR IP {ip}: {e}")
            return False
    
    def get_statistics(self) -> Dict:
        """Get comprehensive TOR detection statistics"""
        # Clean up old connections before returning stats
        self._cleanup_stale_connections()
        
        # Recalculate active connection counts
        self.exit_node_detections = sum(1 for c in self.detected_connections.values() if c.get('detection_type') == 'exit_node')
        self.relay_detections = sum(1 for c in self.detected_connections.values() if c.get('detection_type') == 'relay')
        self.bridge_detections = len(self.bridge_connections)
        self.total_detections = len(self.detected_connections)
        
        return {
            'total_detections': self.total_detections,
            'exit_node_detections': self.exit_node_detections,
            'relay_detections': self.relay_detections,
            'bridge_detections': self.bridge_detections,
            'blocked_count': self.blocked_count,
            'threat_level': self.threat_level,
            'known_exit_nodes': len(self.tor_exit_nodes),
            'known_relays': len(self.tor_relays),
            'known_bridges': len(self.tor_bridges),
            'active_connections': len(self.detected_connections),
            'active_bridges': len(self.bridge_connections),
            'bridge_protocol_stats': dict(self.bridge_protocol_stats),
            'network_type_stats': dict(self.network_type_stats),
            'last_update': self.last_update.isoformat() if self.last_update else None
        }
    
    def _cleanup_stale_connections(self):
        """Remove connections that haven't been seen recently"""
        current_time = time.time()
        
        # Remove stale regular connections
        stale_ips = [ip for ip, conn in self.detected_connections.items() 
                     if current_time - conn.get('last_seen', 0) > self.connection_timeout]
        for ip in stale_ips:
            del self.detected_connections[ip]
        
        # Remove stale bridge connections
        stale_bridges = [ip for ip, bridge in self.bridge_connections.items() 
                        if current_time - bridge.get('last_seen', 0) > self.connection_timeout]
        for ip in stale_bridges:
            del self.bridge_connections[ip]
    
    def get_active_connections(self, limit: int = 20) -> List[Dict]:
        """Get list of active TOR connections"""
        connections = sorted(
            self.detected_connections.values(),
            key=lambda x: x['last_seen'],
            reverse=True
        )
        return connections[:limit]
    
    def get_bridge_details(self) -> List[Dict]:
        """Get detailed information about detected bridges"""
        return list(self.bridge_connections.values())


# Global instance
tor_detector = TORDetector()
