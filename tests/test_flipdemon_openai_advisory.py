"""Source contracts for the AUTOPSY X OpenAI advisory integration."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
ADAPTER = (ROOT / "MQL5/Include/AutopsyX/OpenAIIntelligenceBridge.mqh").read_text(encoding="utf-8")
SERVER = (ROOT / "server/server.js").read_text(encoding="utf-8")
ENV = (ROOT / "server/.env.example").read_text(encoding="utf-8")


class OpenAIAdvisoryContractTests(unittest.TestCase):
    def test_openai_is_opt_in_and_uses_server_bridge_credentials(self):
        self.assertIn("input bool InpEnableOpenAIAdvisory = false", EA)
        self.assertIn("InpOpenAIBridgeUrl", EA)
        self.assertIn("InpOpenAIBridgeKey", EA)
        self.assertIn("OpenAI API key stays server-side", EA)
        self.assertIn("OPENAI_API_KEY=", ENV)
        self.assertIn("OPENAI_MODEL=", ENV)

    def test_adapter_is_advisory_only_and_has_no_trade_authority(self):
        self.assertIn("ADVISORY_ONLY", ADAPTER)
        self.assertNotIn("OrderSend(", ADAPTER)
        self.assertNotIn("CTrade", ADAPTER)
        self.assertNotIn("PositionClose(", ADAPTER)
        self.assertIn("expiryAtMs<=(long)now*1000", ADAPTER)
        self.assertIn("(long)TimeGMT()*1000", ADAPTER)
        self.assertIn("closedBarUtc=closedBar-(TimeCurrent()-TimeGMT())", EA)
        self.assertIn("requestId!=m_pendingRequestId", ADAPTER)
        self.assertIn("barTimeMs!=(long)m_pendingBarTime*1000", ADAPTER)
        self.assertIn("ArraySize(closedBars)<8", ADAPTER)
        self.assertIn("recentBars", ADAPTER)
        self.assertIn("CopyRates(snapshot.symbol,PERIOD_M15,1,12,aiClosedBars)", EA)

    def test_network_calls_are_confined_to_the_advisory_adapter(self):
        self.assertIn('WebRequest("POST",m_baseUrl+"/ai/submit"', ADAPTER)
        self.assertIn('WebRequest("GET",url', ADAPTER)
        tick = EA[EA.index("void OnTick(void)"):EA.index("void OnTimer(void)")]
        self.assertNotIn("AxProcessOpenAIAdvisory", tick)
        self.assertNotIn("WebRequest(", tick)
        transaction_start = EA.find("void OnTradeTransaction(")
        self.assertGreaterEqual(transaction_start, 0)
        transaction = EA[transaction_start:transaction_start + 18000]
        self.assertNotIn("AxProcessOpenAIAdvisory", transaction)
        self.assertNotIn("WebRequest(", transaction)

    def test_advisory_runs_after_timer_side_broker_reconciliation(self):
        timer = EA[EA.index("void OnTimer(void)"):EA.index("void OnTradeTransaction")]
        self.assertIn("AxProcessOpenAIAdvisory();", timer)
        self.assertIn("g_dashboardTelemetry.Publish(g_multiSymbolPortfolio,g_positionStateRegistry)", timer)
        self.assertLess(
            timer.index("g_dashboardTelemetry.Publish(g_multiSymbolPortfolio,g_positionStateRegistry)"),
            timer.index("AxProcessOpenAIAdvisory();"),
        )
        self.assertIn("AxProcessOpenAIAdvisory", EA[EA.index("void AxOpenAIRecordSubmitted"):])

    def test_gateway_uses_responses_api_structured_outputs_and_authenticated_queue(self):
        self.assertIn("https://api.openai.com/v1/responses", SERVER)
        self.assertIn("type: 'json_schema'", SERVER)
        self.assertIn("app.post('/ai/submit', requireBridgeKey", SERVER)
        self.assertIn("app.get('/ai/result/:requestId', requireBridgeKey", SERVER)
        self.assertIn("AbortSignal.timeout(OPENAI_REQUEST_TIMEOUT_MS)", SERVER)
        self.assertIn("authority: 'ADVISORY_ONLY'", SERVER)
        self.assertIn("validateOpenAiAssessment", SERVER)

    def test_gpt_output_never_enters_execution_authorization(self):
        entry = EA[EA.index("bool AxAttemptEntry("):EA.index("void AxProcessTick(void)")]
        self.assertNotIn("g_openAiBridge", entry)
        self.assertNotIn("OpenAI", entry)
        self.assertIn("AX_EXEC_ANALYSIS_ONLY", EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
