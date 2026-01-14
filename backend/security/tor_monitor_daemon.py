"""
TOR Network Monitoring Daemon
Continuously monitors for TOR connections using multiple detection methods.
Inspired by previous implementation with daemon-based monitoring.
"""

import threading
import time
import psutil
import socket
from typing import Dict, List, Set, Tuple, Optional
import logging
from datetime import datetime

logger = logging.getLogger(__name__)


class TORMonitorDaemon:
    """
    Daemon-based TOR monitoring system that continuously checks for:
    1. TOR process (tor.exe) running
    2. SOCKS proxy ports (9050, 9150) active
    3. Network connections to known TOR nodes
    4. Connections through TOR ports
    """
    
    def __init__(self, tor_detector):
        self.tor_detector = tor_detector
        self.is_running = False
        self.monitor_thread = None
        self.check_interval = 2  # Check every 2 seconds
        
        # TOR process names to look for
        self.tor_process_names = {'tor.exe', 'tor', 'firefox.exe', 'torbrowser.exe'}
        
        # TOR ports to monitor
        self.tor_ports = {9001, 9030, 9040, 9050, 9051, 9150}
        self.socks_ports = {9050, 9150}  # SOCKS proxy ports
        
        # Detection state
        self.tor_process_detected = False
        self.socks_proxy_detected = False
        self.active_tor_connections: Set[str] = set()
        
        logger.info("TOR Monitor Daemon initialized")
    
    def start(self):
        """Start the monitoring daemon"""
        if self.is_running:
            logger.warning("TOR Monitor Daemon already running")
            return
        
        self.is_running = True
        self.monitor_thread = threading.Thread(target=self._monitor_loop, daemon=True)
        self.monitor_thread.start()
        logger.info("✅ TOR Monitor Daemon started")
    
    def stop(self):
        """Stop the monitoring daemon"""
        self.is_running = False
        if self.monitor_thread:
            self.monitor_thread.join(timeout=5)
        logger.info("TOR Monitor Daemon stopped")
    
    def _monitor_loop(self):
        """Main monitoring loop"""
        logger.info("🔍 TOR Monitor Daemon loop started")
        check_count = 0
        
        while self.is_running:
            try:
                check_count += 1
                
                # Check 1: TOR process detection
                self._check_tor_process()
                
                # Check 2: SOCKS proxy detection
                self._check_socks_proxy()
                
                # Check 3: Active TOR connections
                self._check_active_connections()
                
                # Log status every 30 seconds (15 checks)
                if check_count % 15 == 0:
                    active = len(self.tor_detector.detected_connections)
                    logger.info(f"📊 TOR Monitor: {active} active detection(s), Process: {self.tor_process_detected}, SOCKS: {self.socks_proxy_detected}")
                
                # Sleep before next check
                time.sleep(self.check_interval)
                
            except Exception as e:
                logger.error(f"Error in TOR monitor loop: {e}")
                time.sleep(self.check_interval)
    
    def _check_tor_process(self):
        """Check if TOR process is running"""
        try:
            for proc in psutil.process_iter(['name', 'pid']):
                try:
                    proc_name = proc.info['name'].lower()
                    if any(tor_name in proc_name for tor_name in self.tor_process_names):
                        if not self.tor_process_detected:
                            self.tor_process_detected = True
                            logger.warning(f"🔴 TOR Process Detected: {proc.info['name']} (PID: {proc.info['pid']})")
                            self._record_tor_process(proc.info)
                        return
                except (psutil.NoSuchProcess, psutil.AccessDenied):
                    continue
            
            # No TOR process found
            if self.tor_process_detected:
                self.tor_process_detected = False
                logger.info("TOR process stopped")
                
        except Exception as e:
            logger.error(f"Error checking TOR process: {e}")
    
    def _check_socks_proxy(self):
        """Check if SOCKS proxy ports are listening"""
        try:
            listening_ports = set()
            
            for conn in psutil.net_connections(kind='inet'):
                if conn.status == 'LISTEN' and conn.laddr.port in self.socks_ports:
                    listening_ports.add(conn.laddr.port)
                    
                    if not self.socks_proxy_detected:
                        self.socks_proxy_detected = True
                        logger.warning(f"🔴 TOR SOCKS Proxy Detected on port {conn.laddr.port}")
                        self._record_socks_detection(conn.laddr.port)
            
            if not listening_ports and self.socks_proxy_detected:
                self.socks_proxy_detected = False
                logger.info("TOR SOCKS proxy stopped")
                
        except Exception as e:
            logger.error(f"Error checking SOCKS proxy: {e}")
    
    def _check_active_connections(self):
        """Check for active connections to TOR network"""
        try:
            current_connections = set()
            
            for conn in psutil.net_connections(kind='inet'):
                # Check outgoing connections
                if conn.status == 'ESTABLISHED' and conn.raddr:
                    remote_ip = conn.raddr.ip
                    remote_port = conn.raddr.port
                    local_port = conn.laddr.port if conn.laddr else None
                    
                    # Check 1: Connection through TOR port
                    if local_port in self.tor_ports or remote_port in self.tor_ports:
                        conn_key = f"{remote_ip}:{remote_port}"
                        current_connections.add(conn_key)
                        
                        if conn_key not in self.active_tor_connections:
                            logger.warning(f"🔴 TOR Port Connection: {conn.laddr.ip}:{local_port} -> {remote_ip}:{remote_port}")
                            self._record_tor_connection(conn)
                    
                    # Check 2: Connection to known TOR node
                    elif remote_ip in self.tor_detector.tor_exit_nodes or remote_ip in self.tor_detector.tor_relays:
                        conn_key = f"{remote_ip}:{remote_port}"
                        current_connections.add(conn_key)
                        
                        if conn_key not in self.active_tor_connections:
                            node_type = "Exit Node" if remote_ip in self.tor_detector.tor_exit_nodes else "Relay"
                            logger.warning(f"🔴 TOR {node_type} Connection: {remote_ip}:{remote_port}")
                            self._record_tor_node_connection(remote_ip, remote_port, node_type.lower().replace(" ", "_"))
            
            # Update active connections
            self.active_tor_connections = current_connections
            
        except Exception as e:
            logger.error(f"Error checking active connections: {e}")
    
    def _record_tor_process(self, proc_info: Dict):
        """Record TOR process detection"""
        try:
            detection_key = 'LOCAL_TOR_PROCESS'
            
            # Update existing detection or create new one
            if detection_key in self.tor_detector.detected_connections:
                # Update last_seen to keep detection alive
                self.tor_detector.detected_connections[detection_key]['last_seen'] = time.time()
                self.tor_detector.detected_connections[detection_key]['count'] = \
                    self.tor_detector.detected_connections[detection_key].get('count', 0) + 1
            else:
                # Create new detection
                detection_data = {
                    'ip': 'LOCAL_TOR_PROCESS',
                    'detection_type': 'local_tor_process',
                    'details': {
                        'description': f"TOR Process: {proc_info['name']} (PID: {proc_info['pid']})",
                        'threat_level': 'HIGH',
                        'process_name': proc_info['name'],
                        'pid': proc_info['pid']
                    },
                    'first_seen': time.time(),
                    'last_seen': time.time(),
                    'count': 1,
                    'blocked': False
                }
                self.tor_detector.detected_connections[detection_key] = detection_data
                self.tor_detector.total_detections += 1
                logger.info(f"✅ New TOR process detection: {proc_info['name']}")
            
        except Exception as e:
            logger.error(f"Error recording TOR process: {e}")
    
    def _record_socks_detection(self, port: int):
        """Record SOCKS proxy detection"""
        try:
            detection_key = f"LOCAL_SOCKS_{port}"
            
            # Update existing detection or create new one
            if detection_key in self.tor_detector.detected_connections:
                # Update last_seen to keep detection alive
                self.tor_detector.detected_connections[detection_key]['last_seen'] = time.time()
                self.tor_detector.detected_connections[detection_key]['count'] = \
                    self.tor_detector.detected_connections[detection_key].get('count', 0) + 1
            else:
                # Create new detection
                detection_data = {
                    'ip': '127.0.0.1',
                    'detection_type': 'local_tor_browser',
                    'details': {
                        'description': f"TOR Browser SOCKS proxy active on port {port}",
                        'threat_level': 'HIGH',
                        'port': port
                    },
                    'first_seen': time.time(),
                    'last_seen': time.time(),
                    'count': 1,
                    'blocked': False
                }
                self.tor_detector.detected_connections[detection_key] = detection_data
                self.tor_detector.total_detections += 1
                logger.info(f"✅ New TOR Browser detection on port {port}")
            
        except Exception as e:
            logger.error(f"Error recording SOCKS detection: {e}")
    
    def _record_tor_connection(self, conn):
        """Record TOR port connection"""
        try:
            remote_ip = conn.raddr.ip
            remote_port = conn.raddr.port
            local_port = conn.laddr.port if conn.laddr else 0
            
            detection_key = f"{remote_ip}_{remote_port}"
            
            # Update existing detection or create new one
            if detection_key in self.tor_detector.detected_connections:
                # Update last_seen to keep detection alive
                self.tor_detector.detected_connections[detection_key]['last_seen'] = time.time()
                self.tor_detector.detected_connections[detection_key]['count'] = \
                    self.tor_detector.detected_connections[detection_key].get('count', 0) + 1
            else:
                # Create new detection
                detection_data = {
                    'ip': remote_ip,
                    'detection_type': 'tor_port_connection',
                    'details': {
                        'description': f"Connection through TOR port {local_port} to {remote_ip}:{remote_port}",
                        'threat_level': 'MEDIUM',
                        'local_port': local_port,
                        'remote_port': remote_port
                    },
                    'first_seen': time.time(),
                    'last_seen': time.time(),
                    'count': 1,
                    'blocked': False
                }
                self.tor_detector.detected_connections[detection_key] = detection_data
                self.tor_detector.total_detections += 1
                logger.info(f"✅ New TOR port connection: {remote_ip}:{remote_port}")
            
        except Exception as e:
            logger.error(f"Error recording TOR connection: {e}")
    
    def _record_tor_node_connection(self, ip: str, port: int, node_type: str):
        """Record connection to known TOR node"""
        try:
            detection_key = f"{ip}_{port}"
            
            # Determine network type for better classification
            if ip in self.tor_detector.tor_exit_nodes:
                network_type = 'exit_node'
                threat_level = 'HIGH'
            else:
                network_type = 'middle_relay'
                threat_level = 'MEDIUM'
            
            # Update existing detection or create new one
            if detection_key in self.tor_detector.detected_connections:
                # Update last_seen to keep detection alive
                self.tor_detector.detected_connections[detection_key]['last_seen'] = time.time()
                self.tor_detector.detected_connections[detection_key]['count'] = \
                    self.tor_detector.detected_connections[detection_key].get('count', 0) + 1
            else:
                # Create new detection
                detection_data = {
                    'ip': ip,
                    'detection_type': network_type,
                    'details': {
                        'description': f"Connection to TOR {node_type} at {ip}:{port}",
                        'threat_level': threat_level,
                        'port': port,
                        'node_type': node_type,
                        'network_type': network_type
                    },
                    'first_seen': time.time(),
                    'last_seen': time.time(),
                    'count': 1,
                    'blocked': False
                }
                self.tor_detector.detected_connections[detection_key] = detection_data
                self.tor_detector.total_detections += 1
                
                # Update statistics
                if network_type == 'exit_node':
                    self.tor_detector.exit_node_detections += 1
                else:
                    self.tor_detector.relay_detections += 1
                
                logger.info(f"✅ New TOR {node_type} connection: {ip}:{port}")
            
        except Exception as e:
            logger.error(f"Error recording TOR node connection: {e}")
    
    def get_status(self) -> Dict:
        """Get current daemon status"""
        return {
            'running': self.is_running,
            'tor_process_detected': self.tor_process_detected,
            'socks_proxy_detected': self.socks_proxy_detected,
            'active_connections': len(self.active_tor_connections),
            'check_interval': self.check_interval
        }


# Global daemon instance (initialized in main.py after tor_detector is ready)
tor_monitor_daemon: Optional[TORMonitorDaemon] = None


def init_tor_monitor(tor_detector):
    """Initialize and start the TOR monitor daemon"""
    global tor_monitor_daemon
    
    if tor_monitor_daemon is None:
        # Update TOR databases in background thread
        import threading
        def update_databases():
            try:
                logger.info("🔄 Updating TOR databases in background...")
                tor_detector._update_tor_databases()
                logger.info(f"✅ TOR databases updated: {len(tor_detector.tor_exit_nodes)} exit nodes, {len(tor_detector.tor_relays)} relays")
            except Exception as e:
                logger.warning(f"Failed to update TOR databases: {e}")
        
        db_thread = threading.Thread(target=update_databases, daemon=True)
        db_thread.start()
        
        # Start monitoring daemon
        tor_monitor_daemon = TORMonitorDaemon(tor_detector)
        tor_monitor_daemon.start()
        logger.info("✅ TOR Monitor Daemon initialized and started")
    
    return tor_monitor_daemon
