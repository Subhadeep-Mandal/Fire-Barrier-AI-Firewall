// Lightweight WebSocket helper for FireBarrier dashboard
export function initWebsocket(onEvent) {
  const url = (location.protocol === 'https:' ? 'wss' : 'ws') + '://localhost:8000/ws/events'
  let ws
  let reconnectDelay = 1000

  function connect() {
    ws = new WebSocket(url)

    ws.onopen = () => {
      console.info('[WS] Connected to', url)
      reconnectDelay = 1000
    }

    ws.onmessage = (ev) => {
      try {
        const data = JSON.parse(ev.data)
        if (onEvent) onEvent(data)
      } catch (e) {
        console.warn('[WS] Invalid message', e)
      }
    }

    ws.onclose = () => {
      console.warn('[WS] Disconnected, reconnecting in', reconnectDelay)
      setTimeout(connect, reconnectDelay)
      reconnectDelay = Math.min(30000, reconnectDelay * 1.5)
    }

    ws.onerror = (err) => {
      console.error('[WS] Error', err)
      try { ws.close() } catch (e) {}
    }
  }

  connect()

  return {
    close: () => { try { ws && ws.close() } catch (e) {} }
  }
}
