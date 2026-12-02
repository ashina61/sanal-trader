import unittest
from backend.autonomous_research import tournament, metrics, period_metrics, research_passed, DAY_MS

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

    def test_no_final_results_for_unselected_strategies(self):
        rows = {i*900000:100.0 for i in range(600)}
        report = tournament({"BTCUSDT": rows, "ETHUSDT": rows})
        self.assertEqual(len(report["comparisons"]), 120)
        self.assertEqual(report["candidateCount"], 120)
        self.assertEqual(len({(r["lane"], r["horizonBars"]) for r in report["comparisons"]}), 120)
        self.assertTrue(all("finalHoldout" not in row for row in report["comparisons"]))
        self.assertFalse(report["automaticOrder"])
        self.assertFalse(report["walletModified"])

    def test_clustered_positive_samples_do_not_pass(self):
        report = period_metrics([(DAY_MS, 2)] * 50 + [(DAY_MS, -1)] * 10)
        self.assertEqual(report["activeUtcDays"], 1)
        self.assertFalse(research_passed(report))

    def test_distributed_positive_sample_can_pass(self):
        observations = [(day * DAY_MS, score) for day in range(5)
                        for score in [2] * 8 + [-1] * 4]
        self.assertTrue(research_passed(period_metrics(observations)))
