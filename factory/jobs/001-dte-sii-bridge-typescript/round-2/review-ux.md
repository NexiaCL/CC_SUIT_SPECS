VERDICT: PASS

n/a - no frontend changes.

`targetRepos` is `[dte-sii-bridge]`, a backend-only service with `kind: backend` in
`factory/config.yaml`. No repo with `kind: frontend` is in scope: the architect ruled `cc-frontend`
out of this job (PDF rendering is deferred to a separate frontend change, and the POS currently
obtains boletas from a third-party WebSocket provider rather than from this bridge).

The service exposes no user interface. Its callers are the consuming platform over Lambda invoke or
a private API Gateway route with an API key.

One UX-adjacent obligation does fall on this job and is covered by the capability specs rather than
by this review: the signing response must carry every field the printed document needs — the 36
fields the legacy `.jrxml` layouts consume, plus the TED and the PDF417 image — so the frontend can
render without a second call. That is AC-65 and task 8.5, verified by QA against a committed field-set
fixture derived from the legacy templates.
