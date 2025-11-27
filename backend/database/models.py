from sqlalchemy import Column, Integer, String, Float, Boolean, DateTime, Text
from .db import Base
from datetime import datetime

class ThreatLog(Base):
    __tablename__ = "threat_logs"

    id = Column(Integer, primary_key=True, index=True)
    timestamp = Column(DateTime, default=datetime.utcnow)
    src_ip = Column(String, index=True)
    dst_ip = Column(String)
    src_port = Column(Integer)
    dst_port = Column(Integer)
    protocol = Column(String)
    detection_method = Column(String)
    severity = Column(String)
    details = Column(Text)
    blocked = Column(Boolean, default=False)

class TrustScore(Base):
    __tablename__ = "trust_scores"

    ip_address = Column(String, primary_key=True, index=True)
    score = Column(Float, default=50.0)
    last_updated = Column(DateTime, default=datetime.utcnow)
    status = Column(String)  # TRUSTED, NEUTRAL, SUSPICIOUS, UNTRUSTED

class SystemLog(Base):
    __tablename__ = "system_logs"

    id = Column(Integer, primary_key=True, index=True)
    timestamp = Column(DateTime, default=datetime.utcnow)
    level = Column(String)
    source = Column(String)
    message = Column(Text)
