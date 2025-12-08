import os
import sys
import math
import hashlib
import shutil
import time
from pathlib import Path
from watchdog.observers import Observer
from watchdog.events import FileSystemEventHandler

class VirusScanner(FileSystemEventHandler):
    """
    Improved VirusScanner with:
      - extension-based suspicious detection
      - double-extension heuristic
      - PE header check for .exe files
      - entropy-based detection (packed/obfuscated files)
      - scanning and real-time monitoring
    """

    def __init__(self, quarantine_dir="quarantine", entropy_threshold=7.2):
        self.quarantine_dir = Path(quarantine_dir)
        self.entropy_threshold = float(entropy_threshold)

        # Known malicious hashes (you may add hashes here).
        self.malicious_hashes = {
            # EICAR SHA256 kept as an example — you can add real malware hashes if you have them.
            "275a021bbfb6489e54d471899f7db9d1663fc695ec2fe2a2c4538aabf651fd0f",
        }

        self.suspicious_extensions = {".exe", ".bat", ".vbs", ".ps1", ".scr", ".jar", ".com"}
        self.scan_history = []

        self.quarantine_dir.mkdir(parents=True, exist_ok=True)

        self.observer = None
        self.is_running = False

    # ----------------------
    # Utility functions
    # ----------------------
    def calculate_hash(self, filepath, algo="sha256"):
        """Return hex digest of file (sha256 by default)."""
        try:
            h = hashlib.new(algo)
            with open(filepath, "rb") as f:
                for chunk in iter(lambda: f.read(8192), b""):
                    h.update(chunk)
            return h.hexdigest()
        except Exception as e:
            print(f"[hash] Error hashing {filepath}: {e}")
            return None

    def calculate_entropy(self, data: bytes):
        """Calculate Shannon entropy of bytes. Returns bits per byte (0..8)."""
        if not data:
            return 0.0
        freq = [0] * 256
        for b in data:
            freq[b] += 1
        entropy = 0.0
        length = len(data)
        for count in freq:
            if count == 0:
                continue
            p = count / length
            entropy -= p * math.log2(p)
        return entropy  # bits/byte

    def is_pe_file(self, filepath):
        """Quick check for PE files: starts with 'MZ' DOS header."""
        try:
            with open(filepath, "rb") as f:
                sig = f.read(2)
            return sig == b"MZ"
        except Exception:
            return False

    def safe_read_bytes(self, filepath, max_bytes=None):
        """Read file bytes safely. If max_bytes is set, read up to that many bytes."""
        try:
            with open(filepath, "rb") as f:
                if max_bytes:
                    return f.read(max_bytes)
                return f.read()
        except Exception as e:
            print(f"[read] Could not read {filepath}: {e}")
            return b""

    def quarantine_file(self, filepath):
        """Quarantine the file by copying then removing original. Use timestamp to avoid name collisions."""
        try:
            filepath = Path(filepath)
            dest_name = f"{filepath.stem}_{int(time.time())}{filepath.suffix}"
            dest_path = self.quarantine_dir / dest_name
            shutil.copy2(filepath, dest_path)
            try:
                filepath.unlink()
            except Exception:
                # If removal fails (locked by system), leave the copy in quarantine but inform.
                print(f"[quarantine] Warning: could not delete original {filepath}; copy saved to {dest_path}")
                return True
            print(f"🛡️ Quarantined → {dest_path}")
            return True
        except Exception as e:
            print(f"[quarantine] Failed to quarantine {filepath}: {e}")
            return False

    # ----------------------
    # Detection logic
    # ----------------------
    def analyze_file(self, filepath):
        """
        Core detection heuristics:
          - hash match (definitive if in DB)
          - suspicious extension (.exe, .bat, etc.)
          - double extension (document.pdf.exe)
          - PE header correctness for .exe
          - entropy threshold for packed/obfuscated files
        """
        filepath = Path(filepath)
        if not filepath.exists() or not filepath.is_file():
            return None

        # read a portion of the file for fast heuristics; we also compute full hash
        # reading full file for hash; but for entropy we can sample up to a few MB
        full_hash = self.calculate_hash(filepath)
        sample_bytes = self.safe_read_bytes(filepath, max_bytes=2 * 1024 * 1024)  # 2 MB sample
        entropy = self.calculate_entropy(sample_bytes)

        ext = filepath.suffix.lower()
        filename = filepath.name

        # baseline result structure
        result = {
            "filepath": str(filepath),
            "filename": filename,
            "hash": full_hash,
            "threat_found": False,
            "threats": [],  # list of detected heuristics
            "severity": "None",
            "entropy": entropy,
            "timestamp": time.time(),
        }

        # 1) Definitive hash-based detection (if in DB)
        if full_hash and full_hash in self.malicious_hashes:
            result["threat_found"] = True
            result["threats"].append("Known Malware (Hash Match)")
            result["severity"] = "CRITICAL"
            # append to history and return early (we'll still attempt quarantine)
            self.scan_history.append(result)
            return result

        # 2) Suspicious extension (exes, scripts)
        if ext in self.suspicious_extensions:
            result["threat_found"] = True
            result["threats"].append(f"Suspicious extension ({ext})")
            result["severity"] = "MEDIUM"

        # 3) Double-extension heuristic (doc.pdf.exe, image.jpg.exe)
        if filename.count(".") > 1:
            parts = filename.split(".")
            if parts[-1].lower() in self.suspicious_extensions:
                # previous extension could be a 'document' equiv — treat as suspicious
                result["threat_found"] = True
                result["threats"].append("Suspicious double extension")
                result["severity"] = max_severity(result["severity"], "HIGH")

        # 4) PE header check for .exe files
        if ext == ".exe":
            if not self.is_pe_file(filepath):
                result["threat_found"] = True
                result["threats"].append("Invalid PE header (not a real MZ header)")
                result["severity"] = max_severity(result["severity"], "HIGH")
            else:
                # valid PE header — still suspicious if very high entropy
                pass

        # 5) Entropy check — packed/obfuscated malware tends to have high entropy
        # threshold configurable; default ~7.2 bits/byte
        if entropy and entropy >= self.entropy_threshold:
            result["threat_found"] = True
            result["threats"].append(f"High entropy ({entropy:.2f}) — possibly packed/obfuscated")
            result["severity"] = max_severity(result["severity"], "HIGH")

        # final logging
        self.scan_history.append(result)
        return result

    def scan_file(self, filepath):
        """Wrapper: analyze and take action (quarantine if threat found)."""
        res = self.analyze_file(filepath)
        if not res:
            return None

        if res["threat_found"]:
            print(f"🚨 THREAT DETECTED: {res['filepath']}")
            print(f"    Reasons: {', '.join(res['threats'])}")
            print(f"    Severity: {res['severity']}, Entropy: {res['entropy']:.2f}")
            self.quarantine_file(res["filepath"])
        else:
            # For benign files, print concise info
            print(f"[OK] {res['filepath']} (entropy={res['entropy']:.2f})")

        return res

    def scan_directory(self, directory_path):
        directory_path = Path(directory_path)
        results = []
        if not directory_path.exists():
            print(f"[scan_dir] Path does not exist: {directory_path}")
            return results

        for root, _, files in os.walk(directory_path):
            for name in files:
                fp = Path(root) / name
                try:
                    r = self.scan_file(fp)
                    if r:
                        results.append(r)
                except Exception as e:
                    print(f"[scan_dir] Error scanning {fp}: {e}")
        return results

    # ----------------------
    # Watchdog event handlers
    # ----------------------
    def on_created(self, event):
        if not event.is_directory:
            print(f"[watch] Created: {event.src_path}")
            # short delay to allow file writing to finish by other process
            time.sleep(0.1)
            self.scan_file(event.src_path)

    def on_modified(self, event):
        if not event.is_directory:
            print(f"[watch] Modified: {event.src_path}")
            time.sleep(0.05)
            self.scan_file(event.src_path)

    # ----------------------
    # Monitoring controls
    # ----------------------
    def start_monitoring(self, path_to_watch="."):
        if self.is_running:
            print("[monitor] Already running")
            return
        self.observer = Observer()
        self.observer.schedule(self, path_to_watch, recursive=True)
        self.observer.start()
        self.is_running = True
        print(f"👁️ Real-time monitoring started on: {path_to_watch}")

    def stop_monitoring(self):
        if self.observer:
            self.observer.stop()
            self.observer.join()
            self.is_running = False
            print("🛑 Real-time monitoring stopped")


# ----------------------
# Helper
# ----------------------
def max_severity(current: str, new: str):
    """Return the higher severity in order: None < Low < Medium < High < CRITICAL"""
    order = {"None": 0, "Low": 1, "MEDIUM": 2, "Medium": 2, "HIGH": 3, "High": 3, "CRITICAL": 4}
    cur_v = order.get(current, 0)
    new_v = order.get(new, 0)
    return new if new_v >= cur_v else current

# ----------------------
# CLI usage
# ----------------------
def print_usage():
    print("Usage:")
    print("  python virus_scanner.py scan <path>        # Recursively scan <path>")
    print("  python virus_scanner.py monitor <path>     # Start real-time monitoring on <path>")
    print("  python virus_scanner.py stop               # (If you run the module interactively to stop monitoring)")
    print("")
    print("Examples:")
    print("  python virus_scanner.py scan ./test_folder")
    print("  python virus_scanner.py monitor ./test_folder")

if __name__ == "__main__":
    scanner = VirusScanner()

    if len(sys.argv) < 2:
        print_usage()
        sys.exit(0)

    cmd = sys.argv[1].lower()
    if cmd == "scan":
        if len(sys.argv) < 3:
            print("Please provide a path to scan.")
            sys.exit(1)
        path = sys.argv[2]
        print(f"[main] Scanning: {path}")
        results = scanner.scan_directory(path)
        print(f"[main] Scan complete. Files scanned: {len(scanner.scan_history)}")
    elif cmd == "monitor":
        path = sys.argv[2] if len(sys.argv) >= 3 else "."
        scanner.start_monitoring(path)
        try:
            while True:
                time.sleep(1)
        except KeyboardInterrupt:
            scanner.stop_monitoring()
    else:
        print_usage()


# ADD THIS 👇 AT THE BOTTOM
virus_scanner = VirusScanner()