## ADDED Requirements

### Requirement: The console reads the address of its POS service
`config.json` of the customer console MAY hold `posSyncBaseUrl`, an `https` origin (or `http` to `localhost` or `127.0.0.1`), without path, query or trailing slash. The console SHALL read it without changing how it reads its other keys: a console with no such key, or with a value that is not acceptable, SHALL start and work as before, with the section "Operadores" hidden.

#### Scenario: Valid address
- **WHEN** `config.json` holds `"posSyncBaseUrl": "https://pos.dealer.nexia.cl/"`
- **THEN** the console uses `https://pos.dealer.nexia.cl` (the trailing slash removed) for the calls of the section

#### Scenario: Not acceptable
- **WHEN** the value is `http://pos.dealer.nexia.cl`, `ftp://x`, an empty string or `https://pos.dealer.nexia.cl/pos`
- **THEN** the console starts, the section is hidden, and no other key of `config.json` is affected

#### Scenario: Absent
- **WHEN** `config.json` has no `posSyncBaseUrl`
- **THEN** the console is exactly the console of today

### Requirement: The run writes the address and the CSP origin for a customer with pos-sync
The ADMIN provisioning step that deploys the tenant console SHALL, when the pinned release names `pos-sync`, put `posSyncBaseUrl` = `https://pos.<alias>.<base domain>` in the `config.json` it writes for the customer and append that origin to the parameter that fills the `connect-src` of the Content-Security-Policy of the stage. When the pinned release does not name `pos-sync`, the file and the origins SHALL be the ones written today. The catalogue console step SHALL NOT change.

#### Scenario: Release with pos-sync
- **WHEN** the step runs for `dealer` in `qa` with a manifest that names `pos-sync`
- **THEN** the stack parameter `ConfigJson` holds `posSyncBaseUrl` `https://pos.dealer.nexia.cl` and `OrigenesConnectCsp` holds the API origin, the identity origin and `https://pos.dealer.nexia.cl`

#### Scenario: Release without pos-sync
- **WHEN** the manifest does not name `pos-sync`
- **THEN** `ConfigJson` has the three keys it has today and `OrigenesConnectCsp` holds the two origins it holds today

#### Scenario: The catalogue console
- **WHEN** the catalogue console step runs for a manifest that names `pos-sync`
- **THEN** its `ConfigJson` and `OrigenesConnectCsp` hold no POS origin

### Requirement: A customer receives the address through its update
A release update that adds `pos-sync` to a customer SHALL also run the step of the tenant console, so that the console of that customer receives the address and the origin, and the order of the steps SHALL stay the one of the run. A release update that changes only the unit `web` SHALL write the address when the customer's manifest already names `pos-sync`.

#### Scenario: Adding pos-sync
- **WHEN** the plan of an update that adds `pos-sync` is computed
- **THEN** it lists `pin-release`, `database`, `migrations`, `tenant-admin-web`, `pos-sync` and `smoke-checks` in that order, and no other step

#### Scenario: New console version
- **WHEN** the plan of an update that changes only `web` is computed for a customer whose manifest names `pos-sync`
- **THEN** it lists `pin-release`, `tenant-admin-web` and `smoke-checks`, and the step writes `posSyncBaseUrl` in the new `config.json`

#### Scenario: Repeating the step
- **WHEN** the step `tenant-admin-web` runs again with the same release
- **THEN** it deploys the same parameters and the stack does not change
