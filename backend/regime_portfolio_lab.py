"""Research-only regime portfolio replay. No live wallet or order access."""
import math
import statistics

BAR_MS = 900_000
DAY_MS = 86_400_000
REGIMES = ("UP", "DOWN", "RANGE")
START = 650.0
FRACTION = .20
COST = .60


def regime(btc, i):
    move = btc[i] / btc[i-24] - 1
    return "UP" if move >= .01 else "DOWN" if move <= -.01 else "RANGE"


def prepare(data, signal_fn):
    if "BTCUSDT" not in data or len(data) < 2:
        raise ValueError("BTC and at least one altcoin required")
    times = sorted(set.intersection(*(set(rows) for rows in data.values())))
    if len(times) < 400 or any(b-a != BAR_MS for a,b in zip(times,times[1:])):
        raise ValueError("Missing aligned candles")
    prices = {s: [rows[t] for t in times] for s, rows in sorted(data.items())}
    if any(not math.isfinite(p) or p <= 0 for seq in prices.values() for p in seq):
        raise ValueError("Invalid market price")
    btc = prices["BTCUSDT"]
    regimes = {}
    events = {}
    for i in range(36, len(times)-1):
        r = regime(btc, i)
        regimes[i] = r
        for symbol, p in prices.items():
            if symbol == "BTCUSDT":
                continue
            for lane, side in signal_fn(p, btc, i).items():
                if side not in (-1, 1):
                    raise ValueError("Invalid direction")
                # Prefer larger absolute one-hour move; ties by symbol.
                rank = abs(p[i]/p[i-4]-1)
                key = (r, lane, i)
                candidate = (rank, symbol, side)
                if key not in events or candidate > events[key]:
                    events[key] = candidate
    return times, prices, regimes, events


def replay(prepared, start, end, policies, cost=COST):
    """At most one portfolio position. Signal close, next close entry, later exit."""
    times, prices, regimes, events = prepared
    equity = peak = START
    max_dd = 0.0
    outcomes = []
    i = max(start, 36)
    while i < end-1 and equity > 0:
        r = regimes.get(i)
        policy = policies.get(r)
        if policy is None:
            i += 1
            continue
        lane, horizon = policy
        candidate = events.get((r, lane, i))
        entry, exit_at = i+1, i+1+horizon
        if candidate is None or exit_at >= end:
            i += 1
            continue
        _, symbol, side = candidate
        p = prices[symbol]
        stake = equity * FRACTION
        # Full assumed round trip cost reserved when marking an open position.
        for j in range(entry, exit_at+1):
            net = side*(p[j]/p[entry]-1)*100-cost
            # 1x isolated proxy: loss cannot exceed reserved stake.
            marked = equity + stake * max(-1.0, net/100)
            peak = max(peak, marked)
            max_dd = max(max_dd, (peak-marked)/peak*100)
            if net <= -100 or j == exit_at:
                equity = marked
                outcomes.append((times[j], equity, stake*max(-1.0, net/100)))
                i = j
                break
    pnls = [row[2] for row in outcomes]
    losses = -sum(x for x in pnls if x < 0)
    gains = sum(x for x in pnls if x > 0)
    by_day = {}
    for stamp, _, pnl in outcomes:
        day = stamp // DAY_MS
        by_day[day] = by_day.get(day, 0.0) + pnl
    return {
        "trades": len(pnls), "activeUtcDays": len(by_day),
        "positiveUtcDays": sum(v > 0 for v in by_day.values()),
        "netReturnPct": round((equity/START-1)*100, 6),
        "endingResearchTry": round(equity, 6),
        "maxMarkedDrawdownPct": round(max_dd, 6),
        "profitFactor": round(gains/losses, 6) if losses else None,
        "winRatePct": round(100*sum(v > 0 for v in pnls)/len(pnls), 6) if pnls else None,
        "costPct": cost,
    }


def qualifies(report, min_trades=20, min_days=3):
    return (report["trades"] >= min_trades
            and report["activeUtcDays"] >= min_days
            and report["positiveUtcDays"] * 5 >= report["activeUtcDays"] * 3
            and report["netReturnPct"] > 0
            and (report["profitFactor"] or 0) >= 1.3
            and report["maxMarkedDrawdownPct"] <= 5)


def portfolio_tournament(data, signal_fn, lanes, horizons):
    prepared = prepare(data, signal_fn)
    n = len(prepared[0])
    a, b = n//2, n*3//4
    policies = {}
    comparisons = []
    for r in REGIMES:
        candidates = []
        for lane in lanes:
            for h in horizons:
                p = {r: (lane,h)}
                dev = replay(prepared, 0, a, p)
                validation = replay(prepared, a, b, p)
                ok = qualifies(dev) and qualifies(validation)
                comparisons.append({"regime":r,"lane":lane,"horizonBars":h,
                                    "development":dev,"validation":validation,
                                    "qualified":ok})
                if ok:
                    candidates.append((validation["netReturnPct"] -
                                       validation["maxMarkedDrawdownPct"], lane,h))
        if candidates:
            _, lane, h = max(candidates)
            policies[r] = (lane,h)
    # The final period is not used to choose the policy or its parameters.
    final = replay(prepared, b, n, policies) if policies else None
    standard = replay(prepared, b, n, policies, .30) if policies else None
    return {
        "status":"RESEARCH_ONLY", "automaticOrder":False, "walletModified":False,
        "candidateCount":len(comparisons), "startingResearchTry":START,
        "maxAllocationPct":FRACTION*100, "maxConcurrentPositions":1,
        "selectedPolicies":{r:{"lane":p[0],"horizonBars":p[1]} for r,p in policies.items()},
        "comparisons":comparisons,
        "finalHoldoutStress":final, "finalHoldoutStandard":standard,
        "researchPassed":bool(final and qualifies(final, 30, 5)),
        "limitations":[
            "Independent hypothetical research balances; never the main wallet.",
            "15m spot close proxy, next close entry; no intrabar fills or actual funding.",
            "Fixed cost and allocation assumptions; short loss clipped to reserved stake.",
            "Current listed symbols and rolling windows may cause selection bias.",
            "Historical pass is not forward validation and cannot authorize orders."
        ],
    }
