import time
from collections import defaultdict

class ZeroTrustEngine:
    def __init__(self):
        self.trust_scores = defaultdict(lambda: 50.0)  # Default score: 50 (Neutral)
        self.access_logs = defaultdict(list)
        self.thresholds = {
            "TRUSTED": 80,
            "SUSPICIOUS": 40,
            "UNTRUSTED": 20
        }
        print("🛡️ Zero Trust Engine Initialized")

    def get_score(self, ip):
        """Get current trust score for an IP."""
        return self.trust_scores[ip]

    def update_score(self, ip, change, reason):
        """
        Update trust score for an IP.
        change: float (positive or negative)
        reason: str (for logging)
        """
        old_score = self.trust_scores[ip]
        self.trust_scores[ip] = max(0.0, min(100.0, old_score + change))
        
        log_entry = {
            "timestamp": time.time(),
            "old_score": old_score,
            "new_score": self.trust_scores[ip],
            "change": change,
            "reason": reason
        }
        self.access_logs[ip].append(log_entry)
        
        # Keep only last 50 logs
        if len(self.access_logs[ip]) > 50:
            self.access_logs[ip].pop(0)
            
        # print(f"🛡️ Zero Trust Update [{ip}]: {old_score} -> {self.trust_scores[ip]} ({reason})")

    def get_trust_level(self, ip):
        """Return trust level based on score."""
        score = self.trust_scores[ip]
        if score >= self.thresholds["TRUSTED"]:
            return "TRUSTED"
        elif score >= self.thresholds["SUSPICIOUS"]:
            return "NEUTRAL"
        elif score >= self.thresholds["UNTRUSTED"]:
            return "SUSPICIOUS"
        else:
            return "UNTRUSTED"

    def evaluate_connection(self, ip, packet_info):
        """
        Evaluate a connection attempt and update score.
        Returns True if allowed, False if denied.
        """
        level = self.get_trust_level(ip)
        
        if level == "UNTRUSTED":
            return False, "Trust score too low"
            
        # Dynamic checks can be added here (e.g., time of day, geo-location)
        
        return True, "Access Granted"

    def report_incident(self, ip, severity):
        """Callback when other modules detect a threat."""
        if severity == "CRITICAL":
            self.update_score(ip, -50, "Critical Threat Detected")
        elif severity == "HIGH":
            self.update_score(ip, -20, "High Severity Threat")
        elif severity == "MEDIUM":
            self.update_score(ip, -10, "Medium Severity Threat")
        elif severity == "LOW":
            self.update_score(ip, -2, "Low Severity Anomaly")

# Global instance
zt_engine = ZeroTrustEngine()
