#!/usr/bin/env python3
"""
TOR Detection Test Script
Simulates TOR traffic to test detection system
"""
import requests
import time
from datetime import datetime

BACKEND_URL = "http://localhost:8000"

def test_tor_api():
    """Test all TOR detection endpoints"""
    
    print("=" * 60)
    print("TOR DETECTION SYSTEM TEST")
    print("=" * 60)
    print()
    
    # Test 1: Get TOR Statistics
    print("1. Testing GET /api/tor-stats")
    try:
        response = requests.get(f"{BACKEND_URL}/api/tor-stats", timeout=5)
        if response.status_code == 200:
            data = response.json()
            print(f"   ✓ SUCCESS")
            print(f"   Total Detections: {data.get('total_detections', 0)}")
            print(f"   Exit Nodes: {data.get('exit_node_detections', 0)}")
            print(f"   Bridges: {data.get('bridge_detections', 0)}")
            print(f"   Relays: {data.get('relay_detections', 0)}")
        else:
            print(f"   ✗ FAILED: Status {response.status_code}")
    except Exception as e:
        print(f"   ✗ ERROR: {e}")
    print()
    
    # Test 2: Get Active Connections
    print("2. Testing GET /api/tor-connections")
    try:
        response = requests.get(f"{BACKEND_URL}/api/tor-connections", timeout=5)
        if response.status_code == 200:
            data = response.json()
            connections = data.get('connections', [])
            print(f"   ✓ SUCCESS")
            print(f"   Active Connections: {len(connections)}")
            if connections:
                print("   Sample connections:")
                for conn in connections[:3]:
                    print(f"     - {conn.get('ip')}: {conn.get('detection_type')}")
        else:
            print(f"   ✗ FAILED: Status {response.status_code}")
    except Exception as e:
        print(f"   ✗ ERROR: {e}")
    print()
    
    # Test 3: Get Bridge Information
    print("3. Testing GET /api/tor-bridges")
    try:
        response = requests.get(f"{BACKEND_URL}/api/tor-bridges", timeout=5)
        if response.status_code == 200:
            data = response.json()
            print(f"   ✓ SUCCESS")
            print(f"   Bridge Protocols: {data.get('protocol_stats', {})}")
        else:
            print(f"   ✗ FAILED: Status {response.status_code}")
    except Exception as e:
        print(f"   ✗ ERROR: {e}")
    print()
    
    # Test 4: Test IP Blocking
    test_ip = "185.220.101.1"  # Known TOR exit node
    print(f"4. Testing POST /api/block-tor-ip/{test_ip}")
    try:
        response = requests.post(f"{BACKEND_URL}/api/block-tor-ip/{test_ip}", timeout=5)
        if response.status_code == 200:
            data = response.json()
            print(f"   ✓ SUCCESS")
            print(f"   Message: {data.get('message')}")
            print(f"   IP: {data.get('ip')}")
            print(f"   Blocked: {data.get('blocked')}")
        else:
            print(f"   ✗ FAILED: Status {response.status_code}")
    except Exception as e:
        print(f"   ✗ ERROR: {e}")
    print()
    
    print("=" * 60)
    print("TEST COMPLETE")
    print("=" * 60)
    print()
    print("NOTE: To see real TOR detections:")
    print("1. Start the backend (python main.py)")
    print("2. Start packet capture on the backend")
    print("3. Download TOR Browser and connect")
    print("4. Browse websites through TOR")
    print("5. Watch detections appear in the Windows app!")


if __name__ == "__main__":
    print()
    print("Starting TOR Detection API Test...")
    print(f"Time: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    print()
    
    # Check if backend is running
    try:
        response = requests.get(f"{BACKEND_URL}/", timeout=3)
        print("✓ Backend is running")
        print()
        time.sleep(1)
        test_tor_api()
    except requests.exceptions.ConnectionError:
        print("✗ ERROR: Backend is not running!")
        print(f"Please start the backend first:")
        print(f"  cd backend")
        print(f"  python main.py")
    except Exception as e:
        print(f"✗ ERROR: {e}")
