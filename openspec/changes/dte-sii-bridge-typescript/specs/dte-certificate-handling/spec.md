# Capability: dte-certificate-handling

## ADDED Requirements

### Requirement: Certificate loaded by S3 reference
The bridge SHALL load the digital certificate as a PKCS#12 keystore from an S3 object identified by
the `certificate.bucket` and `certificate.key` fields of the payload, and SHALL extract both the
X.509 certificate and its private key from the first keystore alias, matching the behaviour of the
superseded Java `obtenerCertificado` / `obtenerLlavePrivada` pair.

#### Scenario: Certificate loaded successfully
- **WHEN** an operation is invoked with a valid S3 reference and the correct password
- **THEN** the bridge SHALL extract the X.509 certificate and private key and proceed

#### Scenario: Certificate object does not exist
- **WHEN** the referenced S3 object is missing
- **THEN** the bridge SHALL fail with `CERTIFICATE_ERROR` stating that the certificate could not be
  retrieved, without revealing the password

#### Scenario: Wrong certificate password
- **WHEN** the supplied password does not open the keystore
- **THEN** the bridge SHALL fail with `CERTIFICATE_ERROR` and SHALL NOT retry with any other value

### Requirement: Certificate password accepted in plain or legacy-encrypted form
The bridge SHALL accept the certificate password either as plain text in the payload field
`certificate.password`, or as a legacy-encrypted value in `certificate.encryptedPassword`
accompanied by `certificate.encryptionSeed`. The legacy form SHALL be decrypted with the same
algorithm as the superseded Java implementation: Triple DES in ECB mode with PKCS#5 padding, using
the first 24 bytes of the MD5 digest of the seed as key material, over a Base64 payload.

#### Scenario: Plain password supplied
- **WHEN** `certificate.password` is present and it is the only password form in the payload
- **THEN** the bridge SHALL use it directly

#### Scenario: Legacy encrypted password supplied
- **WHEN** `certificate.encryptedPassword` and `certificate.encryptionSeed` are present
- **THEN** the bridge SHALL decrypt the password and obtain the same plain text the Java
  implementation produces for the same inputs

#### Scenario: Both forms supplied
- **WHEN** more than one of the plain, legacy-encrypted and secret-reference password forms is present
- **THEN** the bridge SHALL reject the invocation with `VALIDATION_ERROR` rather than guess

### Requirement: Secret-reference password form
The bridge SHALL additionally accept the certificate password as a Secrets Manager reference in
`certificate.secretArn`, reading the password with its own IAM identity at the moment it is needed.
Any operation that enqueues work SHALL require this form, because a queue consumer must be able to
authenticate later without a secret travelling through the queue.

#### Scenario: Secret reference resolved
- **WHEN** an operation is invoked with `certificate.secretArn`
- **THEN** the bridge SHALL read the password from Secrets Manager and SHALL NOT require it in the
  payload

#### Scenario: Dispatch without a secret reference
- **WHEN** `dispatchEnvelope`, or `signDocument` with `dispatch: true`, is invoked with a plain or
  legacy-encrypted password and no `certificate.secretArn`
- **THEN** the bridge SHALL reject the invocation with `VALIDATION_ERROR` stating that dispatch
  requires a secret reference

#### Scenario: Secret cannot be read
- **WHEN** the referenced secret does not exist or IAM denies access
- **THEN** the bridge SHALL fail with `CERTIFICATE_ERROR` naming the reference, and SHALL NOT include
  the reference's value in the error

### Requirement: Certificate secrets are never disclosed
The bridge SHALL NOT log, echo in a response, publish in a queue message, or include in an error
message: the certificate password, the encryption seed, the private key, the raw keystore bytes, or
the full signed document. Log entries SHALL be structured JSON, and payload fields SHALL be redacted
before any logging of the invocation event.

#### Scenario: Invocation event is logged
- **WHEN** an operation logs that it was invoked
- **THEN** the log entry SHALL contain the operation name, `correlationId`, emitter RUT, document
  type and folio, and SHALL NOT contain the certificate password, seed or private key

#### Scenario: Certificate failure is reported
- **WHEN** a certificate operation fails
- **THEN** the error message returned and logged SHALL NOT contain the password or any key material

### Requirement: Certificate expiry is checked before use
The bridge SHALL verify that the certificate's validity window covers the current time before
signing, and SHALL refuse to sign with an expired or not-yet-valid certificate.

#### Scenario: Expired certificate
- **WHEN** the loaded certificate's `notAfter` is in the past
- **THEN** the bridge SHALL fail with `CERTIFICATE_ERROR` naming the expiry date and SHALL NOT sign

#### Scenario: Certificate near expiry
- **WHEN** the loaded certificate expires within 30 days
- **THEN** the bridge SHALL emit a warning log entry and SHALL proceed with the operation

### Requirement: Emitter RUT is derived from the certificate
The bridge SHALL derive the signer RUT from the certificate subject, as the superseded
`Utilities.getRutFromCertificate` did, and SHALL use it as the `RutEnvia` value when submitting to
the SII.

#### Scenario: RUT present in the certificate
- **WHEN** the certificate subject carries the serial number attribute holding the RUT
- **THEN** the bridge SHALL extract it and use it as the sender RUT

#### Scenario: RUT absent from the certificate
- **WHEN** no RUT can be derived from the certificate subject
- **THEN** the bridge SHALL fail with `CERTIFICATE_ERROR` and SHALL NOT substitute the emitter RUT

### Requirement: Per-container certificate cache
The bridge SHALL cache the parsed certificate and private key in the warm container, keyed by the S3
object identity including its ETag, so repeated invocations for the same certificate do not re-read
S3. The cache SHALL hold at most a bounded number of certificates and SHALL NOT be written to disk.

#### Scenario: Second invocation with the same certificate
- **WHEN** a warm container handles a second invocation referencing the same S3 object and ETag
- **THEN** the bridge SHALL reuse the cached key material and SHALL NOT download the object again

#### Scenario: Certificate replaced in S3
- **WHEN** the S3 object has been replaced and its ETag differs from the cached entry
- **THEN** the bridge SHALL download and parse the new certificate

#### Scenario: Cache is memory only
- **WHEN** the function's filesystem is inspected after an invocation
- **THEN** no keystore, private key or password SHALL have been written to `/tmp` or any other path

### Requirement: Buckets are pinned
The bridge SHALL read certificates only from the bucket named by `CERTIFICATE_BUCKET` and SHALL read
and write archived envelopes only in the archive bucket. A request or queue message naming any other
bucket, or a key that is absolute or contains `..`, SHALL be refused with `VALIDATION_ERROR` before
any S3, Secrets Manager or SII call. When `CERTIFICATE_BUCKET` is unset the bridge SHALL read nothing.

#### Scenario: Foreign bucket
- **WHEN** a payload or queue message names a bucket other than the pinned ones
- **THEN** the bridge SHALL refuse it before any collaborator is called
