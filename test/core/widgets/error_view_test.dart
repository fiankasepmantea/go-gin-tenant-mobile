import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/error_view.dart';

Future<void> _pump(WidgetTester tester, Object error) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: <LocalizationsDelegate<dynamic>>[
        AppStrings.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: Scaffold(body: ErrorView(error: error, onRetry: () {})),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a refusal (403) says there is no access and offers no retry', (WidgetTester tester) async {
    await _pump(tester, const ApiException(status: 403, code: 'forbidden', message: 'Forbidden.'));

    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(find.textContaining('does not have access'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('a connection problem still offers a retry', (WidgetTester tester) async {
    await _pump(tester, const ApiException.network());

    expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });
}
