# Day 27: Almgren-Chriss Optimal Execution Planner

## Implementation boundary

This change adds a discrete Almgren-Chriss schedule calculator to the EA include graph. It is analytics only. The main EA does not instantiate or call it. It cannot submit, split, delay, resize, cancel, or close an order; it cannot modify campaign state, stops, exits, risk limits, or execution permissions.

No new fixed risk percentage, position-count restriction, or execution deadline is introduced. No live coefficients are assumed.

## Model

For total quantity X, N intervals, horizon T and dt=T/N, the planner minimises:

eta * SUM((x[i]-x[i-1])^2 / dt) + lambda * sigma^2 * dt * SUM(x[i]^2), for i=0..N-1.

Constraints: x[0]=X, x[N]=0, and remaining inventory must be non-increasing.

- eta is the temporary-impact coefficient.
- sigma is volatility per square-root time unit.
- lambda is the non-negative inventory-risk aversion coefficient.
- T and the volatility time unit must be consistent.
- kappa=sqrt(lambda*sigma^2/eta).

The implementation solves the positive-definite tridiagonal first-order system with the Thomas algorithm. It stores remaining inventory at each boundary, child quantity and trading rate per interval, temporary-impact cost, inventory-risk cost, and their sum.

Permanent linear impact is omitted because, for fixed total quantity under a linear permanent-impact assumption, aggregate permanent impact does not change with the timing schedule. Nonlinear impact, stochastic liquidity, spread, commissions, fees, constraints and stochastic volatility are outside this first version.

## Validation

tests/test_optimal_execution.py uses an independent NumPy reference solver and checks:
- exact initial and terminal inventory boundaries;
- quantity conservation and monotonic remaining inventory;
- uniform execution when risk aversion is zero;
- faster early execution as risk aversion rises;
- slower early execution as temporary impact rises;
- single-interval boundary handling and cost decomposition;
- source isolation from order submission, position closing and lot sizing.

These tests do not compile MQL5. Native MetaEditor compilation and direct MQL5-versus-Python numerical comparison remain required.

## AUTOPSY X calibration requirements

Do not use theoretical coefficients as broker facts. Calibration requires timestamped order decisions, requested quantity, actual fills, bid/ask, volatility, commissions, rejected/unfilled requests and consistent post-decision markouts. Spot FX broker quotes do not expose the consolidated global order book. Deriv synthetic instruments require instrument-specific empirical calibration and must not be treated as exchange order books.

Before any execution-path use:
1. Native MetaEditor compile with zero errors and warnings.
2. Compare MQL5 schedule and costs against the Python reference over a parameter grid.
3. Calibrate impact and volatility by symbol, session and execution mode.
4. Include spread, commission, rejected orders, partial fills and latency in a later empirical cost model.
5. Replay chronologically out of sample.
6. Obtain separate approval before connecting the planner to order routing.

## Instrument-specific research

- XAUUSD: test session changes, news shocks, spread widening and rollover.
- GBPJPY: separate Asian, London and New York liquidity conditions.
- USDCHF and AUDNZD: test quieter periods and broker-specific spread behaviour.
- XAGUSD: calibrate independently from gold.
- Deriv synthetic indices: use their own observed tick and fill process; do not import FX coefficients.

## References

- Almgren, R. and Chriss, N. (2001), Optimal Execution of Portfolio Transactions, Journal of Risk, 3(2), 5-39.
- Almgren, R. (2003), Optimal Execution with Nonlinear Impact Functions and Trading-Enhanced Risk, Applied Mathematical Finance, 10(1), 1-18.
- Obizhaeva, A. and Wang, J. (2013), Optimal Trading Strategy and Supply/Demand Dynamics, Journal of Financial Markets, 16(1), 1-32.
- Kyle, A. S. (1985), Continuous Auctions and Insider Trading, Econometrica, 53(6), 1315-1335.
