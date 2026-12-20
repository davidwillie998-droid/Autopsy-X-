"""Campaign identity persistence and restart migration contracts."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFS = (ROOT / "MQL5/Include/AutopsyX/Defs.mqh").read_text(encoding="utf-8-sig")
POSITION = (ROOT / "MQL5/Include/AutopsyX/PositionStateRegistry.mqh").read_text(encoding="utf-8-sig")
RECOVERY = (ROOT / "MQL5/Include/AutopsyX/RestartRecovery.mqh").read_text(encoding="utf-8-sig")
EA = (ROOT / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5").read_text(encoding="utf-8-sig")
REGISTRAR = (ROOT / "MQL5/Include/AutopsyX/HedgingPyramidLegRegistrar.mqh").read_text(encoding="utf-8-sig")


def test_position_state_keeps_setup_and_parent_campaign_as_separate_fields():
    state = DEFS[DEFS.index("struct SAxPositionState"):DEFS.index("struct SAxExitDecision")]
    assert "string         setupId;" in state
    assert "string         campaignId;" in state


def test_position_registry_appends_campaign_id_without_breaking_legacy_rows():
    assert "#define AX_POSITION_STATE_FIELD_COUNT 46" in POSITION
    assert 'fields[45]=Encode(s.campaignId);' in POSITION
    assert "fieldCount!=44 && fieldCount!=45 && fieldCount!=AX_POSITION_STATE_FIELD_COUNT" in POSITION
    assert 's.campaignId=(fieldCount>=46 && f[45]!="")?Decode(f[45]):s.setupId;' in POSITION
    assert 'StringFormat("LEGACY_POSITION_%I64u",r.positionIdentifier)' in POSITION


def test_restart_registry_writes_campaign_id_and_reads_old_row_shapes():
    assert "#define AX_RECOVERY_FIELD_COUNT 14" in RECOVERY
    assert 'line += StringFormat("|%s",m_records[i].campaignId);' in RECOVERY
    assert "if(n!=6 && n!=12 && n!=13 && n!=AX_RECOVERY_FIELD_COUNT)" in RECOVERY
    assert "int offset=(n>=13)?1:0;" in RECOVERY
    assert 'm_records[m_count].campaignId=(n>=14 && fields[13]!="")?fields[13]:fields[2];' in RECOVERY


def test_entry_assigns_root_campaign_and_restart_restores_it():
    assert "string recoveryCampaignId = lifecycleSetupId;" in EA
    assert "g_posState.campaignId = recoveryCampaignId;" in EA
    assert "recoverySetupId,recoveryCampaignId,_Symbol" in EA
    assert "g_posState.campaignId=recoveredSetup.campaignId;" in EA


def test_hedging_continuation_requires_its_own_setup_and_existing_parent():
    assert "stateTemplate.campaignId==\"\"" in REGISTRAR
    assert "stateTemplate.setupId==stateTemplate.campaignId" in REGISTRAR
    assert "NEW_HEDGING_LEG_REQUIRES_DISTINCT_SETUP_AND_PARENT_CAMPAIGN_IDS" in REGISTRAR
    assert "PARENT_CAMPAIGN_NOT_FOUND_AS_LIVE_SAME_DIRECTION_POSITION" in REGISTRAR
    assert "parentRecord.state.campaignId!=stateTemplate.campaignId" in REGISTRAR
