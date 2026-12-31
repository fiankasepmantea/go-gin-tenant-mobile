# Rules for AI assistants and contributors

Backend: https://github.com/fiankasepmantea/go-gin-tenant-template (its `docs/http-api.md` and `/openapi.json` are the API contract).
Web console: https://github.com/fiankasepmantea/go-gin-tenant-web (same screens, same rules; `src/i18n/messages.ts` has the texts).

## Required

- Everything in this repository is written in English: code, comments, documentation, commit messages, pull request
  descriptions. The only exceptions are the UI texts in `lib/core/i18n/strings_id.dart` and `strings_en.dart`, and the
  Indonesian translations of documents, which sit next to the English file (`*.id.md`). Add every UI text to both
  dictionaries; `flutter test` fails when the keys differ.
- Branch on `ApiException.code` (the `error.code` of the API), never on the message text.
- All HTTP goes through `lib/core/api/api_client.dart`. Screens and controllers never use Dio directly.
- Tokens live only in `SecureTokenStore` (Android Keystore, iOS Keychain). Never in `SharedPreferences`, logs or
  screens.
- Paths passed to `ApiClient` start with `/` and are relative to `/api/v1`.
- Run `flutter analyze` and `flutter test` before finishing.

## Structure

- A feature lives in `lib/features/<feature>/` with four folders, created only when something goes in them:
  `data/` (models, repositories), `logic/` (controllers, providers, pure rules), `screens/` (one screen per file),
  `widgets/` (pieces a screen uses, one public widget per file).
- Shared UI is in `lib/core/widgets/`, one widget per file. `lib/app/` holds only what spans features: session, router,
  the home shell and app-wide providers. A provider sits in the feature that owns the data (`logic/<feature>_providers.dart`).
- Import with `package:go_gin_tenant_mobile/...`, never with `../`. A file stays under about 300 lines: when a screen
  grows past that, move a section into `widgets/`.
- Tests mirror `lib/`: `test/features/<feature>/`, `test/core/<area>/`. Shared fakes are in `test/support/`.

## Forbidden

- Reading, creating or committing real configuration (`config/dart_defines.json`, keystores, `key.properties`). Only
  `*.example` files, without secrets.
- Adding a dependency without a reason in the pull request description.
- Calling a user-facing text by a hard-coded string. Use `context.s.t('key')`.
- Copying third-party designs, wordmarks, images or licensed fonts.
