# ML models (Isolation Forest, LSTM-CNN)
from sklearn.ensemble import IsolationForest
import numpy as np
import joblib
import os

class MLAnomalyDetector:
    def __init__(self):
        self.model = None
        self.is_trained = False
        self.feature_count = 0
        
    def extract_features(self, packet_info):
        """Extract numerical features from packet for ML (Improved)"""
        # Feature engineering matching LSTM/CNN logic
        size = float(packet_info.get('size', 0))
        src_port = float(packet_info.get('src_port', 0))
        dst_port = float(packet_info.get('dst_port', 0))
        protocol = float(packet_info.get('protocol', 0))
        payload_len = float(len(packet_info.get('payload', b'')))
        
        # Log transform size and payload
        log_size = np.log1p(size)
        log_payload = np.log1p(payload_len)
        
        # Port normalization (0-1)
        norm_src_port = src_port / 65535.0
        norm_dst_port = dst_port / 65535.0
        
        # Is privileged port?
        src_priv = 1.0 if src_port < 1024 else 0.0
        dst_priv = 1.0 if dst_port < 1024 else 0.0
        
        # Protocol normalization (assuming max 255)
        norm_protocol = protocol / 255.0
        
        # Time of day normalization
        import time
        norm_time = float(packet_info.get('timestamp', time.time()) % 86400) / 86400.0

        features = [
            log_size,
            norm_src_port,
            norm_dst_port,
            norm_protocol,
            1.0 if packet_info.get('type') == 'TCP' else 0.0,
            1.0 if packet_info.get('type') == 'UDP' else 0.0,
            log_payload,
            src_priv,
            dst_priv,
            norm_time
        ]
        
        return features
    
    def train(self, packet_list):
        """Train Isolation Forest on normal traffic"""
        if len(packet_list) < 50: # Increased minimum requirement
            print("⚠️ Not enough data to train ML model (need 50+ packets)")
            return False
        
        # Extract features from all packets
        X = []
        for packet in packet_list:
            features = self.extract_features(packet)
            X.append(features)
        
        X = np.array(X)
        self.feature_count = X.shape[1]
        
        # Train Isolation Forest
        # contamination='auto' or low value is better if we assume training data is clean
        self.model = IsolationForest(
            contamination=0.01,  # Reduced from 0.15 to 0.01 to minimize false positives
            random_state=42,
            n_estimators=100,    # Updated to 100 as per spec
            max_samples='auto'
        )
        
        print(f"🧠 Training ML model on {len(X)} packets...")
        self.model.fit(X)
        self.is_trained = True
        print("✅ ML model trained!")
        return True
    
    def predict(self, packet_info):
        """Predict if packet is anomaly (-1) or normal (1)"""
        if not self.is_trained:
            return 1  # Default to normal if not trained
        
        features = self.extract_features(packet_info)
        X = np.array([features])
        
        prediction = self.model.predict(X)[0]
        # -1 means anomaly, 1 means normal
        return prediction
    
    def is_anomaly(self, packet_info):
        """Check if packet is anomalous"""
        prediction = self.predict(packet_info)
        return prediction == -1
    
    def save_model(self, filepath='models/isolation_forest.pkl'):
        """Save trained model to disk"""
        if self.is_trained:
            os.makedirs(os.path.dirname(filepath), exist_ok=True)
            joblib.dump(self.model, filepath)
            print(f"💾 Model saved to {filepath}")
    
    def load_model(self, filepath='models/isolation_forest.pkl'):
        """Load trained model from disk"""
        if os.path.exists(filepath):
            self.model = joblib.load(filepath)
            self.is_trained = True
            print(f"📂 Model loaded from {filepath}")
            return True
        return False

# Global instance
ml_detector = MLAnomalyDetector()
ml_detector.load_model()
