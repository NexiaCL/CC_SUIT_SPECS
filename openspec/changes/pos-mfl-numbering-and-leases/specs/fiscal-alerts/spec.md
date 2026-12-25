# Capability: fiscal-alerts

`services/fiscal-config/src/alerts/`. Operations: `listAlerts`, `acknowledgeAlert`, `getAlertSettings`, `putAlertSettings`. Detail in `design.md` D7. Thresholds are configuration; the defaults are labelled placeholders.

## ADDED Requirements

### Requirement: The service opens and resolves, the console acknowledges
The service SHALL open alerts of the 10 types of E7b it owns (two of them, `duplicate_number_rejected` and `outbox_oldest_unsent`, on `AlertRaised` events of `applyLedgerEvents`, A-17) and SHALL resolve them when the condition clears. `acknowledgeAlert` SHALL move `open` to `acknowledged` and SHALL answer the same on repeat, and SHALL refuse `resolved` with `ALERT_STATE_CONFLICT`.

#### Scenario: Low balance thresholds
- **WHEN** a lease of 10,800 numbers has 2,161, then 2,160, then 541, then 540 numbers remaining and the settings are null (the thresholds are "at most 20 percent" = 2,160 and "at most 5 percent" = 540)
- **THEN** no alert SHALL be open at 2,161, `low_balance` SHALL open as `warning` at 2,160, stay `warning` at 541 and become `critical` at 540

#### Scenario: Idempotent opening
- **WHEN** the same condition is evaluated 10 times
- **THEN** one open alert SHALL exist for its subject key

#### Scenario: Resolution
- **WHEN** a new lease raises the balance above the warning threshold
- **THEN** the alert SHALL become `resolved` with `resolvedAt`

#### Scenario: Acknowledge
- **WHEN** an open alert is acknowledged twice and then resolved and acknowledged again
- **THEN** the first two SHALL answer 200 with the same body and the last SHALL answer 409 `ALERT_STATE_CONFLICT`

#### Scenario: Lead times
- **WHEN** a lease expires in 23 hours, a CAF in 29 days and a certificate in 29 days with default settings
- **THEN** `lease_expiring`, `authorization_expiring` and `certificate_expiring` SHALL be open, and at 25 hours, 31 days and 31 days SHALL not

### Requirement: Settings are nullable and versioned
`putAlertSettings` SHALL require `If-Match`, SHALL refuse `criticalRemaining` above `warnRemaining`, SHALL accept up to 200 overrides and SHALL treat null as the profile default.

#### Scenario: Invalid pair
- **WHEN** `warnRemaining` is 100 and `criticalRemaining` 200
- **THEN** the answer SHALL be 422 `VALIDATION_FAILED` with a pointer to `criticalRemaining`

#### Scenario: Override
- **WHEN** an override for instance X and type 39 sets `warnRemaining` 50
- **THEN** only that instance and type SHALL use it

#### Scenario: Default read
- **WHEN** no settings exist
- **THEN** `getAlertSettings` SHALL answer `version` 1 with null thresholds and `ETag: "1"` (the contract example `getAlertSettings.defaults`), and the first `putAlertSettings` with `If-Match: "1"` SHALL store version 2
