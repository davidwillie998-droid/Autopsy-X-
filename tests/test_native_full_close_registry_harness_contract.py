from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HARNESS = (ROOT / "MQL5/Scripts/AutopsyX/FullCloseRegistryRestartHarness.mq5").read_text()


def test_native_harness_uses_production_registry_implementations():
    for include in (
        '<AutopsyX/RestartRecovery.mqh>',
        '<AutopsyX/PositionStateRegistry.mqh>',
        '<AutopsyX/VirtualExitRegistry.mqh>',
        '<AutopsyX/HedgingFullCloseLedger.mqh>',
    ):
        assert include in HARNESS


def test_native_harness_reloads_real_registry_files_between_boots():
    for token in (
        "setupAfterJournal.Init(",
        "positionAfterJournal.Init(",
        "virtualAfterJournal.Init(",
        "ledgerAfterJournal.Init(",
        "setupAfterCleanup.Init(",
        "positionAfterCleanup.Init(",
        "virtualAfterCleanup.Init(",
        "ledgerAfterCleanup.Init(",
    ):
        assert token in HARNESS


def test_native_harness_checks_cleanup_order_and_immutable_replay():
    setup_remove = HARNESS.index("setupAfterJournal.RemoveOpenSetupByPositionIdentifier(")
    position_remove = HARNESS.index("positionAfterJournal.Remove(positionId)")
    virtual_remove = HARNESS.index("virtualAfterJournal.Remove(positionId)")
    assert setup_remove < position_remove < virtual_remove
    assert "Identical replay duplicated the journal row." in HARNESS
    assert "Conflicting replay overwrote an immutable journal row." in HARNESS


def test_native_harness_is_non_trading_and_reports_explicit_result():
    assert "OrderSend(" not in HARNESS
    assert "CTrade" not in HARNESS
    assert "AX RECOVERY HARNESS PASS:" in HARNESS
    assert "AX RECOVERY HARNESS FAIL:" in HARNESS
