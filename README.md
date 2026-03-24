# sports-log-ui

A single-page frontend for the sports-log activity tracking API. Written in Elm to explore the language's architecture and type-safety guarantees. Connects to the sports-log Rust/Axum backend.

---

## Table of Contents

- [Architecture Overview](#architecture-overview)
- [Technology Stack](#technology-stack)
- [Project Structure](#project-structure)
- [Core Types](#core-types)
- [Application Lifecycle](#application-lifecycle)
- [Routing](#routing)
- [Authentication Design](#authentication-design)
- [Data Management](#data-management)
- [Component Design](#component-design)
- [Calendar Implementation](#calendar-implementation)
- [JavaScript Interop (Ports)](#javascript-interop-ports)
- [Page Reference](#page-reference)
- [API Layer](#api-layer)
- [CSS Design System](#css-design-system)
- [Development Setup](#development-setup)
- [Production Build](#production-build)
- [nginx Configuration (Production)](#nginx-configuration-production)
- [Future Work](#future-work)

---

## Architecture Overview

The app is a `Browser.application` — Elm's full SPA mode, which owns the URL bar and handles navigation without full page reloads. All state lives in a single top-level `Model`. The Elm runtime handles the update loop; JavaScript is only involved at two narrow seams: localStorage token persistence (via ports) and the initial page load flag that passes the stored token in.

```
  Browser
    │
    │  localStorage.getItem('sports_log_token')  (on load)
    ▼
  index.html ──flags──► Elm.Main.init
                              │
                    ┌─────────┴──────────┐
                    │     Main.elm        │
                    │  Model / update     │
                    └──┬──────────┬──────┘
                       │          │
                  Http.request  Ports
                       │          │
              sports-log API   localStorage
              (port 3000)      (saveToken /
                               clearToken)
```

In development, Vite runs a dev server on port 5173 and proxies `/auth`, `/activities`, and `/me` requests to the backend at `localhost:3000`, avoiding CORS entirely. In production, nginx serves the static bundle directly and proxies the same paths to the backend container.

---

## Technology Stack

| Concern | Tool | Version | Notes |
|---|---|---|---|
| Language | Elm | 0.19.1 | Stable; no runtime exceptions |
| Build / dev server | Vite + vite-plugin-elm | latest | HMR in dev, static bundle for prod |
| HTTP | elm/http | 2.0.0 | Typed requests, no promises |
| JSON | elm/json | 1.1.4 | Decoder/encoder combinators |
| Routing | elm/url + elm/browser | 1.0.0 / 1.0.2 | URL parser, pushState navigation |
| Date/time | elm/time | 1.0.0 | Posix timestamps, timezone-aware |
| ISO 8601 | rtfeldman/elm-iso8601-date-strings | 1.1.4 | Parse backend timestamp strings |
| Styling | Plain CSS | — | CSS custom properties; no framework |
| Formatter | elm-format | — | Enforces canonical style |

Elm 0.19.1 compiles to a single optimized JavaScript bundle. There are no runtime exceptions — the compiler enforces exhaustive pattern matching and all Maybe/Result values must be handled explicitly.

---

## Project Structure

```
sports-log-ui/
├── elm.json                 Elm manifest (dependencies, source dirs)
├── package.json             npm manifest (Vite, vite-plugin-elm)
├── vite.config.js           Dev server config and API proxy rules
├── index.html               Shell HTML; wires Elm flags and ports
└── src/
    ├── Main.elm             Browser.application: routing, auth state, top-level update
    ├── Ports.elm            Port declarations: saveToken, clearToken
    ├── styles.css           All CSS in one file; CSS custom properties design system
    │
    ├── Types/
    │   ├── Activity.elm     Activity record, JSON decoder, activityIcon, formatDuration
    │   ├── User.elm         User + Profile records, /me response decoder, firstDayDecoder
    │   └── Auth.elm         AuthState type alias
    │
    ├── Api/
    │   ├── Auth.elm         login, register, requestOtp, verifyOtp, verifyEmail,
    │   │                    forgotPassword, resetPassword
    │   ├── Activities.elm   listActivities, createActivity, updateActivity, deleteActivity
    │   └── Profile.elm      getMe, updateProfile, updatePreferences
    │
    ├── Pages/
    │   ├── Login.elm        Three tabs: Password, Code (OTP), Register; OAuth buttons
    │   ├── Activities.elm   Table view + Calendar view; activity modal state
    │   ├── Profile.elm      Display/edit profile and preferences
    │   ├── ForgotPassword.elm  Email input form
    │   ├── ResetPassword.elm   New password form; reads token from URL
    │   ├── VerifyEmail.elm     Auto-calls backend on mount; shows result
    │   └── AuthCallback.elm    OAuth landing: reads ?token, saves, redirects
    │
    └── Components/
        ├── Nav.elm          Top nav bar (user email, Log Out)
        ├── Calendar.elm     Pure calendar grid — date math, 6×7 grid, activity badges
        ├── ActivityForm.elm Create/edit form used inside the modal
        └── Modal.elm        Generic backdrop + dialog; click-outside-to-close
```

---

## Core Types

Defined in `Main.elm` and the `Types/` modules. Understanding these types is the key to understanding the whole app.

### AuthState

```elm
type AuthState
    = Unauthenticated
    | LoadingUser Token          -- token found, /me request in flight
    | Authenticated Token User Profile
```

`Token` is an alias for `String`. When a token is received (from any auth method), the app transitions to `LoadingUser`, fires `GET /me`, and on success transitions to `Authenticated`. Any `GET /me` failure clears the token and returns to `Unauthenticated`.

### RemoteData

```elm
type RemoteData a
    = NotAsked
    | Loading
    | Failure String
    | Success a
```

Used for the activities list. `NotAsked` means no fetch has been attempted yet (user not yet logged in). Activities are fetched once on login and then maintained client-side.

### Route

```elm
type Route
    = LoginRoute
    | AuthCallbackRoute (Maybe String)   -- ?token= from OAuth redirect
    | VerifyEmailRoute String            -- ?token= from email link
    | ForgotPasswordRoute
    | ResetPasswordRoute String          -- ?token= from email link
    | ActivitiesRoute
    | ProfileRoute
    | NotFoundRoute
```

### Model

```elm
type alias Model =
    { key       : Nav.Key
    , route     : Route
    , zone      : Time.Zone          -- user's local timezone, from Time.here
    , now       : Time.Posix         -- current time at init, for calendar default month
    , authState : AuthState
    , activities: RemoteData (List Activity)
    , page      : PageModel          -- per-page state union
    , apiBase   : String             -- empty string in dev (Vite proxy handles it)
    }
```

### Activity

```elm
type alias Activity =
    { id            : ActivityId     -- String (UUID)
    , activityType  : String         -- free-form: "Running", "Cycling", etc.
    , startedAt     : Time.Posix
    , durationSecs  : Int
    , distanceMeters: Maybe Float
    , calories      : Maybe Int
    , notes         : Maybe String
    , source        : String         -- "manual" | "garmin" | "apple"
    , createdAt     : Time.Posix
    }
```

---

## Application Lifecycle

### Startup

```
1. index.html reads localStorage.getItem('sports_log_token')
2. Elm.Main.init is called with { token: <value or null> } as flags
3. init fires two Tasks in parallel:
     - Time.here → GotZone  (store user's timezone for calendar)
     - Time.now  → GotNow   (store current time for default calendar month)
4. If flags.token is present:
     - authState = LoadingUser token
     - fire GET /me → GotMe
   If absent:
     - Nav.pushUrl to /login
5. GotMe (Ok (user, profile)):
     - authState = Authenticated token user profile
     - routeToPage dispatches based on current URL
6. GotMe (Err _):
     - authState = Unauthenticated
     - Ports.clearToken (removes stale token from localStorage)
     - Nav.pushUrl to /login
```

### Navigation

`Browser.application` intercepts all link clicks. Internal links (same origin) go through `Nav.pushUrl` → `UrlChanged` → `parseRoute` → `routeToPage`. External links use `Nav.load` for a full page navigation. Protected routes (`ActivitiesRoute`, `ProfileRoute`) redirect to `/login` if `authState` is not `Authenticated`.

### Token Received

Any time a JWT is received — from password login, OTP verify, or OAuth callback — the same `handleTokenReceived` function runs:

```
handleTokenReceived token:
  1. authState = LoadingUser token
  2. Ports.saveToken token  (write to localStorage)
  3. GET /me → GotMe        (validate token, load user data)
```

---

## Routing

Routes are parsed with `elm/url`'s combinators in `routeParser`:

| URL pattern | Route constructor | Notes |
|---|---|---|
| `/login` | `LoginRoute` | |
| `/auth/callback?token=xxx` | `AuthCallbackRoute (Just "xxx")` | OAuth landing |
| `/verify-email?token=xxx` | `VerifyEmailRoute "xxx"` | Email link landing |
| `/forgot-password` | `ForgotPasswordRoute` | |
| `/reset-password?token=xxx` | `ResetPasswordRoute "xxx"` | Email link landing |
| `/activities` | `ActivitiesRoute` | Protected |
| `/profile` | `ProfileRoute` | Protected |
| _(anything else)_ | `NotFoundRoute` | Redirects to `/activities` |

`NotFoundRoute` redirects to `/activities`, which itself redirects to `/login` if unauthenticated. There is no separate 404 page.

---

## Authentication Design

All three login paths converge on `handleTokenReceived`. The caller doesn't need to know what follows — the startup sequence is always the same.

### Email + Password

1. User fills the **Password** tab and clicks Sign In.
2. `Login.SubmitLogin` is intercepted in `handleLoginMsg`, which fires `Api.Auth.login`.
3. On success the response `{ token: "..." }` is decoded and `Login.LoginResult (Ok token)` is dispatched.
4. `handleLoginMsg` calls `handleTokenReceived token`.

### OTP (Passwordless)

1. User fills the **Code** tab with an email or phone number, selects Email or SMS channel.
2. `SubmitOtpRequest` fires `Api.Auth.requestOtp`. On success, the page advances to `OtpVerifyStep` — the identifier is preserved in the model.
3. User enters the 6-digit code and clicks Verify Code.
4. `SubmitOtpVerify` fires `Api.Auth.verifyOtp`. On success the token is received and `handleTokenReceived` runs.

### Registration

1. User fills the **Register** tab (email + password) and submits.
2. `SubmitRegister` fires `Api.Auth.register`. On success, `registerSuccess = True` and a success message is displayed: "Check your email to verify your account."
3. No token is issued at registration time — the user must click the verification link in their email, which lands on `/verify-email?token=xxx`.
4. `VerifyEmailRoute` mounts `VerifyEmail.elm`, which immediately fires `Api.Auth.verifyEmail`. On success the backend returns a JWT and the standard `handleTokenReceived` flow runs.

### OAuth2 (Google / Facebook)

OAuth buttons in the Register tab are plain `<a>` elements pointing to `/auth/login/google` and `/auth/login/facebook`. These cause a full-page navigation to the backend, which runs the OAuth dance and redirects back to:

```
http://localhost:5173/auth/callback?token=eyJ...
```

Elm initialises at this URL, parses `AuthCallbackRoute (Just token)` from the route, and calls `handleTokenReceived`. The `AuthCallback.elm` view shows a spinner while `/me` is in flight.

### Password Reset

1. User goes to `/forgot-password`, enters their email, and submits.
2. The backend always returns 200 regardless of whether the email exists (prevents enumeration). The form shows a confirmation message.
3. The user clicks the link in the email, which navigates to `/reset-password?token=xxx`.
4. `ResetPasswordRoute` mounts `ResetPassword.elm` with the token pre-loaded from the URL.
5. User submits a new password. On success a confirmation is shown and the user can navigate to login.

---

## Data Management

### Activities Cache

The activities list is loaded once after login with `limit=500` and stored in `model.activities` as `RemoteData (List Activity)`. All filtering and sorting in the table view and all calendar filtering happen purely in Elm with no further HTTP calls.

**Create:** `POST /activities` → on success, prepend the returned `Activity` to the cache list.

**Update:** `PUT /activities/:id` → on success, refetch the full list (`GET /activities?limit=500`) to sync any server-side changes.

**Delete:** `DELETE /activities/:id` → on success, `List.filter` the activity out of the cache by id.

### Table Sort

Sorting is fully client-side. `SortColumn` is one of `SortDate | SortType | SortDuration | SortDistance | SortCalories`. Clicking the same column header toggles `SortDir` between `Asc` and `Desc`. Clicking a different column resets to `Desc`.

```elm
sortActivities SortDate Desc activities
    -- List.sortBy (\a -> Time.posixToMillis a.startedAt) |> List.reverse
```

### Table Filter

A text input in the toolbar filters by `activityType` (case-insensitive equality). Applied before sorting. Calendar view always shows all activities for the selected month — it does not use the text filter.

### Profile Preferences

`profile.firstDayOfWeek` is decoded from the nested `preferences.first_day_of_week` JSONB field returned by `GET /me`. The Activities page receives this value at `init` time and passes it to the Calendar component. When the user changes it on the Profile page, `PUT /me/preferences` sends `{ "first_day_of_week": "monday" | "sunday" }`.

---

## Component Design

### Modal (Components/Modal.elm)

A generic backdrop and centered dialog. The backdrop click fires `ModalClosed`; the dialog uses `Html.Events.custom` with `stopPropagation = True` so clicks inside the dialog don't bubble to the backdrop.

### ActivityForm (Components/ActivityForm.elm)

Used for both create and edit. `initCreate` starts with empty fields; `initEdit activity zone` pre-populates fields from an existing activity, converting `Time.Posix` to a local datetime string for the `<input type="datetime-local">`. Duration is stored as three separate string fields (`durationHours`, `durationMins`, `durationSecs`) and combined by `formDurationSecs : ActivityForm.Model -> Int` in `Pages/Activities.elm`.

### Nav (Components/Nav.elm)

Top bar showing the user's email address and a Log Out button. Rendered only when `authState` is `Authenticated`. Clicking Log Out dispatches `LogOut`, which clears `authState`, resets `activities` to `NotAsked`, fires `Ports.clearToken`, and navigates to `/login`.

---

## Calendar Implementation

`Components/Calendar.elm` is a pure function — it takes a `Config` and a `List Activity` and produces `Html msg` with no internal state.

### Grid generation

The calendar renders a fixed 6×7 grid (42 cells) covering a full month plus leading and trailing days from adjacent months.

```
calendarGrid config:
  1. daysInMonth year month          → how many days this month has
  2. posixForDate year month 1       → Posix for the 1st of the month (UTC midnight)
  3. Time.toWeekday Time.utc posix   → weekday of the 1st
  4. weekdayOffset firstDayOfWeek weekday → how many cells to shift left (0–6)
  5. List.range 0 41                 → 42 indices
  6. For each index i:
       dayIndex = i - leadingDays + 1
       if dayIndex < 1      → cell belongs to previous month
       if dayIndex > daysInMonth → cell belongs to next month
       otherwise            → { year, month, day, isCurrentMonth = True }
```

### Date arithmetic

`posixForDate` converts a (year, month, day) triple to a `Time.Posix` using pure integer arithmetic — no library. The key function is `dateToDays`, which implements the proleptic Gregorian calendar formula:

```elm
dateToDays year month day =
    let y = year - 1
    in 365*y + y//4 - y//100 + y//400
       + (sum of days in months 1..(month-1) for this year)
       + day
       - dateToDaysRaw 1970 1 1   -- subtract Unix epoch offset
```

`monthLengths` accounts for leap years: `modBy 400 == 0`, or (`modBy 4 == 0` and `modBy 100 /= 0`).

### Activity placement

For each cell, activities are filtered by matching `Time.toYear`, `Time.toMonth`, and `Time.toDay` against the cell's (year, month, day) using the user's local `Time.Zone`. This means an activity logged at 11pm UTC in New York appears on the correct local date, not UTC date.

### First day of week

`weekdayOffset firstDay targetDay` computes `modBy 7 (toNum targetDay - toNum firstDay + 7)`, which gives the correct 0–6 offset for any combination of Sun-start or Mon-start weeks. `weekdayHeaders` rotates the `["Sun","Mon"..."Sat"]` list by the same offset for the column labels.

---

## JavaScript Interop (Ports)

Elm is sandboxed — it cannot access localStorage directly. Two ports bridge this gap:

**`src/Ports.elm`:**
```elm
port module Ports exposing (saveToken, clearToken)

port saveToken : String -> Cmd msg
port clearToken : () -> Cmd msg
```

**`index.html` subscriptions:**
```js
app.ports.saveToken.subscribe(t =>
    localStorage.setItem('sports_log_token', t))

app.ports.clearToken.subscribe(() =>
    localStorage.removeItem('sports_log_token'))
```

**`index.html` flags (startup):**
```js
const app = Elm.Main.init({
    node: document.getElementById('app'),
    flags: { token: localStorage.getItem('sports_log_token') || null }
})
```

The `Flags` type in Elm declares `token : Maybe String`, which the JSON decoder maps `null` → `Nothing` and a string → `Just token`. This is the only data that flows from JavaScript into Elm at startup.

---

## Page Reference

### Login (`/login`)

Three-tab layout. All tabs share the same `Login.Model`; field values persist when switching tabs.

| Tab | What it does |
|---|---|
| **Password** | Email + password login; "Forgot password?" link to `/forgot-password` |
| **Code** | Two-step OTP: enter identifier + channel → receive code → enter code |
| **Register** | Create new account; shows OAuth buttons ("Continue with Google / Facebook") |

After successful registration the form shows a confirmation message — no token is issued until email verification is complete.

### AuthCallback (`/auth/callback?token=xxx`)

No interactive UI — shows a loading spinner while `GET /me` is in flight. On success, navigates to `/activities`. On failure, falls back to `/login`. This page exists solely to handle the OAuth2 redirect from the backend.

### VerifyEmail (`/verify-email?token=xxx`)

No interactive UI — fires `POST /auth/verify-email` with the URL token on mount. Shows "Verifying…" while in flight, success or failure message on completion. On success, issues a JWT and navigates to `/activities`.

### ForgotPassword (`/forgot-password`)

Single email input. Submits to `POST /auth/forgot-password`. Always shows a confirmation message after submit (even if the email doesn't exist) because the backend always returns 200.

### ResetPassword (`/reset-password?token=xxx`)

New password input. Token is read from the URL at route parse time and stored in the page model. Submits to `POST /auth/reset-password`. Shows a confirmation on success.

### Activities (`/activities`) — protected

Default landing page after login.

**Toolbar:** Table / Calendar toggle buttons; "+ Add Activity" button; activity type filter input.

**Table view:** Sortable columns (Date, Type, Duration, Distance, Calories, Notes). Click a column header to sort; click again to reverse. Click a row to open the edit modal.

**Calendar view:** Monthly 6×7 grid. Activity badges (emoji icons) appear on their start date in the user's local timezone. Click a badge to open the edit modal. Month navigation with ‹ / › buttons. Respects the `firstDayOfWeek` preference (Sun or Mon).

**Modal:** Create/edit form with fields for activity type (dropdown + free-text), date/time, duration (HH:MM:SS), distance (meters), calories, and notes. Save fires create or update depending on whether `editingId` is set. Delete button available in edit mode.

### Profile (`/profile`) — protected

Displays the user's email (read-only) and editable fields: display name, preferred units (metric/imperial), phone number, and first day of week (Sun/Mon). Save fires `PUT /me/profile` and `PUT /me/preferences` in parallel.

---

## API Layer

All API functions follow the same pattern: they take an `apiBase` string (empty in dev; set to the backend origin in production if needed), required parameters, and a `toMsg` callback. They return a `Cmd msg`.

All protected calls include `Http.header "Authorization" ("Bearer " ++ token)`.

Errors are normalised to `()` via `mapResult` in `Main.elm` before being stored in the model — individual pages don't need to inspect the `Http.Error` variant:

```elm
mapResult : (Result () a -> msg) -> Result Http.Error a -> msg
mapResult toMsg result =
    toMsg (Result.mapError (\_ -> ()) result)
```

### Auth endpoints

| Function | Method | Path | Returns |
|---|---|---|---|
| `login` | POST | `/auth/login` | `Result Http.Error String` (JWT) |
| `register` | POST | `/auth/register` | `Result Http.Error ()` |
| `requestOtp` | POST | `/auth/otp/request` | `Result Http.Error ()` |
| `verifyOtp` | POST | `/auth/otp/verify` | `Result Http.Error String` (JWT) |
| `verifyEmail` | POST | `/auth/verify-email` | `Result Http.Error String` (JWT) |
| `forgotPassword` | POST | `/auth/forgot-password` | `Result Http.Error ()` |
| `resetPassword` | POST | `/auth/reset-password` | `Result Http.Error ()` |

### Profile endpoints

| Function | Method | Path | Returns |
|---|---|---|---|
| `getMe` | GET | `/me` | `Result Http.Error (User, Profile)` |
| `updateProfile` | PUT | `/me/profile` | `Result Http.Error ()` |
| `updatePreferences` | PUT | `/me/preferences` | `Result Http.Error ()` |

### Activities endpoints

| Function | Method | Path | Returns |
|---|---|---|---|
| `listActivities` | GET | `/activities?limit=N` | `Result Http.Error (List Activity)` |
| `createActivity` | POST | `/activities` | `Result Http.Error Activity` |
| `updateActivity` | PUT | `/activities/:id` | `Result Http.Error ()` |
| `deleteActivity` | DELETE | `/activities/:id` | `Result Http.Error ()` |

---

## CSS Design System

All styles are in `src/styles.css`. CSS custom properties define the design tokens so colours and spacing can be changed in one place.

```css
:root {
    --color-primary:     #3b82f6;
    --color-danger:      #ef4444;
    --color-surface:     #1e293b;
    --color-background:  #0f172a;
    --color-text:        #f1f5f9;
    --color-text-muted:  #94a3b8;
    --color-border:      #334155;
    --radius:            6px;
    --shadow:            0 2px 8px rgba(0,0,0,0.4);
}
```

Key CSS classes:

| Class | Purpose |
|---|---|
| `.btn`, `.btn--primary`, `.btn--danger`, `.btn--ghost` | Button variants |
| `.btn--oauth` | Full-width OAuth provider button |
| `.form-group`, `.form-label`, `.form-input` | Labelled input stack |
| `.form-error`, `.form-success` | Inline feedback messages |
| `.activity-table`, `.activity-table__th`, `.activity-table__td` | Sortable data table |
| `.activity-table__th--sortable` | Clickable sort header (cursor: pointer) |
| `.calendar`, `.calendar__grid`, `.calendar__cell` | 7-column CSS grid calendar |
| `.calendar__cell--other-month` | Dimmed leading/trailing days |
| `.calendar__nav`, `.calendar__month-label` | Month navigation bar |
| `.activity-badge` | Emoji icon badge on calendar day |
| `.modal-backdrop`, `.modal-dialog` | Full-viewport overlay + centered card |
| `.login-page`, `.login-card`, `.login-tabs`, `.login-tab--active` | Login card layout |
| `.app-layout`, `.page-container` | Top-level page chrome |
| `.nav`, `.nav__email`, `.nav__logout` | Navigation bar |

---

## Development Setup

### Prerequisites

- Node.js 18+
- Elm 0.19.1 (`npm install -g elm`)
- elm-format (`npm install -g elm-format`) — optional but recommended
- The sports-log Rust backend running on `localhost:3000`

### Install and run

```bash
cd /home/rdoherty/play/elm/sports-log-ui
npm install
npm run dev
# Open http://localhost:5173
```

Vite proxies `/auth`, `/activities`, and `/me` to `http://localhost:3000`, so no CORS configuration is needed in the backend during development.

### Start the backend

```bash
cd /home/rdoherty/play/rust/sports-log
DATABASE_URL=postgres://sports:sports@localhost/sports_log \
JWT_SECRET=devsecret \
APP_BASE_URL=http://localhost:5173 \
GOOGLE_CLIENT_ID=x GOOGLE_CLIENT_SECRET=x \
FACEBOOK_CLIENT_ID=x FACEBOOK_CLIENT_SECRET=x \
cargo run
```

`APP_BASE_URL` must point to the Vite dev server address so that the OAuth callback redirect lands in the Elm app.

### Format code

```bash
npm run format
# or:
elm-format src/ --yes
```

---

## Production Build

```bash
npm run build
# Output: dist/
```

Vite compiles the Elm source to optimised JavaScript (`elm make --optimize`), bundles it with tree-shaking, and emits static files to `dist/`. The Vite dev server and its proxy are not part of the production output.

Copy the `dist/` directory to whatever static file host nginx is configured to serve. The Elm bundle has no runtime dependencies beyond what is embedded in it.

---

## nginx Configuration (Production)

nginx serves the static bundle and proxies API calls to the sports-log container. A minimal site config:

```nginx
server {
    listen 80;
    server_name yourdomain.com;
    root /var/www/sports-log-ui;

    # Serve static files; fall back to index.html for client-side routing
    location / {
        try_files $uri $uri/ /index.html;
    }

    # Proxy API paths to the backend
    location /auth {
        proxy_pass http://sports-log:3000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }

    location /activities {
        proxy_pass http://sports-log:3000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }

    location /me {
        proxy_pass http://sports-log:3000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
}
```

The `try_files $uri $uri/ /index.html` directive is critical — without it, direct navigation to `/activities` or `/profile` returns a 404 because those paths don't exist as files. Elm handles the route client-side once `index.html` loads.

Add TLS via Certbot/Let's Encrypt:

```bash
sudo dnf install certbot python3-certbot-nginx
sudo certbot --nginx -d yourdomain.com
```

---

## Future Work

- **Wire email/SMS back-ends** — registration and OTP flows show the correct UI states, but the backend currently logs instead of sending. Once `lettre` SMTP and Twilio are wired on the backend side, these flows will work end-to-end without any frontend changes.
- **OAuth CSRF validation** — the backend does not yet validate the OAuth2 state parameter in the callback. Until it does, the OAuth flow is vulnerable to CSRF. Frontend change: none required; this is a backend-only fix.
- **Garmin Connect sync** — when the backend gains a Garmin integration, a "Sync Garmin" button on the Activities page would trigger a backend sync and then refetch the activities list.
- **Activity filtering improvements** — the current filter is an exact type match. A dropdown of known types or partial-match search would be more usable.
- **Pagination** — the current `limit=500` fetch works for reasonable volumes. For large accounts, replace with cursor-based pagination and lazy-load as the user scrolls.
- **Units display** — the Activities table always shows distance in km/m. It should read `profile.preferredUnits` and convert to miles when set to `"imperial"`.
- **Error toasts** — failed API calls currently show no user-visible feedback on the Activities page (the error is silently ignored). A toast notification component would improve this.
- **Keyboard navigation** — the modal has no focus trap and no Escape-to-close. Both are expected by users and screen readers.
