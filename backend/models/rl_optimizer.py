import numpy as np

class RLRuleOptimizer:
    def __init__(self):
        self.q_table = {}  # State -> Action -> Value
        self.learning_rate = 0.1
        self.discount_factor = 0.9
        self.epsilon = 0.1
        
        # Actions: 0=Ignore, 1=Block, 2=Alert
        self.actions = [0, 1, 2]

    def get_state(self, packet_info):
        """Convert packet info to a simplified state tuple."""
        # State: (Protocol, DestPortBucket, SizeBucket)
        proto = packet_info.get('protocol', 0)
        port = packet_info.get('dst_port', 0)
        port_bucket = port // 1000  # 0-65
        size = packet_info.get('size', 0)
        size_bucket = size // 100   # 0-15
        
        return (proto, port_bucket, size_bucket)

    def choose_action(self, state):
        """Choose action using Epsilon-Greedy policy."""
        if np.random.uniform(0, 1) < self.epsilon:
            return np.random.choice(self.actions)
        
        if state not in self.q_table:
            self.q_table[state] = np.zeros(len(self.actions))
            
        return np.argmax(self.q_table[state])

    def update(self, state, action, reward, next_state):
        """Update Q-Table based on feedback."""
        if state not in self.q_table:
            self.q_table[state] = np.zeros(len(self.actions))
        if next_state not in self.q_table:
            self.q_table[next_state] = np.zeros(len(self.actions))
            
        old_value = self.q_table[state][action]
        next_max = np.max(self.q_table[next_state])
        
        new_value = (1 - self.learning_rate) * old_value + \
                    self.learning_rate * (reward + self.discount_factor * next_max)
                    
        self.q_table[state][action] = new_value

# Global instance
rl_optimizer = RLRuleOptimizer()
