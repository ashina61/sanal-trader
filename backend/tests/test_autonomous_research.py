import unittest
from backend.autonomous_research import tournament, metrics

class ResearchTest(unittest.TestCase):
    def test_flat_market_has_no_winner(self):
        rows = {i*900000:100.0 for i in range(600)}
        report = tournament({"BTCUSDT":rows,"ETHUSDT":rows})
        self.assertIsNone(report["selected"])
        self.assertFalse(report["walletModified"])

    def test_gaps_rejected(self):
        rows = {i*900000:100.0 for i in range(600) if i!=300}
        with self.assertRaises(ValueError):
            tournament({"BTCUSDT":rows,"ETHUSDT":rows})

    def test_net_metrics(self):
        self.assertEqual(metrics([2,-1])["profitFactor"],2)
        self.assertEqual(metrics([2,-1])["meanNetPct"],.5)
