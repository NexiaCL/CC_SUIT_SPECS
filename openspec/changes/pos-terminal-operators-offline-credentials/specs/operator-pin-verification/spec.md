# Capability: operator-pin-verification

`pos-core/src/operators/{pin,lockout}.ts` and the scrypt adapters. Design D4, D5. Format and vectors from P05 D4.

## ADDED Requirements

### Requirement: The verifier format is parsed strictly
`parseVerifier` SHALL accept only `scrypt$N=<int>,r=<int>,p=<int>$<salt>$<hash>` with `N` a power of two from 1,024 to 1,048,576, `r` 1 to 16, `p` 1 to 4, a 16-byte base64url salt and a 32-byte base64url hash, and SHALL throw `VERIFIER_INVALID` otherwise.

#### Scenario: Valid default string
- **WHEN** the P05 vector string for PIN `483920` is parsed
- **THEN** it SHALL give `N` 32768, `r` 8, `p` 1, a 16-byte salt and a 32-byte hash

#### Scenario: Invalid strings
- **WHEN** the 4 invalid strings of the P05 vectors file (wrong prefix, `N` not a power of two, salt of 15 bytes, hash of 31 bytes) and 6 more (empty, `N` 512, `N` 2,097,152, `r` 0, `p` 5, extra `$` segment) are parsed
- **THEN** each SHALL throw `VERIFIER_INVALID`

### Requirement: Verification with the contract vectors
`verifyPin(pin, verifier, scrypt)` SHALL derive with the string's own parameters, compare all 32 bytes without an early exit and return a boolean. It SHALL return true for the vector PINs and false for any other.

#### Scenario: Vectors through Node scrypt
- **WHEN** PIN `483920` is checked against `scrypt$N=32768,r=8,p=1$AAECAwQFBgcICQoLDA0ODw$zTXJLH7dC5ccu9ddBnpYBlNsSIonv8xACaTbuOeKKAc` and PIN `0000` against `...$8lgyWvFmUnPn8WM87XfdGJ2fg3KkrluP7lNPb8UUrrQ`
- **THEN** both SHALL be true, and `483921` and `0001` SHALL be false

#### Scenario: Same vectors through the browser adapter
- **WHEN** the Vitest suite runs the same two checks with the `@noble/hashes` adapter
- **THEN** both SHALL be true

#### Scenario: Vectors file
- **WHEN** the test reads `services/sync/contracts/operator-verifier/vectors.json`
- **THEN** every valid vector SHALL verify and every invalid string SHALL be refused, and a test SHALL fail if the file is absent in the acceptance run

#### Scenario: Constant-time comparison
- **WHEN** a static test inspects the compare function
- **THEN** it SHALL use a loop over all bytes accumulating a difference, with no `===` on hash text and no early `return` inside the loop

#### Scenario: Input outside 4 to 8 digits
- **WHEN** the PIN is `123`, `123456789`, `12a456` or empty
- **THEN** the sign-in SHALL be refused with the standard refusal and `derive` SHALL not be called

#### Scenario: Time on the reference
- **WHEN** the labelled test `operator-pin-time` runs one derivation with `N` 32768
- **THEN** it SHALL print the elapsed milliseconds and fail only above 2,000 ms (placeholder)

### Requirement: Local lockout
A failure SHALL reset the count when the previous failure is more than 86,400 s old, then add 1. From 5 failures the operator SHALL be locked for `min(900, 30 x 2^(n-5))` seconds, a locked attempt SHALL be refused without hashing, a success SHALL clear the counter, and the login PIN and the supervisor PIN SHALL have separate counters.

#### Scenario: Lock schedule
- **WHEN** failures 1 to 11 occur one after another at the moments the locks end
- **THEN** the lock lengths SHALL be 0, 0, 0, 0, 30, 60, 120, 240, 480, 900, 900 seconds

#### Scenario: Locked attempt is not hashed
- **WHEN** an attempt arrives 10 s into a 30 s lock
- **THEN** the outcome SHALL be `LOCKED` with 20 seconds left and `derive` SHALL not be called

#### Scenario: Success clears
- **WHEN** 4 failures are followed by a correct PIN
- **THEN** `getAttemptState` SHALL show 0 failures and no lock

#### Scenario: Old failures forgotten
- **WHEN** 4 failures occurred 2 days ago and one more occurs now
- **THEN** the count SHALL be 1

#### Scenario: Clock moved back
- **WHEN** the clock is set 1 hour back during a 900 s lock
- **THEN** the attempt SHALL still be refused until the original `lockedUntil`

#### Scenario: Separate supervisor counter
- **WHEN** an operator has 5 login failures and then a supervisor PIN is tried
- **THEN** the supervisor attempt SHALL NOT be locked and its counter SHALL be stored under `<operatorId>#sup`

### Requirement: One refusal text
A wrong PIN, a malformed PIN and an operator that cannot sign in SHALL show the same text `operator.error.notAccepted`; only `LOCKED` and `SNAPSHOT_EXPIRED` SHALL show their own texts.

#### Scenario: Same text
- **WHEN** a wrong PIN, a 3-digit PIN and an operator with an invalid verifier are tried
- **THEN** the three rendered texts SHALL be identical

### Requirement: No secret in logs or errors
The PIN, the verifier text and the salt SHALL not appear in any log call, error text or serialised state.

#### Scenario: Spy logger
- **WHEN** a sign-in succeeds and another fails
- **THEN** no log call or error SHALL contain the PIN, the verifier or the salt
