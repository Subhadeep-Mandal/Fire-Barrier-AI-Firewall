Change summary — FireBarrier additions and wiring (detailed)

This file lists all code changes I made and what each file contains. These changes add TLS metadata extraction, a federated-weights PoC, websocket broadcasting, a CNN/flow skeleton, and frontend websocket wiring.

Backend changes

- `backend/models/tls_metadata.py` (added)
  - Minimal ClientHello parser (best-effort) to extract TLS ClientHello metadata: ciphers, extensions, supported groups, SNI and a JA3-like raw string/hash. PoC-only parser — not a full TLS implementation.

- `backend/models/federated_learning.py` (added)
  - Simple proof-of-concept federated aggregator. Accepts base64-encoded `.npz` payloads from clients via `submit_weights()` and stores them in memory. `aggregate_weights()` averages collected weight arrays element-wise and returns a base64-encoded `.npz` with averaged weights.
  - NOTE: This is not secure; use TFF/Flower and secure aggregation + DP for production.

- `backend/api/routes.py` (modified)
  - Added API endpoints:
    - `POST /api/federated/submit` — accept JSON `{ "weights_b64": "..." }` and store client weights.
    - `GET  /api/federated/global` — returns aggregated weights as `{ "weights_b64": "..." }` when available.

- `backend/api/websocket.py` (added/modified)
  - Websocket router using FastAPI:
    - `GET /ws/events` (websocket) — clients connect here to receive real-time events.
  - Exposes `push_event(event)` helper that is thread-safe: it schedules sending on the FastAPI event loop using `asyncio.run_coroutine_threadsafe`.
  - `register_loop(loop)` registers the running event loop (called at startup) so worker threads (packet capture) can schedule broadcasts.

- `backend/main.py` (modified)
  - Includes the new API router (`/api`) and websocket router.
  - On startup registers the running event loop with `api.websocket.register_loop(...)` so broadcasts work.

- `backend/capture/packet_sniffer.py` (modified)
  - Integrated TLS metadata extraction: calls `tls_metadata.extract_tls_metadata(packet)` and stores `packet_info['tls']` when found.
  - Added websocket event push: builds a small `event` dictionary for each packet (or threat) and calls `api.websocket.push_event(event)` to broadcast.
  - Integrated `capture/flow_extractor.py` and `models/cnn_classifier.py` hooks: `flow_tracker.add_packet(packet_info)` and call `cnn_classifier.predict_flow` if model is trained. If the CNN reports a threat, the detection is merged into existing logic.

- `backend/capture/flow_extractor.py` (added)
  - Simple per-flow tracker that stores recent packet_info objects in a deque keyed by 5-tuple. Provides `add_packet()` and `get_flow_sequence()` helpers.

- `backend/models/cnn_classifier.py` (added)
  - Lightweight 1D-CNN Keras model skeleton with `build_model()`, `train()`, `predict_flow()`, `save_model()` and `load_model()` methods. PoC; model architecture and feature choices are minimal and intended as a starting point.

Frontend changes

- `frontend/src/utils/ws.js` (added)
  - Small helper `initWebsocket(onEvent)` that connects to `ws://localhost:8000/ws/events` and invokes `onEvent` for each parsed incoming JSON event. Includes simple reconnection/backoff logic.

- `frontend/src/pages/Dashboard.jsx` (modified)
  - Imports `initWebsocket` and opens a WebSocket on mount.
  - On incoming `threat` events: prepends the event to the dashboard `threats` state and increments `stats.threats_detected`.
  - On incoming `packet` events: updates `stats.total_packets` and `networkData` for the activity chart.

Notes, caveats, and next steps

- TLS parsing is a best-effort, minimal ClientHello parser and will not handle all TLS record-layer variants, fragmented records, or QUIC. It extracts a JA3-like string and MD5 hash for quick fingerprinting; consider using a robust parser (`pyshark`/tshark, scapy-ssl_tls) for production needs.
- Federated aggregator is an unprotected average of client weights (PoC only). For production, pick a federated learning framework (Flower/TFF) and add secure aggregation and differential privacy.
- Websocket broadcasting is thread-safe but assumes the FastAPI server registers its running loop on startup; ensure the server is started normally (not via some atypical ASGI runner) so the loop registration works.
- CNN/flow code is a scaffold. Training pipeline and labeling are needed to produce a useful classifier; consider adding persistent storage for sequences or an offline training script.
- Packet capture and firewall actions require elevated privileges; be careful when running on production hosts.

If you want, I can now:
- Wire the frontend's Threats page to show the new events more richly, or
- Add a tiny federated demo client script that posts sample `.npz` weights and fetches the aggregated global model, or
- Implement a training script to generate training data and train the CNN model from stored sequences.

I implemented the training CLI and recorded the change below.

---

2025-11-17 12:00:00 UTC — Added CNN training CLI and documentation

- `backend/train_cnn.py` (added)
  - CLI utility to collect sequences from the in-memory `flow_tracker` (when capture is running) and save them to a `.npz` dataset.
  - Labels are derived from sequence packets: any packet with `packet['threat'] == True` marks the sequence as positive.
  - Training mode loads a `.npz` (fields `X` and `y`) and calls `models.cnn_classifier.cnn_classifier.train(X, y, epochs=...)`.
  - Usage examples provided in the script header.

Notes:
- Run `python backend/train_cnn.py --collect --out data/sequences.npz` while capture is running to gather sequences.
- Then run `python backend/train_cnn.py --train --data data/sequences.npz --epochs 10` to train and save the CNN model.

Which of the next items should I do next?

