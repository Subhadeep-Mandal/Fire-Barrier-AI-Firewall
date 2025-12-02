import unittest
from backend.models.zero_trust import zt_engine
from backend.models.tls_metadata import extract_tls_metadata
from backend.response.playbooks import playbook_manager

class TestSecurityModules(unittest.TestCase):

    def test_zero_trust_scoring(self):
        ip = "192.168.1.50"
        initial_score = zt_engine.get_score(ip)
        self.assertEqual(initial_score, 50.0)
        
        zt_engine.update_score(ip, 10, "Good behavior")
        self.assertEqual(zt_engine.get_score(ip), 60.0)
        
        zt_engine.update_score(ip, -100, "Bad behavior")
        self.assertEqual(zt_engine.get_score(ip), 0.0)

    def test_playbook_execution(self):
        context = {'src_ip': '10.0.0.5', 'severity': 'LOW'}
        result = playbook_manager.execute_playbook('log_only', context)
        self.assertTrue(result)

    def test_tls_extraction(self):
        # Mock a TLS ClientHello packet (simplified)
        # This is just a placeholder as constructing a valid raw TLS packet in test is complex
        # We test the empty case
        res = extract_tls_metadata(b'\x00\x00')
        self.assertEqual(res, {})

if __name__ == '__main__':
    unittest.main()
