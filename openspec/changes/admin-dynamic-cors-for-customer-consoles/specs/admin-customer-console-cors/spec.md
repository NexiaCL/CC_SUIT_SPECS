## ADDED Requirements

### Requirement: The identity API allows the ADMIN console and the console of each active customer, and no other origin
The API of ADMIN SHALL allow an origin when it is exactly one of: an entry of the static list of the stage (the ADMIN console), or `https://admin.<alias>.<base domain>` or `https://catalogue.<alias>.<base domain>` of a tenant whose status is `active`, where each host is the one the provisioning run names for the customer. The comparison SHALL be equality of the whole origin string. It SHALL NOT allow a prefix, a suffix, another scheme, a port, another case, a trailing slash, `null`, an empty value or `*`, and it SHALL NOT allow the console of a tenant that is `provisioning`, `suspended` or unknown.

#### Scenario: The console of an active customer
- **WHEN** a page at `https://admin.dealer.nexia.cl` calls the identity API and the tenant `dealer` is `active`
- **THEN** the origin is allowed, with no change in ADMIN and no deploy

#### Scenario: The catalogue console of an active customer
- **WHEN** a page at `https://catalogue.dealer.nexia.cl` calls the identity API and the tenant `dealer` is `active`
- **THEN** the origin is allowed, and `https://catalogue.dealer.nexia.cl.evil.example` and `http://catalogue.dealer.nexia.cl` are not

#### Scenario: A customer that is not active
- **WHEN** the tenant `dealer` is `provisioning` or `suspended`
- **THEN** the origin of its console is not allowed

#### Scenario: Look-alike origins
- **WHEN** the origin is `https://admin.dealer.nexia.cl.evil.example`, `http://admin.dealer.nexia.cl`, `https://admin.dealer.nexia.cl:8443`, `https://ADMIN.dealer.nexia.cl`, `https://admin.dealer.nexia.cl/`, `null` or empty
- **THEN** none is allowed

#### Scenario: The ADMIN console
- **WHEN** the origin is an entry of the static list of the stage
- **THEN** it is allowed whether or not the database answers

### Requirement: The static list never holds a wildcard
The static list of every stage SHALL hold only `https` origins (`http` to a loopback host in the local stage). A `*` or a value that is not an origin SHALL stop the start of the function with an error that names the setting and never its value, in every stage.

#### Scenario: A wildcard in the list
- **WHEN** the configured list contains `*`
- **THEN** the function does not start and the message names `CORS_ALLOWED_ORIGINS`

### Requirement: The application answers the preflight
Every `OPTIONS` request that reaches the API SHALL be answered by the application with `204`. For an allowed origin the answer SHALL carry `access-control-allow-origin` set to that origin, `access-control-allow-methods` `GET,OPTIONS,POST,PUT`, `access-control-allow-headers` `authorization,content-type,if-match,x-correlation-id`, `access-control-max-age` 600 and `Vary: Origin`. For any other origin it SHALL carry none of the `access-control-*` headers.

#### Scenario: An allowed origin asks to POST
- **WHEN** `https://admin.dealer.nexia.cl` sends a preflight for `POST /auth/invitations/accept` with `Access-Control-Request-Method: POST`
- **THEN** the answer is `204` with `access-control-allow-origin: https://admin.dealer.nexia.cl`

#### Scenario: A foreign origin
- **WHEN** `https://evil.example.com` sends the same preflight
- **THEN** the answer is `204` with no `access-control-*` header, so the browser refuses the call

### Requirement: A normal response carries the CORS headers only for an allowed origin
A response to a request with an allowed `Origin` SHALL carry `access-control-allow-origin` set to that origin, `access-control-expose-headers` `etag,retry-after,x-correlation-id` and `Vary: Origin`. A response to any other request SHALL carry no `access-control-allow-origin`, and CORS SHALL change nothing about status, body or the checks of the route.

#### Scenario: An allowed origin calls a protected route without a token
- **WHEN** the console of an active customer calls a protected route with no token
- **THEN** the answer is `401` and carries the CORS headers, so the console can read the error

#### Scenario: A request without an origin
- **WHEN** a request has no `Origin` header
- **THEN** its response carries no `access-control-allow-origin` and is otherwise the same

### Requirement: The consoles of customers follow the database, with a bounded delay, and fail closed
The set of active customer consoles SHALL be read from the database and MAY be cached for at most 60 seconds per container. When the read fails, the API SHALL allow only the static list and SHALL log the type of the failure and no value. A previous list SHALL NOT be reused past its expiry.

#### Scenario: A customer is suspended
- **WHEN** a tenant leaves `active` and 60 seconds pass
- **THEN** the origin of its console is no longer allowed

#### Scenario: The database cannot be read
- **WHEN** the read of the active tenants fails
- **THEN** the ADMIN console is still allowed, the console of a customer is not, and the log holds only the error type

### Requirement: CORS is not an access control
Allowing an origin SHALL NOT bypass the token, the rate limit or the permission check of any route.

#### Scenario: The same request from a tool without a browser
- **WHEN** a client that ignores CORS calls a protected route with no token
- **THEN** the answer is `401`, as it is for a request from an allowed origin
