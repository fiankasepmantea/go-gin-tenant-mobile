/// The endpoints the signed-in user may call (GET /auth/permissions).
class MyPermissions {
  const MyPermissions(this._granted) : _all = false;

  /// Everything is allowed: used when the list is not known (the API still decides).
  const MyPermissions.all()
      : _granted = const <String>{},
        _all = true;

  final Set<String> _granted;
  final bool _all;

  /// True when [method] on [path] (for example `GET`, `users/import/template`; the `/api/v1/` prefix is added) is
  /// granted. Route parameters are written as the API writes them, for example `users/:id`.
  bool can(String method, String path) => _all || _granted.contains('$method /api/v1/$path');
}
