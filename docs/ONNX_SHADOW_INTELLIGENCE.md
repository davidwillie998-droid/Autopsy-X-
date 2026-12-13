# AUTOPSY X ONNX Shadow Intelligence

## Status

The MQL5 inference adapter is implemented as a shadow-only component. No trained model binary is committed yet. The EA option remains disabled by default. Do not enable it until a reviewed ONNX artifact has been trained against the exact serving schema below and installed in the terminal's MQL5\\Files directory.

## Model interface

- One input tensor: float32, shape `[1, 12]`.
- One output tensor: float32, shape `[1, 2]`.
- Output values must each be finite and within [0, 1].
- The two output positions are fixed by schema `AX-OHLC3-DUALDIR2-v3`:
  1. upward-direction model output for the 10-bar horizon
  2. upward-direction model output for the 20-bar horizon

These are model outputs, not trade permissions or calibrated probabilities until calibration evidence proves that property.

## Exact feature schema

The adapter reads four completed bars using `CopyRates(symbol, timeframe, 1, 4, rates)`. It constructs twelve float features from the three most recent completed bars, newest first. For each bar, in this order: open, high, low, close.

Each price is normalised as:

`price / previous_older_bar_close - 1`

The preceding close is the next older bar in the copied series. The fourth copied bar supplies the denominator for the oldest of the three feature bars. The current forming bar is never used.

Python training and offline replay must reproduce this ordering, bar selection, normalisation and float32 conversion exactly. Any schema change requires a new schema version and retraining.

## Runtime behavior

- The model is loaded from the configured file in `MQL5\\Files` using `OnnxCreate`. The default file name is `AutopsyX_Directional_v3.onnx`.
- Input/output counts, tensor kinds and float32 types are checked.
- Tensor shapes are explicitly set.
- Inference uses `ONNX_NO_CONVERSION`, `matrixf` and `vectorf`.
- Successful predictions are cached by symbol, timeframe and closed-bar timestamp.
- Failed data reads, inference failures, invalid values and stale bars produce no prediction.
- The model has no order, position, stop, lot-sizing, campaign-exit or risk-coordinator calls.
- The adapter does not feed the primary scorer. It is observational until a separately reviewed promotion.

## Installing the approved artifact

After training and validation, copy the approved binary to:

`MQL5/Files/AutopsyX_Directional_v3.onnx`

The EA input `InpOnnxModelFile` selects the file name. The file loader validates the model's input/output counts, tensor ranks, data types and shapes before enabling inference. A missing or incompatible file leaves ONNX unavailable and does not prevent the core EA from initializing. Record the model SHA-256, training data window, feature-schema version, training code revision, validation report and calibration report in the model registry.

The binary is deliberately absent from this repository. A placeholder or random model would create false confidence and cannot validate inference behavior.

## Promotion gates

1. Verify the exported graph's operators against the target MT5 terminal's ONNX runtime.
2. Load the actual artifact in MetaEditor/MT5 and verify metadata and tensor shapes.
3. Reproduce Python predictions with MQL5 features on identical historical timestamps.
4. Run chronological walk-forward and untouched out-of-sample tests with spread, commission, swap and slippage.
5. Record calibration, inference latency, missing-data rate and out-of-distribution behavior.
6. Compare the baseline EA against ONNX shadow output using ablation. Do not grant score or execution authority without evidence of stable incremental value.

ONNX failure means no ONNX evidence. It must never bypass existing execution eligibility, protective stops, adaptive monetary sizing, account-wide reservations, campaign lifecycle or recovery locks.


## Python training/serving feature parity

The reference implementation is `python/autopsy_research/onnx_features.py`. It accepts exactly four CLOSED bars ordered newest first and returns a float32 tensor of shape `[1,12]`. Unit tests in `python/tests/test_onnx_features.py` lock the feature order, normalisation, shape and invalid-data behavior.

This is a reference contract, not yet proof of terminal parity. Before approving a model, export identical timestamped OHLC fixtures from MT5 and Python and compare all twelve float32 features exactly (or within a documented float32 tolerance). The model training pipeline must import this function rather than duplicate feature calculations.


## Training target definition

The first research target set uses both 10-bar and 20-bar forward horizons. The
Python reference is `python/autopsy_research/onnx_labels.py`; the default
horizons and schema version are explicit in that module.

For each origin bar t and horizon h, the directional outcome is calculated
from the close at t+h relative to the close at t. The neutral band is the
larger of (a) a configurable ATR-scaled minimum move at t and (b) the
round-trip transaction cost estimate at t. A move above the band is labelled
up (1); a move below the negative band is labelled down (0). A move inside
the band is masked from directional loss rather than being incorrectly
treated as a down move. Rows without a complete future horizon are also
masked.

The label builder accepts chronological closes, ATR and round-trip cost
estimates. Feature rows must remain strictly causal and must not include
future bars. Training and validation splits must be chronological, with
purging/embargo of at least the longest label horizon at split boundaries.
Fit normalisers and any calibration only on the training fold. Do not treat
overlapping 10/20-bar labels as independent observations when estimating
uncertainty.

The 0.25 ATR default is a configurable research starting point, not a
universal market threshold. It must be selected inside training folds and
reported per symbol/timeframe. Costs must reflect the relevant broker,
instrument, spread, commission and expected slippage. The target generator
does not create a profitability claim or authorize execution.

The MQL5 serving adapter exposes only the two supervised direction outputs
under the two-output `AX-OHLC3-DUALDIR2-v3` contract. Trend, continuation,
reversal and execution-difficulty outputs are deliberately excluded until
independent, leakage-safe target definitions and validation tests exist. This is an
interface alignment only, not a trained model or native-terminal validation.
No ONNX model should be promoted until an artifact is trained against this
exact output order, loaded in MetaTrader 5, and validated against identical
Python/MT5 fixtures and chronological out-of-sample evidence.


## Reproducible training and export

The first trainer is `python/autopsy_research/onnx_train.py`. It consumes one
symbol/timeframe CSV, sorted oldest first, with these columns:

`timestamp,open,high,low,close,atr,round_trip_cost`

Run it from the repository root after installing NumPy and ONNX:

```bash
python -m pip install numpy onnx
PYTHONPATH=python python -m autopsy_research.onnx_train \
  data/your_symbol_timeframe.csv \
  --output artifacts/autopsy_x_shadow.onnx
```

The trainer builds features through the shared `onnx_features.build_features`
function and targets through `onnx_labels.build_direction_targets`. It fits
two independent logistic heads, one per horizon, using only chronological
training rows. It excludes a 20-bar embargo before validation, fits feature
normalisation on training rows only, and requires both classes in train and
validation for each horizon. The exporter folds the training normalisation
into the ONNX weights and writes a single `Gemm -> Sigmoid` graph with input
`[1,12]` and output `[1,2]`.

The validation report includes row count, threshold accuracy, Brier score,
log loss and positive rate. These metrics are diagnostics, not evidence of
trading profitability. The sigmoid scores are explicitly uncalibrated. The
input CSV hash and chronological split timestamps are embedded as ONNX
metadata. Run separate experiments per symbol/timeframe; do not concatenate
different instruments or timeframes into one unsegmented CSV.

This trainer is a reproducible baseline, not a production model-selection
system. It does not perform hyperparameter search, probability calibration,
cross-symbol generalisation, or broker execution simulation. Keep the EA
shadow option disabled until a real dataset has been trained, the exported
graph has passed ONNX checker and MT5 runtime loading, and matching MT5/Python
feature fixtures and untouched chronological evaluation have been reviewed.
