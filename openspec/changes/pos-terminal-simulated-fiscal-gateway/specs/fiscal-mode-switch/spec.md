# Capability: fiscal-mode-switch

`packages/pos-core/src/identity/config.ts` (one member, outside both lanes), `apps/terminal/src/app/features/supervisor/{fiscal-mode.provider,fiscal-mode-status.component}.ts`, i18n key `supervisor`; lane L15. Design D10, D14.

## ADDED Requirements

### Requirement: The configuration member
`TerminalConfig.fiscal` SHALL accept an optional member `mode` with the value `SIMULATED` or `MFL`; an absent or null `mode` SHALL read as not configured, and any other value SHALL be refused with `CONFIG_MEMBER_UNKNOWN` naming `fiscal.mode`. Every existing configuration without `mode` SHALL still validate.

#### Scenario: Values
- **WHEN** stored configurations with `fiscal.mode` `SIMULATED`, `MFL`, absent and `TEST` are loaded
- **THEN** the first three SHALL validate with `fiscal.mode` `SIMULATED`, `MFL` and absent (the member is omitted from the validated object, so every existing configuration compares equal; readers use `fiscal.mode ?? null`), and the fourth SHALL throw `CONFIG_MEMBER_UNKNOWN` with member `fiscal.mode`

### Requirement: The configured mode and the production-build guard
`supervisor/fiscal-mode.provider.ts` SHALL provide `FISCAL_MODE` as `resolveFiscalMode({ configured: <stored fiscal.mode>, developmentBuild: DEVELOPMENT_BUILD })`. On a build that is not a development build no stored value SHALL make the mode `SIMULATED`.

#### Scenario: Default on a development build
- **WHEN** a development build starts with no stored `fiscal.mode`
- **THEN** `FISCAL_MODE.mode` SHALL be `SIMULATED` and sales SHALL complete with simulated documents

#### Scenario: Simulation configured on a production build
- **WHEN** a non-development build starts with stored `fiscal.mode` `SIMULATED`
- **THEN** `FISCAL_MODE` SHALL be `{ mode: 'MFL', configured: 'SIMULATED', refused: 'SIMULATION_NOT_ALLOWED' }`, `FISCAL_POLICY` SHALL require fiscal grade, and no simulated gateway SHALL be created

### Requirement: The permanent banner
A banner component SHALL be rendered by the app shell (`app.ts`) on every route, including `/checkout` and `/checkout/pay` where the status bar is hidden because the shopper reads those screens (decision S3: the banner always shows in simulated mode): in `SIMULATED` the text `MODO SIMULADO - SIN VALOR TRIBUTARIO` with an icon, `role="status"` and no close control; with `refused` set the text `Modo simulado no permitido en esta compilación` with `role="alert"`. In `MFL` without refusal the banner SHALL render nothing and a status slot `fiscal-mode` (registered through `STATUS_SLOT`, so it appears only where the status bar does) SHALL show the text `Fiscal: MFL`; in the other two states the slot SHALL render nothing, so the banner is never doubled. The state SHALL be told by text and icon, never by colour alone, and the strings SHALL live under `supervisor.fiscalMode.*` in `es-CL` and `en`.

#### Scenario: Banner on the pay screen
- **WHEN** the app runs in `SIMULATED` and the route is `/checkout/pay`
- **THEN** the shell SHALL show `MODO SIMULADO - SIN VALOR TRIBUTARIO` with `role="status"` and no button that hides it

#### Scenario: Refused simulation
- **WHEN** `refused` is `SIMULATION_NOT_ALLOWED`
- **THEN** the shell SHALL show the refusal text with `role="alert"` on every route

### Requirement: Closing the simulation on a switch to MFL
The provider SHALL keep the last applied mode in the storage key `cc-suit.fiscal-mode.applied`. When the applied mode is `SIMULATED` and the resolved mode is `MFL`, it SHALL write one `AUDIT_EVENT` of type `FISCAL_SIMULATION_CLOSED` with `{ terminalId, throughSequence, disposition: 'DISCARDED', closedAt }` (`throughSequence` the terminal's last sequence) and the event id `deterministicEventId('AUDIT_EVENT', 'FISCAL_SIMULATION_CLOSED:<terminalId>:<throughSequence>')`, and only then store `MFL`. No simulated document SHALL be sent to any gateway, instance or authority by the switch.

#### Scenario: Switch writes the close once
- **WHEN** a terminal with 12 simulated documents and last sequence 40 starts in `MFL` after `SIMULATED`, stops before storing the applied mode, and starts again
- **THEN** exactly one `FISCAL_SIMULATION_CLOSED` event with `throughSequence` 40 and `disposition` `DISCARDED` SHALL exist, its upload entry SHALL be queued once, and the applied mode SHALL be `MFL`

#### Scenario: Nothing is submitted
- **WHEN** the switch runs with a gateway spy bound in `MFL`
- **THEN** the spy SHALL receive 0 `sign` and 0 `consult` calls for the 12 completed simulated sales

#### Scenario: Answered sale is not stranded
- **WHEN** a sale is `AWAITING_DOCUMENT` with a journal entry `ANSWERED` by the simulator and the terminal starts in `MFL` after `SIMULATED`
- **THEN** the sale SHALL be completed by `requestDocument` with `requireFiscalGrade` false and 0 gateway calls before the `FISCAL_SIMULATION_CLOSED` event is written

#### Scenario: No close without a switch
- **WHEN** the terminal starts in `SIMULATED` after `SIMULATED`, or in `MFL` after `MFL`
- **THEN** no `FISCAL_SIMULATION_CLOSED` event SHALL be written
