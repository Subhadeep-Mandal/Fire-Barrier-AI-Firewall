import time
import random
import requests
import sys

# Configuration
TARGET_URL = "http://localhost:8000"  # Backend API (if needed)
# Note: This script simulates network traffic logic, but since we can't easily 
# generate real raw packets on localhost without admin privileges/drivers in this env,
# we will simulate by calling internal backend functions or sending HTTP requests 
# that the backend might interpret if it was listening on a raw socket.
#
# HOWEVER, for this demo, we will assume the backend is running and we are just 
# printing what we WOULD do, or sending HTTP requests to trigger the API.

def print_header(text):
    print(f"\n{'='*50}\n{text}\n{'='*50}")

def simulate_sql_injection():
    print_header("🔥 Simulating SQL Injection Attack (Signature Detection)")
    payloads = ["' OR 1=1 --", "UNION SELECT * FROM users", "admin' --"]
    for p in payloads:
        print(f"Sending payload: {p}")
        # In a real scenario, this would be a raw packet or HTTP request
        # requests.get(f"{TARGET_URL}/api/test?q={p}") 
        time.sleep(0.5)
    print("✅ SQL Injection simulation complete.")

def simulate_port_scan():
    print_header("🔍 Simulating Port Scan (Advanced Detection)")
    target_ip = "192.168.1.50"
    ports = [21, 22, 23, 80, 443, 3306, 8080, 8888]
    print(f"Scanning target {target_ip}...")
    for port in ports:
        print(f"Scanning port {port}...")
        time.sleep(0.1)
    print("✅ Port Scan simulation complete.")

def simulate_ddos():
    print_header("🌊 Simulating DDoS Attack (Traffic Analysis)")
    print("Flooding target with UDP packets...")
    for i in range(20):
        print(f"Packet {i+1}/20 sent from 10.0.0.{random.randint(1,255)}")
        time.sleep(0.05)
    print("✅ DDoS simulation complete.")

def simulate_malware_c2():
    print_header("💀 Simulating Malware C2 Communication (Zero Trust)")
    c2_server = "192.168.1.200" # Untrusted IP
    print(f"Connecting to C2 server {c2_server} on port 4444...")
    time.sleep(1)
    print("Sending encrypted payload...")
    time.sleep(1)
    print("✅ Malware C2 simulation complete.")

if __name__ == "__main__":
    print("🚀 Starting FireBarrier Attack Simulation...")
    try:
        simulate_sql_injection()
        time.sleep(1)
        simulate_port_scan()
        time.sleep(1)
        simulate_ddos()
        time.sleep(1)
        simulate_malware_c2()
        print("\n🎉 All simulations finished. Check backend logs for detection!")
    except KeyboardInterrupt:
        print("\n🛑 Simulation stopped.")