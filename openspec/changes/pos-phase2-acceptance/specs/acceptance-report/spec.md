# Capability: acceptance-report

What the acceptance run writes and how it judges. Reports live in `openspec/changes/pos-phase2-acceptance/reports/`.

## ADDED Requirements

### Requirement: One report per criterion, with a number and a verdict
Each criterion P-1 to P-13 and S-1 to S-10 SHALL have `reports/<date>-criterion-<id>.md` with: command and arguments, the seed, the five commit ids, the host and Docker versions, the targets used with their status (DECIDED or PLACEHOLDER), the measured numbers, every threshold compared, the mutation or control result, the verdict, and findings. The verdict SHALL be one of MET, NOT MET, PARTIAL, NOT MEASURED (with reason), BLOCKED (with the gate: Q7, PoC-4, Phase 2G). A verdict SHALL NOT be MET without at least one measured number and the control result.

#### Scenario: Report without a number is rejected
- **WHEN** the report validator reads a report that says MET and contains no measured value
- **THEN** it SHALL fail the run

#### Scenario: Placeholder is labelled
- **WHEN** a verdict uses the 150 ms scan-to-line target
- **THEN** the report SHALL print the word PLACEHOLDER next to the target

#### Scenario: Gate shown
- **WHEN** a criterion needs hardware that P22 would supply
- **THEN** its verdict or its sub-verdict SHALL read BLOCKED (Q7 and PoC-4) and no number SHALL be invented

#### Scenario: Report is repeatable
- **WHEN** the command and seed in a report are run again on a fresh stack
- **THEN** the inputs SHALL be identical (outputs may differ in timing)

### Requirement: Propagation report and skew report
`reports/<date>-propagation-report.md` SHALL hold, per run of P-11, the population, outcomes, share within 20 s, p50, p95, maximum, the samples above 20 s, the derived poll interval for hint-down runs, and the limits. `reports/<date>-skew-matrix.md` SHALL follow the spec `version-skew-matrix`.

#### Scenario: Propagation report content
- **WHEN** the five P-11 runs finish
- **THEN** the report SHALL have five sections with the numbers above and a final table of excluded counts by reason

### Requirement: A summary with every criterion, and what is not claimed
`reports/<date>-summary.md` SHALL list the 13 Phase 2 criteria, the 10 Phase 2S criteria, the skew matrix and the web suites with verdicts and links; the durations; the resource peak and the LIMITED flag; the findings with the owning change; and a section "Not proved by this run" stating: single host and loopback; fakes in place of hardware and P22 gated status; bridge double and no contact with the authority; certification mode only and no production issuance (Phase 2G not done); placeholders; the user's round 3 tax statements treated as working assumptions and UNCONFIRMED; the sample-size bounds of design D4; Android and the encrypted store not run.

#### Scenario: Complete summary
- **WHEN** the run ends
- **THEN** the summary SHALL have 23 criterion rows, the skew row, the web suite rows, and the section "Not proved by this run" with the 8 items above

#### Scenario: Findings carry an owner
- **WHEN** a criterion is NOT MET
- **THEN** the summary SHALL list the finding with criterion id, seed, command, observed, expected, and the name of the change that owns the behaviour, and SHALL not propose a code patch

#### Scenario: Failed run is still reported
- **WHEN** the run stops early (budget, cap or crash)
- **THEN** the summary SHALL be written with the criteria that ran and the others as NOT MEASURED with the reason

### Requirement: Failures become spec updates
For each NOT MET or PARTIAL criterion the orchestrator SHALL open a spec update against the owning change (AGENTS.md section 7: artifacts first) before any code is changed, and SHALL re-run only that criterion afterwards. P23 SHALL record the re-run as an addendum with the same seed.

#### Scenario: Addendum
- **WHEN** a criterion is re-run after a spec update and fix
- **THEN** the report SHALL gain an addendum with the new commit ids, the same seed and the new verdict, and the old verdict SHALL stay in the file

#### Scenario: No silent edit
- **WHEN** a report file is modified after its first write
- **THEN** the change SHALL appear as an addendum section and a test comparing the original text prefix SHALL pass
