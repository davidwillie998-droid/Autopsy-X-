"""File-backed reference model for full-close crash/restart boundaries.

This model checks the required persistence protocol independently of MetaTrader.
It does not execute or replace the MQL5 implementation; source-contract tests
remain responsible for checking the production call order.
"""
from __future__ import annotations

import json
from pathlib import Path

import pytest


class SimulatedCrash(RuntimeError):
    pass


class FullCloseRecoveryModel:
    def __init__(self, root: Path):
        self.root = root
        self.root.mkdir(parents=True, exist_ok=True)
        self.paths = {
            "ledger": root / "ledger.json",
            "setups": root / "setups.json",
            "positions": root / "positions.json",
            "virtual": root / "virtual.json",
        }
        self.state = {
            name: self._read(path)
            for name, path in self.paths.items()
        }

    @staticmethod
    def _read(path: Path):
        if not path.exists():
            return {}
        return json.loads(path.read_text(encoding="utf-8"))

    def _persist(self, name: str):
        path = self.paths[name]
        temporary = path.with_suffix(path.suffix + ".tmp")
        temporary.write_text(
            json.dumps(self.state[name], sort_keys=True),
            encoding="utf-8",
        )
        temporary.replace(path)

    def seed(self, position_id: str):
        self.state["setups"][position_id] = {"campaign": position_id}
        self.state["positions"][position_id] = {"state": "managed"}
        self.state["virtual"][position_id] = {
            "action_locked": True,
            "action_code": 4,
            "baseline_volume": 1.0,
        }
        for name in ("setups", "positions", "virtual"):
            self._persist(name)

    def recover(self, broker_live: set[str], complete_history: set[str],
                crash_after: str | None = None) -> bool:
        all_resolved = True
        for position_id in list(self.state["virtual"]):
            action = self.state["virtual"][position_id]
            if not action.get("action_locked") or action.get("action_code") != 4:
                continue
            if position_id in broker_live or position_id not in complete_history:
                all_resolved = False
                continue

            final_record = {
                "position_id": position_id,
                "final_deal": f"deal-{position_id}",
                "closed_volume": 1.0,
                "net": 12.5,
            }
            existing = self.state["ledger"].get(position_id)
            if existing is not None and existing != final_record:
                all_resolved = False
                continue
            self.state["ledger"][position_id] = final_record
            self._persist("ledger")
            if crash_after == "journal":
                raise SimulatedCrash("crash after durable journal")

            self.state["setups"].pop(position_id, None)
            self._persist("setups")
            if crash_after == "setup":
                raise SimulatedCrash("crash after setup cleanup")

            self.state["positions"].pop(position_id, None)
            self._persist("positions")
            if crash_after == "position":
                raise SimulatedCrash("crash after position-state cleanup")

            self.state["virtual"].pop(position_id, None)
            self._persist("virtual")
            if crash_after == "virtual":
                raise SimulatedCrash("crash after virtual-exit cleanup")

        return all_resolved


@pytest.mark.parametrize("crash_point", ["journal", "setup", "position", "virtual"])
def test_restart_replay_finishes_every_interrupted_cleanup_once(tmp_path, crash_point):
    first_boot = FullCloseRecoveryModel(tmp_path)
    first_boot.seed("P-100")

    with pytest.raises(SimulatedCrash):
        first_boot.recover(
            broker_live=set(),
            complete_history={"P-100"},
            crash_after=crash_point,
        )

    restarted = FullCloseRecoveryModel(tmp_path)
    assert restarted.recover(broker_live=set(), complete_history={"P-100"})

    assert list(restarted.state["ledger"]) == ["P-100"]
    assert restarted.state["ledger"]["P-100"]["final_deal"] == "deal-P-100"
    assert "P-100" not in restarted.state["setups"]
    assert "P-100" not in restarted.state["positions"]
    assert "P-100" not in restarted.state["virtual"]

    # A further restart/replay must not create a second accounting row.
    replayed_again = FullCloseRecoveryModel(tmp_path)
    assert replayed_again.recover(broker_live=set(), complete_history={"P-100"})
    assert len(replayed_again.state["ledger"]) == 1


def test_unresolved_campaign_does_not_starve_other_closed_campaigns(tmp_path):
    boot = FullCloseRecoveryModel(tmp_path)
    for position_id in ("P-LIVE", "P-CLOSED-A", "P-CLOSED-B"):
        boot.seed(position_id)

    resolved = boot.recover(
        broker_live={"P-LIVE"},
        complete_history={"P-CLOSED-A", "P-CLOSED-B"},
    )

    assert not resolved
    assert "P-LIVE" in boot.state["virtual"]
    assert "P-CLOSED-A" not in boot.state["virtual"]
    assert "P-CLOSED-B" not in boot.state["virtual"]
    assert set(boot.state["ledger"]) == {"P-CLOSED-A", "P-CLOSED-B"}

    restarted = FullCloseRecoveryModel(tmp_path)
    assert not restarted.recover(
        broker_live={"P-LIVE"},
        complete_history={"P-CLOSED-A", "P-CLOSED-B"},
    )
    assert set(restarted.state["ledger"]) == {"P-CLOSED-A", "P-CLOSED-B"}


def test_conflicting_replay_record_is_not_overwritten(tmp_path):
    boot = FullCloseRecoveryModel(tmp_path)
    boot.seed("P-CONFLICT")
    boot.state["ledger"]["P-CONFLICT"] = {
        "position_id": "P-CONFLICT",
        "final_deal": "different-deal",
        "closed_volume": 1.0,
        "net": 12.5,
    }
    boot._persist("ledger")

    resolved = boot.recover(
        broker_live=set(),
        complete_history={"P-CONFLICT"},
    )

    assert not resolved
    assert boot.state["ledger"]["P-CONFLICT"]["final_deal"] == "different-deal"
    assert "P-CONFLICT" in boot.state["virtual"]
