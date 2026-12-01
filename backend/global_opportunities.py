"""Public DEX discovery, research only; no order or wallet access."""
import json
import math
import urllib.request
from collections import defaultdict

BASE = "https://api.dexscreener.com"

def fetch(path):
    req = urllib.request.Request(BASE+path, headers={"User-Agent":"SanalTraderResearch/1.0"})
    with urllib.request.urlopen(req, timeout=12) as response:
        raw = response.read(2000001)
    if len(raw)>2000000:
        raise ValueError("oversized response")
    return json.loads(raw)

def number(x):
    try:
        n=float(x)
        return n if math.isfinite(n) else 0
    except (ValueError, TypeError):
        return 0

def rank(rows):
    best={}
    for p in rows:
        if not isinstance(p,dict):
            continue
        token=(p.get("baseToken") or {}).get("address")
        chain=p.get("chainId")
        liq=number((p.get("liquidity") or {}).get("usd"))
        vol=number((p.get("volume") or {}).get("h1"))
        change=number((p.get("priceChange") or {}).get("m5"))
        tx=(p.get("txns") or {}).get("m5") or {}
        buys,sells=number(tx.get("buys")),number(tx.get("sells"))
        price=number(p.get("priceUsd"))
        if not token or chain not in ("solana","base","ethereum") or liq<200000 or vol<25000 or buys+sells<20 or price<=0 or not 0<change<10:
            continue
        score=math.log1p(vol/liq)*(buys-sells)/(buys+sells)
        if score<=0:
            continue
        item={"chain":chain,"token":token,"pair":p.get("pairAddress"),"priceUsd":price,"liquidityUsd":liq,"volume1hUsd":vol,"momentum5mPct":change,"activityScore":score,"automaticOrder":False}
        key=(chain,token)
        if key not in best or liq>best[key]["liquidityUsd"]:
            best[key]=item
    return sorted(best.values(),key=lambda x:x["activityScore"],reverse=True)[:30]

def discover():
    groups=defaultdict(set)
    for p in fetch("/token-profiles/latest/v1"):
        chain=p.get("chainId")
        token=p.get("tokenAddress")
        if chain in ("solana","base","ethereum") and isinstance(token,str) and token.isalnum():
            groups[chain].add(token)
    rows=[]
    for chain,tokens in groups.items():
        rows.extend(fetch("/tokens/v1/"+chain+"/"+",".join(sorted(tokens)[:30])))
    return {"mode":"RESEARCH_ONLY","candidates":rank(rows),"automaticOrder":False}

if __name__=="__main__":
    print(json.dumps(discover(),indent=2,allow_nan=False))
