import os
import hashlib
import shutil
import time
import threading
from watchdog.observers import Observer
from watchdog.events import FileSystemEventHandler

class VirusScanner(FileSystemEventHandler):
    def __init__(self, quarantine_dir="quarantine"):
        self.quarantine_dir = quarantine_dir
        self.malicious_hashes = {
            # EICAR Test File Hash (Standard Anti-Virus Test File)
            "275a021bbfb6489e54d471899f7db9d1663fc695ec2fe2a2c4538aabf651fd0f",
            # Example malicious hashes (placeholders)
            "5e884898da28047151d0e56f8dc6292773603d0d6aabbdd62a11ef721d1542d8",
        }
        self.suspicious_extensions = {".exe", ".bat", ".vbs", ".ps1", ".scr", ".jar"}
        self.scan_history = []
        self.is_running = False
        self.observer = None
        
        if not os.path.exists(self.quarantine_dir):
            os.makedirs(self.quarantine_dir)

    def calculate_hash(self, filepath):
        """Calculate SHA256 hash of a file"""
        sha256_hash = hashlib.sha256()
        try:
            with open(filepath, "rb") as f:
                for byte_block in iter(lambda: f.read(4096), b""):
                    sha256_hash.update(byte_block)
            return sha256_hash.hexdigest()
        except Exception as e:
            print(f"Error hashing file {filepath}: {e}")
            return None

    def scan_file(self, filepath):
        """Scan a single file for threats"""
        if not os.path.exists(filepath):
            return None

        filename = os.path.basename(filepath)
        file_hash = self.calculate_hash(filepath)
        
        threat_found = False
        threat_name = "Unknown"
        severity = "Low"

        # 1. Hash-based Detection
        if file_hash in self.malicious_hashes:
            threat_found = True
            threat_name = "Known Malware (Hash Match)"
            severity = "CRITICAL"

        # 2. Heuristic Detection (Double Extensions)
        # e.g., document.pdf.exe
        if not threat_found and filepath.count('.') > 1:
            parts = filename.split('.')
            if parts[-1] in self.suspicious_extensions and parts[-2] in ["pdf", "doc", "docx", "xls", "xlsx", "jpg", "png"]:
                threat_found = True
                threat_name = "Suspicious Double Extension"
                severity = "HIGH"

        # 3. Heuristic Detection (Suspicious Script in Downloads)
        if not threat_found and "Downloads" in filepath:
             _, ext = os.path.splitext(filepath)
             if ext in self.suspicious_extensions:
                 # Just a warning, not a confirmed threat, but we log it
                 pass

        result = {
            "filepath": filepath,
            "filename": filename,
            "hash": file_hash,
            "threat_found": threat_found,
            "threat_name": threat_name,
            "severity": severity,
            "timestamp": time.time()
        }
        
        self.scan_history.append(result)
        
        if threat_found:
            print(f"🚨 THREAT DETECTED: {filepath} - {threat_name}")
            self.quarantine_file(filepath)
            
        return result

    def quarantine_file(self, filepath):
        """Move malicious file to quarantine"""
        try:
            filename = os.path.basename(filepath)
            dest_path = os.path.join(self.quarantine_dir, filename)
            shutil.move(filepath, dest_path)
            print(f"🛡️ File Quarantined: {dest_path}")
            return True
        except Exception as e:
            print(f"❌ Failed to quarantine {filepath}: {e}")
            return False

    def scan_directory(self, directory_path):
        """Recursively scan a directory"""
        results = []
        for root, _, files in os.walk(directory_path):
            for file in files:
                filepath = os.path.join(root, file)
                result = self.scan_file(filepath)
                if result:
                    results.append(result)
        return results

    # Watchdog Event Handlers
    def on_created(self, event):
        if not event.is_directory:
            self.scan_file(event.src_path)

    def on_modified(self, event):
        if not event.is_directory:
            self.scan_file(event.src_path)

    def start_monitoring(self, path_to_watch):
        """Start real-time monitoring"""
        if self.is_running:
            return
            
        self.observer = Observer()
        self.observer.schedule(self, path_to_watch, recursive=True)
        self.observer.start()
        self.is_running = True
        print(f"👁️ Real-time Virus Protection started on: {path_to_watch}")

    def stop_monitoring(self):
        """Stop real-time monitoring"""
        if self.observer:
            self.observer.stop()
            self.observer.join()
            self.is_running = False
            print("🛑 Real-time Virus Protection stopped")

# Singleton instance
virus_scanner = VirusScanner()
