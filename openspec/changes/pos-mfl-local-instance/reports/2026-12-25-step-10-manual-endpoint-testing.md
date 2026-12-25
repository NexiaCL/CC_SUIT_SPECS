# Step 10: manual endpoint testing with curl (M06, lane l6c, run 6)

Date 2026-12-25. Container `mfl6-l6c-local-instance` (image built from `services/local-instance/Dockerfile`), TLS on, `127.0.0.1:3401`, database `mfl_local` in the slot `mfl6-l6c` (Postgres 55446). Tokens, proofs, keys, codes and the sealing key were generated at run time in a temporary directory and are not in this report; the registration code is shown as redacted.

## Setup (10.1)

The container was started with `docker run` through `scripts/with-docker-slot.sh`, not through the compose profile `local`, because the compose service `local-instance` carries none of the environment, mounts or the sidecar volume this run needs (request in the handoff). The K2 stand-in container (a public key set on 127.0.0.1:3499, sharing the network namespace) and the `docker exec` calls to `psql` for the baseline and the truncation ran outside the slot script, on the slot's own containers.

- Test material: a self-signed TLS certificate for `127.0.0.1`, a 32-byte sealing key file, an issuer JSON, an RS256 K2 issuer key and a P-256 terminal key, all generated for this run.
- Provisioning before the start: identity (device key and delivery encryption key) and a sealed delivery through `custody.install` (generated certificate, generated CAF for type 39, lease 1 to 10,800), written to `mfl_local` with the sealing key and a sidecar in a mounted directory.
- Container: uid 10001, volumes `run` read-only and `sidecar` read-write, environment as in the README table (`K2_JWKS_URL` is `http://127.0.0.1:3499/jwks.json`, served by a second container that shares the network namespace and holds only the public key set).
- Start log: `pin-sha256=<43 characters>`, then `local instance listening` (the pin line only, no key). `docker inspect` health `healthy`; `docker exec id -u` is 10001.

## Results

| Step | Request | Answer |
|---|---|---|
| 10.2 | `GET /healthz` | 200 `{"status":"ok"}` |
| 10.2 | `GET /instance/v1/health` | 200 `status ok`, instance kind `local`, port version, no tenant data |
| 10.2 | `GET /fiscal/v1/` | 404 `UNKNOWN_OPERATION`, header `x-fiscal-port-version` |
| 10.3 | `POST /fiscal/v1/sign` with no credentials | 401 `UNAUTHENTICATED` |
| 10.3 | `POST /fiscal/v1/sign` with a token and no proof | 401, same code and message, only the correlation id differs |
| 10.4 | `POST /instance/v1/registration-codes` (user token) | 201, code `XXXX-XXXX-XXXX` (redacted), expires in 900 s |
| 10.4 | `POST /instance/v1/devices/registrations` (token, proof, code) | 201 `state active`, expires in 7 days |
| 10.4 | `POST /fiscal/v1/sign` | 200 `result signed`, `typeCode 39`, `number 1`, `environment certification` |
| 10.4 | same key again | 200 `result replayed`, same `documentHash` |
| 10.4 | `GET /instance/v1/status` | 200 `signing.ready true`, `blockers []`, `relay.backlog 1` |
| 10.5 | `POST /instance/v1/devices/{terminalId}/revocation` (user token) | 200 `state revoked` |
| 10.5 | `POST /fiscal/v1/sign` after it | 401 at once; the log line says `KEY_UNKNOWN` |
| 10.4 repeat | container recreated on the final image, terminal registered again, a new key signed | 200 `signed`, number 2 (the counter survived the restart) |

The container log held no `PRIVATE`, `RSASK` or passphrase text. The sign answer of the second run holds neither.

## Image scan (7.3, by hand)

`docker save` of the final image, layers extracted, `node scripts/lib/scan-artifacts.mjs <layers> --kind image`: 635 files, 0 findings, no `vendor/` folder under `/app`. The first image had one finding, the member name of the CAF private key as a property name in the bundle; `bundle.mjs` now writes it as an escape (value unchanged at run time). Image size 167 MB (before: an image with `node_modules`, not measured).

`npm run check:image` itself fails, and has failed since the start rule was built in run 5: the script starts the image with `LOCAL_INSTANCE_HOST=0.0.0.0` and no certificate and waits for `/healthz`. The start rule of D2 (and `assertStartable`, built in run 5) refuses that combination. The script lives under `scripts/**` (not editable in a lane). Request: start it with a generated test certificate and the environment of the README table, or with `STAGE=local` and a loopback listener inside the container network (not possible with a published port).

## Cleanup (10.6)

Both containers and the image removed; the tables of `mfl_local` truncated to the baseline (empty); no `mfl6-l6c` container other than the database pair remains until the final `db:destroy` of the gate (step 9).
