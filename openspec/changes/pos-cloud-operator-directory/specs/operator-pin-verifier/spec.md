# Capability: operator-pin-verifier

The format of the PIN verifier, its derivation in the cloud and the vectors that P06 uses to verify on the terminal. Design D4. Code in `services/sync/src/operators/verifier.ts`; vectors in `services/sync/contracts/operator-verifier/vectors.json`.

## ADDED Requirements

### Requirement: Verifier format and parameters
`deriveVerifier(pin, salt, params?)` SHALL return `scrypt$N=<N>,r=<r>,p=<p>$<salt>$<hash>` where salt and hash are base64url without padding, the default parameters are N 32768, r 8, p 1, the salt is 16 bytes and the hash is 32 bytes (a string of 89 characters with the defaults). `crypto.scrypt` SHALL be called with `maxmem` of 67,108,864 bytes. `parseVerifier(text)` SHALL return the parameters, the salt and the hash, or fail with `VERIFIER_INVALID` for a wrong prefix, an `N` that is not a power of two between 1,024 and 1,048,576, an `r` or `p` outside 1 to 16, a salt that is not 16 bytes or a hash that is not 32 bytes.

#### Scenario: Vector 1
- **WHEN** `deriveVerifier("483920", bytes 0x00 to 0x0f)` runs with the defaults
- **THEN** the result SHALL equal `scrypt$N=32768,r=8,p=1$AAECAwQFBgcICQoLDA0ODw$zTXJLH7dC5ccu9ddBnpYBlNsSIonv8xACaTbuOeKKAc` and have 89 characters

#### Scenario: Vector 2
- **WHEN** `deriveVerifier("0000", bytes 0x00 to 0x0f)` runs through the low-level function
- **THEN** the result SHALL equal `scrypt$N=32768,r=8,p=1$AAECAwQFBgcICQoLDA0ODw$8lgyWvFmUnPn8WM87XfdGJ2fg3KkrluP7lNPb8UUrrQ`

#### Scenario: Default maxmem would fail
- **WHEN** a test derives with the default `maxmem`
- **THEN** it SHALL fail with `ERR_CRYPTO_INVALID_SCRYPT_PARAMS`, which proves the explicit `maxmem` is needed

#### Scenario: Invalid strings
- **WHEN** `parseVerifier` receives the 4 invalid strings of the vectors file (wrong prefix, `N=1000`, salt of 15 bytes, hash of 31 bytes)
- **THEN** each SHALL fail with `VERIFIER_INVALID`

### Requirement: Verification is constant time
`verifyPin(pin, verifier)` SHALL derive with the parameters and salt of the string and compare the hashes with `crypto.timingSafeEqual`.

#### Scenario: Match and mismatch
- **WHEN** `verifyPin("483920", vector1)` and `verifyPin("483921", vector1)` run
- **THEN** the first SHALL be true and the second false, and the source SHALL contain no `===` comparison of hashes (lint rule or grep test)

### Requirement: PIN rules
`checkPinRules(pin)` SHALL accept only digits, length 4 to 8, refuse a PIN of one repeated digit and a PIN that is a straight ascending or descending run over its whole length.

#### Scenario: Table of PINs
- **WHEN** the rule runs over `4829`, `48392011`, `483`, `483920111`, `1111`, `123456`, `987654`, `12a456`, `135790`
- **THEN** it SHALL accept `4829`, `48392011` and `135790`, and refuse the other 6 with the reasons `TOO_SHORT`, `TOO_LONG`, `ALL_SAME`, `RUN`, `RUN`, `NOT_DIGITS` in that order of the refused entries (`483`, `483920111`, `1111`, `123456`, `987654`, `12a456`)

### Requirement: Vector file is the contract with the terminal
`vectors.json` SHALL hold `version` 1, the 2 derivation vectors, the 4 invalid strings and the parameter limits of `parseVerifier`, and SHALL contain no real PIN. The change SHALL NOT edit the file after merge except by a spec update.

#### Scenario: File content
- **WHEN** a contract test reads the file
- **THEN** it SHALL find `version` 1, 2 vectors, 4 invalid strings, and the recomputed vectors SHALL equal the stored ones
