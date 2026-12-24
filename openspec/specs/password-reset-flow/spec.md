# password-reset-flow Specification

## Purpose
TBD - created by archiving change reset-password-frontend-flow. Update Purpose after archive.
## Requirements
### Requirement: Reset-password route reads the token from the email link
The system SHALL provide a public route `/reset-password` in `03-frontEnd` that reads a
`token` query parameter from the URL, matching the link format sent by the
`authForgotPassword` email (`${FRONT_END_URL}/reset-password?token=<resetToken>`).

#### Scenario: Valid link opens the reset form
- **WHEN** a user navigates to `/reset-password?token=<value>` with a non-empty token
- **THEN** the system SHALL render the new-password form

#### Scenario: Link opened without a token
- **WHEN** a user navigates to `/reset-password` with no `token` query parameter (or an
  empty one)
- **THEN** the system SHALL render an invalid-link message and SHALL NOT render the
  new-password form or call the backend

### Requirement: New-password form validates input before submission
The system SHALL require a new password and a confirmation of that password, and SHALL
NOT submit the request to the backend unless both fields are filled and match.

#### Scenario: Empty password
- **WHEN** the user submits the form with the password field empty
- **THEN** the system SHALL show a validation error and SHALL NOT call the backend

#### Scenario: Passwords do not match
- **WHEN** the user enters a password and a different value in the confirmation field,
  then submits
- **THEN** the system SHALL show a "passwords do not match" validation error and SHALL
  NOT call the backend

#### Scenario: Valid matching passwords
- **WHEN** the user enters the same non-empty value in both the password and
  confirmation fields, then submits
- **THEN** the system SHALL call `AuthService.resetPassword(token, password)`, which
  performs `POST ${environment.APIS.AUTH}/reset-password` with body
  `{ token, password }`

### Requirement: Successful reset shows confirmation and a path to login
The system SHALL show a success confirmation when the backend responds successfully to
the reset request, and SHALL let the user proceed to `/login`.

#### Scenario: Backend confirms the password was updated
- **WHEN** the `POST /reset-password` request succeeds
- **THEN** the system SHALL replace the form with a success message and SHALL provide a
  way to navigate to `/login`

### Requirement: Invalid or expired token shows a recoverable error state
The system SHALL distinguish an invalid/expired token response from a generic failure and
SHALL provide a way for the user to request a new reset link.

#### Scenario: Token is invalid or expired
- **WHEN** the `POST /reset-password` request fails with an HTTP 400 response
- **THEN** the system SHALL show an inline message indicating the link is invalid or
  expired, and SHALL show a link to `/forgot-password` to request a new one

#### Scenario: Reused token after a successful reset
- **WHEN** the same reset link is submitted a second time after a first successful
  password reset
- **THEN** the backend responds with the same HTTP 400 "invalid or expired token" error,
  and the system SHALL show the same recoverable error state as any other invalid/expired
  token

### Requirement: Non-token backend or network failures show a generic error
The system SHALL distinguish a non-400 failure (network error, backend unavailable, HTTP
500, etc.) from the invalid/expired-token case and SHALL give the user feedback rather
than failing silently.

#### Scenario: Backend is unreachable or returns a non-400 error
- **WHEN** the `POST /reset-password` request fails with no response, or with an HTTP
  status other than 400
- **THEN** the system SHALL show a generic error notification and SHALL NOT show the
  invalid/expired-token panel or the success panel

