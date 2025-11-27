from response.playbooks import playbook_manager
from models.zero_trust import zt_engine

class AutoResponseSystem:
    def __init__(self):
        self.enabled = True
        print("🤖 Auto Response System Online")

    def process_threat(self, packet_info):
        """
        Analyze a threat and trigger appropriate response playbook.
        """
        if not self.enabled:
            return

        severity = packet_info.get('severity', 'LOW')
        src_ip = packet_info.get('src_ip')
        
        if not src_ip:
            return

        # Check Zero Trust Score
        trust_level = zt_engine.get_trust_level(src_ip)
        
        playbook_to_run = "log_only"
        
        # Decision Logic
        if severity == 'CRITICAL':
            playbook_to_run = "block_ip"
        elif severity == 'HIGH':
            if trust_level in ['SUSPICIOUS', 'UNTRUSTED']:
                playbook_to_run = "block_ip"
            else:
                playbook_to_run = "log_only"
        elif trust_level == 'UNTRUSTED':
            playbook_to_run = "block_ip"
            
        # Execute
        playbook_manager.execute_playbook(playbook_to_run, packet_info)

# Global instance
auto_responder = AutoResponseSystem()
