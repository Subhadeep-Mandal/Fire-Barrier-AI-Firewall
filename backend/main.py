from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from contextlib import asynccontextmanager
import asyncio
import uvicorn
from capture.packet_sniffer import packet_capture
from security.ip_blocker import ip_blocker
from security.virus_scanner import virus_scanner
from security.deception import deception_module
from security.tor_detector import tor_detector
from security.tor_monitor_daemon import init_tor_monitor
from api import routes as api_routes
from api import websocket as ws_broadcast
from database.db import init_db


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Lifespan event handler for startup/shutdown"""
    # Startup
    init_db() # Initialize Database
    
    # Initialize TOR monitor daemon for continuous detection
    init_tor_monitor(tor_detector)
    
    # Guard against duplicate packet capture on reload
    if not packet_capture.is_running:
        packet_capture.start_capture()
    
    # Start Virus Protection (Monitor Downloads folder)
    import os
    downloads_path = os.path.expanduser("~/Downloads")
    if os.path.exists(downloads_path):
        virus_scanner.start_monitoring(downloads_path)
    else:
        # Fallback to current directory if Downloads doesn't exist
        virus_scanner.start_monitoring(".")

    # Start Deception Module (Honey Ports)
    deception_module.start_honey_ports()

    try:
        ws_broadcast.register_loop(asyncio.get_running_loop())
    except Exception:
        pass
    yield
    # Shutdown (cleanup if needed in future)

app = FastAPI(title="AI-NGFW Backend", lifespan=lifespan)

# include API router (federated endpoints, websocket router lives separately)
app.include_router(api_routes.router, prefix="/api")
# websocket endpoints
app.include_router(ws_broadcast.router)


# CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:5173"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/")
def read_root():
    return {"message": "AI-NGFW Backend Running with Advanced Threat Detection!"}


@app.get("/api/stats")
def get_stats():
    stats = packet_capture.get_stats()
    return {
        "total_packets": int(stats['total_packets']),
        "threats_detected": int(stats['threats_detected']),
        "ml_threats": int(stats['ml_threats']),
        "lstm_threats": int(stats.get('lstm_threats', 0)),
        "ml_trained": bool(stats['ml_trained']),
        "lstm_trained": bool(stats.get('lstm_stats', {}).get('is_trained', False)),
        "cnn_trained": bool(stats.get('cnn_trained', False)), # NEW
        "lstm_sequences_collected": int(stats.get('lstm_stats', {}).get('sequences_collected', 0)),
        "lstm_sequences_needed": int(stats.get('lstm_stats', {}).get('sequences_needed', 20)),
        "blocked_ips_count": len(ip_blocker.get_blocked_ips()),
        "threat_stats": stats.get('threat_stats', {}),
        "status": "running"
    }


@app.get("/api/packets")
def get_packets():
    stats = packet_capture.get_stats()
    return stats['recent_packets']


@app.get("/api/threats")
def get_threats():
    """Get recent threat packets - last 10 threats"""
    threats = packet_capture.threat_list
    
    clean_threats = []
    for threat in threats:
        clean_threat = {
            'id': int(threat.get('id', 0)),
            'src_ip': threat.get('src_ip', 'N/A'),
            'dst_ip': threat.get('dst_ip', 'N/A'),
            'src_port': int(threat.get('src_port', 0)) if threat.get('src_port') else None,
            'dst_port': int(threat.get('dst_port', 0)) if threat.get('dst_port') else None,
            'type': threat.get('type', 'OTHER'),
            'size': int(threat.get('size', 0)),
            'detection_method': threat.get('detection_method', 'Unknown'),
            'blocked': bool(threat.get('blocked', False)),
            'severity': threat.get('severity', 'LOW'),
            'threat_types': threat.get('threat_types', []),
            'timestamp': float(threat.get('timestamp', 0))
        }
        clean_threats.append(clean_threat)
    
    return clean_threats


@app.get("/api/threat-stats")
def get_threat_stats():
    """Get detailed threat statistics by category"""
    stats = packet_capture.get_stats()
    threat_stats = stats.get('threat_stats', {})
    
    return {
        "categories": {
            "ddos": threat_stats.get('ddos', 0),
            "port_scan": threat_stats.get('port_scan', 0),
            "malware": threat_stats.get('malware', 0),
            "sql_injection": threat_stats.get('sql_injection', 0),
            "xss": threat_stats.get('xss', 0),
            "command_injection": threat_stats.get('command_injection', 0),
            "directory_traversal": threat_stats.get('directory_traversal', 0)
        },
        "total_advanced_threats": sum(threat_stats.values()),
        "most_common": max(threat_stats.items(), key=lambda x: x[1])[0] if threat_stats else "none"
    }


@app.get("/api/lstm-stats")
def get_lstm_stats():
    """Get detailed LSTM training and detection statistics"""
    stats = packet_capture.get_stats()
    lstm_stats = stats.get('lstm_stats', {})
    
    return {
        "is_trained": lstm_stats.get('is_trained', False),
        "sequences_collected": lstm_stats.get('sequences_collected', 0),
        "sequences_needed": lstm_stats.get('sequences_needed', 20),
        "sequence_length": lstm_stats.get('sequence_length', 10),
        "training_progress": min(1000, int((lstm_stats.get('sequences_collected', 0) / 20) * 100)),
        "lstm_threats_detected": int(stats.get('lstm_threats', 0)),
        "status": "trained" if lstm_stats.get('is_trained', False) else "collecting_data"
    }


@app.get("/api/blocked-ips")
def get_blocked_ips():
    """Get list of blocked IPs"""
    return {
        "blocked_ips": ip_blocker.get_blocked_ips(),
        "count": len(ip_blocker.get_blocked_ips())
    }


@app.post("/api/block-ip/{ip_address}")
def block_ip_manual(ip_address: str):
    """Manually block an IP"""
    success = ip_blocker.block_ip(ip_address)
    return {
        "success": success,
        "ip": ip_address,
        "message": f"IP {ip_address} {'blocked' if success else 'could not be blocked'}"
    }


@app.post("/api/unblock-ip/{ip_address}")
def unblock_ip_manual(ip_address: str):
    """Manually unblock an IP"""
    success = ip_blocker.unblock_ip(ip_address)
    return {
        "success": success,
        "ip": ip_address,
        "message": f"IP {ip_address} {'unblocked' if success else 'could not be unblocked'}"
    }


@app.post("/api/unblock-all")
def unblock_all_ips():
    """Unblock all blocked IPs"""
    blocked_ips = ip_blocker.get_blocked_ips().copy()
    unblocked = []
    failed = []
    
    for ip in blocked_ips:
        success = ip_blocker.unblock_ip(ip)
        if success:
            unblocked.append(ip)
        else:
            failed.append(ip)
    
    return {
        "unblocked": unblocked,
        "failed": failed,
        "message": f"Unblocked {len(unblocked)} IPs, failed: {len(failed)}"
    }


# === TOR Detection Endpoints ===

@app.get("/api/tor-stats")
def get_tor_stats():
    """Get TOR detection statistics"""
    try:
        stats = tor_detector.get_statistics()
        # Convert defaultdict to regular dict for JSON serialization
        if 'bridge_protocol_stats' in stats:
            stats['bridge_protocol_stats'] = dict(stats['bridge_protocol_stats'])
        if 'network_type_stats' in stats:
            stats['network_type_stats'] = dict(stats['network_type_stats'])
        return stats
    except Exception as e:
        print(f"Error getting TOR stats: {e}")
        return {
            "total_detections": 0,
            "exit_node_detections": 0,
            "relay_detections": 0,
            "bridge_detections": 0,
            "blocked_count": 0,
            "threat_level": "LOW",
            "known_exit_nodes": 0,
            "known_relays": 0,
            "known_bridges": 0,
            "active_connections": 0,
            "active_bridges": 0,
            "bridge_protocol_stats": {},
            "network_type_stats": {},
            "last_update": None
        }


@app.get("/api/tor-connections")
def get_tor_connections():
    """Get active TOR connections"""
    connections = tor_detector.get_active_connections(limit=50)
    return {
        "connections": connections,
        "count": len(connections)
    }


@app.get("/api/tor-bridges")
def get_tor_bridges():
    """Get detected TOR bridge details"""
    bridges = tor_detector.get_bridge_details()
    return {
        "bridges": bridges,
        "count": len(bridges)
    }


@app.post("/api/block-tor-ip/{ip_address}")
def block_tor_ip(ip_address: str):
    """Block a TOR IP address"""
    success = tor_detector.block_tor_ip(ip_address)
    return {
        "success": success,
        "ip": ip_address,
        "blocked": success,
        "message": f"TOR IP {ip_address} {'blocked successfully' if success else 'could not be blocked'}"
    }


if __name__ == "__main__":
    uvicorn.run(app, host="0.0.0.0", port=8000)
