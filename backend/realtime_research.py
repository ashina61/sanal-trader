"""Read-only public Binance WebSocket research. Never writes wallet or orders.
Run: pip install websockets; python -m backend.realtime_research
"""
import asyncio
import json
import math
import time
from collections import defaultdict, deque

URL = "wss://data-stream.binance.vision:443/ws/!bookTicker"
# Individual bookTicker streams are supported; subscribe explicitly.
URL = "wss://data-stream.binance.vision:443/ws"
SYMBOLS = ("btcusdt", "ethusdt", "solusdt", "xrpusdt", "bnbusdt", "dogeusdt")
FEE = 0.001

class Probe:
    def __init__(self):
        self.history = defaultdict(deque)
        self.last_report = {}

    def observe(self, symbol, bid, ask, now):
        if not all(math.isfinite(x) for x in (bid, ask, now)) or not 0 < bid <= ask:
            return None
        q = self.history[symbol]
        if q and now < q[-1][0]:
            return None
        q.append((now, bid, ask))
        while len(q) > 1 and q[1][0] <= now - 60:
            q.popleft()
        if now - q[0][0] < 60 or now - q[0][0] > 65:
            return None
        _, old_bid, old_ask = q[0]
        # Historical executable round-trip proxy, not a forward forecast.
        long_net = bid * (1-FEE) / (old_ask * (1+FEE)) - 1
        short_net = (old_bid*(1-FEE)-ask*(1+FEE))/old_bid
        if now - self.last_report.get(symbol, -1e9) < 10:
            return None
        self.last_report[symbol] = now
        return dict(symbol=symbol, spread_bps=10000*(ask-bid)/((ask+bid)/2),
                    historical_long_net_pct=100*long_net,
                    historical_short_net_pct=100*short_net,
                    window_seconds=now-q[0][0])

async def run():
    import websockets
    delay = 1
    while True:
        try:
            probe = Probe()
            async with websockets.connect(URL, ping_interval=20, open_timeout=15) as ws:
                await ws.send(json.dumps(dict(method="SUBSCRIBE",
                    params=[s+"@bookTicker" for s in SYMBOLS], id=1)))
                while True:
                    msg = json.loads(await asyncio.wait_for(ws.recv(), timeout=30))
                    if "s" not in msg:
                        if "code" in msg:
                            raise RuntimeError(str(msg))
                        continue
                    delay = 1
                    result = probe.observe(msg["s"], float(msg["b"]), float(msg["a"]), time.monotonic())
                    if result:
                        print(json.dumps(result), flush=True)
        except (OSError, TimeoutError, RuntimeError, websockets.exceptions.WebSocketException) as exc:
            print(json.dumps(dict(error=str(exc), retry_seconds=delay)), flush=True)
            await asyncio.sleep(delay)
            delay = min(60, delay*2)

if __name__ == "__main__":
    asyncio.run(run())
