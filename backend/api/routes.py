# API endpoints
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import Optional
from models import federated_learning

router = APIRouter()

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