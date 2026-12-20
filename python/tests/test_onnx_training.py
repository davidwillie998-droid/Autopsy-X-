"""Tests for the leakage-aware dual-horizon ONNX training pipeline."""
import csv
import tempfile
import unittest
from pathlib import Path

import numpy as np

from autopsy_research.onnx_train import _fit_logistic, export_onnx, train_from_csv


class OnnxTrainingTests(unittest.TestCase):
    def test_logistic_fit_exports_raw_feature_parameters(self):
        rng = np.random.default_rng(41)
        x = rng.normal(size=(500, 12)).astype(np.float32)
        y = (x[:, 0] - 0.5 * x[:, 1] > 0.0).astype(np.float64)
        model = _fit_logistic(x, y, epochs=1200, learning_rate=0.08, l2=1e-4)
        scores = 1.0 / (1.0 + np.exp(-np.clip(x @ model.weights + model.bias, -40, 40)))
        self.assertEqual(model.weights.shape, (12,))
        self.assertGreater(float(np.mean((scores >= 0.5) == y)), 0.9)

    def test_csv_training_is_chronological_and_records_embargo(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "bars.csv"
            count = 900
            rng = np.random.default_rng(7)
            close = 100.0 + np.cumsum(rng.normal(0.0, 0.8, count))
            close = np.maximum(close, 10.0)
            with path.open("w", newline="", encoding="utf-8") as handle:
                writer = csv.writer(handle)
                writer.writerow(["timestamp", "open", "high", "low", "close", "atr", "round_trip_cost"])
                for i in range(count):
                    o = close[i] - 0.1
                    writer.writerow([f"2025-01-{i+1:04d}", o, close[i] + 0.4, close[i] - 0.4,
                                     close[i], 0.5, 0.05])
            result = train_from_csv(path, epochs=400, minimum_class_samples=5)
            self.assertEqual(len(result.models), 2)
            self.assertEqual([m["horizon_bars"] for m in result.metrics], [10, 20])
            self.assertLess(result.train_end_timestamp, result.validation_start_timestamp)
            self.assertEqual(len(result.input_sha256), 64)

            # Validate the exported graph and its CPU inference contract.
            import onnx
            import onnxruntime as ort
            model_path = export_onnx(result, Path(directory) / "model.onnx")
            graph = onnx.load(model_path)
            onnx.checker.check_model(graph)
            self.assertEqual([dim.dim_value for dim in graph.graph.input[0].type.tensor_type.shape.dim], [1, 12])
            self.assertEqual([dim.dim_value for dim in graph.graph.output[0].type.tensor_type.shape.dim], [1, 2])
            self.assertEqual([node.op_type for node in graph.graph.node], ["Gemm", "Sigmoid"])
            session = ort.InferenceSession(str(model_path), providers=["CPUExecutionProvider"])
            sample = np.zeros((1, 12), dtype=np.float32)
            actual = session.run(None, {"features": sample})[0]
            expected = np.asarray([[1.0 / (1.0 + np.exp(-model.bias)) for model in result.models]], dtype=np.float32)
            self.assertEqual(actual.shape, (1, 2))
            np.testing.assert_allclose(actual, expected, rtol=1e-6, atol=1e-6)

    def test_rejects_non_chronological_csv(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "bars.csv"
            with path.open("w", newline="", encoding="utf-8") as handle:
                writer = csv.writer(handle)
                writer.writerow(["timestamp", "open", "high", "low", "close", "atr", "round_trip_cost"])
                writer.writerow(["2025-01-02", 100, 101, 99, 100, 1, 0.1])
                writer.writerow(["2025-01-01", 100, 101, 99, 100, 1, 0.1])
            with self.assertRaises(ValueError):
                train_from_csv(path)


if __name__ == "__main__":
    unittest.main()
