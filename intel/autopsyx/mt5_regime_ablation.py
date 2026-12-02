"""Spread-aware forward-return comparison of regime direction vs SuperTrend agreement."""
from __future__ import annotations
import argparse, bisect, csv, json, math
from collections import Counter
from pathlib import Path
from typing import Any
from .mt5_snapshot import audit_snapshot

REQUIRED = {"record_type","schema_version","symbol","time_msc","bid","ask","score_updated",
"regime_classification_available","regime_classification_time","regime_class",
"supertrend_available","supertrend_direction","supertrend_bar_time"}
BULLISH={1,2}
BEARISH={4,5}

def _int(row: dict[str,str], key: str) -> int:
    value=row.get(key,"")
    if value is None or not value.strip(): raise ValueError(f"missing integer field: {key}")
    return int(value)

def _float(row: dict[str,str], key: str) -> float:
    value=row.get(key,"")
    if value is None or not value.strip(): raise ValueError(f"missing numeric field: {key}")
    result=float(value)
    if not math.isfinite(result): raise ValueError(f"non-finite numeric field: {key}")
    return result

def _direction(regime_class: int) -> int:
    return 1 if regime_class in BULLISH else (-1 if regime_class in BEARISH else 0)

def _metrics(values: list[float], minimum: int) -> dict[str,Any]:
    n=len(values)
    if n < minimum:
        return {"samples":n,"eligible":False,"minimum_samples":minimum,
                "mean_net_bps":None,"median_net_bps":None,"win_rate":None}
    ordered=sorted(values); mid=n//2
    median=ordered[mid] if n%2 else (ordered[mid-1]+ordered[mid])/2
    return {"samples":n,"eligible":True,"minimum_samples":minimum,
            "mean_net_bps":sum(values)/n,"median_net_bps":median,
            "win_rate":sum(v>0 for v in values)/n}

def evaluate_regime_ablation(path: str|Path, *, horizon_ms: int=60_000,
                             max_label_lag_ms: int=5_000,
                             minimum_samples: int=30) -> dict[str,Any]:
    if horizon_ms<=0 or max_label_lag_ms<0 or minimum_samples<1:
        raise ValueError("horizon must be positive, lag non-negative and minimum samples positive")
    source=Path(path); integrity=audit_snapshot(source)
    if not integrity.valid_for_replay_import:
        raise ValueError("snapshot failed integrity preflight; ablation refused")
    ticks=[]; by_bar={}; symbol=None
    with source.open("r",newline="",encoding="utf-8-sig") as handle:
        reader=csv.DictReader(handle); missing=REQUIRED-set(reader.fieldnames or ())
        if missing: raise ValueError(f"schema-v2 ablation columns missing: {sorted(missing)}")
        for row in reader:
            if row.get("record_type")=="SUMMARY": continue
            if row.get("record_type")!="TICK": raise ValueError("unexpected record type")
            if _int(row,"schema_version")!=2: raise ValueError("forward ablation requires schema version 2")
            current=row.get("symbol","")
            if not current: raise ValueError("empty symbol")
            if symbol is None: symbol=current
            elif current!=symbol: raise ValueError("one ablation file must contain exactly one symbol")
            timestamp=_int(row,"time_msc"); bid=_float(row,"bid"); ask=_float(row,"ask")
            if bid<=0 or ask<=bid: raise ValueError("invalid quote")
            ticks.append((timestamp,bid,ask))
            if _int(row,"score_updated")!=1 or _int(row,"regime_classification_available")!=1: continue
            class_time=_int(row,"regime_classification_time"); direction=_direction(_int(row,"regime_class"))
            if class_time<=0 or direction==0: continue
            st_available=_int(row,"supertrend_available")==1
            st_direction=_int(row,"supertrend_direction"); st_time=_int(row,"supertrend_bar_time")
            by_bar[class_time]={"timestamp":timestamp,"direction":direction,
                "st_valid":st_available and st_time==class_time and st_direction in (-1,1),
                "st_direction":st_direction}
    if not ticks or not by_bar: raise ValueError("no quote ticks or scored directional classifications")
    ticks.sort(key=lambda x:x[0]); times=[x[0] for x in ticks]
    samples=sorted(by_bar.values(),key=lambda x:x["timestamp"]); total=len(samples)
    ends={"development":samples[max(0,math.ceil(total*.60)-1)]["timestamp"],
          "validation":samples[max(0,math.ceil(total*.80)-1)]["timestamp"],
          "holdout":samples[-1]["timestamp"]}
    groups={s:{"baseline":[],"enhanced":[]} for s in ends}; counts=Counter()
    for i,sample in enumerate(samples):
        split="development" if i/total<.60 else ("validation" if i/total<.80 else "holdout")
        counts[f"{split}_directional_observations"]+=1
        if not sample["st_valid"]: counts["supertrend_missing_or_stale"]+=1
        elif sample["st_direction"]==sample["direction"]: counts["supertrend_agreements"]+=1
        else: counts["supertrend_conflicts"]+=1
        target=sample["timestamp"]+horizon_ms
        if target>ends[split]:
            counts["label_crosses_split_boundary"]+=1; continue
        xi=bisect.bisect_left(times,target)
        if xi>=len(ticks): counts["missing_future_quote"]+=1; continue
        xt,xbid,xask=ticks[xi]
        if xt-target>max_label_lag_ms: counts["future_quote_outside_tolerance"]+=1; continue
        if xt>ends[split]: counts["label_crosses_split_boundary"]+=1; continue
        ei=bisect.bisect_left(times,sample["timestamp"])
        if ei>=len(ticks) or ticks[ei][0]!=sample["timestamp"]:
            counts["missing_entry_quote"]+=1; continue
        _,ebid,eask=ticks[ei]
        # Executable-side return includes the observed round-trip spread.
        net=(xbid-eask)/eask*10000 if sample["direction"]>0 else (ebid-xask)/ebid*10000
        if not math.isfinite(net): counts["invalid_forward_return"]+=1; continue
        groups[split]["baseline"].append(net)
        if sample["st_valid"] and sample["st_direction"]==sample["direction"]:
            groups[split]["enhanced"].append(net)
    report={"path":str(source),"symbol":symbol,"schema_version":2,"horizon_ms":horizon_ms,
      "max_label_lag_ms":max_label_lag_ms,
      "chronological_split":"first 60% development, next 20% validation, final 20% holdout",
      "integrity_preflight":integrity.to_dict(),"observation_counts":dict(sorted(counts.items())),
      "splits":{},"interpretation":"Research-only directional forward-return comparison. Executable bid/ask sides include observed spread, but commissions, slippage, latency, fills, sizing and portfolio overlap are not modelled. Enhanced results are conditional on SuperTrend agreement, not proof of causal improvement or live strategy performance."}
    for split,values in groups.items():
        baseline=values["baseline"]; enhanced=values["enhanced"]
        report["splits"][split]={"baseline_regime":_metrics(baseline,minimum_samples),
          "supertrend_agreement_filter":_metrics(enhanced,minimum_samples),
          "enhanced_sample_coverage":len(enhanced)/len(baseline) if baseline else 0.0}
    return report

def main() -> int:
    parser=argparse.ArgumentParser(description="Spread-aware MT5 regime/SuperTrend forward-outcome study.")
    parser.add_argument("snapshot",type=Path); parser.add_argument("--horizon-ms",type=int,default=60_000)
    parser.add_argument("--max-label-lag-ms",type=int,default=5_000)
    parser.add_argument("--minimum-samples",type=int,default=30); args=parser.parse_args()
    try: result=evaluate_regime_ablation(args.snapshot,horizon_ms=args.horizon_ms,
        max_label_lag_ms=args.max_label_lag_ms,minimum_samples=args.minimum_samples)
    except (OSError,ValueError) as exc: parser.error(str(exc))
    print(json.dumps(result,indent=2,sort_keys=True)); return 0

if __name__=="__main__": raise SystemExit(main())
