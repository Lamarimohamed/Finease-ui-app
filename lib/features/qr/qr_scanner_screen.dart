import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../shared/widgets/finease_widgets.dart';

/// Reusable camera QR scanner powered by `mobile_scanner`, with a demo manual
/// payload entry fallback for emulators and tests.
class QrScannerScreen extends StatefulWidget {
  final String? title;
  final String? demoSamplePayload;
  final String? demoSampleLabel;

  const QrScannerScreen({
    super.key,
    this.title,
    this.demoSamplePayload,
    this.demoSampleLabel,
  });

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController();
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null && raw.trim().isNotEmpty) {
        _handled = true;
        Navigator.of(context).pop(raw.trim());
        return;
      }
    }
  }

  Future<void> _enterManually() async {
    final ctrl = TextEditingController(text: widget.demoSamplePayload ?? '');
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(ctx.tr('qr_paste_title'), style: AppText.heading),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: ctx.tr('qr_paste_hint'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(ctx.tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: Text(
              ctx.tr('continue'),
              style: const TextStyle(color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (!mounted || value == null || value.isEmpty) return;
    _handled = true;
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(
              title: widget.title ?? context.tr('scan_qr'),
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            MobileScanner(
                              controller: _controller,
                              onDetect: _onDetect,
                              errorBuilder: (_, _) => Container(
                                color: AppColors.heading,
                                alignment: Alignment.center,
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  context.tr('qr_camera_unavailable'),
                                  style: AppText.footnote.copyWith(
                                    color: Colors.white,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                            Center(
                              child: Container(
                                width: 220,
                                height: 220,
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: AppColors.primary,
                                    width: 3,
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (widget.demoSamplePayload != null) ...[
                      PrimaryButton(
                        label: widget.demoSampleLabel ??
                            context.tr('qr_use_demo_scan'),
                        onPressed: () {
                          _handled = true;
                          Navigator.of(context).pop(widget.demoSamplePayload);
                        },
                      ),
                      const SizedBox(height: 10),
                    ],
                    SecondaryButton(
                      label: context.tr('qr_paste_action'),
                      onPressed: _enterManually,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
