## ADDED Requirements

### Requirement: The terminal default clock is the system clock
The terminal assembly SHALL bind `CLOCK_PORT` to a clock whose `nowIso()` reads the system time and whose `monotonicMs()` never decreases. `FakeClock` SHALL be used only by tests that inject it.

#### Scenario: Time moves
- **WHEN** the clock is read twice with time passing between the reads
- **THEN** the second `nowIso()` SHALL be later than the first and the value SHALL parse as an ISO 8601 UTC timestamp

#### Scenario: Monotonic without a performance timer
- **WHEN** the environment has no `performance` object and the wall clock goes backwards
- **THEN** `monotonicMs()` SHALL not return a smaller value than before

#### Scenario: Default binding
- **WHEN** `CLOCK_PORT` is resolved from the terminal root injector
- **THEN** it SHALL NOT be a fake

### Requirement: Prices are read at the real time
Checkout SHALL price a scan at the time given by the bound clock.

#### Scenario: QA-shaped catalogue
- **WHEN** the replica holds a price list valid from 2026-12-01, a tenant assignment from 2026-12-15 and an entry of 2900 valid from 2026-12-24, and the clock reads 2026-12-24 or later
- **THEN** scanning its barcode SHALL add a line priced 2900

#### Scenario: Frozen clock regression
- **WHEN** the same catalogue is scanned with a clock frozen at 2026-01-01
- **THEN** the scan SHALL fail with `PRICE_UNAVAILABLE`
