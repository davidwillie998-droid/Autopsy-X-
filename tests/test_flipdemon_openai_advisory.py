"""Source contracts for the AUTOPSY X OpenAI advisory integration."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8")
ADAPTER = (ROOT / "MQL5/Include/AutopsyX/OpenAIIntelligenceBridge.mqh").read_text(encoding="utf-8")
SERVER = (ROOT / "server/server.js").read_text(encoding="utf-8")
ENV = (ROOT / "server/.env.example").read_text(encoding="utf-8")
SERVER_TEST = (ROOT / "server/test/openai-advisory.test.js").read_text(encoding="utf-8")


def extract_function_body(source: str, signature: str) -> str:
    start = source.index(signature)
    opening = source.index("{", start)
    depth = 0
    quote = None
    escaped = False
    line_comment = False
    block_comment = False
    index = opening
    while index < len(source):
        char = source[index]
        following = source[index + 1] if index + 1 < len(source) else ""
        if line_comment:
            if char == "\n":
                line_comment = False
        elif block_comment:
            if char == "*" and following == "/":
                block_comment = False
                index += 1
        elif quote:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == quote:
                quote = None
        elif char == "/" and following == "/":
            line_comment = True
            index += 1
        elif char == "/" and following == "*":
            block_comment = True
            index += 1
        elif char in ('"', "'"):
            quote = char
        elif char == "{":
            depth += 1
        elif char == "}":
            depth -= 1
            if depth == 0:
                return source[start:index + 1]
        index += 1
    raise AssertionError("Unterminated function: " + signature)



def function_body(source, signature):
    """Return one C-like function, using balanced braces rather than the next function name."""
    start = source.find(signature)
    if start < 0:
        raise AssertionError(f"Missing function: {signature}")
    opening = source.find("{", start)
    if opening < 0:
        raise AssertionError(f"Missing function body: {signature}")
    depth = 0
    quoted = None
    escaped = False
    line_comment = False
    block_comment = False
    i = opening
    while i < len(source):
        ch = source[i]
        nxt = source[i + 1] if i + 1 < len(source) else ""
        if line_comment:
            if ch == "\\n":
                line_comment = False
        elif block_comment:
            if ch == "*" and nxt == "/":
                block_comment = False
                i += 1
        elif quoted:
            if escaped:
                escaped = False
            elif ch == "\\\\":
                escaped = True
            elif ch == quoted:
                quoted = None
        elif ch == "/" and nxt == "/":
            line_comment = True
            i += 1
        elif ch == "/" and nxt == "*":
            block_comment = True
            i += 1
        elif ch in ('"', "'"):
            quoted = ch
        elif ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                return source[start:i + 1]
        i += 1
    raise AssertionError(f"Unclosed function body: {signature}")


class OpenAIAdvisoryContractTests(unittest.TestCase):
    def test_openai_is_opt_in_and_uses_server_bridge_credentials(self):
        self.assertIn("input bool InpEnableOpenAIAdvisory = false", EA)
        self.assertIn("InpOpenAIBridgeUrl", EA)
        self.assertIn("InpOpenAIBridgeKey", EA)
        self.assertIn("OpenAI API key stays server-side", EA)
        self.assertIn("OPENAI_API_KEY=", ENV)
        self.assertIn("OPENAI_MODEL=", ENV)
        self.assertIn("OPENAI_JOB_JOURNAL_PATH=", ENV)
        self.assertIn("OPENAI_JOB_JOURNAL_PERSISTENCE_ACK=", ENV)
        self.assertIn("durable advisory journal restores completed results", SERVER_TEST)
        self.assertIn("Bridge restarted while this request was processing", SERVER_TEST)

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
        tick = extract_function_body(EA, "void OnTick(void)")
        self.assertNotIn("AxProcessOpenAIAdvisory", tick)
        self.assertNotIn("WebRequest(", tick)
        transaction = extract_function_body(EA, "void OnTradeTransaction(")
        self.assertNotIn("AxProcessOpenAIAdvisory", transaction)
        self.assertNotIn("WebRequest(", transaction)

    def test_advisory_runs_after_timer_side_broker_reconciliation(self):
        timer = extract_function_body(EA, "void OnTimer(void)")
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
        self.assertIn("OPENAI_ACTIVE_MAX = 4", SERVER)
        self.assertIn("dispatchOpenAiJobs();", SERVER)
        self.assertIn("OpenAI advisory queue is full", SERVER)
        self.assertIn("job.status === 'completed' || job.status === 'failed'", SERVER)
        self.assertIn("job.status === 'queued'", SERVER)
        self.assertIn("initializeOpenAiJobJournal", SERVER)
        self.assertIn("validateStoredOpenAiJobs", SERVER)
        self.assertIn("openAiJobWriteQueue.catch(() => {}).then", SERVER)
        self.assertIn("job.assessment.expiryAtMs <= now", SERVER)
        self.assertIn("OPENAI_JOB_JOURNAL_PERSISTENCE_ACK", SERVER)
        self.assertIn("OpenAI advisory persistence is unavailable", SERVER)
        self.assertIn("Bridge restarted while this request was processing", SERVER)
        self.assertIn("now - job.publishedAtMs > OPENAI_JOB_TTL_MS", SERVER)
        self.assertIn("Queued snapshot expired before restart recovery", SERVER)
        self.assertIn("await persistOpenAiJobJournal()", SERVER)
        self.assertIn("if (openAiJobJournalReady) dispatchOpenAiJobs()", SERVER)

    def test_gpt_output_never_enters_execution_authorization(self):
        entry = extract_function_body(EA, "bool AxAttemptEntry(")
        self.assertNotIn("g_openAiBridge", entry)
        self.assertNotIn("OpenAI", entry)
        self.assertIn("AX_EXEC_ANALYSIS_ONLY", EA)


if __name__ == "__main__":
    unittest.main(verbosity=2)
