import re

class PhishingDetector:
    def __init__(self):
        self.suspicious_keywords = [
            "login", "signin", "verify", "account", "update", "secure", "banking", 
            "paypal", "apple", "google", "microsoft", "netflix"
        ]
        # Regex for suspicious domains (e.g., overly long, too many hyphens, IP addresses in URL)
        self.ip_url_pattern = re.compile(r'http://\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}')
        self.suspicious_domain_pattern = re.compile(r'-{2,}') # Multiple hyphens

    def check_packet(self, packet_info):
        """
        Check for Phishing patterns in DNS or HTTP traffic.
        Returns: (is_phishing, message, severity)
        """
        payload = packet_info.get('payload', b'').decode('utf-8', errors='ignore').lower()
        
        if not payload:
            return False, None, None

        # 1. Check for DNS Queries to suspicious domains
        # (Simplified: looking for keywords in payload if it looks like a domain)
        
        # 2. Check for HTTP Host headers or URL patterns
        if "host:" in payload or "get " in payload:
            for keyword in self.suspicious_keywords:
                # Simple heuristic: keyword + suspicious TLD or typo
                # This is a basic example. Real phishing detection needs a large dataset.
                if keyword in payload:
                    # Check if it's the official domain? Hard to do without a whitelist.
                    # Instead, look for "paypal-secure" type patterns
                    if f"{keyword}-" in payload or f"-{keyword}" in payload:
                         return True, f"Potential Phishing Site Detected ({keyword} variant)", "HIGH"

        # 3. IP Address as URL (Common in low-effort phishing)
        if self.ip_url_pattern.search(payload):
             return True, "Suspicious IP-based URL access", "MEDIUM"

        return False, None, None

phishing_detector = PhishingDetector()
