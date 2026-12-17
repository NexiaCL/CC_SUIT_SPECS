---
description: Frontend development standards, best practices, and conventions for the CC Suite micro-frontend platform — Angular 16/17, single-spa, SCSS, Ionic/Capacitor mobile apps.
globs: ["03-microFront/repos/**/*.{ts,html,scss}", "01-CC_Operaciones/**/*.{ts,html,scss}", "08-Recepcion/**/*.{ts,html,scss}", "10-Mermas/**/*.{ts,html,scss}"]
alwaysApply: true
---

# Frontend Standards — CC Suite

## Table of Contents

- [Overview](#overview)
- [Technology Stack](#technology-stack)
- [Project Structure](#project-structure)
- [Micro-Frontend Architecture](#micro-frontend-architecture)
- [Coding Standards](#coding-standards)
- [SCSS / Design System](#scss--design-system)
- [State Management](#state-management)
- [Auth & Security](#auth--security)
- [Multi-Tenant SaaS Patterns](#multi-tenant-saas-patterns)
- [Testing Standards](#testing-standards)
- [Mobile Standards](#mobile-standards)
- [Performance Best Practices](#performance-best-practices)
- [Development Workflow](#development-workflow)

---

## Overview

The CC Suite frontend is a **micro-frontend platform** orchestrated by **single-spa 5** with **Angular 16** as the primary framework (Angular 17 in `cc-config-front`). Each module is an independent deployable unit served at its own port locally and from S3/CloudFront in production.

---

## Technology Stack

### Shell / Orchestration
- **single-spa 5** — micro-frontend lifecycle orchestration
- **single-spa-layout** — declarative layout for route-to-MF mapping
- **SystemJS 6** — module loader (import maps)
- **Webpack 5** — bundler for root-config and all MFs
- **TypeScript** — required in all MFs

### MF Applications
- **Angular 16** (primary) / Angular 17 (`cc-config-front`)
- **single-spa-angular 8/9** — Angular adapter for single-spa
- **SCSS** — styles (no CSS Modules, no Tailwind in web MFs)
- **Angular CLI** — scaffolding and build

### Design System
- **cc-library-front** — shared SCSS variables, mixins, and component styles
- **Vite** — dev server for the design system (`:8080`)
- Consumed via `<link>` tag in `index.ejs` of root-config

### Mobile
- **Angular + Ionic** — UI components and native bridge
- **Capacitor** — native runtime (iOS / Android)
- **TailwindCSS** — utility styles for mobile apps only

### Auth
- **Keycloak** (EKS) — OIDC identity provider
- **keycloak-js** — browser adapter loaded in root-config
- **JWT Authorizer Lambda** — backend token validation

---

## Project Structure

```
03-microFront/repos/
├── cc-library-front/          # Design system (SCSS + assets) — :8080
├── cc-front-general/          # root-config shell — :9000
├── cc-auth-front/             # mf-cc-auth — :4206
├── cc-mf-header/              # mf-cc-header — :4201
├── cc-mf-footer/              # mf-cc-footer — :4202
├── cc-mf-aside-navbar/        # mf-cc-aside-navbar — :4203
├── cc-opeaciones-front/       # mf-cc-operaciones — :4204
├── cc-inventario-front/       # mf-cc-inventario — :4205
├── cc-oc-front/               # mf-cc-ordenes-compra — :4207
├── cc-config-front/           # mf-cc-configuracion — :4208 (Angular 17)
└── cc-mermas-front/           # mf-cc-mermas — :4210
```

Each MF follows the standard single-spa-angular layout:
```
<mf-repo>/
├── src/
│   ├── app/
│   │   ├── components/        # Reusable UI components
│   │   ├── pages/             # Route-level components
│   │   ├── services/          # Injectable services
│   │   ├── models/            # TypeScript interfaces and types
│   │   └── app.module.ts
│   ├── single-spa/
│   │   └── asset-url.ts
│   └── main.single-spa.ts     # single-spa lifecycle exports
├── webpack.config.js
└── angular.json
```

---

## Micro-Frontend Architecture

### Lifecycle Exports (required in every MF)

Every MF must export the three single-spa lifecycle hooks from `main.single-spa.ts`:

```typescript
import { singleSpaAngular } from 'single-spa-angular';
import { platformBrowserDynamic } from '@angular/platform-browser-dynamic';
import { AppModule } from './app/app.module';

const lifecycles = singleSpaAngular({
  bootstrapFunction: singleSpaProps =>
    platformBrowserDynamic().bootstrapModule(AppModule),
  template: '<mf-cc-<module>-root />',
  Router,
  NavigationStart,
  NgZone,
});

export const { bootstrap, mount, unmount } = lifecycles;
```

### Port Assignment

| MF | Port |
|----|------|
| cc-library-front | 8080 |
| cc-front-general (root) | 9000 |
| mf-cc-header | 4201 |
| mf-cc-footer | 4202 |
| mf-cc-aside-navbar | 4203 |
| mf-cc-operaciones | 4204 |
| mf-cc-inventario | 4205 |
| mf-cc-auth | 4206 |
| mf-cc-ordenes-compra | 4207 |
| mf-cc-configuracion | 4208 |
| mf-cc-mermas | 4210 |

### Import Map Rules

- The root-config `index.ejs` references each MF via SystemJS import map
- **Never hardcode** `localhost` or `127.0.0.1` in import maps — use environment-driven values
- Production must use a separately deployed `importmap.json` per environment (dev/qa/prod), not inlined in `index.ejs`

```json
// importmap.json (per environment)
{
  "imports": {
    "@cc/root-config": "https://cdn.example.com/root-config/main.js",
    "@cc/mf-cc-operaciones": "https://cdn.example.com/operaciones/main.js"
  }
}
```

### Shared Dependencies

Declare shared Angular/RxJS packages in `webpack.config.js` as externals to avoid loading duplicate frameworks:

```javascript
// webpack.config.js (each MF)
module.exports = (config) => {
  config.externals = ['@angular/core', '@angular/common', '@angular/router', 'rxjs'];
  return config;
};
```

---

## Coding Standards

### Naming Conventions

- **Components**: PascalCase — `InventoryListComponent`, `OrderDetailComponent`
- **Services**: PascalCase + `Service` suffix — `ProductService`, `AuthService`
- **Models/Interfaces**: PascalCase — `Product`, `OrderLine`, `UserProfile`
- **Variables/functions**: camelCase — `selectedProduct`, `handleSubmit`, `fetchOrders`
- **Constants**: UPPER_SNAKE_CASE — `MAX_PAGE_SIZE`, `DEFAULT_WAREHOUSE_ID`
- **Files**: kebab-case — `inventory-list.component.ts`, `order.service.ts`
- **SCSS classes**: BEM kebab-case — `order-card`, `order-card__title`, `order-card--selected`
- **Angular selectors**: `cc-<module>-<component>` — `cc-ops-order-card`, `cc-inv-product-table`

### Component Conventions

- **Always use standalone components** for new development (Angular 16+ standalone API)
- Use **OnPush change detection** by default
- Prefer **signals** for reactive state when targeting Angular 17+
- Keep components small — extract logic to services and pure functions

```typescript
// Good
@Component({
  selector: 'cc-inv-product-card',
  templateUrl: './product-card.component.html',
  styleUrls: ['./product-card.component.scss'],
  changeDetection: ChangeDetectionStrategy.OnPush,
  standalone: true,
  imports: [CommonModule, RouterModule],
})
export class ProductCardComponent {
  @Input({ required: true }) product!: Product;
  @Output() selected = new EventEmitter<Product>();
}
```

### TypeScript Requirements

- **Strict mode** enabled in every MF (`"strict": true` in `tsconfig.json`)
- No `any` — use proper types or `unknown` with type guards
- Always type HTTP responses: `this.http.get<Product[]>('/api/products')`
- Use `readonly` for properties that should not be mutated after initialization

### Service Layer

- All HTTP calls go through Angular services — never call `HttpClient` from components
- Services use `inject()` (Angular 14+ functional injection) for new code
- Handle errors at the service level and rethrow typed errors

```typescript
@Injectable({ providedIn: 'root' })
export class ProductService {
  private readonly http = inject(HttpClient);
  private readonly apiUrl = inject(API_URL_TOKEN);

  getProducts(warehouseId: string): Observable<Product[]> {
    return this.http.get<Product[]>(`${this.apiUrl}/products`, {
      params: { warehouseId },
    }).pipe(
      catchError((err) => {
        console.error('Failed to fetch products:', err);
        return throwError(() => new Error('Unable to load products'));
      })
    );
  }
}
```

---

## SCSS / Design System

- **cc-library-front** is the single source of truth for design tokens (colors, spacing, typography)
- Import shared variables/mixins — never redeclare design tokens inside a MF
- Use BEM methodology for component class names
- Do **not** use inline styles or `[style]` bindings in Angular templates — use CSS classes

```scss
// Good: consume from design system
@use '@cc/library/variables' as vars;

.order-card {
  background: vars.$color-surface;
  padding: vars.$spacing-md;

  &__title {
    font-size: vars.$font-size-lg;
    font-weight: 600;
  }

  &--selected {
    border: 2px solid vars.$color-primary;
  }
}
```

### CC Suite consoles (`CC_SUIT_*`) — design tokens

The `CC_SUIT_TENANT_ADMIN`, `CC_SUIT_ADMIN` and `CC_SUIT_MAESTRA` consoles do not use `cc-library-front`. Their tokens come from the approved Stitch design systems (project `8184313551218293133`: "Consola de administración" light, "Consola Operativa Oscura" dark).

- Canonical file: [`docs/design/design-tokens.css`](./design/design-tokens.css), with its contract test `docs/design/design-tokens.test.mjs` (`node --test docs/design/design-tokens.test.mjs`): same roles in both themes, Stitch anchor values, WCAG AA contrast.
- Each console keeps a byte-identical copy at `frontend/src/design-tokens.css`. Never edit a copy; change the canonical file and copy it.
- Light is the default; dark follows `prefers-color-scheme`, and `data-theme="light"` or `"dark"` on `<html>` overrides it.
- Success, warning and neutral roles are additions, not Stitch roles.
- `npm run check:design-tokens` compares the copy with its recorded `design-tokens.sha256` and, when `CC_SUIT_SPECS` is checked out next to the repository, with the canonical file. The release pipeline checks out only the console, so there only the recorded hash is verified.
- The theme choice (System, Light, Dark) is stored in `localStorage` key `console.theme`; templates use token utilities (`bg-surface-container-lowest`, `text-on-surface`, `border-outline-variant`, `bg-primary`) and `npm run check:i18n` fails on fixed palette classes or colour literals.
- Change: `tenantadmin-stitch-design-tokens` (TENANT_ADMIN first; ADMIN and MAESTRA follow in their own changes).

### CC Suite consoles (`CC_SUIT_*`) — layout

Applied first to `CC_SUIT_TENANT_ADMIN` (change `tenantadmin-stitch-layout`); ADMIN and MAESTRA adopt it later.

- **Shell:** from `lg` (1024 px) a fixed 256 px sidebar (brand, tenant alias block, navigation, footer with language, theme and sign-out); no top bar unless a feature needs one. Below `lg` a strip with a menu button opens the same sidebar in a native modal `<dialog id="nav-drawer">`: focus moves to "Cerrar menú", Escape, the close button, a backdrop click and navigation close it and return focus to the menu button, the page behind is inert and does not scroll, and it closes if the viewport grows to `lg`.
- **Theme button:** one button cycles system, light, dark; its accessible name states the current and the next choice and a polite status region announces the change. The stored choice (`console.theme`) is applied from the root component, so screens without the sidebar follow it.
- **Icons:** inline SVG through `ui-icon`, paths from `@material-symbols/svg-400` kept in `shared/ui/icons.ts`. Icon fonts and external font addresses are banned (CSP, one request less) and `check-sources` fails on them. Inter is served from `public/fonts` (OFL licence next to it).
- **Elevation:** `--shadow-card`, `--shadow-raised`, `--shadow-primary`, `--shadow-primary-hover` and `--shadow-drawer`, built from `--color-shadow`; no shadow colour literal in templates.
- **Radii:** Stitch `rounded-lg` is `rounded-md` in the app and `rounded-xl` is `rounded-lg`.
- **Filters:** chips (`ui-filter-group`) for the stores list, a segmented control for terminals; both set `aria-pressed` and show a check icon on the pressed option.
- **Status:** pills with a dot (`ui-badge`); the meaning is always in the text.

---

## State Management

- Use **Angular services with BehaviorSubject / signals** for shared state within a MF
- Do **not** use NgRx unless the MF has genuinely complex global state (discuss in team)
- For cross-MF communication, use **single-spa custom events** or a shared service injected via the root-config import map

```typescript
// Within-MF shared state
@Injectable({ providedIn: 'root' })
export class InventoryStateService {
  private readonly _products = new BehaviorSubject<Product[]>([]);
  readonly products$ = this._products.asObservable();

  setProducts(products: Product[]): void {
    this._products.next(products);
  }
}
```

---

## Auth & Security

- **Never** access JWT tokens directly in components — use `AuthService`
- Attach the Authorization header via an Angular `HttpInterceptor`
- The Keycloak JS adapter is initialized in the root-config; MFs receive the token through a shared custom event or import-map-exposed service
- **Do not** hardcode Keycloak URLs — read from environment config injected at runtime

```typescript
// auth.interceptor.ts
export const authInterceptor: HttpInterceptorFn = (req, next) => {
  const token = inject(AuthService).getToken();
  if (!token) return next(req);
  return next(req.clone({ setHeaders: { Authorization: `Bearer ${token}` } }));
};
```

---

## Multi-Tenant SaaS Patterns

Introduced by the `saas-platform-foundation` change so the platform can serve tenants with different branding and auth providers without a rebuild.

### Dynamic theming — CSS custom properties

`cc-library-front` exposes brand colors and logo as CSS custom properties on `:root`, with compile-time defaults (the platform's own default brand, currently matching the Comercial Castro tenant's colors) that any tenant can override at runtime:

```scss
// cc-library-front, base/_colors.scss
:root {
    --color-primary: #{map-get(color.$business-color, "primary")};
    --color-secondary: #{map-get(color.$business-color, "secondary")};
    --color-accent: #{map-get(color.$color, "blue")};
    --logo-url: url("/assets/icons/logo_CC.svg");
}
```

Components that need brand colors reference the custom property with the original value as an inline SCSS fallback — this is how you make an EXISTING hardcoded color tenant-overridable without a new class:

```scss
.cc-button-primary {
    background-color: var(--color-primary, #{map-get(color.$primary-color, "normal")});
}
```

`cc-front-general`'s bootstrap fetches the tenant's theming from `GET /config/theming` and applies it to `:root` via `element.style.setProperty(...)` **before** `registerApplication`/`start()` — no MF mounts before theming is resolved:

```typescript
// cc-suite-root-config.ts
loadAndApplyTheming().finally(() => {
  applications.forEach(registerApplication);
  layoutEngine.activate();
  start();
});
```

The fetch has a 3-second timeout (`AbortController`) and always resolves to platform defaults on any failure (timeout, non-2xx, network error) — theming must never block app startup. A component that needs the logo (e.g. as an `<img src>`, which can't bind directly to a CSS custom property) reads it via `getComputedStyle`:

```typescript
public get logoUrl(): string {
  const cssValue = getComputedStyle(document.documentElement).getPropertyValue('--logo-url').trim();
  const match = cssValue.match(/^url\((["']?)(.*)\1\)$/);
  return match ? match[2] : this.assetService.getAsset('icons/logo_CC.svg');
}
```

**Not every hardcoded color should become tenant-overridable** — only brand-identity colors (primary/secondary/accent, buttons that carry brand color). Leave UI-system colors (greys, status/success/error colors) alone; making those tenant-configurable would break visual consistency for reasons unrelated to branding.

### Auth provider detection

A tenant has exactly one active auth provider (`keycloak`, `google`, or `custom`), returned by `GET /config/auth` (public, no auth required, never returns secrets). Fetch this **before** initializing any provider-specific SDK — historically this codebase eagerly initialized Keycloak via `APP_INITIALIZER` regardless of tenant; that's no longer correct once more than one provider exists:

```typescript
// app.module.ts
export function authInitFactory(authService: AuthService, keycloakService: KeycloakService) {
  return async () => {
    const config = await authService.loadAuthConfig(); // GET /config/auth, falls back to 'keycloak' on error
    if (config.provider === 'keycloak') {
      await keycloakService.init();
    }
    // google/custom: no eager SDK init needed — Google Identity Services loads
    // lazily from the login page itself, custom needs nothing until form submit
  };
}
```

The login page branches its rendered UI (and only that — not separate routes) on `authConfig().provider`: a Keycloak redirect button, a Google Identity Services sign-in button (loaded dynamically via `google.accounts.id`, not the old Keycloak-brokered "idpHint" social login), or a username/password form posting to `cc-auth-service`. All three ultimately produce a JWT stored under the same `localStorage` key (`currentUser`) so the rest of the app — interceptors, guards — doesn't need to know which provider issued the token; read it via a generic accessor:

```typescript
getBearerToken(): string | null {
  const user = this._currentUser();
  if (!user) return null;
  return user.token ?? user.keycloack?.token ?? null; // keycloack kept for backward compat
}
```

### Module Federation (evaluation, not yet adopted platform-wide)

The platform's default MF loading mechanism remains SystemJS + import maps (see [Import Map Rules](#import-map-rules)) — this has NOT changed. `cc-inventario-front` has an **additive** Module Federation pilot (design.md D6) for evaluation: a `ModuleFederationPlugin` registration alongside the existing `single-spa-angular` UMD output (not replacing it), declaring `zone.js`/`@angular/core`/`@angular/common`/`@angular/router` as shared singletons. Do not extend this pattern to other MFs until the pilot's build/runtime results are validated — see `docs/adr-frontend-architecture.md`.

---

## Testing Standards

- **Unit tests**: Jasmine + Karma (Angular default), required for services and complex logic
- **E2E tests**: Cypress or Playwright per MF when critical user flows exist
- Use `data-testid` attributes for E2E element selection — never rely on CSS classes or text
- Test file naming: `<name>.spec.ts` co-located with the source file

```typescript
describe('ProductService', () => {
  let service: ProductService;
  let httpMock: HttpTestingController;

  beforeEach(() => {
    TestBed.configureTestingModule({ imports: [HttpClientTestingModule] });
    service = TestBed.inject(ProductService);
    httpMock = TestBed.inject(HttpTestingController);
  });

  it('should fetch products for a warehouse', () => {
    service.getProducts('WH01').subscribe(products => {
      expect(products.length).toBeGreaterThan(0);
    });
    const req = httpMock.expectOne(r => r.url.includes('/products'));
    req.flush([{ id: '1', name: 'Test Product' }]);
  });
});
```

---

## Mobile Standards

Mobile apps (`cc-operaciones-mobile`, `cc-inventario-mobile`, `cc-recepcion-mercancia-front`, `cc-mermas-mobile`) share the same Angular conventions above plus:

- **Ionic components** for native-feel UI — use `<ion-*>` instead of plain HTML where an Ionic equivalent exists
- **TailwindCSS** for layout and spacing utilities (mobile apps only — not in web MFs)
- **Capacitor plugins** for native features (camera, filesystem, push notifications) — never use deprecated Cordova plugins
- Each mobile app is standalone — no shared shell between them (known technical debt, see roadmap)
- Test on device or simulator before merging — do not rely solely on browser simulation

```typescript
// Good: Ionic + Angular in mobile
@Component({
  selector: 'app-product-scan',
  template: `
    <ion-header>
      <ion-toolbar>
        <ion-title>Scan Product</ion-title>
      </ion-toolbar>
    </ion-header>
    <ion-content class="p-4">
      <ion-button expand="block" (click)="openCamera()">
        Scan barcode
      </ion-button>
    </ion-content>
  `,
})
export class ProductScanPage {
  async openCamera(): Promise<void> {
    const result = await BarcodeScanner.scan();
    // handle result
  }
}
```

---

## Performance Best Practices

- **Lazy load** feature modules within each MF (Angular router lazy loading)
- Use **OnPush** change detection on all components
- Avoid subscribing in templates with `async` pipe when a component-level subscription is cleaner
- **Do not** import the entire `@cc/library-front` bundle — import only what the MF needs
- Keep bundle size per MF under 500 KB (initial chunk) — monitor with `webpack-bundle-analyzer`

---

## Development Workflow

### Starting Local Environment

Start in this order (each in a separate terminal):

```bash
# 1. Design System
cd 03-microFront/repos/cc-library-front && npm run dev   # :8080

# 2. Root config
cd 03-microFront/repos/cc-front-general && npm start     # :9000

# 3. Layout MFs (always required)
cd 03-microFront/repos/cc-mf-header && npm run serve:single-spa:mf-cc-header
cd 03-microFront/repos/cc-mf-footer && npm run serve:single-spa:mf-cc-footer
cd 03-microFront/repos/cc-mf-aside-navbar && npm run serve:single-spa:mf-cc-aside-navbar
cd 03-microFront/repos/cc-auth-front && npm run serve:single-spa:mf-cc-auth

# 4. Feature MF (only those needed)
cd 03-microFront/repos/cc-inventario-front && npm start  # :4205
```

Open: http://localhost:9000

### Branches and Commits

- Feature branches: `feat/<module>/<description>` — e.g., `feat/inventario/add-bulk-transfer`
- Fix branches: `fix/<module>/<description>`
- Commit messages in English, imperative mood: `Add product search filter to inventory list`
- Keep branches small and focused — one logical change per PR

### Code Quality Gates

- `ng build --configuration production` must succeed with zero errors
- No TypeScript `strict` violations
- SonarQube scan (`sonar-scanner`) must pass before merging — each repo has its own `sonar-project.properties`
- ESLint (`ng lint`) with zero errors
