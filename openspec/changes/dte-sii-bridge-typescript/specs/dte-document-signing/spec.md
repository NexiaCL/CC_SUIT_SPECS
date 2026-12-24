# Capability: dte-document-signing

## ADDED Requirements

### Requirement: Supported document types
The bridge SHALL build and sign boletas of SII type 39 (boleta electrónica afecta) and 41 (boleta
electrónica exenta), and DTEs of SII type 33 (factura electrónica), 34 (factura no afecta o exenta),
52 (guía de despacho), 56 (nota de débito) and 61 (nota de crédito). Any other type SHALL be
rejected.

#### Scenario: Boleta type requested
- **WHEN** `signDocument` is invoked with document type 39 or 41
- **THEN** the bridge SHALL build the document against the SII boleta schema

#### Scenario: DTE type requested
- **WHEN** `signDocument` is invoked with document type 33, 34, 52, 56 or 61
- **THEN** the bridge SHALL build the document against the SII DTE schema

#### Scenario: Unsupported type requested
- **WHEN** `signDocument` is invoked with a document type outside the supported set
- **THEN** the bridge SHALL reject it with `VALIDATION_ERROR` naming the unsupported type

### Requirement: Document built from the payload
The bridge SHALL assemble the document from payload data only: `IdDoc` (type, folio, issue date,
payment and transfer indicators), `Emisor`, `Receptor`, `Totales`, line items, references, payments,
and free text. It SHALL NOT read emitter, branch, tax-rate or document-type data from any database.

#### Scenario: Complete document assembled
- **WHEN** the payload carries emitter, receiver, totals and at least one line item
- **THEN** the bridge SHALL produce a document whose values match the payload exactly

#### Scenario: Document identifier format
- **WHEN** a boleta is assembled
- **THEN** its document `ID` attribute SHALL follow the `N<folio>T<tipo>` form used by the
  superseded implementation

#### Scenario: Type 52 without transfer data
- **WHEN** a type 52 guía de despacho is requested without the transfer indicators the SII requires
- **THEN** the bridge SHALL reject it with `VALIDATION_ERROR` before signing

### Requirement: Monetary amounts are taken, not recomputed
The bridge SHALL use the net, exempt, tax and total amounts supplied in the payload, and SHALL NOT
recalculate them from line items or from a tax rate. It SHALL verify internal consistency and reject
documents whose totals do not agree with their line items.

The consistency check SHALL use a tolerance of **1 Chilean peso per document**: a document is
consistent when the absolute difference between each declared total and the figure computed from its
line items is at most 1. The tolerance exists because the SII's tax amounts are rounded to whole
pesos.

#### Scenario: Totals agree exactly
- **WHEN** each declared total equals the figure computed from the line items
- **THEN** the bridge SHALL accept them unchanged

#### Scenario: Totals differ within the rounding tolerance
- **WHEN** a declared total differs from the computed figure by exactly 1 peso
- **THEN** the bridge SHALL accept the declared total unchanged and SHALL NOT recompute it

#### Scenario: Totals differ beyond the rounding tolerance
- **WHEN** a declared total differs from the computed figure by more than 1 peso
- **THEN** the bridge SHALL reject the document with `VALIDATION_ERROR` reporting both figures, and
  SHALL NOT silently correct either

### Requirement: TED generated with the CAF
The bridge SHALL generate the electronic stamp (TED) by assembling the `DD` block from the document
data and the CAF supplied in the payload, and signing it with the CAF private key using
SHA1withRSA, emitting the result as the `FRMT` element. The CAF SHALL be supplied as XML in the
payload and SHALL NOT be fetched from a database.

#### Scenario: TED generated
- **WHEN** a valid CAF covering the requested folio is supplied
- **THEN** the bridge SHALL produce a TED whose `FRMT` verifies against the CAF public key

#### Scenario: Folio outside the CAF range
- **WHEN** the requested folio falls outside the authorised range of the supplied CAF
- **THEN** the bridge SHALL fail with `CAF_ERROR` naming the folio and the CAF range, and SHALL NOT
  stamp the document

#### Scenario: CAF document type mismatch
- **WHEN** the CAF authorises a different document type than the one requested
- **THEN** the bridge SHALL fail with `CAF_ERROR` and SHALL NOT stamp the document

### Requirement: Enveloped XML signature
The bridge SHALL sign the stamped document with an enveloped XMLDSig signature using SHA-1 digests,
RSA-SHA1 signatures and the `REC-xml-c14n-20010315` canonicalisation method, with `KeyInfo`
carrying both `KeyValue` and `X509Data`, reproducing the signature profile the SII accepts from the
superseded implementation.

#### Scenario: Signature applied
- **WHEN** a stamped document is signed
- **THEN** the output SHALL carry a `Signature` element referencing the document element and
  verifying against the certificate public key

#### Scenario: Signature algorithms are fixed
- **WHEN** the signature is produced
- **THEN** the digest method SHALL be SHA-1 and the signature method SHALL be RSA-SHA1, and these
  SHALL NOT be configurable by the caller

### Requirement: ISO-8859-1 encoding is preserved end to end
Every XML document the bridge produces, stores or transmits SHALL be encoded in ISO-8859-1, and the
bridge SHALL NOT convert document bytes to UTF-8 at any point of the signing pipeline.

The one deliberate exception is the digest input. Canonical XML 1.0
(`REC-xml-c14n-20010315`) defines its output as UTF-8 octets, and XMLDSig digests that octet stream,
so `DigestValue` SHALL be SHA-1 over the UTF-8 octets of the canonicalised referenced element. This
is not a violation of the rule above: the document bytes remain ISO-8859-1, and digesting the
ISO-8859-1 bytes instead would make every accented document fail verification by any standard
verifier, including the SII's.

#### Scenario: Document with accented characters
- **WHEN** a document carries characters such as `ñ`, `á` or `°` in a name, address or item
  description
- **THEN** the signed XML SHALL declare `ISO-8859-1`, those characters SHALL each occupy a single
  byte in the output (`0xF1`, `0xE1`, `0xB0`), no UTF-8 lead byte SHALL appear, and the signature
  SHALL verify

#### Scenario: Digest input is the canonical octet stream
- **WHEN** a signed document's `DigestValue` is recomputed independently
- **THEN** it SHALL equal SHA-1 over the UTF-8 octets of the canonicalised referenced element, and
  SHALL NOT equal the digest of that element's ISO-8859-1 bytes

#### Scenario: Byte equivalence with the legacy output
- **WHEN** the same document input is signed by the bridge and by the superseded Java service with
  the same certificate, CAF and timestamp
- **THEN** the canonicalised signed payloads SHALL be byte-identical

### Requirement: Three verifications before returning
Before returning a signed document, the bridge SHALL verify the stamp, the schema conformance
against the official SII XSD, and the XML signature — the equivalent of `verifyTimbre`,
`verifyXML` and `verifySignature` in the superseded implementation — and SHALL fail the operation if
any of them does not pass.

#### Scenario: All verifications pass
- **WHEN** stamp, schema and signature all verify
- **THEN** the bridge SHALL return the signed document together with its TED

#### Scenario: Schema verification fails
- **WHEN** the assembled document does not validate against the SII XSD
- **THEN** the bridge SHALL fail with `SIGNATURE_ERROR` reporting the schema violation and SHALL NOT
  return or enqueue the document

#### Scenario: Stamp verification fails
- **WHEN** the generated stamp does not verify against the CAF
- **THEN** the bridge SHALL fail with `CAF_ERROR` and SHALL NOT return or enqueue the document

### Requirement: Signing is pure and side-effect free
A `signDocument` invocation SHALL NOT submit anything to the SII, SHALL NOT write to the dispatch
queue unless the caller requested dispatch explicitly, and SHALL NOT mutate any stored state. The
only permitted write is the claim-check object that carries a signed document too large to return
inline, and it SHALL be written under a response prefix distinct from the envelope archive, so it is
never mistaken for a folio claim.

#### Scenario: Sign without dispatch
- **WHEN** `signDocument` is invoked with `dispatch: false` or without the flag
- **THEN** the bridge SHALL return the signed document and SHALL NOT enqueue or transmit it

#### Scenario: Sign and dispatch
- **WHEN** `signDocument` is invoked with `dispatch: true`
- **THEN** the bridge SHALL return the signed document and SHALL enqueue the envelope exactly once

### Requirement: Verification report states the schema mode
The signing result SHALL include `verifications.schemaMode`, with the value `structural` while the
official XSDs are not vendored and `xsd` once they are, so a caller can tell which validation ran.

#### Scenario: XSDs not vendored
- **WHEN** a document is signed and the XSDs are not vendored
- **THEN** `verifications.schemaMode` SHALL be `structural` and XSD conformance SHALL be reported as
  UNVERIFIED
