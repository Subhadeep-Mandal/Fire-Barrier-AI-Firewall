#!/usr/bin/env python3
"""
Test TOR SOCKS Detection
Simulates TOR Browser traffic to localhost:9150
"""

import sys
sys.path.insert(0, '../backend')

from security.tor_detector import tor_detector

print("="*60)
print("TOR SOCKS DETECTION TEST")
print("="*60)

# Test 1: TOR Browser SOCKS traffic (127.0.0.1:9150)
print("\n[Test 1] TOR Browser → localhost:9150 (SOCKS)")
packet1 = {
    'src_ip': '10.246.141.49',
    'dst_ip': '127.0.0.1',
    'src_port': 54321,
    'dst_port': 9150,
    'type': 'TCP',
    'size': 256
}

is_tor, detection_type, details = tor_detector.check_packet(packet1)
print(f"  Detected: {is_tor}")
print(f"  Type: {detection_type}")
print(f"  Details: {details.get('type', 'N/A')}")
print(f"  Risk: {details.get('risk_level', 'N/A')}")

# Test 2: TOR OR port (9001)
print("\n[Test 2] Connection to localhost:9001 (OR port)")
packet2 = {
    'src_ip': '10.246.141.49',
    'dst_ip': '127.0.0.1',
    'src_port': 54322,
    'dst_port': 9001,
    'type': 'TCP',
    'size': 512
}

is_tor, detection_type, details = tor_detector.check_packet(packet2)
print(f"  Detected: {is_tor}")
print(f"  Type: {detection_type}")

# Test 3: Real TOR exit node (should still work)
print("\n[Test 3] Real TOR exit node (171.25.193.132)")
packet3 = {
    'src_ip': '10.246.141.49',
    'dst_ip': '171.25.193.132',
    'src_port': 54323,
    'dst_port': 443,
    'type': 'TCP',
    'size': 1024
}

is_tor, detection_type, details = tor_detector.check_packet(packet3)
print(f"  Detected: {is_tor}")
print(f"  Type: {detection_type}")
print(f"  IP: {details.get('ip', 'N/A')}")

# Test 4: Normal HTTPS (should NOT detect)
print("\n[Test 4] Normal HTTPS (google.com:443)")
packet4 = {
    'src_ip': '10.246.141.49',
    'dst_ip': '142.250.185.78',
    'src_port': 54324,
    'dst_port': 443,
    'type': 'TCP',
    'size': 800
}

is_tor, detection_type, details = tor_detector.check_packet(packet4)
print(f"  Detected: {is_tor}")
print(f"  Type: {detection_type}")

print("\n" + "="*60)
print("TEST COMPLETE")
print("="*60)
print("\nCurrent TOR Statistics:")
stats = tor_detector.get_statistics()
print(f"  Exit Nodes DB: {stats['known_exit_nodes']}")
print(f"  Active Connections: {stats['active_connections']}")
print(f"  Total Detections: {stats['total_detections']}")
