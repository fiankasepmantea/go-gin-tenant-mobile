import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';

/// A failed load with a retry button.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    // A refusal (403) is not a connection problem and trying again will not change it.
    final failure = error;
    final forbidden = failure is ApiException && failure.status == 403;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              forbidden ? Icons.lock_outline : Icons.cloud_off_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(forbidden ? s.t('error.forbiddenPage') : s.errorText(error), textAlign: TextAlign.center),
            if (!forbidden) ...<Widget>[
              const SizedBox(height: 16),
              FilledButton.tonal(onPressed: onRetry, child: Text(s.t('common.retry'))),
            ],
          ],
        ),
      ),
    );
  }
}
