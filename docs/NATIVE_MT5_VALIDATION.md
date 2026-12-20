# Native MT5 validation

Static Python and Node checks do not compile MQL5. The native build must run on Windows with the MetaTrader 5 terminal and MetaEditor installed.

## 1. Prepare the terminal

1. Open the MT5 terminal that will be used for validation.
2. Select **File -> Open Data Folder**.
3. Open the `MQL5` folder inside that data folder and copy its full path.
4. Close MetaEditor if it is already compiling another project.

Do not use the terminal installation's `Program Files\...` MQL5 directory unless the terminal is running in portable mode. The data folder opened by MT5 is the correct target.

## 2. Run the native compiler

Open PowerShell at the repository root and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\mt5_native_validation.ps1 `
  -RepositoryRoot (Get-Location).Path `
  -Mql5DataPath "C:\Users\<user>\AppData\Roaming\MetaQuotes\Terminal\<instance-id>\MQL5" `
  -MetaEditorPath "C:\Program Files\MetaTrader 5\metaeditor64.exe"
```

Replace both example paths with the paths on the Windows machine. The script copies the repository MQL5 source tree into the selected terminal data folder, compiles the main FlipDemon EA and every MQL5 test script in `Scripts\AutopsyX`, then checks the MetaEditor log for **zero errors and zero warnings** and verifies that each EX5 was produced.

The artifacts are written to `artifacts/native-mt5`:
- `*.compile.log` compiler logs
- `*.ex5` compiled binaries
- `native-mt5-build-summary.json` machine-readable result

A missing compiler summary, missing EX5, any error, or any warning makes the script fail. Do not treat a source-hygiene pass as a native compile.

## 3. Required Strategy Tester evidence

After a clean compile, run the EA in MT5 Strategy Tester before enabling broker execution:

- Confirm the EA initializes without missing-symbol, indicator-handle, persistence, or broker-capability errors.
- Test the configured portfolio symbols with **Every tick based on real ticks** where broker history is available.
- Exercise multi-symbol PAPER campaign open, independent management, full exit, and terminal restart recovery.
- Exercise netting and hedging accounts separately. Netting naturally aggregates exposure into one broker position per symbol; hedging can hold multiple tickets.
- Test rejected orders, ambiguous fills, stop modification failures, and disconnect/reconnect recovery.
- Export the tester report and Journal/Experts logs with the exact terminal build, broker/server, account mode, symbol list, timeframe, dates, and inputs.

Keep `ANALYSIS_ONLY` as the default. Do not switch to LIVE or attach it to a funded account based only on a successful compile. A clean build proves compilation, not execution quality or profitability.
