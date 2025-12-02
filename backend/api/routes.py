# API endpoints
from fastapi import APIRouter, HTTPException, Depends
from sqlalchemy.orm import Session
from typing import List, Optional
from pydantic import BaseModel
from database.db import get_db
from database.models import ThreatLog, TrustScore, SystemLog
from models import federated_learning
from models.zero_trust import zt_engine
from security.virus_scanner import virus_scanner
from security.ip_blocker import ip_blocker

router = APIRouter()

# --- Pydantic Models ---
class BlockRequest(BaseModel):
    target: str
    type: str # "IP" or "Domain"
    group: str = "Manual"

class ScanRequest(BaseModel):
    path: str

class ScanResult(BaseModel):
    filepath: str
    filename: str
    hash: Optional[str]
    threat_found: bool
    threat_name: str
    severity: str
    timestamp: float

class ThreatLogSchema(BaseModel):
    id: int
    timestamp: str
    src_ip: str
    detection_method: str
    severity: str
    blocked: bool
    
    class Config:
        orm_mode = True

class TrustScoreSchema(BaseModel):
    ip_address: str
    score: float
    status: str

# --- Endpoints ---

@router.get("/logs/threats", response_model=List[ThreatLogSchema])
def get_threat_logs(limit: int = 50, db: Session = Depends(get_db)):
    """Get recent threat logs from database"""
    return db.query(ThreatLog).order_by(ThreatLog.timestamp.desc()).limit(limit).all()

@router.get("/trust-scores", response_model=List[TrustScoreSchema])
def get_trust_scores(db: Session = Depends(get_db)):
    """Get all active trust scores"""
    # Sync in-memory scores to DB first (optional optimization)
    for ip, score in zt_engine.trust_scores.items():
        status = zt_engine.get_trust_level(ip)
        db_score = db.query(TrustScore).filter(TrustScore.ip_address == ip).first()
        if not db_score:
            db_score = TrustScore(ip_address=ip, score=score, status=status)
            db.add(db_score)
        else:
            db_score.score = score
            db_score.status = status
    db.commit()
    
    return db.query(TrustScore).all()

# --- Federated Learning Endpoints ---

class WeightsPayload(BaseModel):
    weights_b64: str

@router.post('/federated/submit')
def submit_weights(payload: WeightsPayload):
    ok = federated_learning.submit_weights(payload.weights_b64)
    if not ok:
        raise HTTPException(status_code=400, detail='Invalid weights payload')
    return {'success': True, 'pending': federated_learning.pending_count()}

@router.get('/federated/global')
def get_global():
    data = federated_learning.aggregate_weights()
    if data is None:
        return {'available': False, 'message': 'No aggregated model yet'}
    return {'available': True, 'weights_b64': data}

# --- Virus Scanner Endpoints ---

@router.post("/scan/file", response_model=ScanResult)
def scan_file(request: ScanRequest):
    """Scan a specific file for threats"""
    result = virus_scanner.scan_file(request.path)
    if not result:
        raise HTTPException(status_code=404, detail="File not found")
    return result

@router.post("/scan/directory", response_model=List[ScanResult])
def scan_directory(request: ScanRequest):
    """Scan a directory recursively"""
    results = virus_scanner.scan_directory(request.path)
    return results

from security.deception import deception_module

# --- Deception Module Endpoints ---

@router.get("/deception/logs")
def get_deception_logs():
    """Get logs of honey port hits"""
    return deception_module.logs

# --- Access Control Endpoints ---

@router.get("/blocked-ips")
def get_blocked_rules():
    """Get all blocked IPs and Domains grouped by category"""
    return ip_blocker.get_grouped_rules()

@router.post("/block")
def block_target(req: BlockRequest):
    """Block an IP or Domain"""
    if req.type.lower() == "ip":
        success = ip_blocker.block_ip(req.target, req.group)
    elif req.type.lower() == "domain":
        success = ip_blocker.block_domain(req.target, req.group)
    else:
        raise HTTPException(status_code=400, detail="Invalid type. Use 'IP' or 'Domain'")
    
    if not success:
        raise HTTPException(status_code=400, detail="Failed to block target (already blocked or error)")
    return {"status": "blocked", "target": req.target, "group": req.group}

@router.post("/unblock-ip/{ip}")
def unblock_ip_legacy(ip: str):
    """Legacy endpoint for unblocking IP"""
    success = ip_blocker.unblock_ip(ip)
    if not success:
        raise HTTPException(status_code=404, detail="IP not found in blocklist")
    return {"status": "unblocked", "ip": ip}

@router.post("/unblock")
def unblock_target(req: BlockRequest):
    """Unblock an IP or Domain"""
    if req.type.lower() == "ip":
        success = ip_blocker.unblock_ip(req.target)
    elif req.type.lower() == "domain":
        success = ip_blocker.unblock_domain(req.target)
    else:
        raise HTTPException(status_code=400, detail="Invalid type")

    if not success:
        raise HTTPException(status_code=404, detail="Target not found in blocklist")
    return {"status": "unblocked", "target": req.target}

@router.get("/scan/history", response_model=List[ScanResult])
def get_scan_history():
    """Get history of scanned files"""
    return virus_scanner.scan_history
# API endpoints