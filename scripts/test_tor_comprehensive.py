#!/usr/bin/env python3
"""
Comprehensive TOR Detection System Test
Tests both false positive prevention and real TOR detection
"""
import sys
import os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)) + '/../backend')

from security.tor_detector import TORDetector

def test_tor_detection():
    print("=" * 70)
    print("COMPREHENSIVE TOR DETECTION TEST")
    print("=" * 70)
    print()
    
    # Initialize detector
    print("1. Initializing TOR Detector...")
    detector = TORDetector()
    print(f"   ✓ Loaded {len(detector.tor_exit_nodes)} exit nodes")
    print(f"   ✓ Loaded {len(detector.tor_relays)} relays")
    print(f"   ✓ Loaded {len(detector.tor_bridges)} bridges")
    print()
    
    # Test 1: False Positive Prevention (YouTube, Google, Cloudflare)
    print("2. Testing FALSE POSITIVE Prevention:")
    print("   (These should NOT be detected as TOR)")
    print()
    
    normal_traffic = [
        {'name': 'YouTube', 'src_ip': '142.250.185.142', 'dst_ip': '192.168.1.100', 'dst_port': 443},
        {'name': 'Google DNS', 'src_ip': '8.8.8.8', 'dst_ip': '192.168.1.100', 'dst_port': 53},
        {'name': 'Cloudflare', 'src_ip': '1.1.1.1', 'dst_ip': '192.168.1.100', 'dst_port': 443},
        {'name': 'Facebook', 'src_ip': '157.240.241.35', 'dst_ip': '192.168.1.100', 'dst_port': 443},
        {'name': 'CloudFront CDN', 'src_ip': '13.224.157.123', 'dst_ip': '192.168.1.100', 'dst_port': 443},
    ]
    
    false_positives = 0
    for traffic in normal_traffic:
        packet = {
            'src_ip': traffic['src_ip'],
            'dst_ip': traffic['dst_ip'],
            'dst_port': traffic['dst_port'],
            'protocol': 6,
            'type': 'TCP',
            'payload': b'GET / HTTP/1.1\\r\\nHost: example.com\\r\\n'
        }
        
        is_tor, det_type, details = detector.check_packet(packet)
        
        if is_tor:
            print(f"   ✗ FALSE POSITIVE: {traffic['name']} ({traffic['src_ip']}) detected as {det_type}")
            false_positives += 1
        else:
            print(f"   ✓ CORRECT: {traffic['name']} ({traffic['src_ip']}) not detected")
    
    print()
    print(f"   False Positive Rate: {false_positives}/{len(normal_traffic)} = {(false_positives/len(normal_traffic)*100):.1f}%")
    print()
    
    # Test 2: True Positive Detection (Real TOR nodes)
    print("3. Testing TRUE POSITIVE Detection:")
    print("   (These SHOULD be detected as TOR)")
    print()
    
    # Get some real TOR nodes from database
    exit_nodes = list(detector.tor_exit_nodes)[:5]
    relays = list(detector.tor_relays)[:3]
    
    true_positives = 0
    total_tor = len(exit_nodes) + len(relays)
    
    print("   Testing Exit Nodes:")
    for exit_node in exit_nodes:
        packet = {
            'src_ip': exit_node,
            'dst_ip': '192.168.1.100',
            'dst_port': 8080,
            'src_port': 443,
            'protocol': 6,
            'type': 'TCP'
        }
        
        is_tor, det_type, details = detector.check_packet(packet)
        
        if is_tor and det_type == 'exit_node':
            print(f"   ✓ DETECTED: {exit_node} as EXIT NODE")
            true_positives += 1
        else:
            print(f"   ✗ MISSED: {exit_node} (Type: {det_type})")
    
    print()
    print("   Testing Relays:")
    for relay in relays:
        packet = {
            'src_ip': relay,
            'dst_ip': '192.168.1.100',
            'dst_port': 9001,
            'src_port': 9001,
            'protocol': 6,
            'type': 'TCP'
        }
        
        is_tor, det_type, details = detector.check_packet(packet)
        
        if is_tor and det_type == 'relay':
            print(f"   ✓ DETECTED: {relay} as RELAY")
            true_positives += 1
        else:
            print(f"   ✗ MISSED: {relay} (Type: {det_type})")
    
    print()
    print(f"   True Positive Rate: {true_positives}/{total_tor} = {(true_positives/total_tor*100):.1f}%")
    print()
    
    # Test 3: Statistics
    print("4. Detection Statistics:")
    stats = detector.get_statistics()
    print(f"   Total Detections: {stats['total_detections']}")
    print(f"   Exit Nodes: {stats['exit_node_detections']}")
    print(f"   Relays: {stats['relay_detections']}")
    print(f"   Bridges: {stats['bridge_detections']}")
    print(f"   Threat Level: {stats['threat_level']}")
    print()
    
    # Test 4: Block Functionality
    print("5. Testing Block Functionality:")
    test_ip = "185.220.101.1"
    print(f"   Attempting to block {test_ip}...")
    
    try:
        result = detector.block_tor_ip(test_ip)
        if result:
            print(f"   ✓ Successfully blocked {test_ip}")
        else:
            print(f"   ✗ Failed to block {test_ip} (may need Admin rights)")
    except Exception as e:
        print(f"   ✗ Error: {e}")
    print()
    
    # Final Summary
    print("=" * 70)
    print("TEST SUMMARY")
    print("=" * 70)
    
    if false_positives == 0:
        print("✓ FALSE POSITIVE TEST: PASSED (0 false positives)")
    else:
        print(f"✗ FALSE POSITIVE TEST: FAILED ({false_positives} false positives)")
    
    if true_positives == total_tor:
        print("✓ TRUE POSITIVE TEST: PASSED (100% detection)")
    else:
        print(f"⚠ TRUE POSITIVE TEST: {(true_positives/total_tor*100):.1f}% detection rate")
    
    print()
    print("RECOMMENDATIONS:")
    if false_positives > 0:
        print("- False positives detected. Behavioral analysis has been disabled.")
        print("- Only known TOR nodes from official databases will be detected.")
    
    print("- To see real TOR detections:")
    print("  1. Download TOR Browser")
    print("  2. Connect to TOR network")
    print("  3. Browse any website")
    print("  4. Watch detections in the app!")
    print()
    
    return false_positives == 0 and true_positives == total_tor


if __name__ == "__main__":
    success = test_tor_detection()
    sys.exit(0 if success else 1)
