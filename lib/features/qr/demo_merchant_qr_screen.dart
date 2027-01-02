import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/money/money.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../shared/widgets/finease_widgets.dart';
import 'scan_to_pay_screen.dart';

/// Demo Merchant QR generator screen (Feature C):
/// Generates both Static (customer types amount) and Dynamic (fixed DZD amount)
/// merchant QR codes using `qr_flutter` for testing Scan to Pay.
class DemoMerchantQrScreen extends StatefulWidget {
  const DemoMerchantQrScreen({super.key});

  @override
  State<DemoMerchantQrScreen> createState() => _DemoMerchantQrScreenState();
}

class _DemoMerchantQrScreenState extends State<DemoMerchantQrScreen> {
  int _mode = 1; // 0: Static QR, 1: Dynamic QR
  final _nameCtrl = TextEditingController(text: 'Café Casbah Algiers (Demo)');
  final _idCtrl = TextEditingController(text: 'MRC-DZ-1042');
  final _amountCtrl = TextEditingController(text: '1250');

  @override
  void dispose() {
    _nameCtrl.dispose();
    _idCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  FineaseQrPayload get _payload {
    final amt = _mode == 1 ? Money.parseToCentimes(_amountCtrl.text) : null;
    return FineaseQrPayload(
      kind: 'merchant',
      identifier: _idCtrl.text.trim().isEmpty ? 'MRC-DZ-0001' : _idCtrl.text.trim(),
      displayName: _nameCtrl.text.trim().isEmpty
          ? 'Demo Merchant'
          : _nameCtrl.text.trim(),
      amountCentimes: (amt != null && amt > 0) ? amt : null,
      currency: 'DZD',
    );
  }

  @override
  Widget build(BuildContext context) {
    final payload = _payload;
    final encoded = payload.encode();
    final dzd = Currency.byCode('DZD');

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(title: context.tr('merchant_qr_title')),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  FinEaseSegmentedPicker(
                    options: [
                      context.tr('stp_static_qr'),
                      context.tr('stp_dynamic_qr'),
                    ],
                    selectedIndex: _mode,
                    onChanged: (i) => setState(() => _mode = i),
                  ),
                  const SizedBox(height: 16),

                  // Generated QR Card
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
                          data: encoded,
                          version: QrVersions.auto,
                          size: 200,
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
                        const SizedBox(height: 12),
                        Text(
                          payload.displayName,
                          style: AppText.heading,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          payload.isDynamic && payload.amountCentimes != null
                              ? '${Money.format(payload.amountCentimes!, dzd)} • ${context.tr('stp_dynamic_qr')}'
                              : context.tr('stp_static_qr_hint'),
                          style: AppText.footnoteMedium.copyWith(
                            color: AppColors.primary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  FinEaseInput(
                    label: context.tr('stp_merchant_label'),
                    controller: _nameCtrl,
                    prefix: const Icon(
                      Icons.storefront_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  FinEaseInput(
                    label: context.tr('stp_merchant_id'),
                    controller: _idCtrl,
                    onChanged: (_) => setState(() {}),
                  ),
                  if (_mode == 1) ...[
                    const SizedBox(height: 10),
                    FinEaseInput(
                      label: '${context.tr('amount')} (DZD)',
                      hint: '1250',
                      controller: _amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                  const SizedBox(height: 18),
                  PrimaryButton(
                    label: context.tr('merchant_qr_test_scan'),
                    leading: const Icon(
                      Icons.qr_code_scanner_rounded,
                      size: 18,
                      color: AppColors.white,
                    ),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ScanToPayScreen(initialRawQr: encoded),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SecondaryButton(
                    label: context.tr('copy_code'),
                    leading: const Icon(
                      Icons.copy_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: encoded));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(context.tr('copied'))),
                      );
                    },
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
