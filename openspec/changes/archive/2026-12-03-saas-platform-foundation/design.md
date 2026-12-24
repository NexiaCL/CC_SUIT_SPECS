## Context

La plataforma actual sirve exclusivamente a Comercial Castro. Está compuesta por:
- **Frontend**: 11 micro-frontends Angular 16 orquestados por single-spa 5 + SystemJS, más 4 apps móviles Ionic/Capacitor.
- **Backend**: 14 servicios AWS Lambda (Node.js/TypeScript) con Serverless Framework. Integración SAP B1 obligatoria vía WSO2 MI + cc_maestra.
- **Auth**: Keycloak en EKS como único proveedor OIDC. Lambda Authorizer valida JWT RS256.
- **Configuración**: todo hardcoded por ambiente en `config.{stage}.json` dentro de cada repo.

Para convertir esto en SaaS multi-tenant se requiere introducir una capa de configuración por tenant y desacoplar SAP y Keycloak como dependencias opcionales, sin romper la operación actual de Comercial Castro.

---

## Goals / Non-Goals

**Goals:**
- Introducir tenant config como fuente de verdad para theming, auth provider y parámetros SAP.
- Hacer la integración SAP B1 completamente opcional: si no hay config, los servicios operan sin ella.
- Soportar tres providers de auth (Keycloak, Google OAuth, custom user/password) seleccionables por tenant.
- Unificar la validación de tokens en el Lambda Authorizer para aceptar los tres tipos.
- Proveer un CRUD de productos en cc_maestra independiente de SAP.
- Aplicar colores y logo por tenant dinámicamente en el frontend sin rebuild.
- Documentar y decidir la arquitectura frontend (micro-frontend vs. single Angular app).

**Non-Goals:**
- Migración del frontend en esta iteración (la decisión arquitectónica se documenta pero la migración es trabajo separado).
- Multi-tenancy a nivel de base de datos separada por tenant (se usa row-level isolation en la misma BD).
- Soporte de Microsoft Azure AD / SSO corporativo (fuera de alcance inicial).
- Facturación o gestión de subscripciones SaaS (billing engine fuera de alcance).

---

## Decisions

### D1: Tenant config storage — tabla centralizada en cc_maestra

**Decisión**: Crear tabla `tenant_config` en la base de datos de `cc_maestra` con columnas para `tenant_id`, theming (logo URL, primary/secondary colors), auth provider (`keycloak|google|custom`), Keycloak params, SAP B1 params (encriptados) y un campo `features` JSON para flags.

**Alternativas consideradas**:
- AWS Parameter Store por tenant → viable pero costoso en latencia y en número de parámetros; no apto para theming dinámico.
- Archivo JSON por tenant en S3 → no transaccional, difícil de mantener desde una UI.

**Rationale**: Centralizar en BD permite UI de administración simple, queries eficientes y control de acceso por rol.

---

### D2: SAP B1 — feature flag por tenant

**Decisión**: Cada llamada a SAP en los servicios se envuelve en un guard `if (tenantConfig.sap.enabled)`. El valor se inyecta en el contexto del handler Lambda al inicializar. Si `sap.enabled === false`, el flujo continúa sin el paso SAP y el estado queda en "pendiente SAP" o se omite según el caso de uso.

**Alternativas consideradas**:
- Servicios SAP separados → duplicación de código y complejidad de deploy.
- Middleware Lambda Layer con el flag → más limpio a largo plazo pero sobre-ingeniería para primera iteración.

**Rationale**: Wrapper inline es el cambio mínimo que no rompe nada existente y es auditable.

---

### D2b: Acceso de servicios externos a `tenant_config` — conexión directa a BD

**Decisión**: Los servicios backend externos a `cc_maestra` (`cc-recepcion-mercancia-service`, `cc-oc-services`, `cc-mermas-services`) que necesitan credenciales SAP reales (URL, CompanyDB, usuario, password) para ejecutar el guard `sap.enabled` y la llamada SAP resuelven `getTenantConfig(tenantId)` mediante **conexión directa de solo lectura a la base de datos de `cc_maestra`** (tabla `tenant_config`), no vía HTTP. Cada servicio desencripta `sap_password_enc` localmente con KMS (mismo key ARN/permiso ya usado por `cc_maestra`). El resultado se cachea en memoria (TTL 5 min, warm Lambda) igual que en `cc_maestra`.

**Alternativas consideradas**:
- Endpoint HTTP interno `GET /internal/config/sap` protegido con API key compartida → agrega una nueva superficie de autenticación servicio-a-servicio y un secreto adicional a rotar; descartado por simplicidad dado el estado actual del código (credenciales SAP hoy ya viven en archivos de config planos por repo).
- `GET /config/sap` existente (admin-only, sin secretos) → no aplica, es para el panel de administración con JWT de usuario, no para llamadas servicio-a-servicio.

**Rationale**: Evita introducir un nuevo mecanismo de autenticación entre servicios; reutiliza el acceso a BD que estos servicios ya tienen (mismo patrón `BDHost/BDUser/BDPassword` vía SSM). El costo es acoplamiento directo al esquema de `cc_maestra.tenant_config` desde 3 repos adicionales — si el esquema cambia, hay que actualizar los 4 repos.

**Nota de infraestructura**: Cada uno de estos 3 repos requiere que su Lambda tenga (a) acceso de red (VPC/security group) a la instancia MySQL de `cc_maestra`, (b) credenciales de solo lectura sobre `tenant_config`, y (c) permiso IAM `kms:Decrypt` sobre la key usada para `sap_password_enc`. Ninguno de estos tres requisitos existe hoy — deben aprovisionarse antes de deploy a QA/prod.

---

### D3: Auth multi-provider — nuevo servicio `cc-auth-service`

**Decisión**: Crear `cc-auth-service` (Lambda) con tres endpoints:
- `POST /auth/google` — valida `id_token` de Google y emite JWT propio.
- `POST /auth/login` — valida user/password contra tabla `users` y emite JWT propio.
- `GET /auth/keycloak-config` — devuelve config pública de Keycloak para el tenant.

El JWT propio usa RS256 con clave privada en AWS Secrets Manager por tenant.

**Alternativas consideradas**:
- Usar el Lambda Authorizer actual para validar Google tokens directamente → acoplamiento no deseado; el Authorizer debería solo validar, no federarse.
- Auth0 como capa de abstracción → costo y dependencia externa innecesarios dado que ya existe infraestructura.

**Rationale**: Separar la emisión (cc-auth-service) de la validación (Authorizer) sigue SRP y permite escalar cada pieza independientemente.

---

### D4: Lambda Authorizer — validación multi-token

**Decisión**: Refactorizar el Authorizer para detectar el tipo de token por el campo `iss` del JWT:
- `accounts.google.com` → verificar con Google public keys (JWKS).
- dominio Keycloak del tenant → verificar con Keycloak JWKS endpoint.
- dominio propio → verificar con clave pública del tenant en Secrets Manager.

El Authorizer cachea las JWKS keys (TTL 5 min) para reducir latencia.

**Rationale**: Un único Authorizer reutilizable evita duplicar la lógica de autorización en cada servicio.

**Addendum (post-implementación)**: no existía un Authorizer único — cada repo backend tenía su propia copia standalone (`authorizer-api/`, ej. `cc-recepcion-auth`), no wired (bloque `authorizer` comentado en todos los `serverless.yml`), usando un `JWT_SECRET` estático (no JWKS dinámico). Se decidió alojar el Authorizer unificado dentro de `cc-auth-service` (co-ubicado con la emisión de JWT propios, reutilizando el mismo acceso a Secrets Manager y a `tenant_config`), en vez de refactorizar una de las copias existentes o mantener N copias duplicadas. Las copias antiguas por repo quedan obsoletas y deben limpiarse cuando cada repo active el nuevo Authorizer por ARN (fuera de alcance de esta sesión).

---

### D5: Theming dinámico — CSS custom properties + API

**Decisión**: `cc-library-front` expone sus tokens de diseño como CSS custom properties (`--color-primary`, `--color-secondary`, `--logo-url`). El root-config (`cc-front-general`) llama a un endpoint `GET /config/theming` al bootstrap y aplica las propiedades en `:root` del documento.

**Alternativas consideradas**:
- Rebuild del design system por tenant → impracticable en SaaS.
- SCSS variables compiladas en tiempo de deploy → no dinámico.

**Rationale**: CSS custom properties son soportadas en todos los navegadores target y permiten cambio en runtime sin re-compilación.

---

### D6: Frontend — mantener micro-frontend con mejoras de performance

**Decisión**: No migrar a una single Angular app en esta iteración. En cambio, aplicar mejoras puntuales:
1. **Preload** de los MFs de layout (header, footer, aside) en el root-config.
2. **Module Federation** (Webpack 5) como reemplazo progresivo de SystemJS para eliminar la dependencia de import maps manuales.
3. **Lazy loading** de MFs de contenido solo cuando la ruta es activada.
4. **Shared singleton** de Angular core (Zone.js, Angular CDK) declarado en el root-config.

**Alternativas consideradas**:
- Migrar a single Angular app → simplifica DX pero requiere refactor de todos los repos, implica downtime de features durante migración y pierde el beneficio de deploys independientes por módulo.
- Nx Monorepo → mejora DX pero no resuelve la complejidad de runtime de SystemJS.

**Rationale**: Las mejoras de performance propuestas atacan los síntomas principales (latencia inicial, complejidad de import maps) sin el riesgo de una migración masiva. Module Federation es el camino estándar de la industria para esta arquitectura.

---

## Risks / Trade-offs

| Riesgo | Mitigación |
|---|---|
| Latencia adicional al cargar tenant config en cada request Lambda | Cachear config en memoria del Lambda (warm) con TTL de 5 min; usar Lambda SnapStart si se migra a JVM |
| Claves SAP B1 expuestas en tabla si la BD es comprometida | Encriptar campos sensibles con KMS antes de guardar; acceso restringido por IAM role |
| Google JWKS endpoint down → todos los usuarios Google no pueden autenticarse | Cachear JWKS keys por 1h; log de fallback con alerta CloudWatch |
| Migración de Keycloak existente a nuevo flujo multi-provider rompe sesiones activas | Feature flag: nuevo flujo solo activo para nuevos tenants; Comercial Castro sigue en modo Keycloak |
| CSS custom properties no aplicadas antes de que los MFs monten → flash de estilo incorrecto | Bloquear el render de MFs hasta que el theming esté aplicado; mostrar skeleton con colores neutros |
| Module Federation requiere versiones compatibles de Webpack en todos los MFs | Auditar y alinear versiones Webpack antes de activar shared modules |

---

## Migration Plan

1. **Fase 0 — Infraestructura**: crear tabla `tenant_config` y tabla `users`; deploy de `cc-auth-service`; refactor del Lambda Authorizer (backward compatible con tokens Keycloak existentes).
2. **Fase 1 — Backend SAP opcional**: agregar `sap.enabled` flag en todos los servicios; Comercial Castro mantiene `sap.enabled = true`.
3. **Fase 2 — Theming**: implementar endpoint de theming en cc_maestra; actualizar cc-library-front y cc-front-general.
4. **Fase 3 — Product master**: CRUD de productos en cc_maestra; UI en cc-config-front.
5. **Fase 4 — Auth flexible**: activar Google y custom auth en cc-auth-service; UI de selección de provider en cc-config-front.
6. **Fase 5 — Frontend performance**: preload de MFs de layout; evaluación de Module Federation en un MF piloto.

**Rollback**: cada fase es independiente. Las fases 0-2 son backward compatible. Las fases 3-5 agregan funcionalidad nueva sin modificar flujos existentes.

---

## Open Questions

1. **Row-level isolation vs. schema por tenant**: ¿es suficiente `tenant_id` en cada tabla o se requiere schema separado para los primeros clientes? Decidir antes de Fase 0.
2. **Onboarding de tenant**: ¿manual (script SQL) o UI de superadmin? Definir para Fase 1.
3. **Mobile apps**: ¿las 4 apps móviles también deben soportar theming dinámico? Si sí, requiere trabajo adicional en Capacitor.
4. **Module Federation**: ¿adoptar en todos los MFs a la vez o progresivamente? Definir piloto (sugerido: cc-inventario-front).
5. **Encriptación de credenciales SAP**: ¿KMS con clave por tenant o clave maestra única? Implicación de costo en KMS.
