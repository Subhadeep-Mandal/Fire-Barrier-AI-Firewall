from fastapi import APIRouter, WebSocket
import asyncio
import json

router = APIRouter()

# Connected websockets
clients = set()

# Event loop reference (set by main at startup)
loop = None


def register_loop(ev_loop: asyncio.AbstractEventLoop):
	global loop
	loop = ev_loop


async def _broadcast(event: dict):
	dead = []
	for ws in list(clients):
		try:
			await ws.send_json(event)
		except Exception:
			dead.append(ws)
	for ws in dead:
		try:
			clients.remove(ws)
		except Exception:
			pass


def push_event(event: dict):
	"""Thread-safe helper to schedule a broadcast on the running loop."""
	try:
		if loop is None:
			return
		asyncio.run_coroutine_threadsafe(_broadcast(event), loop)
	except Exception:
		return


@router.websocket('/ws/events')
async def events_ws(ws: WebSocket):
	await ws.accept()
	clients.add(ws)
	try:
		while True:
			# Keep connection alive; clients may send pings
			await ws.receive_text()
	except Exception:
		pass
	finally:
		try:
			clients.remove(ws)
		except Exception:
			pass
