"""Research-only chronological strategy tournament; never touches the wallet."""
import datetime as dt
import math
import statistics
from backend.walk_forward import fetch_klines

HORIZONS = (1, 2, 4, 8, 12)
COSTS = (.30, .60)
FAMILIES = ("momentum", "reversal", "breakout", "relative_strength")
SCALES = (.75, 1.0, 1.5)
DIRECTIONS = (1, -1)
LANES = tuple(f"{family}:{scale}:{side}" for family in FAMILIES for scale in SCALES for side in DIRECTIONS)
DAY_MS = 86_400_000

def base_signals(p, b, i, scale):
    r = p[i]/p[i-4]-1
    market = b[i]/b[i-4]-1
    recent = p[i-int(24*scale):i]
    out = {}
    if abs(r) >= .008*scale:
        out["momentum"] = 1 if r > 0 else -1
    if abs(r) >= .015*scale and (p[i]-p[i-1])*r < 0:
        out["reversal"] = -1 if r > 0 else 1
    if p[i] > max(recent):
        out["breakout"] = 1
    elif p[i] < min(recent):
        out["breakout"] = -1
    if abs(r-market) >= .01*scale:
        out["relative_strength"] = 1 if r > market else -1
    return out

def signals(p, b, i):
    out = {}
    for scale in SCALES:
        for family, side in base_signals(p, b, i, scale).items():
            out[f"{family}:{scale}:{side}"] = side
    return out

def metrics(values):
    gains = sum(max(0, x) for x in values)
    losses = sum(max(0, -x) for x in values)
    return {"samples": len(values), "meanNetPct": statistics.mean(values) if values else None,
            "profitFactor": gains/losses if losses else None}

def period_metrics(observations):
    values = [value for _, value in observations]
    by_day = {}
    for stamp, value in observations:
        by_day.setdefault(stamp // DAY_MS, []).append(value)
    return {
        **metrics(values),
        "activeUtcDays": len(by_day),
        "positiveUtcDays": sum(statistics.mean(day) > 0 for day in by_day.values()),
    }


def research_passed(final):
    # More symbols in one market move are not independent evidence.
    return bool(
        final["samples"] >= 50
        and final["activeUtcDays"] >= 5
        and final["positiveUtcDays"] * 5 >= final["activeUtcDays"] * 3
        and final["meanNetPct"] > 0
        and (final["profitFactor"] or 0) >= 1.5
    )


def tournament(data):
    if "BTCUSDT" not in data or len(data)<2:
        raise ValueError("BTC and altcoin required")
    times = sorted(set.intersection(*(set(v) for v in data.values())))
    if len(times)<400 or any(y-x != 900000 for x,y in zip(times,times[1:])):
        raise ValueError("Insufficient contiguous aligned candles")
    b = [data["BTCUSDT"][t] for t in times]
    if any(not math.isfinite(x) or x<=0 for v in data.values() for x in v.values()):
        raise ValueError("Invalid prices")
    # Separate development, selection and untouched final evaluation.
    boundaries = (0, int(.5*len(times)), int(.75*len(times)), len(times))
    books = {}
    for lane in LANES:
        for h in HORIZONS:
            for cost in COSTS:
                books[(lane,h,cost)] = [[],[],[]]
    for symbol, rows in data.items():
        if symbol == "BTCUSDT":
            continue
        p = [rows[t] for t in times]
        for part,(start,end) in enumerate(zip(boundaries,boundaries[1:])):
            next_allowed = {}
            for i in range(max(36,start),end-1):
                for lane,side in signals(p,b,i).items():
                    for h in HORIZONS:
                        if i+1+h>=end or i<next_allowed.get((lane,h),0):
                            continue
                        gross = side*(p[i+1+h]/p[i+1]-1)*100
                        for cost in COSTS:
                            books[(lane,h,cost)][part].append((times[i+1+h], gross-cost))
                        next_allowed[(lane,h)] = i+1+h
    candidates = []
    comparisons = []
    for lane in LANES:
        for h in HORIZONS:
            dev, selection, _ = books[(lane,h,.60)]
            dev_summary, selection_summary = map(period_metrics, (dev, selection))
            qualified = bool(
                len(dev) >= 30 and len(selection) >= 30
                and dev_summary["activeUtcDays"] >= 3
                and selection_summary["activeUtcDays"] >= 3
                and dev_summary["meanNetPct"] > 0
                and selection_summary["meanNetPct"] > 0
            )
            comparisons.append({"lane": lane, "horizonBars": h,
                                "development": dev_summary, "selection": selection_summary,
                                "qualified": qualified})
            if qualified:
                candidates.append((selection_summary["meanNetPct"], lane,h))
    chosen = max(candidates) if candidates else None
    result = {
        "status": "RESEARCH_ONLY", "bars": len(times), "selected": None,
        "selectionCandidates": len(candidates), "walletModified": False,
        "automaticOrder": False, "symbols": sorted(data), "barMinutes": 15,
        "firstCloseUtc": dt.datetime.fromtimestamp(times[0]/1000, dt.timezone.utc).isoformat(),
        "lastCloseUtc": dt.datetime.fromtimestamp(times[-1]/1000, dt.timezone.utc).isoformat(),
        "costScenariosPct": list(COSTS), "comparisonCostPct": .60,
        "comparisons": comparisons,
        "candidateCount": len(LANES)*len(HORIZONS),
        "limitations": [
            "Binance spot-close proxy; short borrow, funding and venue fills are not reproduced.",
            "Trades are independent per symbol only; cross-symbol exposure may overlap.",
            "Fixed cost scenarios are not actual fees or a portfolio-return model.",
            "Rolling historical evaluations are research, not forward confirmation.",
        ],
    }
    if chosen:
        _,lane,h = chosen
        final = period_metrics(books[(lane,h,.60)][2])
        result["selected"] = {"lane":lane,"direction":"SPOT" if lane.endswith(":1") else "SHORT","horizonBars":h,"stressCostPct":.60,
                              "finalHoldout":final,
                              "standardCostHoldout":period_metrics(books[(lane,h,.30)][2]),
                              "researchPassed":research_passed(final)}
    return result

if __name__ == "__main__":
    import json
    symbols=("BTCUSDT","ETHUSDT","SOLUSDT","BNBUSDT","XRPUSDT","ADAUSDT","LINKUSDT")
    now = dt.datetime.now(dt.timezone.utc)
    from backend.regime_portfolio_lab import portfolio_tournament
    data = {s:dict(fetch_klines(s, now=now)) for s in symbols}
    report = tournament(data)
    report["regimePortfolioLab"] = portfolio_tournament(data, signals, LANES, HORIZONS)
    print(json.dumps(report,indent=2,allow_nan=False))
