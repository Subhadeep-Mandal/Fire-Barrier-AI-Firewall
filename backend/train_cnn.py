#!/usr/bin/env python3
"""Training CLI for the CNN classifier (PoC).

Usage examples:
  # Collect sequences from an already-running capture (in-memory flow tracker)
  python train_cnn.py --collect --out data/sequences.npz

  # Train model from saved sequences
  python train_cnn.py --train --data data/sequences.npz --epochs 10

The collector reads `capture.flow_extractor.flow_tracker` in-memory data and
serializes sequences where length >= cnn.sequence_length. Labels are inferred
from any packet in sequence having `packet['threat'] == True`.

This is a developer utility for local PoC training.
"""
import argparse
import os
import numpy as np


def collect_sequences(out_path, seq_len=32):
    try:
        from capture.flow_extractor import flow_tracker
    except Exception as e:
        print('❌ Could not import flow_tracker (is capture running?):', e)
        return False

    X = []
    y = []

    for key, deq in list(flow_tracker.flows.items()):
        seqs = list(deq)
        if len(seqs) < seq_len:
            continue

        # sliding windows across the flow
        for i in range(len(seqs) - seq_len + 1):
            window = seqs[i:i + seq_len]
            features = []
            label = 0
            for p in window:
                # Improved Feature Extraction (Matching LSTM)
                size = float(p.get('size', 0))
                src_port = float(p.get('src_port', 0) or 0)
                dst_port = float(p.get('dst_port', 0) or 0)
                protocol = float(p.get('protocol', 0) or 0)
                payload_len = float(len(p.get('payload', b''))) if p.get('payload') else 0.0
                
                features.append([
                    np.log1p(size),                   # Log Size
                    src_port / 65535.0,               # Norm Src Port
                    dst_port / 65535.0,               # Norm Dst Port
                    protocol / 255.0,                 # Norm Protocol
                    1.0 if p.get('type') == 'TCP' else 0.0,
                    1.0 if p.get('type') == 'UDP' else 0.0,
                    np.log1p(payload_len),            # Log Payload
                    1.0 if src_port < 1024 else 0.0,  # Src Privileged
                    1.0 if dst_port < 1024 else 0.0,  # Dst Privileged
                    float(p.get('timestamp', 0) % 86400) / 86400.0 # Norm Time
                ])
                if p.get('threat'):
                    label = 1

            X.append(features)
            y.append(label)

    if not X:
        print('⚠️ No sequences collected (not enough flow data).')
        return False

    os.makedirs(os.path.dirname(out_path) or '.', exist_ok=True)
    np.savez(out_path, X=np.array(X), y=np.array(y))
    print(f"✅ Collected {len(X)} sequences -> {out_path}")
    return True


def train_from_data(data_path, epochs=10):
    try:
        from models.cnn_classifier import cnn_classifier
    except Exception as e:
        print('❌ Could not import cnn_classifier:', e)
        return False

    if not os.path.exists(data_path):
        print('❌ Data file not found:', data_path)
        return False

    npz = np.load(data_path, allow_pickle=True)
    X = np.array(npz['X'])
    y = np.array(npz['y'])

    print(f"🧠 Training CNN on {len(X)} sequences (epochs={epochs})...")
    try:
        cnn_classifier.train(X, y, epochs=epochs)
        print('✅ Training complete. Model saved by the classifier.')
        return True
    except Exception as e:
        print('❌ Training failed:', e)
        return False


def main():
    parser = argparse.ArgumentParser(description='Train CNN classifier (PoC)')
    parser.add_argument('--collect', action='store_true', help='Collect sequences from in-memory flow tracker')
    parser.add_argument('--out', type=str, default='data/sequences.npz', help='Output path for collected sequences')
    parser.add_argument('--train', action='store_true', help='Train CNN from dataset')
    parser.add_argument('--data', type=str, default='data/sequences.npz', help='Path to .npz dataset with X and y')
    parser.add_argument('--epochs', type=int, default=10, help='Training epochs')
    parser.add_argument('--seq-len', type=int, default=32, help='Sequence length used for collection')

    args = parser.parse_args()

    if args.collect:
        success = collect_sequences(args.out, seq_len=args.seq_len)
        if not success:
            return 1

    if args.train:
        success = train_from_data(args.data, epochs=args.epochs)
        if not success:
            return 2

    if not args.collect and not args.train:
        parser.print_help()
        return 0

    return 0


if __name__ == '__main__':
    raise SystemExit(main())
