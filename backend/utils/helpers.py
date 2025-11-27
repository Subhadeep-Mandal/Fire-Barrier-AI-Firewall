import re
import time
import socket
import json
from datetime import datetime

def validate_ip(ip_address):
    """
    Validate if a string is a valid IPv4 address.
    """
    pattern = r'^((25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\.){3}(25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)$'
    if re.match(pattern, ip_address):
        return True
    return False

def get_timestamp():
    """
    Return current timestamp in ISO format.
    """
    return datetime.now().isoformat()

def format_log_message(level, message, source="System"):
    """
    Format a log message with timestamp and severity.
    """
    return f"[{get_timestamp()}] [{level}] [{source}] {message}"

def is_private_ip(ip):
    """
    Check if an IP address is private (RFC 1918).
    """
    if not validate_ip(ip):
        return False
    
    parts = [int(x) for x in ip.split('.')]
    
    # 10.0.0.0 - 10.255.255.255
    if parts[0] == 10:
        return True
    
    # 172.16.0.0 - 172.31.255.255
    if parts[0] == 172 and 16 <= parts[1] <= 31:
        return True
    
    # 192.168.0.0 - 192.168.255.255
    if parts[0] == 192 and parts[1] == 168:
        return True
        
    # 127.0.0.0 - 127.255.255.255 (Loopback)
    if parts[0] == 127:
        return True
        
    return False

def safe_json_serialize(obj):
    """
    Safely serialize an object to JSON, handling non-serializable types.
    """
    def default(o):
        if isinstance(o, (datetime,)):
            return o.isoformat()
        if isinstance(o, (bytes,)):
            return o.decode('utf-8', errors='ignore')
        if isinstance(o, (set,)):
            return list(o)
        return str(o)
    
    return json.dumps(obj, default=default)
