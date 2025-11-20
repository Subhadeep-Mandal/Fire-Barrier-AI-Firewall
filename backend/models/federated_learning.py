"""Simple federated-weights aggregator (PoC).

Clients POST base64-encoded .npz of model weights to `submit_weights`.
The server aggregates (simple averaging) when `aggregate_weights` is called and
returns a base64 .npz payload representing the averaged global weights.

This is a proof-of-concept only — not secure. For production use Flower/TFF
and secure aggregation with DP.
"""
import base64
import io
import numpy as np
import threading

"""Simple federated-weights aggregator (PoC).

Clients POST base64-encoded .npz of model weights to `submit_weights`.
The server aggregates (simple averaging) when `aggregate_weights` is called and
returns a base64 .npz payload representing the averaged global weights.

This is a proof-of-concept only — not secure. For production use Flower/TFF
and secure aggregation with DP.
"""
import base64
import io
import numpy as np
import threading

_lock = threading.Lock()
_collected = []


def submit_weights(b64_npz: str):
    """Submit a base64-encoded .npz (client-side weights)."""
    try:
        data = base64.b64decode(b64_npz)
        buf = io.BytesIO(data)
        npz = np.load(buf, allow_pickle=True)
        arrays = [npz[f] for f in npz.files]
        with _lock:
            _collected.append(arrays)
        return True
    except Exception:
        return False


def aggregate_weights():
    """Aggregate collected weights by simple element-wise averaging.
    Returns base64-encoded .npz with averaged arrays, or None if nothing to aggregate.
    """
    with _lock:
        if not _collected:
            return None
        # Ensure shapes align
        try:
            stacked = list(zip(*_collected))
            averaged = [np.mean(np.stack(x, axis=0), axis=0) for x in stacked]
        except Exception:
            _collected.clear()
            return None
        _collected.clear()

    out = io.BytesIO()
    # Save arrays with keys a0,a1,...
    np.savez(out, *averaged)
    return base64.b64encode(out.getvalue()).decode('ascii')


def pending_count():
    with _lock:
        return len(_collected)
