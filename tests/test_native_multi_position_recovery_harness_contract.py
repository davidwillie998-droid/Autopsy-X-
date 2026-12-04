from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HARNESS = (ROOT / "MQL5/Scripts/AutopsyX/FullCloseMultiPositionRecoveryHarness.mq5").read_text()


def test_multi_position_harness_uses_production_registries():
    for include in (
        '<AutopsyX/RestartRecovery.mqh>',
        '<AutopsyX/PositionStateRegistry.mqh>',
        '<AutopsyX/VirtualExitRegistry.mqh>',
        '<AutopsyX/HedgingFullCloseLedger.mqh>',
    ):
        assert include in HARNESS


def test_harness_seeds_three_distinct_campaigns_and_only_two_close_journals():
    for token in ("idA=baseId+1", "idB=baseId+2", "idC=baseId+3"):
        assert token in HARNESS
    assert 'setup.RecordOpenSetup(ticketA,idA' in HARNESS
    assert 'setup.RecordOpenSetup(ticketB,idB' in HARNESS
    assert 'setup.RecordOpenSetup(ticketC,idC' in HARNESS
    assert 'ledger.Record(closeA)' in HARNESS
    assert 'ledger.Record(closeB)' in HARNESS
    assert 'ledger.Record(closeC)' not in HARNESS
    assert 'Unresolved C must not have a fabricated close journal.' in HARNESS


def test_harness_finalizes_a_and_b_but_preserves_unresolved_c():
    for token in (
        'RemoveOpenSetupByPositionIdentifier(idA)',
        'positionsBoot2.Remove(idA)',
        'exitsBoot2.Remove(idA)',
        'RemoveOpenSetupByPositionIdentifier(idB)',
        'positionsBoot2.Remove(idB)',
        'exitsBoot2.Remove(idB)',
        'positionsBoot3.FindByIdentifier(idC,positionRecord)',
        'exitsBoot3.Find(idC,loadedExit)',
        'loadedExit.actionLocked && loadedExit.actionCode==4',
    ):
        assert token in HARNESS
    assert 'positionsBoot3.Count()==1' in HARNESS
    assert 'exitsBoot3.Count()==1' in HARNESS
    assert 'ledgerBoot3.Count()==2' in HARNESS


def test_harness_reloads_registries_and_checks_immutable_replay():
    for token in (
        'setupBoot2.Init(', 'positionsBoot2.Init(', 'exitsBoot2.Init(', 'ledgerBoot2.Init(',
        'setupBoot3.Init(', 'positionsBoot3.Init(', 'exitsBoot3.Init(', 'ledgerBoot3.Init(',
        'ledgerBoot3.Record(closeA)', 'ledgerBoot3.Record(closeB)',
        'Conflicting A replay was accepted.',
    ):
        assert token in HARNESS


def test_harness_is_non_trading_and_reports_scope():
    assert 'OrderSend(' not in HARNESS
    assert 'CTrade' not in HARNESS
    assert 'AX MULTI RECOVERY HARNESS PASS:' in HARNESS
    assert 'AX MULTI RECOVERY HARNESS FAIL:' in HARNESS
    assert 'No broker orders are submitted' in HARNESS
