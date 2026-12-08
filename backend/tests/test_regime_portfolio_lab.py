import unittest
from backend.regime_portfolio_lab import prepare, replay, portfolio_tournament, regime, qualifies, BAR_MS

def feed(n=600):
    return {"BTCUSDT":{i*BAR_MS:100.0 for i in range(n)},
            "ALTUSDT":{i*BAR_MS:100.0 for i in range(n)},
            "ZZZUSDT":{i*BAR_MS:100.0 for i in range(n)}}

def always(p,b,i):
    return {"test":1}

class RegimePortfolioTests(unittest.TestCase):
    def test_flat_costs_reject_all(self):
        data=feed()
        result=portfolio_tournament(data, always, ["test"], [1,4])
        self.assertEqual(result["candidateCount"],6)
        self.assertFalse(result["selectedPolicies"])
        self.assertIsNone(result["finalHoldoutStress"])
        self.assertFalse(result["walletModified"])
        self.assertFalse(result["automaticOrder"])

    def test_single_position_next_close_and_boundary(self):
        data=feed()
        for i in range(600):
            data["ALTUSDT"][i*BAR_MS]=100+i
            data["ZZZUSDT"][i*BAR_MS]=100+i
        prepared=prepare(data,always)
        r=replay(prepared,36,40,{"RANGE":("test",2)},.60)
        self.assertEqual(r["trades"],1)
        expected=650+130*(2/137-.006)
        self.assertAlmostEqual(r["endingResearchTry"],expected,places=5)
        self.assertEqual(replay(prepared,36,39,{"RANGE":("test",2)})["trades"],0)

    def test_regime_uses_past_only(self):
        self.assertEqual(regime([100]*24+[102,1],24),"UP")
        self.assertEqual(regime([100]*24+[98,1000],24),"DOWN")
        self.assertEqual(regime([100]*24+[100,1000],24),"RANGE")

    def test_holdout_does_not_change_selection(self):
        data=feed()
        a=portfolio_tournament(data,always,["test"],[1])
        for i in range(450,600):
            data["ALTUSDT"][i*BAR_MS]=100+i
        b=portfolio_tournament(data,always,["test"],[1])
        self.assertEqual(a["selectedPolicies"],b["selectedPolicies"])
        self.assertEqual(a["comparisons"],b["comparisons"])

    def test_drawdown_and_cost(self):
        data=feed()
        r=replay(prepare(data,always),36,60,{"RANGE":("test",2)})
        self.assertLess(r["netReturnPct"],0)
        self.assertGreater(r["maxMarkedDrawdownPct"],0)
        self.assertFalse(qualifies(r))
