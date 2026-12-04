"""Static regression checks for account-isolated open-setup recovery."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RECOVERY = (ROOT / "MQL5/Include/AutopsyX/RestartRecovery.mqh").read_text(
    encoding="utf-8-sig"
)


def init_block():
    start = RECOVERY.index("bool               Init(const string eaName,const string symbol,const ulong magic)")
    end = RECOVERY.index("// Fail closed on an existing registry", start)
    return RECOVERY[start:end]


def test_open_setup_registry_filename_is_account_scoped():
    block = init_block()
    assert "AccountInfoInteger(ACCOUNT_LOGIN)" in block
    assert '"%s_%s_%I64u_%s_OpenSetups_v3.csv"' in block
    assert "accountLogin" in block


def test_unscoped_legacy_registry_is_quarantined_not_imported():
    block = init_block()
    assert "OpenSetups_v2.csv" in block
    assert '".legacy_unscoped"' in block
    assert "FileMove(legacyFileName,0,legacyQuarantineName,0)" in block
    assert "no cross-account records imported" in block
    assert "legacyFileName" in block


def test_ambiguous_existing_quarantine_fails_closed():
    block = init_block()
    assert "FileIsExist(legacyQuarantineName)" in block
    assert "refusing ambiguous migration" in block
    assert "m_persistOk=false;" in block
    assert "return(false);" in block
