import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../data/backend.dart';
import '../../state/data_providers.dart';
import '../../widgets/ui.dart';

final _slipProvider = FutureProvider.family<(String, String, Uint8List), String>((ref, fileId) async {
  final repo = ref.watch(orderRepoProvider);
  final info = await repo.slipInfo(fileId);
  final bytes = await repo.slipBytes(fileId);
  return (info.name, info.mimeType, Uint8List.fromList(bytes));
});

/// CU-34 My payment slip: the customer's own uploaded slip (image or PDF).
class SlipScreen extends ConsumerWidget {
  const SlipScreen({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(orderProvider(orderId)).value;
    final slipId = order?.paymentSlipId;
    final slip = slipId == null ? null : ref.watch(_slipProvider(slipId));

    return Theme(
      data: Theme.of(context).copyWith(extensions: [PremifyColors.dark]),
      child: Scaffold(
        backgroundColor: Palette.neutral950,
        body: SafeArea(
          child: Column(
            children: [
              SizedBox(
                height: 64,
                child: Row(
                  children: [
                    const SizedBox(width: 4),
                    IconBtn(L.arrowLeft, label: 'Back', color: Palette.neutral50, onTap: () => context.pop()),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '#${orderNo(orderId)}',
                            style: const TextStyle(fontFamily: T.mono, fontWeight: FontWeight.w600, fontSize: 15, height: 20 / 15, color: Palette.neutral50),
                          ),
                          if (order != null) Text('Uploaded ${dayMonthTime(order.createdAt)}', style: T.bodySm.copyWith(color: Palette.neutral400)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: slip == null
                    ? (order == null
                          ? const Loading()
                          : Center(
                              child: Text('No slip on this order.', style: T.bodyMd.copyWith(color: Palette.neutral400)),
                            ))
                    : slip.when(
                        loading: () => const Loading(),
                        error: (e, _) => Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              '$e',
                              textAlign: TextAlign.center,
                              style: T.bodyMd.copyWith(color: Palette.neutral400),
                            ),
                          ),
                        ),
                        data: (s) => s.$2.contains('pdf')
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 96,
                                      height: 120,
                                      decoration: BoxDecoration(color: Palette.neutral800, borderRadius: BorderRadius.circular(8)),
                                      child: const Icon(L.fileText, size: 44, color: Palette.neutral50),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(s.$1, style: T.titleSm.copyWith(color: Palette.neutral50)),
                                    Text('${(s.$3.length / 1024).round()} KB · PDF', style: T.bodySm.copyWith(color: Palette.neutral400)),
                                  ],
                                ),
                              )
                            : InteractiveViewer(
                                maxScale: 4,
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: Image.memory(s.$3, fit: BoxFit.contain),
                                    ),
                                  ),
                                ),
                              ),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 16, top: 8),
                child: Text('Pinch to zoom · only our staff can see this slip', style: T.bodySm.copyWith(color: Palette.neutral400)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
