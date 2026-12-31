import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/validation/validators.dart';

/// The name, the username and the e-mail of the user form. The username cannot be changed once the user exists.
class UserProfileFields extends StatelessWidget {
  const UserProfileFields({
    super.key,
    required this.name,
    required this.username,
    required this.email,
    required this.editing,
    required this.error,
  });

  final TextEditingController name;
  final TextEditingController username;
  final TextEditingController email;
  final bool editing;

  /// The failed save, if any: its field problems show under the matching input.
  final Object? error;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final v = Validators(s);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextFormField(
          controller: name,
          decoration: InputDecoration(labelText: s.t('users.name')),
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.words,
          forceErrorText: s.fieldError(error, 'name'),
          validator: v.name,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: username,
          readOnly: editing,
          decoration: InputDecoration(labelText: s.t('form.username')),
          textInputAction: TextInputAction.next,
          autocorrect: false,
          enableSuggestions: false,
          forceErrorText: s.fieldError(error, 'username'),
          validator: editing ? null : v.username,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: email,
          decoration: InputDecoration(labelText: s.t('users.email')),
          textInputAction: editing ? TextInputAction.done : TextInputAction.next,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          enableSuggestions: false,
          forceErrorText: s.fieldError(error, 'email'),
          validator: v.email,
        ),
      ],
    );
  }
}
