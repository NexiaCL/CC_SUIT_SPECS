## Why

La plataforma Comercial Castro está actualmente hardcoded para un único cliente (Comercial Castro), con colores, logo, integración SAP B1 y autenticación Keycloak como dependencias obligatorias. Convertirla en una SaaS multi-tenant requiere desacoplar todas estas configuraciones para que cada cliente pueda operar con sus propios branding, catálogo de productos y método de autenticación, sin necesidad de SAP B1 ni Keycloak.

## What Changes

- **Multi-tenant theming**: logo y paleta de colores configurables por tenant, almacenados en backend y aplicados dinámicamente en el frontend al iniciar sesión.
- **Mantenedor de productos**: CRUD completo de productos en `cc_maestra` independiente de SAP; cuando SAP B1 está configurado, sincroniza; cuando no, opera de forma autónoma.
- **SAP B1 como conector opcional**: panel de configuración para ingresar los parámetros de SAP B1 (URL, usuario, password, company DB). Los servicios solo intentan enviar datos a SAP si estos parámetros existen y están activos.
- **Frontend — decisión arquitectónica**: evaluar migración del micro-frontend (single-spa + 11 MFs) a una sola aplicación Angular con lazy loading, para reducir complejidad de arranque, import maps y deploy. La propuesta incluye un análisis de trade-offs y define la dirección a seguir.
- **Autenticación flexible**: Keycloak pasa a ser opcional. El sistema soportará tres providers:
  1. **Keycloak** (OIDC, comportamiento actual)
  2. **Google OAuth 2.0** (sign-in directo con cuenta Google)
  3. **Username + password** (tabla de usuarios propia, JWT emitido por nuestro sistema)
- **Validación de token unificada**: el Lambda Authorizer acepta tokens de cualquiera de los tres providers y valida su firma y vigencia antes de permitir acceso a los servicios.
- **Panel de configuración de tenant**: UI centralizada (cc-config-front) donde el administrador configura theming, provider de auth y parámetros de SAP B1.

## Capabilities

### New Capabilities

- `multi-tenant-theming`: Gestión y aplicación de logo y colores por tenant; API de configuración visual y mecanismo de carga dinámica en frontend.
- `product-master-maintainer`: CRUD de productos en cc_maestra sin dependencia obligatoria de SAP; interfaz de administración de catálogo de productos.
- `sap-b1-optional-connector`: Panel de configuración para parámetros de SAP B1; lógica condicional en servicios para enviar o no datos a SAP según configuración activa del tenant.
- `flexible-auth`: Soporte de Keycloak, Google OAuth y autenticación custom (user/password + JWT propio); selección del provider por tenant en el panel de configuración.
- `unified-token-validator`: Lambda Authorizer multi-provider que valida tokens de Keycloak, Google y JWT custom, con detección automática del tipo de token.
- `frontend-architecture-decision`: Análisis comparativo micro-frontend actual vs. single Angular app; decisión documentada con plan de migración o mejoras de performance sobre la arquitectura actual.

### Modified Capabilities

_(ninguna especificación existente cambia — primera iteración de specs en este proyecto)_

## Impact

- **cc_maestra**: nuevo módulo de productos (CRUD), nueva tabla `tenant_config` (SAP params, auth provider, theming).
- **cc-config-front** (Angular MF de configuración): nuevas secciones de tenant admin — theming, auth, SAP B1.
- **Lambda Authorizer** (todos los servicios): refactor para soportar múltiples providers de JWT.
- **cc-library-front** (design system): soporte de CSS custom properties para theming dinámico.
- **Frontend shell (cc-front-general)**: carga de configuración de theming al bootstrapping; posible migración arquitectónica.
- **Todos los servicios backend**: validación de token actualizada; llamadas a SAP envueltas en flag condicional.
- **Nueva infraestructura**: tabla `users` (auth custom), tabla `tenant_config`, posible nuevo servicio `cc-auth-service` para emisión de JWT custom.
