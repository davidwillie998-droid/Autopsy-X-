# AUTOPSY X release environments

## Environment map

This repository contains two independently evolving application surfaces. Do not force them onto one shared development branch:

| Surface | Staging source | Production source |
|---|---|---|
| Web dashboard | `develop` | Repository default branch: `claude/install-ui-ux-pro-max-ooxkv2` |
| FlipDemon MT5 engine and bridge | `flipdemon-staging` | Existing reviewed release/PR path, currently PR #51 and related follow-up work |

The default branch is currently `claude/install-ui-ux-pro-max-ooxkv2`. It is not named `main`. Preserve that branch as the current production baseline until a separately reviewed repository-wide migration is approved.

The MT5 development line is heavily diverged from the default branch. Do not merge it wholesale or use a blind rebase to create a single branch. The staging branches are isolated validation lanes, not permission to merge unrelated research, EA, or dashboard changes.

## Render staging

A separate Blueprint is provided at `render.staging.yaml`. Create a new Render Blueprint and explicitly select that file. It defines two new services only:

- `autopsy-x-dashboard-staging`, built from `develop`.
- `autopsy-x-bridge-staging`, built from `flipdemon-staging`.

The Blueprint does not edit `render.yaml`, rename, or redeploy the existing production services. Both staging services use `autoDeployTrigger: checksPass`.

During Render setup:
1. Connect the existing GitHub repository.
2. Select `render.staging.yaml` as the Blueprint file.
3. Set a staging-only `ANTHROPIC_API_KEY` for the bridge. Never reuse or copy production secrets.
4. Allow Render to generate a separate `BRIDGE_KEY`.
5. Confirm the bridge's `ALLOWED_ORIGIN` is the staging dashboard origin.
6. Keep `RISK_COORDINATOR_KEY`, `RISK_LEDGER_PATH`, and `RISK_LEDGER_PERSISTENCE_ACK` unset. The distributed risk coordinator must remain disabled until a dedicated persistent disk, independent secret, backup plan, and storage-recovery test exist.
7. Verify both staging health endpoints and the dashboard-to-staging-bridge connection before any user testing.

The staging bridge is intentionally configured without a persistent disk. Its in-memory quote/account cache is disposable. Do not use it as a risk authority, a production data store, or a destination for production account credentials or journals.

## GitHub checks

- `dashboard-staging.yml` runs dashboard syntax/structure checks only. It does not run bridge code from the dashboard branch.
- `flipdemon-staging.yml` runs the EA Python contract/regression suites, MQL5 source hygiene checks, static safety audit, and Node bridge tests from the isolated MT5 staging branch. This is the bridge version used by the staging Render Blueprint.
- GitHub Actions checks are source-level evidence. They do not compile MQL5, exercise a broker, verify a Render deployment, or establish profitability.

## MT5 staging and production

Staging must use a separate MT5 terminal data folder and a broker demo account. Keep execution in `ANALYSIS_ONLY` while source and lifecycle checks run. Broker-demo execution requires a separately reviewed test plan and explicit enablement.

Production release requires all of the following:
1. CI checks pass on the exact commit being released.
2. Native MetaEditor compilation reports zero errors and zero warnings.
3. Strategy Tester results are archived for the approved symbols and test periods.
4. Broker-demo evidence covers fills, partial fills, rejection, requotes, latency, duplicate callbacks, restart recovery, hedging/netting behavior, and multi-symbol ownership.
5. The release artifact, source commit, input configuration, and test evidence are recorded together.
6. A human approves the production release and deployment window.

No GitHub or Render staging workflow deploys to production. Do not change the existing production Render Blueprint or service settings as part of staging setup.

## Rollback and data safety

- Keep each released EA binary and its source commit immutable.
- Roll back the application artifact, not broker history or execution journals.
- Back up production persistent data before any schema or journal migration.
- Test migrations against copied staging data first.
- Never copy production API keys, broker credentials, account identifiers, risk journals, or customer data into staging.
- If broker state and local journals disagree, quarantine new entries and reconcile from broker-confirmed positions, orders, and deals. Never clear the discrepancy by overwriting the journal.

## Explicit limitations

The Render Blueprint is committed configuration, not a deployed service. A Render operator must create/sync it and supply the staging secret. GitHub branch creation does not configure branch protection or Render access controls. Native MetaEditor and broker-demo validation require the Windows MT5 environment and cannot be truthfully reported as completed by GitHub CI.
