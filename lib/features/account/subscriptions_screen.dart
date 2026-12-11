import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/models.dart';
import '../../state/data_providers.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/ui.dart';
import '../shell.dart';
import 'orders_screen.dart';

/// CU-35 My subscriptions (from completed orders with start/end dates).
class SubscriptionsScreen extends ConsumerStatefulWidget {
  const SubscriptionsScreen({super.key});
  @override
  ConsumerState<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends ConsumerState<SubscriptionsScreen> {
  bool _expired = false;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final subs = ref.watch(subscriptionsProvider);
    final all = subs.value ?? const <Subscription>[];
    final active = all.where((s) => !s.expired).toList();
    final expired = all.where((s) => s.expired).toList();
    final list = _expired ? expired : active;
    return Screen(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TopBar(title: 'My subscriptions'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Segmented<bool>(
              options: const [false, true],
              value: _expired,
              height: 48,
              labels: {false: 'Active (${active.length})', true: 'Expired (${expired.length})'},
              onChanged: (v) => setState(() => _expired = v),
            ),
          ),
          Expanded(
            child: subs.isLoading && all.isEmpty
                ? const Loading()
                : list.isEmpty
                ? SingleChildScrollView(
                    child: EmptyState(
                      icon: L.refreshCw,
                      title: _expired ? 'Nothing expired' : 'No active subscriptions',
                      body: _expired ? 'Ended plans will show up here so you can renew them.' : 'Once an order is completed, its plan and end date show up here.',
                      action: _expired ? null : 'Browse the shop',
                      onAction: () => context.go('/shop'),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final s = list[i];
                      final urgent = s.expired || s.endingSoon;
                      final product = ref.watch(productByIdProvider(s.item.productId));
                      return RiseIn(
                        child: PCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  OrderItemArt(item: s.item, size: 52),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(s.item.productName, style: T.titleSm.copyWith(color: c.fg1)),
                                        Text('${s.item.planName.isEmpty ? '' : '${s.item.planName} · '}${s.expired ? 'Ended' : 'Ends'} ${dayMonthYear(s.end)}', style: T.bodySm.copyWith(color: c.fg2)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(s.expired ? 'Expired' : '${s.daysLeft} days left', style: T.labelMd.copyWith(color: s.expired ? c.error : (s.endingSoon ? c.pending.fg : c.fg2))),
                                  ),
                                  Text('${s.totalDays} days', style: T.labelMd.copyWith(color: c.fg3)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(minHeight: 6, value: s.daysLeft / s.totalDays, color: s.endingSoon ? c.primary : c.success, backgroundColor: c.surface3),
                              ),
                              const SizedBox(height: 12),
                              Btn(
                                'Renew · ${rs(product?.planAt(0).price ?? s.item.price)}',
                                icon: L.refreshCw,
                                kind: urgent ? BtnKind.primary : BtnKind.outline,
                                height: 44,
                                glow: false,
                                onTap: () => context.push('/product/${s.item.productId}'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
