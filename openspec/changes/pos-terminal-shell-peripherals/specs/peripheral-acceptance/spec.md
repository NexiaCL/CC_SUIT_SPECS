# Capability: peripheral-acceptance

What "works" means on the reference terminal. Rationale in `design.md` D4 and D5. All hardware runs are tagged `@hardware`, excluded from `verify`, and run with `npm run test:hardware` and a hardware profile.

## ADDED Requirements

### Requirement: 200 consecutive repetitions per device cycle without a restart
For each device whose gate is open, the runner SHALL execute its scripted cycle 200 times in a row on the reference terminal with no manual restart and SHALL report repetitions completed, failures with their `DevicePortError` code, and the elapsed time. The cycles are: print one short test slip, scan a fixed set of 10 codes, weigh the reference weight, open the drawer, payment handshake with one approved and one declined scripted outcome per repetition pair. The report SHALL state that 200 clean repetitions bound the per-cycle failure rate below about 1.5% (3 divided by 200) at 95% confidence and SHALL NOT call the result reliability.

#### Scenario: Clean run
- **WHEN** 200 printer repetitions complete with 0 failures and 0 restarts
- **THEN** the report row SHALL read `200/200, 0 failures, 0 restarts` with the elapsed time and the device id

#### Scenario: One failure
- **WHEN** repetition 137 fails with `TIMEOUT`
- **THEN** the cycle SHALL be NOT MET, the report SHALL name repetition 137 and the code, and the run SHALL continue to 200 to count all failures

#### Scenario: Runner refuses without a profile
- **WHEN** `npm run test:hardware` runs with no `HARDWARE_PROFILE`
- **THEN** it SHALL exit 2 with a message naming the variable

#### Scenario: Control run with fakes
- **WHEN** the same runner runs 200 repetitions with the fake devices
- **THEN** it SHALL report `200/200` for every port (proves the harness, not the hardware) and the report SHALL label it CONTROL

### Requirement: Fault cases end in the documented error and recover
For each device the runner SHALL inject each fault of its row (printer paper out and cover open; scale unstable and no reading; scanner device removed; payment terminal declined and timeout; drawer no answer) 20 times, and each SHALL end in the `DevicePortError` code of `design.md` D3 and the next call without the fault SHALL succeed with no restart.

#### Scenario: Paper out recovers
- **WHEN** paper is removed, a print is attempted 20 times, and paper is replaced
- **THEN** each attempt SHALL reject with `PAPER_OUT` and the next print SHALL succeed

#### Scenario: Unplugged scanner
- **WHEN** the scanner is unplugged and plugged back
- **THEN** scans SHALL resume without restarting the shell

#### Scenario: Garbage from the device
- **WHEN** a scripted device answer is malformed
- **THEN** the call SHALL reject with a `DevicePortError` and no unhandled exception SHALL reach the app

### Requirement: Criterion 8 is measured on the reference terminal
The runner SHALL measure, over 1,000 scans through the real scanner adapter and the checkout screen, the time from the scan event to the line shown, and SHALL report p50, p95 and maximum in milliseconds, the terminal model, the shell and the catalogue size. The target SHALL be read from the single configuration file of the acceptance run (placeholder 150 ms, OQ-16) and the verdict SHALL be MET or NOT MET against that value only, with the label PLACEHOLDER when the value was not set by the user.

#### Scenario: Numbers present
- **WHEN** the run finishes
- **THEN** the report SHALL hold 1,000 samples counted, p50, p95, maximum and the target with its source

#### Scenario: Browser value is not substituted
- **WHEN** the P23 report holds a browser measurement and this change's report exists
- **THEN** criterion 8 SHALL cite the reference-terminal numbers and label the browser numbers as a pre-measurement

### Requirement: Reports state environment and exclusions
Every report SHALL name the date, the commit id, the shell and runtime and version, the OS, each device with model and connection, each driver version, the repetition counts, the seeds, and anything not run with the reason. A device whose gate is closed SHALL appear as `NOT RUN (gate closed)`.

#### Scenario: Closed gate shown
- **WHEN** the scale gate is closed
- **THEN** the report SHALL list the scale as `NOT RUN (gate closed)` and SHALL not give a result for it

#### Scenario: Report has no secret or card data
- **WHEN** the report is scanned for 13 to 19 digit Luhn-valid runs, PEM markers and the `d` member of a JWK
- **THEN** none SHALL be found
