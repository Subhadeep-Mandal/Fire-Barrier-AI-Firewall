import os
os.environ['TF_CPP_MIN_LOG_LEVEL'] = '2'  # Suppress TensorFlow info messages
import numpy as np
import tensorflow as tf
from tensorflow import keras
from tensorflow.keras.models import Sequential
from tensorflow.keras.layers import LSTM, Dense, Dropout
from collections import deque
import time
import os

class LSTMThreatDetector:
    def __init__(self):
        self.model = None
        self.is_trained = False
        self.sequence_length = 10
        self.feature_dim = 10  # Updated to match new feature extraction
        self.packet_sequences = deque(maxlen=self.sequence_length)
        self.training_sequences = []
        self.training_labels = []
        self.min_training_samples = 20  # Lowered from 100 for faster training
        self.model_path = 'models/lstm_model.keras'
        
        self.feature_means = None
        self.feature_stds = None
        
        print("🧠 LSTM Detector initialized (needs training)")
    
    def extract_features(self, packet_info):
        """Extract numerical features from packet with better preprocessing"""
        # Feature engineering
        size = float(packet_info.get('size', 0))
        src_port = float(packet_info.get('src_port', 0))
        dst_port = float(packet_info.get('dst_port', 0))
        protocol = float(packet_info.get('protocol', 0))
        payload_len = float(len(packet_info.get('payload', b'')))
        
        # Log transform size and payload to handle large variance
        log_size = np.log1p(size)
        log_payload = np.log1p(payload_len)
        
        # Port normalization (0-1)
        norm_src_port = src_port / 65535.0
        norm_dst_port = dst_port / 65535.0
        
        # Is privileged port?
        src_priv = 1.0 if src_port < 1024 else 0.0
        dst_priv = 1.0 if dst_port < 1024 else 0.0

        features = [
            log_size,
            norm_src_port,
            norm_dst_port,
            protocol / 255.0, # Normalize protocol
            1.0 if packet_info.get('type') == 'TCP' else 0.0,
            1.0 if packet_info.get('type') == 'UDP' else 0.0,
            log_payload,
            src_priv,
            dst_priv,
            float(packet_info.get('timestamp', time.time()) % 86400) / 86400.0 # Normalize time of day
        ]
        return np.array(features)
    
    def add_packet_sequence(self, packet_info, is_threat=False):
        """Add packet to sequence buffer"""
        features = self.extract_features(packet_info)
        # Update feature dim if it changed
        if len(features) != self.feature_dim:
            self.feature_dim = len(features)
            
        self.packet_sequences.append(features)
        
        if len(self.packet_sequences) == self.sequence_length:
            sequence = np.array(list(self.packet_sequences))
            self.training_sequences.append(sequence)
            self.training_labels.append(1 if is_threat else 0)
    
    def build_model(self):
        """Build Advanced LSTM neural network architecture"""
        from tensorflow.keras.layers import Bidirectional, BatchNormalization
        
        model = Sequential([
            Bidirectional(LSTM(64, return_sequences=True), input_shape=(self.sequence_length, self.feature_dim)),
            BatchNormalization(),
            Dropout(0.3),
            
            Bidirectional(LSTM(32, return_sequences=False)),
            BatchNormalization(),
            Dropout(0.3),
            
            Dense(32, activation='relu'),
            Dropout(0.2),
            
            Dense(16, activation='relu'),
            Dense(1, activation='sigmoid')
        ])
        
        model.compile(
            optimizer=keras.optimizers.Adam(learning_rate=0.001),
            loss='binary_crossentropy',
            metrics=['accuracy', keras.metrics.Precision(name='precision'), keras.metrics.Recall(name='recall')]
        )
        
        return model
    
    def normalize_features(self, sequences):
        """Normalize features for better training"""
        sequences = np.array(sequences)
        
        if self.feature_means is None:
            reshaped = sequences.reshape(-1, self.feature_dim)
            self.feature_means = np.mean(reshaped, axis=0)
            self.feature_stds = np.std(reshaped, axis=0) + 1e-8
        
        normalized = (sequences - self.feature_means) / self.feature_stds
        return normalized
    
    def train(self):
        """Train LSTM model on collected sequences"""
        if len(self.training_sequences) < self.min_training_samples:
            print(f"⏳ LSTM: Need {self.min_training_samples - len(self.training_sequences)} more sequences to train")
            return False
        
        print(f"🧠 Training LSTM on {len(self.training_sequences)} sequences...")
        
        X = np.array(self.training_sequences)
        y = np.array(self.training_labels)
        
        X = self.normalize_features(X)
        
        self.model = self.build_model()
        
        try:
            history = self.model.fit(
                X, y,
                epochs=20,
                batch_size=32,
                validation_split=0.2,
                verbose=0,
                callbacks=[
                    keras.callbacks.EarlyStopping(
                        monitor='val_loss',
                        patience=5,
                        restore_best_weights=True
                    )
                ]
            )
            
            final_accuracy = history.history['accuracy'][-1]
            final_val_accuracy = history.history.get('val_accuracy', [0])[-1]
            
            print(f"✅ LSTM trained! Accuracy: {final_accuracy:.2%} | Val Accuracy: {final_val_accuracy:.2%}")
            
            self.is_trained = True
            self.save_model()
            
            return True
            
        except Exception as e:
            print(f"❌ LSTM training failed: {e}")
            return False
    
    def predict_threat(self, packet_info):
        """Predict if current packet sequence is a threat"""
        if not self.is_trained or self.model is None:
            return False
        
        features = self.extract_features(packet_info)
        self.packet_sequences.append(features)
        
        if len(self.packet_sequences) < self.sequence_length:
            return False
        
        try:
            sequence = np.array(list(self.packet_sequences))
            sequence = sequence.reshape(1, self.sequence_length, self.feature_dim)
            
            # FIX: Check normalization parameters
            if self.feature_means is None or self.feature_stds is None:
                reshaped = sequence.reshape(-1, self.feature_dim)
                self.feature_means = np.mean(reshaped, axis=0)
                self.feature_stds = np.std(reshaped, axis=0) + 1e-8
            
            sequence = (sequence - self.feature_means) / self.feature_stds
            
            prediction = self.model.predict(sequence, verbose=0)[0][0]
            
            is_threat = prediction > 0.5  # Threshold can be adjusted
            
            if is_threat:
                print(f"🔴 LSTM detected threat! Confidence: {prediction:.2%}")
            
            return is_threat
            
        except Exception as e:
            print(f"❌ LSTM prediction error: {e}")
            return False
    
    def save_model(self):
        """Save trained model and normalization parameters"""
        try:
            os.makedirs(os.path.dirname(self.model_path), exist_ok=True)
            
            self.model.save(self.model_path)
            
            # Save normalization parameters
            norm_path = self.model_path.replace('.keras', '_norm.npz')
            if self.feature_means is not None and self.feature_stds is not None:
                np.savez(norm_path, means=self.feature_means, stds=self.feature_stds)
                print(f"💾 LSTM model and normalization saved")
            else:
                print(f"💾 LSTM model saved")
                
        except Exception as e:
            print(f"❌ Failed to save model: {e}")
    
    def load_model(self):
        """Load trained model and normalization parameters"""
        if os.path.exists(self.model_path):
            try:
                self.model = keras.models.load_model(self.model_path)
                
                # Load normalization parameters
                norm_path = self.model_path.replace('.keras', '_norm.npz')
                if os.path.exists(norm_path):
                    norm_data = np.load(norm_path)
                    means = norm_data['means']
                    stds = norm_data['stds']
                    
                    if means.shape[0] != self.feature_dim:
                        print(f"⚠️ LSTM normalization dimension mismatch ({means.shape[0]} vs {self.feature_dim}). Resetting model.")
                        self.feature_means = None
                        self.feature_stds = None
                        self.model = None
                        self.is_trained = False
                    else:
                        self.feature_means = means
                        self.feature_stds = stds
                        print(f"✅ LSTM model and normalization loaded")
                else:
                    print(f"⚠️ LSTM model loaded but normalization params missing")
                
                self.is_trained = True
                return True
                
            except Exception as e:
                print(f"❌ Failed to load model: {e}")
                return False
        return False
    
    def get_stats(self):
        """Get LSTM statistics"""
        return {
            'is_trained': self.is_trained,
            'sequences_collected': len(self.training_sequences),
            'sequences_needed': max(0, self.min_training_samples - len(self.training_sequences)),
            'sequence_length': self.sequence_length
        }

# Global instance
lstm_detector = LSTMThreatDetector()
lstm_detector.load_model()
