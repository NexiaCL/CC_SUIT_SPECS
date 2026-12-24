## Why

The cashiers of a customer, their roles and their PINs can only be created today by calling the operator directory API of the POS sync service (`/pos/v1`) with a tenant administrator token, or with a shell script. The customer's own administrator, who already manages stores and terminals in the customer console (`CC_SUIT_TENANT_ADMIN/frontend`), has no screen for it, so a customer cannot start selling without help from the vendor. The service is deployed per customer since `pos-sync-service-aws-deploy`, and its CORS already allows the origin of the customer console, so the screen is the missing half.

## What Changes

- A section **Operadores** in the customer console, for the role `tenant_admin`: list operators (active or inactive), create, edit (name, roles, stores), reset PIN and supervisor PIN, deactivate and reactivate.
- Role management in the same section: list, create and edit a role with its permissions (from the closed list the terminal knows) and its five limits, and a one-click creation of the three default roles (`cashier`, `supervisor`, `manager`) for a new customer.
- The snapshot lifetime setting (`snapshotTtlHours`) next to the roles.
- The console learns the address of the POS service of its customer: a new key `posSyncBaseUrl` in `config.json`, and its origin in the `connect-src` of the Content-Security-Policy of the customer stage. The ADMIN provisioning run writes both for the customer when the pinned release names `pos-sync`, and a customer that is already deployed receives them through its release update. The screen is hidden when the key is absent.
- PINs are typed once in a dialog, sent over TLS and kept by no model, service, storage, URL, toast or log (the rule already used for the terminal enrolment PIN).
- Out of scope: the device revocation list (stays API only), a per-operator audit view, import of operators from a file, and the iOS origin of the terminal.

## Capabilities

### New Capabilities

- `tenant-console-operators`: the screens of operators, roles and snapshot lifetime of the customer console, their rules (PIN handling, versioned edits, limits, errors, accessibility, languages) and the access to them.
- `tenant-console-pos-service-origin`: how the console receives the address of the POS service of its customer (`posSyncBaseUrl` and its CSP origin), written by the ADMIN provisioning run, including the update of a customer that already exists.

### Modified Capabilities

None. The main specs folder is empty; the console capabilities are still inside their changes (`pos-tenant-admin-console-web`), and this change only adds to them.

## Impact

- `CC_SUIT_TENANT_ADMIN/frontend`: a new feature folder `operators/` (API service, pages, dialogs), the route and the sidebar entry, `AppConfig`, `config.json` of the dev setup, the strings `es-CL` and `en`, unit tests and an E2E spec. The `core` and `shared/ui` copies shared with the other consoles are not changed.
- `CC_SUIT_ADMIN/backend`: the shared site step (`createSiteStackStep`) for the tenant console writes `posSyncBaseUrl` and the CSP origin; the release update plan runs the console step again when `pos-sync` is added to a customer; tests, `docs/deploy.md`.
- `CC_SUIT_POS/services/sync`: no code change. It already serves `/pos/v1` with the CORS origin of the console. The script `scripts/pos-operators.sh` stays as the headless path.
- Depends on `pos-sync-service-aws-deploy` (deployed) and on the Stitch layout of the console (`tenantadmin-stitch-layout`, branch `feature/tenantadmin-stitch-layout`).
- Risk: the console stage is redeployed for each customer that gets the screen; a customer without `pos-sync` keeps today's console unchanged.
