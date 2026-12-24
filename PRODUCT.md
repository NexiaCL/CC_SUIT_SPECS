# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

- **Cashier (primary):** works a supermarket checkout in Chile. Scans first, needs speed, and often works with poor or no connectivity.
- **Store customer (primary viewer at the till):** the till screen may be visible to the shopper, who watches each scan to verify product, quantity, price and total from 1 to 2 m. The till must be legible to them and must never expose operator data, permissions, approvals, internal errors or the offline state. Confirmed by the user on 2026-12-22. Decided: one shared screen with a customer zone (no second monitor for now), and the store logo shown when idle.
- **Tenant admin and branch admin (primary):** customer staff who use the self-service console (`CC_SUIT_TENANT_ADMIN`) to manage stores, terminals, enrolment codes, users, roles and configuration. Cashier and branch admin are roles within a tenant.
- **Vendor support and sales staff (secondary):** use the platform admin (`CC_SUIT_ADMIN`) to create and manage tenants, entitlements, country profiles, support access and audit.

Inferred from `docs/pos-platform/`; confirmed by the user on 2026-12-22.

## Product Purpose

A multichannel, offline-first, multi-tenant SaaS point-of-sale platform. The first product is a supermarket checkout, sold first in Chile. Fiscal rules are country configuration, and Mexico is the likely second market.

Units, each in its own repo: product master (`CC_SUIT_MAESTRA`), POS terminal (`CC_SUIT_POS`), signing module (`CC_SUIT_MFL`), tenant console (`CC_SUIT_TENANT_ADMIN`), platform admin (`CC_SUIT_ADMIN`). This repo holds specs only, so this PRODUCT.md covers all of their UIs.

## Positioning

Per `docs/pos-platform/00-market-analysis.md` section 11.5: a scan-first till, a precise product model, and fiscal rules treated as country configuration. Mostly UNCONFIRMED inference.

## Operating Context

- Reference sizing example only: 4 stores with 6 terminals each, medium connectivity, stores that may or may not have a server.
- Checkout documents for the Chile profile: boleta, factura, nota de crédito.
- Card payments go through external payment terminals, so the POS keeps no card data (open).
- Hardware (scales, printers, scanners) is not defined.

## Capabilities and Constraints

- UIs are Angular, with Tailwind v4 in the web client; the till is Angular/Ionic.
- English-only technical artifacts (code, docs, tickets); UI language is not decided (open Q11).
- Open: scale, commercial model, extra currencies, data residency.

## Brand Commitments

- Stitch design tokens with light and dark themes exist for TENANT_ADMIN (see `stitch/`, `docs/design`).

## Evidence on Hand

- `docs/pos-platform/` (market analysis, functional and technical architecture, roadmap).
- `docs/design`, `stitch/` and `docs/stitch-screen-export.md`.
- No real customer testimonials, benchmarks or pricing on hand. Do not fabricate them.

## Product Principles

- Scan-first and fast at the till; offline is a normal state, not an error.
- Country rules are configuration, never hard-coded.
- Each customer's data stays inside its tenant.
- The till serves two readers at once: the cashier (speed) and the shopper (verification). Show the shopper only what is theirs.
- Consoles favour scanability and consistency over expression.

## Accessibility & Inclusion

Not established. Open decision.
