import subprocess
import platform
import os
import ctypes
from collections import defaultdict

class IPBlocker:
    def __init__(self):
        self.blocked_ips = {} # Map IP -> Group
        self.blocked_domains = {} # Map Domain -> Group
        self.is_windows = platform.system() == 'Windows'
        
        if self.is_windows and not self.check_admin():
            print("\n⚠️ WARNING: FireBarrier is NOT running with Administrator privileges!")
            print("   IP Blocking and Domain Blocking will NOT work.")
            print("   Please restart the application as Administrator.\n")

        self.whitelist = {"127.0.0.1", "0.0.0.0", "localhost", "LOCAL_TOR", "192.168.1.1"} # Basic whitelist
        self.hosts_path = r"C:\Windows\System32\drivers\etc\hosts" if self.is_windows else "/etc/hosts"
        
        # Predefined categories for group blocking
        self.category_domains = {
            "Social Media": ["facebook.com", "twitter.com", "instagram.com", "tiktok.com", "linkedin.com", "snapchat.com", "reddit.com"],
            "Adult Content": ["pornhub.com", "xvideos.com", "xnxx.com", "chaturbate.com"],
            "Gambling": ["bet365.com", "pokerstars.com", "888casino.com"],
            "Streaming": ["netflix.com", "hulu.com", "disneyplus.com", "twitch.tv"],
            "Gaming": ["steamcommunity.com", "roblox.com", "epicgames.com"],
            "Ads": ["doubleclick.net", "googleadservices.com", "adnxs.com"]
        }

    def check_admin(self):
        """Check if running as Administrator"""
        try:
            return ctypes.windll.shell32.IsUserAnAdmin()
        except:
            return False

    def _expand_domain(self, domain):
        """Expand simple names to common domains (e.g. 'facebook' -> 'facebook.com')"""
        if "." in domain:
            return [domain]
        
        # If no TLD, try common ones
        return [f"{domain}.com", f"{domain}.net", f"{domain}.org", f"{domain}.in"]

    def is_private_ip(self, ip):
        """Check if IP is private or loopback"""
        if ip == '127.0.0.1' or ip == 'localhost': return True
        if ip.startswith("127."): return True
        if ip.startswith("10."): return True
        if ip.startswith("192.168."): return True
        if ip.startswith("172."):
            try:
                second = int(ip.split('.')[1])
                if 16 <= second <= 31: return True
            except:
                pass
        return False

    def block_ip(self, ip_address, group="Manual"):
        """Block an IP address using Windows Firewall or iptables"""
        if ip_address in self.whitelist or self.is_private_ip(ip_address):
            print(f"🛡️ Skipped blocking local/private IP: {ip_address}")
            return False

        if ip_address in self.blocked_ips:
            print(f"⚠️ {ip_address} already blocked")
            return False
        
        try:
            if self.is_windows:
                self._block_ip_windows(ip_address)
            else:
                self._block_ip_linux(ip_address)
            
            self.blocked_ips[ip_address] = group
            print(f"🚫 BLOCKED: {ip_address} (Group: {group})")
            return True
            
        except subprocess.CalledProcessError as e:
            print(f"❌ Failed to block {ip_address}: Command failed with exit code {e.returncode}")
            if e.stderr:
                print(f"   Error details: {e.stderr.decode().strip()}")
            return False
        except Exception as e:
            print(f"❌ Failed to block {ip_address}: {e}")
            return False

    def block_domain(self, domain, group="Manual"):
        """Block a domain (and its variants) by adding it to the hosts file"""
        
        # Handle "Block All in Category" logic
        if domain.lower() == "all" and group in self.category_domains:
            targets = self.category_domains[group]
            print(f"📚 Blocking all domains in category: {group}")
        else:
            targets = self._expand_domain(domain)

        success_count = 0
        for target in targets:
            if target in self.blocked_domains:
                continue
            
            try:
                # Check if already in hosts file to avoid duplicates
                with open(self.hosts_path, "r") as f:
                    content = f.read()
                    if f" {target} " in content or f" {target}\n" in content:
                        self.blocked_domains[target] = group
                        continue

                with open(self.hosts_path, "a") as f:
                    f.write(f"\n127.0.0.1 {target} # Blocked by FireBarrier ({group})")
                
                self.blocked_domains[target] = group
                print(f"🚫 BLOCKED DOMAIN: {target} (Group: {group})")
                success_count += 1
            except PermissionError:
                print(f"❌ Permission denied: Cannot edit hosts file. Run as Admin.")
                return False
            except Exception as e:
                print(f"❌ Failed to block domain {target}: {e}")
        
        return success_count > 0 or (domain.lower() == "all" and len(targets) > 0)

    def unblock_domain(self, domain):
        """Unblock a domain by removing it from the hosts file"""
        try:
            with open(self.hosts_path, "r") as f:
                lines = f.readlines()
            
            with open(self.hosts_path, "w") as f:
                for line in lines:
                    if domain not in line or "FireBarrier" not in line:
                        f.write(line)
            
            if domain in self.blocked_domains:
                del self.blocked_domains[domain]
            print(f"✅ UNBLOCKED DOMAIN: {domain}")
            return True
        except Exception as e:
            print(f"❌ Failed to unblock domain {domain}: {e}")
            return False
    
    def _block_ip_windows(self, ip_address):
        """Block IP on Windows using netsh"""
        rule_name = f"AI-NGFW_Block_{ip_address.replace('.', '_')}"
        
        # Block inbound traffic
        cmd_in = [
            'netsh', 'advfirewall', 'firewall', 'add', 'rule',
            f'name={rule_name}_IN',
            'dir=in',
            'action=block',
            f'remoteip={ip_address}'
        ]
        
        # Block outbound traffic
        cmd_out = [
            'netsh', 'advfirewall', 'firewall', 'add', 'rule',
            f'name={rule_name}_OUT',
            'dir=out',
            'action=block',
            f'remoteip={ip_address}'
        ]
        
        subprocess.run(cmd_in, check=True, capture_output=True)
        subprocess.run(cmd_out, check=True, capture_output=True)
    
    def _block_ip_linux(self, ip_address):
        """Block IP on Linux using iptables"""
        # Block INPUT
        cmd_input = ['sudo', 'iptables', '-A', 'INPUT', '-s', ip_address, '-j', 'DROP']
        # Block OUTPUT
        cmd_output = ['sudo', 'iptables', '-A', 'OUTPUT', '-d', ip_address, '-j', 'DROP']
        
        subprocess.run(cmd_input, check=True, capture_output=True)
        subprocess.run(cmd_output, check=True, capture_output=True)
    
    def unblock_ip(self, ip_address):
        """Unblock an IP address"""
        if ip_address not in self.blocked_ips:
            print(f"⚠️ {ip_address} is not blocked")
            return False
        
        try:
            if self.is_windows:
                self._unblock_ip_windows(ip_address)
            else:
                self._unblock_ip_linux(ip_address)
            
            del self.blocked_ips[ip_address]
            print(f"✅ UNBLOCKED: {ip_address}")
            return True
            
        except Exception as e:
            print(f"❌ Failed to unblock {ip_address}: {e}")
            return False
    
    def _unblock_ip_windows(self, ip_address):
        """Unblock IP on Windows"""
        rule_name = f"AI-NGFW_Block_{ip_address.replace('.', '_')}"
        
        cmd_in = ['netsh', 'advfirewall', 'firewall', 'delete', 'rule', f'name={rule_name}_IN']
        cmd_out = ['netsh', 'advfirewall', 'firewall', 'delete', 'rule', f'name={rule_name}_OUT']
        
        subprocess.run(cmd_in, check=True, capture_output=True)
        subprocess.run(cmd_out, check=True, capture_output=True)
    
    def _unblock_ip_linux(self, ip_address):
        """Unblock IP on Linux"""
        cmd_input = ['sudo', 'iptables', '-D', 'INPUT', '-s', ip_address, '-j', 'DROP']
        cmd_output = ['sudo', 'iptables', '-D', 'OUTPUT', '-d', ip_address, '-j', 'DROP']
        
        subprocess.run(cmd_input, check=True, capture_output=True)
        subprocess.run(cmd_output, check=True, capture_output=True)
    
    def get_blocked_ips(self):
        """Get list of blocked IPs"""
        return list(self.blocked_ips.keys())

    def get_grouped_rules(self):
        """Get all rules grouped by category"""
        groups = defaultdict(list)
        
        for ip, group in self.blocked_ips.items():
            groups[group].append({"target": ip, "type": "IP"})
            
        for domain, group in self.blocked_domains.items():
            groups[group].append({"target": domain, "type": "Domain"})
            
        return groups
    
    def is_blocked(self, ip_address):
        """Check if IP is blocked"""
        return ip_address in self.blocked_ips

# Global instance
ip_blocker = IPBlocker()
