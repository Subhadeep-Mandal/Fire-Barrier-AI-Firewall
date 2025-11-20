
# Simple flow extractor to aggregate packets into per-flow sequences (PoC)
import time
from collections import defaultdict, deque

class FlowTracker:
    def __init__(self, max_seq=50):
        # key -> deque of packet_info dicts
        self.flows = defaultdict(lambda: deque(maxlen=max_seq))
        self.max_seq = max_seq

    def _flow_key(self, packet_info):
        return (
            packet_info.get('src_ip'),
            packet_info.get('dst_ip'),
            packet_info.get('src_port'),
            packet_info.get('dst_port'),
            packet_info.get('protocol')
        )

    def add_packet(self, packet_info):
        key = self._flow_key(packet_info)
        self.flows[key].append(packet_info)

    def get_flow_sequence(self, packet_info, length=32):
        key = self._flow_key(packet_info)
        seq = list(self.flows.get(key, []))
        if not seq:
            return []
        # return last `length` packets
        return seq[-length:]

    def clear_old(self, cutoff_seconds=300):
        now = time.time()
        for k in list(self.flows.keys()):
            # keep flows that have recent packets
            recent = self.flows[k]
            if not recent:
                del self.flows[k]


# global instance
flow_tracker = FlowTracker()

