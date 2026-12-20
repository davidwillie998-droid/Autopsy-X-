# Account Flip Capital Ledger v2 Migration Contract

## Status

Design contract for the v1-to-v2 journal migration. This document does not enable v2 writes or change the live ledger. The v1 journal remains authoritative until a separately reviewed implementation and its recovery tests are complete.

## Why a schema change is required

Version 1 records strategy BUY/SELL execution deals and account adjustments. They do not persist `DEAL_POSITION_ID` or a cost-attribution state. Standalone broker commission deals therefore cannot be assigned safely to a campaign using magic number alone.

Version 2 must keep three accounting domains separate:

1. **Strategy realised P/L:** EA-owned execution deals and costs attached to those deals.
2. **External account flows/adjustments:** deposits, withdrawals and other broker balance adjustments, retaining their existing classification.
3. **Standalone broker costs:** additional, daily, monthly or agent commissions. These require a separate total and explicit attribution state.

Unlinked or ambiguous standalone costs remain unallocated account costs. They must not be inserted into external cash-flow baselines or distributed arbitrarily across campaigns.

## V2 record requirements

Every v2 record retains the v1 identity and monetary fields and adds:

- `positionIdentifier`: broker `DEAL_POSITION_ID`, zero when unavailable or not applicable.
- `attributionStatus`: a closed enum distinguishing legacy/unassessed, confirmed EA-owned, unallocated account cost and ambiguous ownership.
- A version-2 event domain for standalone broker costs.

A v1 trade or external-flow record copied during migration must retain its original ticket, timestamp, magic, symbol, event type, deal type and all monetary values exactly. Its position identifier is zero and its attribution is legacy/unassessed. Migration must not fabricate position identifiers or retroactively infer ownership.

## Migration identity

Derive a stable migration identity from account login, EA magic, broker-server identity and a checksum of the complete immutable v1 journal. Store that identity in the v2 staging journal and completion marker. Reject artifacts whose identity does not match the current source journal.

The checksum must cover the exact source bytes, including the header and record terminators. Do not derive identity from parsed totals alone.

## Publication and recovery protocol

1. Open and validate v1 read-only. Verify header identity, canonical record encoding, sequence continuity, checksums, duplicate-ticket exclusion and aggregate totals.
2. Create a new staging file with exclusive-create semantics. Never truncate or overwrite an existing stage or final artifact.
3. Copy each v1 record into its v2 legacy representation, preserving original field values. Flush after writing.
4. Reopen the stage independently. Validate every record, sequence, uniqueness, migration identity, record count and aggregate totals against the v1 source.
5. Publish the final v2 artifact only when the destination does not already exist. Do not assume `FileMove()` is an atomic rename.
6. Reopen and validate the published final artifact independently.
7. Write the completion marker last, using exclusive creation. The marker contains migration identity, source checksum, v2 checksum and record count.
8. Keep v1 permanently as the rollback and audit source. Do not delete, rename, or modify it.

## Startup recovery matrix

| Final v2 | Stage | Marker | Required action |
|---|---|---|---|
| Valid | Absent | Absent | Validate against v1, then publish marker |
| Valid | Valid | Absent | Validate both; require exact expected identity/content before marker publication |
| Absent | Valid | Absent | Validate stage against v1, then publish final and marker |
| Invalid | Valid | Any | Quarantine invalid final; rebuild or publish only after independent validation |
| Missing/invalid | Any | Present | Fail closed; marker cannot establish that the data file is valid |
| Valid but identity mismatch | Any | Any | Quarantine and fail closed |
| Any | Partial/corrupt | Any | Preserve source; quarantine incomplete artifact and rebuild only under explicit recovery rules |

If both final and stage exist, validate both independently. Never select one based on file existence or modification time. Preserve invalid artifacts for diagnosis rather than silently deleting them.

## Commission attribution rules after migration

- Continue recording commission, swap and fee fields attached to EA BUY/SELL execution deals in strategy realised P/L.
- For a standalone cost with a nonzero position identifier, resolve the identifier against broker execution history and establish that the position contains an EA-owned execution before assigning it to the strategy.
- If ownership cannot be established uniquely, retain it as unallocated or ambiguous.
- Standalone costs without a position identifier remain unallocated.
- Do not infer ownership from magic number alone.
- Duplicate broker tickets remain idempotent. A repeated ticket with conflicting content quarantines the ledger.

## Required automated recovery tests

- Exact v1-to-v2 field preservation, including full double precision.
- Migration identity changes when source bytes, account, magic or server identity changes.
- Stage write interruption, short write and flush/reopen validation failure.
- Crash after stage validation, during publication, after final publication and before marker publication.
- Existing valid final, invalid final, partial final and pre-existing stage.
- Both stage and final present with matching and mismatching contents.
- Marker missing, malformed, stale or inconsistent with final checksum.
- v1 remains byte-for-byte unchanged in every success and failure path.
- Duplicate ticket and aggregate overflow protections remain active.
- Legacy v1 records remain legacy/unattributed and never acquire fabricated position identifiers.
- Standalone commissions remain outside both strategy P/L and external cash-flow totals until attribution is confirmed.

## Activation gate

Do not switch the live ledger to v2 until the migration implementation passes the complete recovery test matrix, the v1 fixture corpus is preserved, MQL5 source hygiene passes, and a native MetaEditor compile is performed. Broker-side commission attribution requires separate broker-history validation. Until then, v1 remains the only active ledger format and unsupported standalone costs remain visibly unallocated.
