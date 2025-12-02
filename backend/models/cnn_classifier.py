
# Lightweight 1D-CNN classifier for flow sequences (PoC)
import os
import numpy as np
import tensorflow as tf
from tensorflow import keras
from tensorflow.keras.models import Sequential
from tensorflow.keras.layers import Conv1D, GlobalMaxPooling1D, Dense, Dropout, BatchNormalization

class CNNClassifier:
    def __init__(self):
        self.model = None
        self.is_trained = False
        self.sequence_length = 32
        self.feature_dim = 8
        self.model_path = 'models/cnn_model.keras'
        
        # Training buffer
        self.training_sequences = []
        self.training_labels = []
        self.min_training_samples = 200  # Auto-trains at 200 samples

    def build_model(self):
        model = Sequential([
            # Layer 1: 16 filters
            Conv1D(16, kernel_size=3, activation='relu', padding='same', input_shape=(self.sequence_length, self.feature_dim)),
            BatchNormalization(),
            Dropout(0.3),
            
            # Layer 2: 8 filters
            Conv1D(8, kernel_size=3, activation='relu', padding='same'),
            BatchNormalization(),
            Dropout(0.3),
            
            GlobalMaxPooling1D(),
            
            Dense(16, activation='relu'),
            Dropout(0.4),
            Dense(1, activation='sigmoid')
        ])
        
        model.compile(
            optimizer=keras.optimizers.Adam(learning_rate=0.001),
            loss='binary_crossentropy', 
            metrics=['accuracy', keras.metrics.Precision(), keras.metrics.Recall()]
        )
        return model

    def add_flow_sequence(self, sequence, is_threat=False):
        """Add sequence to training buffer"""
        if len(sequence) == self.sequence_length:
            self.training_sequences.append(sequence)
            self.training_labels.append(1 if is_threat else 0)
            
            # Auto-train if threshold reached
            if len(self.training_sequences) >= self.min_training_samples and not self.is_trained:
                print(f"🧠 Auto-training CNN on {len(self.training_sequences)} samples...")
                self.train(self.training_sequences, self.training_labels)

    def train(self, X, y, epochs=10):
        X = np.array(X)
        y = np.array(y)
        if X.ndim != 3:
            raise ValueError('X must be shape (N, seq_len, feat_dim)')
        self.model = self.build_model()
        self.model.fit(X, y, epochs=epochs, batch_size=32, validation_split=0.1, verbose=1)
        self.is_trained = True
        self.save_model()

    def predict_flow(self, sequence):
        """Predict on a single sequence: sequence shape (seq_len, feat_dim) or list"""
        if not self.is_trained or self.model is None:
            return False
        seq = np.array(sequence)
        if seq.ndim == 2:
            seq = seq.reshape(1, seq.shape[0], seq.shape[1])
        try:
            pred = float(self.model.predict(seq, verbose=0)[0][0])
            return pred > 0.5, pred
        except Exception:
            return False, 0.0

    def save_model(self):
        try:
            os.makedirs(os.path.dirname(self.model_path), exist_ok=True)
            self.model.save(self.model_path)
        except Exception:
            pass

    def load_model(self):
        if os.path.exists(self.model_path):
            try:
                self.model = keras.models.load_model(self.model_path)
                self.is_trained = True
                return True
            except Exception:
                return False
        return False

# Global instance
cnn_classifier = CNNClassifier()
cnn_classifier.load_model()

