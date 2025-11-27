import time
from security.ip_blocker import ip_blocker
from models.zero_trust import zt_engine

class PlaybookManager:
    def __init__(self):
        self.playbooks = {
            "block_ip": self._pb_block_ip,
            "isolate_host": self._pb_isolate_host,
            "log_only": self._pb_log_only
        }
        print("📚 Playbook Manager Initialized")

    def execute_playbook(self, name, context):
        """Execute a specific playbook with context data."""
        if name in self.playbooks:
            print(f"▶️ Executing Playbook: {name}")
            return self.playbooks[name](context)
        else:
            print(f"❌ Playbook not found: {name}")
            return False

    def _pb_block_ip(self, context):
        """Playbook: Block IP Address"""
        ip = context.get('src_ip')
        if not ip:
            return False
            
        # Step 1: Block IP
        success = ip_blocker.block_ip(ip)
        
        # Step 2: Zero Trust Update
        zt_engine.report_incident(ip, "CRITICAL")
        
        # Step 3: Log
        print(f"✅ [Playbook] IP {ip} blocked and trust score slashed.")
        return success

    def _pb_isolate_host(self, context):
        """Playbook: Isolate Host (Simulation)"""
        # In a real scenario, this would interact with a switch or EDR agent
        ip = context.get('src_ip')
        print(f"⚠️ [Playbook] Isolating host {ip} from network (Simulated)")
        zt_engine.update_score(ip, -100, "Host Isolation Triggered")
        return True

    def _pb_log_only(self, context):
        """Playbook: Log Incident Only"""
        ip = context.get('src_ip')
        severity = context.get('severity', 'LOW')
        zt_engine.report_incident(ip, severity)
        print(f"ℹ️ [Playbook] Incident logged for {ip}")
        return True

# Global instance
playbook_manager = PlaybookManager()
