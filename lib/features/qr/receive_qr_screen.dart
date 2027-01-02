import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/money/money.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../shared/widgets/finease_widgets.dart';

/// Receive Money QR screen displaying the user's QR code (`qr_flutter`),
/// full name underneath, optional requested amount, copy/share, and a Demo
/// incoming transfer trigger whose notification shows sender name and amount.
class ReceiveQrScreen extends StatefulWidget {
  const ReceiveQrScreen({super.key});

  @override
  State<ReceiveQrScreen> createState() => _ReceiveQrScreenState();
}

class _ReceiveQrScreenState extends State<ReceiveQrScreen> {
  final _amountCtrl = TextEditingController();
  bool _simulating = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  int? get _optionalAmountCentimes {
    final parsed = Money.parseToCentimes(_amountCtrl.text);
    return (parsed != null && parsed > 0) ? parsed : null;
  }

  Future<void> _simulateIncoming(AppStore store) async {
    if (_simulating) return;
    setState(() => _simulating = true);
    final cur = store.currencyObj;
    final amt = _optionalAmountCentimes ?? 250000; // Default 2,500.00
    const senderName = 'Yasmine Mansouri';

    final res = await store.receiveDemoTransfer(
      senderName: senderName,
      amountCentimes: amt,
      currency: cur.code,
    );
    if (!mounted) return;
    setState(() => _simulating = false);
    if (res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${context.tr('received_from')} $senderName: ${Money.format(amt, cur)}',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final user = store.user;
    final cur = store.currencyObj;
    final optAmt = _optionalAmountCentimes;
    final fullName = user?.fullName ?? 'Finease User';
    final accNumber = user?.accountNumber ?? '167894264852';

    final payload = FineaseQrPayload(
      kind: 'p2p',
      identifier: accNumber,
      displayName: fullName,
      phone: user?.phone,
      amountCentimes: optAmt,
      currency: optAmt != null ? cur.code : null,
    ).encode();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(
              title: context.tr('receive_qr_title'),
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.stroke),
                    ),
                    child: Column(
                      children: [
                        QrImageView(
                          data: payload,
                          version: QrVersions.auto,
                          size: 210,
                          backgroundColor: AppColors.white,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: AppColors.heading,
                          ),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: AppColors.heading,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          fullName,
                          style: AppText.title2,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${user?.phone ?? ''} • $accNumber',
                          style: AppText.caption1,
                          textAlign: TextAlign.center,
                        ),
                        if (optAmt != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              Money.format(optAmt, cur),
                              style: AppText.subheadingSemibold.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  FinEaseInput(
                    label: '${context.tr('receive_optional_amount')} (${cur.code})',
                    hint: '0.00',
                    controller: _amountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: context.tr('receive_share_copy'),
                    onPressed: () {
                      final shareText = optAmt != null
                          ? 'FinEase Pay $fullName ($accNumber) — ${Money.format(optAmt, cur)}\n$payload'
                          : 'FinEase Pay $fullName ($accNumber)\n$payload';
                      Clipboard.setData(ClipboardData(text: shareText));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(context.tr('receive_copied')),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  SecondaryButton(
                    label: context.tr('receive_simulate_demo'),
                    onPressed: _simulating ? null : () => _simulateIncoming(store),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
