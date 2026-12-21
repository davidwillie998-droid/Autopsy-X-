"""Point-in-time contract tests for macro swing holding evidence."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]
HEADER = ROOT / "MQL5/Include/AutopsyX/MacroSwingHoldingIntelligence.mqh"
ADAPTER = ROOT / "MQL5/Include/AutopsyX/MacroSwingBridgeAdapter.mqh"
REGISTRY = ROOT / "MQL5/Include/AutopsyX/MultiSymbolMacroHoldingRegistry.mqh"
TREND = ROOT / "MQL5/Include/AutopsyX/MultiSymbolTrendContext.mqh"
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"


class MacroSwingHoldingContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = HEADER.read_text(encoding="utf-8-sig")
        cls.adapter = ADAPTER.read_text(encoding="utf-8-sig")
        cls.registry = REGISTRY.read_text(encoding="utf-8-sig")
        cls.trend = TREND.read_text(encoding="utf-8-sig")
        cls.ea = EA.read_text(encoding="utf-8-sig")

    def test_header_guard_and_observational_scope(self):
        self.assertIn("#ifndef AX_MACROSWINGHOLDINGINTELLIGENCE_MQH", self.source)
        self.assertIn("#endif // AX_MACROSWINGHOLDINGINTELLIGENCE_MQH", self.source)
        self.assertIn("Corroborative only", self.source)
        self.assertIsNone(re.search(r"\b(OrderSend|PositionOpen|CTrade)\b", self.source))

    def test_all_evidence_carries_point_in_time_provenance(self):
        for field in ("observationTime", "publicationTime", "receivedTime",
                      "periodEndTime", "sampleCount", "confidence"):
            self.assertIn(field, self.source)

    def test_future_publication_and_receipt_are_rejected(self):
        self.assertIn("item.publicationTime>asOf", self.source)
        self.assertIn("item.receivedTime>asOf", self.source)
        self.assertIn("item.receivedTime<item.publicationTime", self.source)

    def test_stale_records_are_rejected(self):
        self.assertIn("(long)(asOf-item.publicationTime)>m_maxAgeSeconds", self.source)

    def test_quarterly_shift_and_seasonality_require_completed_history(self):
        self.assertIn("AX_MACRO_SWING_QUARTERLY_SHIFT", self.source)
        self.assertIn("const SAxMacroSwingObservation &quarterly", self.source)
        self.assertIn("SAxMacroSwingObservation items[4]", self.source)
        self.assertIn("bool requiresCompletedHistory=(i>=2)", self.source)
        self.assertIn("item.periodEndTime>asOf", self.source)
        self.assertIn("item.sampleCount<m_minCompletedHistorySamples", self.source)

    def test_unavailable_evidence_is_neutral_and_non_authoritative(self):
        self.assertIn("AX_MACRO_SWING_DIR_NEUTRAL", self.source)
        self.assertIn("MACRO_EVIDENCE_UNAVAILABLE_OR_STALE", self.source)
        self.assertIn("macroAligned", self.source)
        self.assertIn("macroOpposed", self.source)

    def test_bridge_adapter_uses_authenticated_https_or_loopback_http_and_expected_symbol_route(self):
        self.assertIn('IsAllowedTransportUrl(baseUrl)', self.adapter)
        self.assertIn('http://127.0.0.1', self.adapter)
        self.assertIn('StringFind(url,prefix)!=0', self.adapter)
        self.assertIn('StringSubstr(url,prefixLength,1)==":"', self.adapter)
        self.assertIn('"/macro/"+symbol', self.adapter)
        self.assertIn('"x-bridge-key: "+m_bridgeKey', self.adapter)
        self.assertIn('WebRequest("GET"', self.adapter)
        self.assertIn("MACRO_BRIDGE_SYMBOL_OR_RECEIPT_INVALID", self.adapter)

    def test_bridge_adapter_validates_all_four_categories_and_point_in_time_fields(self):
        for category in ("interest_differential", "commercial_cot",
                         "quarterly_shift", "seasonality"):
            self.assertIn(category, self.adapter)
        for field in ("observationAtMs", "publicationAtMs", "receivedAtMs",
                      "periodEndAtMs", "sampleCount"):
            self.assertIn(field, self.adapter)
        self.assertIn("publicationMs>receivedMs", self.adapter)
        self.assertIn("periodEndMs>observationMs", self.adapter)
        self.assertIn("recordReceivedMs", self.adapter)

    def test_portfolio_macro_registry_is_symbol_isolated_and_refreshes_outside_tick(self):
        self.assertIn("#ifndef AX_MULTISYMBOL_MACRO_HOLDING_REGISTRY_MQH", self.registry)
        self.assertIn("CMacroSwingBridgeAdapter m_adapters[]", self.registry)
        self.assertIn("m_adapters[i].Refresh(m_symbols[i],now)", self.registry)
        self.assertIn("m_adapters[index].Evaluate(swingDirection,asOf,assessment)", self.registry)
        self.assertIn("g_multiSymbolMacroHolding.Configure(portfolioSymbols", self.ea)
        self.assertIn("g_multiSymbolMacroHolding.RefreshDue(TimeCurrent(),InpMacroRefreshSeconds)", self.ea)
        self.assertNotIn("_Symbol", self.registry)

    def test_macro_assessment_is_symbol_keyed_and_never_overrules_structure(self):
        self.assertIn("AxUpdateMacroHoldingAssessment(const string symbol,const ENUM_AX_DIR heldDirection)", self.ea)
        self.assertIn("g_multiSymbolMacroHolding.Evaluate(symbol,direction,TimeCurrent(),assessment)", self.ea)
        self.assertIn("AxUpdateMacroHoldingAssessment(live.symbol,live.direction);", self.ea)
        self.assertIn("void OnTimer(void)", self.ea)
        holding = self.ea[self.ea.index("bool AxHoldingThesisInvalidated("):
                          self.ea.index("\n// Margin utilisation", self.ea.index("bool AxHoldingThesisInvalidated("))]
        self.assertIn("AxUpdateMacroHoldingAssessment(_Symbol,heldDirection);", holding)
        self.assertIn("alignedStructureCount<2 && opposingStructureCount<2", holding)
        self.assertIn("return(opposingStructureCount==3);", holding)
        self.assertIn("SnapshotValid()", holding)
        self.assertIn("availableStructureCount<2", holding)
        self.assertIn("AxMacroConfirmsStructuralReversal(g_macroHoldingAssessment", holding)
        self.assertNotIn("assessment.macroOpposed", holding)
        self.assertNotIn("assessment.macroAligned", holding)
        self.assertIn("AxMacroConfirmedStructureExit(live.direction)", self.ea)
        self.assertIn("AxMacroConfirmedStructureExit(g_posState.dir)", self.ea)
        self.assertIn("g_macroHoldingAssessment.dataQualified=false", self.ea)
        self.assertIn("g_macroHoldingAssessment.reason=\"MACRO_EVIDENCE_UNAVAILABLE_OR_STALE\"", self.ea)

    def test_macro_exit_requires_multiple_independent_sources_and_structures(self):
        self.assertIn("opposingStructureCount<2", self.source)
        self.assertIn("assessment.opposingCount<2", self.source)
        self.assertIn("assessment.opposingScore>=1.0", self.source)
        self.assertIn("assessment.opposingScore>assessment.supportingScore*1.5", self.source)
        self.assertIn("AX_EXIT_MACRO_STRUCTURE_REVERSAL", self.ea)

    def test_neutral_or_missing_timeframes_never_count_as_opposition(self):
        self.assertIn("w1Snapshot.bias==AX_W1_BEARISH", self.trend)
        self.assertIn("d1Snapshot.bias==AX_D1_BEARISH", self.trend)
        self.assertIn("h4Bias==AX_DIR_SELL", self.trend)
        self.assertIn("w1Snapshot.bias==AX_W1_BULLISH", self.trend)
        self.assertIn("d1Snapshot.bias==AX_D1_BULLISH", self.trend)
        self.assertIn("h4Bias==AX_DIR_BUY", self.trend)
        self.assertIn("availableStructureCount<2", self.ea)


if __name__ == "__main__":
    unittest.main(verbosity=2)
