import json

class MitreMapper:
    def __init__(self):
        self.mapping = {
            "ddos": {"id": "T1498", "name": "Network Denial of Service", "tactic": "Impact"},
            "port_scan": {"id": "T1046", "name": "Network Service Scanning", "tactic": "Discovery"},
            "sql_injection": {"id": "T1190", "name": "Exploit Public-Facing Application", "tactic": "Initial Access"},
            "xss": {"id": "T1190", "name": "Exploit Public-Facing Application", "tactic": "Initial Access"},
            "command_injection": {"id": "T1059", "name": "Command and Scripting Interpreter", "tactic": "Execution"},
            "malware": {"id": "T1204", "name": "User Execution", "tactic": "Execution"},
            "phishing": {"id": "T1566", "name": "Phishing", "tactic": "Initial Access"},
            "directory_traversal": {"id": "T1083", "name": "File and Directory Discovery", "tactic": "Discovery"}
        }

    def get_mitre_info(self, threat_type):
        """Get MITRE ATT&CK details for a given threat type."""
        # Normalize key
        key = threat_type.lower().replace(" ", "_")
        
        # Direct match
        if key in self.mapping:
            return self.mapping[key]
            
        # Partial match
        for k, v in self.mapping.items():
            if k in key:
                return v
                
        return {"id": "T1000", "name": "Unknown Technique", "tactic": "Unknown"}

mitre_mapper = MitreMapper()
