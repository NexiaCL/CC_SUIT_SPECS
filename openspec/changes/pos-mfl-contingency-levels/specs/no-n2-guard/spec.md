# Capability: no-n2-guard

`packages/mfl-core/src/levels/no-n2.test.ts` and `no-n2-allowlist.json`. N2 was removed in round 7: with no instance reachable no document is issued and the sale is blocked. K9 keeps `N2` in its schema and nothing emits it.

## ADDED Requirements

### Requirement: No code path emits N2
For every state and observation of the module, and for 10,000 random sequences of 100 observations (seeds 1 to 10,000), the output phase SHALL be `N0`, `N1` or `BLOCKED` and the reported level SHALL be `N0` or `N1`.

#### Scenario: Exhaustive
- **WHEN** the 750 cases of `design.md` D5 are evaluated
- **THEN** no output SHALL be `N2`

#### Scenario: Random
- **WHEN** the 10,000 sequences run
- **THEN** no output SHALL be `N2` and no phase outside the three SHALL occur

### Requirement: The repository does not mention N2 outside an allow-list
The scan SHALL read every tracked text file except `node_modules`, `dist`, `docs` and `openspec`, and SHALL fail on an emitted value (the quoted literal `'N2'`, `"N2"`, a backtick form, or `N2` followed by `:` or `=`) unless the file is in `no-n2-allowlist.json` with a reason. Prose and comments that say there is no N2 SHALL NOT be flagged.

#### Scenario: Clean tree
- **WHEN** the scan runs on the repository
- **THEN** it SHALL pass and the allow-list SHALL name only this test and the K9 excerpt fixture

#### Scenario: Planted token
- **WHEN** a temporary file containing `signingLevel: 'N2'` is added to a copy of the tree
- **THEN** the scan SHALL fail naming the file and line number only

#### Scenario: Comment is not an emission
- **WHEN** a temporary file contains the comment `// there is no N2`
- **THEN** the scan SHALL pass

#### Scenario: Allow-list entries need reasons
- **WHEN** an entry has a reason shorter than 20 characters
- **THEN** the test SHALL fail

### Requirement: Offline policy has no deferral
`OfflinePolicy` of the Chile plug-in and the test signer SHALL never return a mode other than `issue_now` or `refuse`, and no error code or status SHALL contain `N2` or `defer`.

#### Scenario: Catalogue scan
- **WHEN** the error catalogue of the fiscal port and the status values are scanned
- **THEN** none SHALL contain `N2` or `defer`
