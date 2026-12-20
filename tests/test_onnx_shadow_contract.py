"""Source contracts for the AUTOPSY X ONNX shadow adapter."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
EA = ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"
ENGINE = ROOT / "MQL5/Include/AutopsyX/OnnxIntelligenceEngine.mqh"
DOC = ROOT / "docs/ONNX_SHADOW_INTELLIGENCE.md"


class OnnxShadowContracts(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.ea = EA.read_text(encoding="utf-8-sig")
        cls.engine = ENGINE.read_text(encoding="utf-8-sig")
        cls.doc = DOC.read_text(encoding="utf-8-sig")

    def test_ea_option_is_disabled_and_validated_file_loader_is_configured(self):
        self.assertIn("InpEnableOnnxShadowInference = false", self.ea)
        self.assertIn("InpOnnxModelFile = \"AutopsyX_Directional_v3.onnx\"", self.ea)
        self.assertIn("InitFromFile(InpOnnxModelFile,AX_ONNX_MODEL_VERSION)", self.ea)
        self.assertIn("OnnxCreate(fileName,ONNX_DEFAULT)", self.engine)
        self.assertIn("bool IsReady(void) const", self.engine)
        self.assertNotIn("#ifdef AX_ONNX_EMBEDDED_MODEL", self.ea)

    def test_model_shape_and_types_are_explicit(self):
        self.assertIn("OnnxGetInputCount(m_handle)!=1", self.engine)
        self.assertIn("OnnxGetOutputCount(m_handle)!=1", self.engine)
        self.assertIn("ONNX_DATA_TYPE_FLOAT", self.engine)
        self.assertIn("const ulong inputShape[]={1,AX_ONNX_INPUT_FEATURES}", self.engine)
        self.assertIn("const ulong outputShape[]={1,AX_ONNX_OUTPUTS}", self.engine)
        self.assertIn("#define AX_ONNX_OUTPUTS 2", self.engine)
        self.assertIn("#define AX_ONNX_MODEL_VERSION \"AX-OHLC3-DUALDIR2-v3\"", self.engine)
        self.assertIn("directionUp10Probability=output[0]", self.engine)
        self.assertIn("directionUp20Probability=output[1]", self.engine)
        self.assertIn("ONNX_NO_CONVERSION", self.engine)

    def test_closed_bar_features_are_symbol_and_timeframe_owned(self):
        self.assertIn("CopyRates(symbol,timeframe,1,4,rates)", self.engine)
        self.assertIn("rates[0].time", self.engine)
        self.assertIn("FindCache(const string symbol,const ENUM_TIMEFRAMES timeframe)", self.engine)
        self.assertIn("m_cache[cacheIndex].barTime==latestClosedBar", self.engine)

    def test_invalid_predictions_fail_closed(self):
        self.assertIn("ONNX_RUN_FAILED", self.engine)
        self.assertIn("ONNX_OUTPUT_INVALID", self.engine)
        self.assertIn("value<0.0 || value>1.0", self.engine)
        self.assertIn("return(false)", self.engine)

    def test_shadow_adapter_has_no_trade_authority(self):
        for forbidden in ("CTrade", "OrderSend(", "PositionClose(", "Buy(", "Sell("):
            self.assertNotIn(forbidden, self.engine)
        self.assertIn("observational", self.doc.lower())
        self.assertIn("does not feed the primary scorer", self.doc.lower())

    def test_schema_and_promotion_gates_are_documented(self):
        self.assertIn("price / previous_older_bar_close - 1", self.doc)
        self.assertIn("upward-direction model output for the 10-bar horizon", self.doc)
        self.assertIn("upward-direction model output for the 20-bar horizon", self.doc)
        self.assertIn("walk-forward", self.doc)
        self.assertIn("untouched out-of-sample", self.doc)
        self.assertIn("model SHA-256", self.doc)


if __name__ == "__main__":
    unittest.main()
