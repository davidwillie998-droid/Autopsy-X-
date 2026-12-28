# AUTOPSY X strategy arbitration contract

## Scope

`StrategyArbitration.mqh` is a regime-aware evidence resolver for six strategy families: momentum, mean reversion, trend following, pairs trading, breakout, and grid/martingale progression. It does not replace the existing `CSignalScorer`, `CRegimeEngine`, `CRiskEngine`, `Hybrid Lot Size Intelligence`, or the execution router.

The resolver accepts already-qualified evidence records. It does not calculate indicators, create pair residuals, detect breakouts, set lots, modify campaigns, or submit orders. It is not yet included in the live EA entry path.

## Strategy roles

| Strategy | Eligible regime | Role in arbitration |
|---|---|---|
| Momentum | Trend, strong trend, breakout | Directional evidence |
| Trend following | Trend, strong trend, breakout | Directional evidence |
| Breakout | Breakout, strong trend | Directional evidence |
| Mean reversion | Range, mean reversion | Contrarian residual evidence |
| Pairs trading | Range, mean reversion | Relative-value residual evidence |
| Grid/martingale | Separate progression gate | Never votes on direction |

Grid/martingale is deliberately excluded from directional voting. Its proposal must be explicitly qualified, non-directional, and fresh; its permission must still come from the separate campaign progression, account-wide exposure, margin and solvency checks, and the existing execution confirmation gate. A grid or martingale state must never manufacture a buy/sell thesis.

## Evidence contract

Each directional strategy supplies:

- a known strategy identifier and BUY/SELL direction;
- an explicit qualified flag;
- finite confidence in [0, 100];
- a finite normalized edge quality in [0, 1], mapped by each producer from its own cost-adjusted edge;
- the timestamp of the completed source bar;
- the source timeframe interval in seconds;
- a diagnostic reason.

The arbiter rejects unqualified, invalid, future-dated, stale, or regime-incompatible evidence. Since MQL5 bar timestamps normally refer to bar-open times, the maximum evidence age is one full source interval plus a bounded delivery tolerance. This avoids falsely rejecting H1/H4 observations after a fixed 180-second threshold.

Accepted evidence is weighted by confidence and normalized edge quality. Raw z-scores, points, returns, and spread units are never compared directly across strategy families. The resolver returns a direction only when the dominant side satisfies both the configured agreement fraction and directional margin. Otherwise it returns unresolved. The output is a signal decision only, never trade permission.

## Required next integration work

1. Build and test independent evidence producers for momentum, trend, breakout, mean reversion, and cointegrated pairs.
2. Connect the current `CSignalScorer` as one evidence producer without duplicating its score calculation.
3. Build a separate progression proposal from the existing campaign state and Hybrid Lot Size Intelligence. The proposal must be approved by the existing account survival and broker constraints before any order.
4. Feed the arbiter output into the single existing entry funnel, preserving emergency controls, risk permission, preflight checks, durable intent, asynchronous submission, and transaction reconciliation.
5. Add deterministic MQL5/Python parity tests, out-of-sample walk-forward validation, multi-symbol conflict tests, restart/recovery tests, and broker demo tests.

## Non-claims

The presence of six strategy identifiers does not mean six complete strategy producers exist. In the current audited tree, momentum and trend/regime evidence are present in the live pipeline; breakout classification exists in the live regime engine; the OU estimator and mean-reversion qualification are research components; a production cointegration/pairs producer is not yet verified; grid/martingale progression must be treated as campaign management, not a standalone signal. Native MetaEditor compilation and broker validation remain outstanding.
