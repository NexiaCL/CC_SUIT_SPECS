## ADDED Requirements

### Requirement: The catalogue console is a release unit
The system SHALL treat the catalogue console as the release unit `catalogue-web`, built and published by the pipeline of `CC_SUIT_MAESTRA` to `catalogue-web/<version>/` of the release bucket, with its own `latest.json` pointer. A complete release of the unit MUST hold the template and `site/index.html`.

#### Scenario: The pipeline publishes the console
- **WHEN** the pipeline of the master finishes a build of `frontend/`
- **THEN** the objects `catalogue-web/<version>/template.yml` and `catalogue-web/<version>/site/index.html` exist and `catalogue-web/latest.json` names the version

#### Scenario: The build carries no customer data
- **WHEN** the published site is inspected
- **THEN** it holds no URL of a customer and no `localhost`, and `config.json` is the only file a customer replaces

### Requirement: A manifest may name the unit without invalidating older ones
The system SHALL read `catalogue-web` as an optional unit of a manifest. The id of a manifest that does not name it SHALL be the same as before this change, and the id of one that names it SHALL include it.

#### Scenario: Existing pin keeps its id
- **WHEN** the manifest `m-44fbb06ec14b7735` (three units) is read
- **THEN** it is accepted and `manifestIdOf` of its three versions still returns that id

#### Scenario: Newest release includes the unit
- **WHEN** a run asks for the newest release and `catalogue-web/latest.json` exists
- **THEN** the manifest written for the run names `catalogue-web` and its id includes it

### Requirement: The run deploys the console of each customer
The system SHALL run a step `catalogue-web` after `maestra-services` and before `smoke-checks`. The step SHALL deploy the stack `<alias>-<environment>-catalogue-web` from the pinned release at `catalogue.<alias>.<base domain>`, publish the site to the bucket the stack reports, and write a `config.json` with `apiBaseUrl` = `https://maestra.<alias>.<base domain>`, `issuerBaseUrl` = the identity origin and `defaultLocale` = `es-CL`.

#### Scenario: Successful deployment
- **WHEN** the step runs for a customer whose DNS zone, wildcard certificate and pinned release exist
- **THEN** the stack is created, the site and `config.json` are in its bucket, the distribution is invalidated and the step is `succeeded`

#### Scenario: Release without the unit
- **WHEN** the pinned release does not name `catalogue-web`
- **THEN** the step fails with `catalogue_web_not_released` and deploys nothing

#### Scenario: Missing identity origin
- **WHEN** the worker has no identity origin
- **THEN** the step fails with `identity_origin_missing` before any stack is touched

#### Scenario: Retry repeats only this step
- **WHEN** the step failed and the user presses "Reintentar"
- **THEN** only `catalogue-web` runs again and the steps before it are not repeated

### Requirement: The console host is reserved and unique
The system SHALL name the host `catalogue.<alias>.<base domain>` from the same `endpointNames` that the stacks, the CORS policy and the smoke check use, and SHALL refuse an alias whose host is reserved.

#### Scenario: One source for the host
- **WHEN** the step, the CORS policy and the smoke check ask for the console host of one customer
- **THEN** all three receive the same string

### Requirement: Both APIs accept the console origin
The system SHALL allow `https://catalogue.<alias>.<base domain>` in the CORS of the master API of that customer, besides the origin of its tenant admin console, and SHALL allow it in the identity API of ADMIN only while the tenant is `active`. No wildcard, no `null` and no prefix match is allowed.

#### Scenario: Master API of the customer
- **WHEN** a browser sends a preflight from `https://catalogue.<alias>.<base domain>` to `https://maestra.<alias>.<base domain>`
- **THEN** the answer allows that origin and no other origin than the two consoles of the customer

#### Scenario: Identity API of an active customer
- **WHEN** the console of an active customer signs in
- **THEN** the identity API allows its origin

#### Scenario: Customer not active
- **WHEN** a request comes from the console origin of a tenant in `provisioning`, `suspended` or unknown
- **THEN** the identity API does not allow the origin

### Requirement: Smoke check covers the console
The system SHALL extend `smoke-checks` so that the run fails when `https://catalogue.<alias>.<base domain>/` or `/config.json` does not answer 200.

#### Scenario: Console healthy
- **WHEN** the console and its `config.json` answer 200
- **THEN** the check passes

#### Scenario: Console missing
- **WHEN** the host does not answer
- **THEN** `smoke-checks` fails naming the console, and `activate` does not run

### Requirement: An active customer can receive the console
The system SHALL allow the step to run for an `active` customer without changing its status, issuing a second invitation or repeating any other step.

#### Scenario: Existing customer
- **WHEN** the step runs for `dealer` with a pinned manifest that names `catalogue-web`
- **THEN** only the console stack and its site are created and the customer stays `active`
