import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/api/api_exception.dart';
import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/confirm_dialog.dart';
import 'package:go_gin_tenant_mobile/core/widgets/empty_view.dart';
import 'package:go_gin_tenant_mobile/core/widgets/error_view.dart';
import 'package:go_gin_tenant_mobile/core/widgets/feedback.dart';
import 'package:go_gin_tenant_mobile/features/operator/data/operator_models.dart';
import 'package:go_gin_tenant_mobile/features/operator/logic/operator_filter.dart';
import 'package:go_gin_tenant_mobile/features/operator/logic/operator_providers.dart';
import 'package:go_gin_tenant_mobile/features/operator/widgets/contract_dialog.dart';
import 'package:go_gin_tenant_mobile/features/operator/widgets/new_tenant_dialog.dart';
import 'package:go_gin_tenant_mobile/features/operator/widgets/operator_tenant_tile.dart';
import 'package:go_gin_tenant_mobile/features/operator/widgets/rename_dialog.dart';
import 'package:go_gin_tenant_mobile/features/operator/widgets/suspend_dialog.dart';

/// Every tenant with its contract: search, filters, contract editing, rename, suspend and resume, the contract check
/// and new tenants. Every change reloads the list from the server.
class OperatorConsoleScreen extends ConsumerStatefulWidget {
  const OperatorConsoleScreen({super.key});

  @override
  ConsumerState<OperatorConsoleScreen> createState() => _OperatorConsoleScreenState();
}

class _OperatorConsoleScreenState extends ConsumerState<OperatorConsoleScreen> {
  final TextEditingController _search = TextEditingController();
  OperatorFilter _filter = OperatorFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() => ref.invalidate(operatorTenantsProvider);

  /// Runs a change, reloads the list, and says what went wrong in a message.
  Future<void> _run(Future<void> Function() change) async {
    try {
      await change();
      _reload();
    } on ApiException catch (error) {
      if (!mounted) return;
      showMessage(context, context.s.errorText(error));
    }
  }

  Future<void> _onAction(OperatorTenant tenant, OperatorAction action) async {
    final repository = ref.read(operatorRepositoryProvider);
    if (repository == null) return;
    final s = context.s;
    switch (action) {
      case OperatorAction.contract:
        final savedContract = await showDialog<bool>(context: context, builder: (BuildContext context) => ContractDialog(tenant: tenant));
        if (savedContract == true) {
          // The server also changed the status when the contract asks for it: reload to show what it says.
          _reload();
          if (mounted) showMessage(context, s.t('operator.saved'));
        }
      case OperatorAction.rename:
        final savedName = await showDialog<bool>(context: context, builder: (BuildContext context) => RenameDialog(tenant: tenant));
        if (savedName == true) {
          _reload();
          if (mounted) showMessage(context, s.t('operator.renamed'));
        }
      case OperatorAction.suspend:
        final reason = await showDialog<String>(context: context, builder: (BuildContext context) => SuspendDialog(tenant: tenant));
        if (reason != null) await _run(() => repository.suspend(tenant.code, reason: reason));
      case OperatorAction.resume:
        final name = tenant.name.isEmpty ? tenant.code : tenant.name;
        final ok = await confirmDialog(
          context,
          title: s.t('operator.resumeTitle'),
          body: s.t(tenant.overdue ? 'operator.resumeBodyOverdue' : 'operator.resumeBody', <String, Object>{'name': name}),
          confirmLabel: s.t('operator.resume'),
        );
        if (ok) await _run(() => repository.resume(tenant.code));
    }
  }

  Future<void> _enforce() async {
    final repository = ref.read(operatorRepositoryProvider);
    if (repository == null) return;
    final s = context.s;
    try {
      final suspended = await repository.enforce();
      _reload();
      if (!mounted) return;
      await infoDialog(
        context,
        title: s.t('operator.enforceTitle'),
        body: suspended.isEmpty ? s.t('operator.enforceNone') : s.t('operator.enforceDone', <String, Object>{'list': suspended.join(', ')}),
      );
    } on ApiException catch (error) {
      if (mounted) showMessage(context, s.errorText(error));
    }
  }

  Future<void> _newTenant() async {
    final s = context.s;
    final created = await showDialog<OperatorTenant>(context: context, builder: (BuildContext context) => const NewTenantDialog());
    if (created == null) return;
    _reload();
    if (mounted) showMessage(context, s.t('operator.created', <String, Object>{'name': created.name}));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final tenants = ref.watch(operatorTenantsProvider);
    final filters = <OperatorFilter, String>{
      OperatorFilter.all: s.t('operator.filterAll'),
      OperatorFilter.attention: s.t('operator.filterAttention'),
      OperatorFilter.suspended: s.t('operator.filterSuspended'),
      OperatorFilter.due: s.t('operator.filterDue'),
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('operator.title')),
        actions: <Widget>[
          IconButton(tooltip: s.t('operator.enforce'), icon: const Icon(Icons.rule), onPressed: _enforce),
          IconButton(
            tooltip: s.t('operator.signOut'),
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(operatorKeyProvider.notifier).clear(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newTenant,
        icon: const Icon(Icons.add),
        label: Text(s.t('operator.new')),
      ),
      body: SafeArea(
        child: tenants.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace _) => ErrorView(error: error, onRetry: _reload),
          data: (List<OperatorTenant> all) {
            final shown = filterTenants(all, _filter, _search.text);
            return RefreshIndicator(
              onRefresh: () async {
                _reload();
                await ref.read(operatorTenantsProvider.future);
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                children: <Widget>[
                  Text(
                    s.t('operator.summary', <String, Object>{'n': all.length, 'm': attentionCount(all)}),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _search,
                    decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: s.t('operator.search')),
                    onChanged: (String _) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: <Widget>[
                      for (final entry in filters.entries)
                        ChoiceChip(
                          label: Text(entry.value),
                          selected: _filter == entry.key,
                          onSelected: (bool _) => setState(() => _filter = entry.key),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (shown.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 48),
                      child: EmptyView(
                        message: all.isEmpty ? s.t('operator.empty') : s.t('operator.noMatch'),
                        icon: Icons.apartment_outlined,
                      ),
                    )
                  else
                    for (final tenant in shown)
                      OperatorTenantTile(tenant: tenant, onAction: (OperatorAction action) => _onAction(tenant, action)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
