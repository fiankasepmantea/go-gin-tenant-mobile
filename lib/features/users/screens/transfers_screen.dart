import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:go_gin_tenant_mobile/core/i18n/app_strings.dart';
import 'package:go_gin_tenant_mobile/core/widgets/empty_view.dart';
import 'package:go_gin_tenant_mobile/core/widgets/error_view.dart';
import 'package:go_gin_tenant_mobile/features/users/data/transfer.dart';
import 'package:go_gin_tenant_mobile/features/users/logic/users_providers.dart';

/// 2026-12-17 14:05, in the time zone of the phone.
String formatTransferTime(DateTime time) {
  final t = time.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
}

/// The history of one user (moves, promotions, demotions), newest first (GET /users/:id/transfers).
class TransfersScreen extends ConsumerStatefulWidget {
  const TransfersScreen({super.key, required this.userId});

  final String userId;

  @override
  ConsumerState<TransfersScreen> createState() => _TransfersScreenState();
}

class _TransfersScreenState extends ConsumerState<TransfersScreen> {
  List<Transfer>? _items;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await ref.read(usersRepositoryProvider).transfers(widget.userId);
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    Widget body;
    final items = _items;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = ErrorView(error: _error!, onRetry: _load);
    } else if (items == null || items.isEmpty) {
      body = EmptyView(message: s.t('transfers.empty'), icon: Icons.swap_horiz);
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        separatorBuilder: (BuildContext context, int index) => const SizedBox(height: 8),
        itemBuilder: (BuildContext context, int index) => _TransferCard(item: items[index]),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(s.t('transfers.title'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: body),
        ),
      ),
    );
  }
}

class _TransferCard extends StatelessWidget {
  const _TransferCard({required this.item});

  final Transfer item;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final theme = Theme.of(context);
    final none = s.t('transfers.none');
    Widget line(String label, String? from, String? to) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text.rich(
          TextSpan(
            children: <InlineSpan>[
              TextSpan(text: '$label: ', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline)),
              TextSpan(text: '${from ?? none} → '),
              TextSpan(text: to ?? none, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      );
    }

    final by = item.changedByName;
    final kindKey = switch (item.effectiveKind) {
      Transfer.kindPromotion => 'transfers.kindPromotion',
      Transfer.kindDemotion => 'transfers.kindDemotion',
      Transfer.kindPosition => 'transfers.kindPosition',
      _ => 'transfers.kindTransfer',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(s.t(kindKey), style: theme.textTheme.titleSmall),
            const SizedBox(height: 2),
            Text(
              by == null || by.isEmpty
                  ? formatTransferTime(item.createdAt)
                  : '${formatTransferTime(item.createdAt)} · ${s.t('transfers.by', <String, Object>{'name': by})}',
              style: theme.textTheme.labelMedium,
            ),
            if (item.unitMoved) line(s.t('transfers.unit'), item.fromUnit, item.toUnit),
            if (item.groupMoved) line(s.t('transfers.group'), item.fromGroupName, item.toGroupName),
            if (item.positionOrLevelMoved) line(s.t('transfers.position'), item.fromPosition, item.toPosition),
          ],
        ),
      ),
    );
  }
}
