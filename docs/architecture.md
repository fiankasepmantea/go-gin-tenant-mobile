# Architecture

```text
screen (ConsumerWidget)  ->  controller / provider (Riverpod)  ->  repository  ->  ApiClient (Dio)  ->  API
```

## One place for HTTP: `ApiClient`

`lib/core/api/api_client.dart` is the only code that talks HTTP.

- Adds `Authorization: Bearer <access token>` to every call except the public ones (`authenticated: false`).
- Refreshes an access token that is about to expire **before** the call, and once after a `401`, then repeats the call.
- Refresh tokens are single use and rotated by the server (reusing one revokes every session). So concurrent calls
  that need a refresh share **one** refresh request (`_inflightRefresh`).
- If the server refuses the refresh token (a 4xx other than 408 and 429), the tokens are cleared and the session
  callback runs; the router then shows the login screen with a notice. A network error or a 5xx during refresh keeps
  the session, so a bad connection never signs anybody out.
- Every failure is an `ApiException` with the stable `code` of the API. Screens map it to a text with
  `AppStrings.errorText` and to field messages with `AppStrings.fieldError`.

Paths always start with `/` and are relative to `API_BASE_URL/api/v1` (Dio joins the two by plain concatenation).

## Tenants

The tenant code is typed at login and sent as `X-Tenant-Code`. After login the tenant comes from the token, so no
other call sends it. The code is remembered in `SharedPreferences` to prefill the next login.

## Session and routing

`sessionProvider` holds `loading`, `signedOut` or `signedIn`. It starts `loading`, reads the token store once, and is
changed by login, sign out, password change and a refused refresh. `redirectFor` in `lib/app/router.dart` decides where
each state may go and is unit tested. Data providers watch `signedInProvider`, so a new sign in never shows the data
of the previous account.

## Permissions screen

Same rule as the web console: if the group is the one of the signed-in user, a change that removes
`GET /api/v1/groups`, `GET/PUT /api/v1/groups/:id/permissions` or `GET /api/v1/rbac/endpoints` is refused before it is
sent (`lockoutRisk`). When the app cannot find out whether it is the user's own group, it assumes it is.

## Users who may not manage groups

A user whose group was not granted `GET /api/v1/groups` (a cashier, for example) gets `403` on the group list. The app
asks the server instead of guessing: `canReadGroupsProvider` is false after such a `403`, and then

- the Groups tab is left out of the bottom navigation (and the user is moved away if they were on it),
- the users list shows the group of a user only when its name is known, and never "No group" for a user who has one,
- the group filter and the group picker of the user form are hidden (an edit sends the user's group back unchanged),
- `ErrorView` shows a lock and "no access" for a `403`, without a retry button.

While the list loads, or when it fails for another reason (no connection), the app assumes access. The server stays the
only authority: this only keeps the screens honest. See the backend `docs/rbac.md`.

## Which users a person sees

The API decides, and the app only shows what it gets. Every user in `GET /users` carries `group_name`, so a row reads
`username · group` without loading the groups (a user who may not read groups still sees the name). Each group has a
`user_visibility`: `tenant` (members see every user of the tenant, the default) or `group` (members see only the users
of their own group). Users of another tenant are never returned, whatever the setting. The group form has a selector
for it. A user who sees only their group also cannot add users to another group, and the API answers `403` or `404`
where the app would offer it: the screens do not hide those actions. Inside a `group` group a user also has a level
(`group_rank`, 0-1000, a field in the user form): a user sees the users of the group of lower or equal level, so a manager
sees the staff and the staff does not see the manager. The API enforces it; the list simply comes back shorter. See the backend `docs/users-api.md`.

For an organisation with a tree of units (Mabes, Polda, Polres, Polsek) a user has a unit (`unit_id`, `unit_code`, `unit_name`) and a group can have the visibility `unit`: its members see their own unit and every unit below it. The user form shows a unit picker when `GET /units` is allowed (administrators; for anyone else the list is empty and the picker is hidden, and the unit is sent only when the picker could show it). The units themselves are managed in the web console. A person with two roles has extra groups (`extra_groups` on the user, chips in the user form): permissions add up and the widest visibility wins; the chips are sent only when the form could show every extra group the user has (needs backend migration 000017). Needs the backend migration 000016.

Backend migration 000018 adds, and the app uses: a default level per group (`default_rank`, a field in the group form; the user form starts with the level of the chosen group until the administrator types another one), a picture per user (`avatar_file_id`; chosen from the gallery with `image_picker`, made small by the picker (512 px, JPEG), sent with `PUT /users/:id/avatar` and shown with `GET /auth/users/:id/avatar` through the API client, so the token is never in an image address; the bytes are cached per file id), the profile card (`GET /auth/profile`: top of the Account screen, one line above the user list), the history of moves between units and groups (`GET /users/:id/transfers`; History in the user menu and in the edit form) and filters that contain the text (`username`, `name`). After a sign out the login screen starts with the tenant that was used (kept in `SharedPreferences`; it holds only the tenant code, never a token). The only new dependency is `image_picker`, for the gallery.

## Updates

`GET /public/app-versions/check` runs once at start. `force_update` shows a screen that blocks the app and opens the
package or store link. `update_available` without `force_update` shows a note on the Account screen. A failed check never blocks
anything.

## Texts

`lib/core/i18n/strings_id.dart` and `strings_en.dart` hold the texts; `flutter test` checks that both have the same
keys and placeholders and that every key used in `lib/` exists. There is no code generation on purpose.

## Structure and import

The **Structure** tab (the fourth branch of the shell, so the branches of Users, Groups and Account keep their indexes) holds
the units (`GET/POST /units`, `PATCH/DELETE /units/:id`) and the positions (`GET/POST /positions`, `PATCH/DELETE
/positions/:id`). It shows when the group may read units or positions; each tab, button and menu item shows only when the
group may call its endpoint. Lists load 10 per request (infinite scroll). Add and edit are dialogs; a delete asks first,
and a 409 `conflict` (users or units below, or users holding the position) opens a message instead of a generic error.
A unit code is digits only; a new code also changes the codes below it, and the API answers 409 (taken) or 400 (related
by prefix). A position has a level (0-1000) and the most holders per unit (`max_per_unit`, 0 = no limit).

**Import** (`/users/import`, the upload button of the Users screen, needs `POST /users/import`) sends one `.xlsx` file as
multipart field `file` to `POST /users/import`. "Check" adds `?dry_run=true` (nothing is created); "Import" creates the
users, all or nothing. A 422 `validation_failed` lists `row N column` with a rule, shown per row. The file is limited to
5 MiB (checked before the upload) and 500 users. The template is downloaded in the web console, not in the app. The only
new dependency is `file_picker`, for the system file chooser (no storage permission needed).

## One-time codes and contact data

A forgotten password can be reset by an e-mail link, or by a 6-digit code sent by e-mail or WhatsApp
(`POST /auth/password/otp/request`, then `/auth/password/otp/reset`; the `/reset-code` screen). Changing the own password asks
for a code when the server says so (a 422 on the field `code`): the form then shows the channel choice and the code input,
and the code goes along as `otp`. The **Account** screen shows the e-mail address and the WhatsApp number (`phone`, `+62…`),
and changes either through `POST /auth/account/contact/otp` (the code goes to the NEW value) and `PUT /auth/account/contact`.
The user forms have an optional WhatsApp number; an empty text removes it on edit. `otpErrorText` maps the field of the
422 answer (`code`, `channel`, `contact`) and a 409 to a text.

## Operator console

The login screen has an **Operator console** entry (`/operator`, reachable signed out). The operator key is typed, checked
with one call (`GET /operator/tenants`), and kept in `operatorKeyProvider`: **memory only**, never in the token store, the
preferences or a log, and gone when the app closes or the operator leaves the console. Calls go through
`OperatorRepository`, which sends `Authorization: Bearer <key>` with `authenticated: false`, so no user token is added and
no refresh is tried. The console lists the tenants (search, filters, "needs attention" first), edits the contract (the
server syncs the status: a renewed contract resumes a tenant that was stopped for the contract), renames, suspends and
resumes, runs the contract check and creates a tenant with its first administrator. Every change reloads the list.
The tenant logo is not edited here: the tenant administrator sets it in the Account screen.
