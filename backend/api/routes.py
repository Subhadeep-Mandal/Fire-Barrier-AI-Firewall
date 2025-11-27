# API endpoints
from fastapi import APIRouter, HTTPException, Depends
from sqlalchemy.orm import Session
from typing import List, Optional
from pydantic import BaseModel
from database.db import get_db
from database.models import ThreatLog, TrustScore, SystemLog
from models import federated_learning
from models.zero_trust import zt_engine

router = APIRouter()

# --- Pydantic Models ---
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
# API endpoints