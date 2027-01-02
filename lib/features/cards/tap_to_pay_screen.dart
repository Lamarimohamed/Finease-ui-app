import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/money/money.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../shared/widgets/finease_widgets.dart';
import '../wallet/transaction_receipt_sheet.dart';

/// Simulated Tap to Pay screen (Feature D):
/// - Pick an active card from My Cards Wallet
/// - Unlock with 6-digit PIN or biometrics (required above configurable threshold)
/// - Animated "Hold near terminal" wave pulse (simulated, NO real NFC HCE)
/// - Demo success (with receipt) or failure (with automatic refund)
/// - Configurable per-tap limit and PIN threshold
class TapToPayScreen extends StatefulWidget {
  const TapToPayScreen({super.key});

  @override
  State<TapToPayScreen> createState() => _TapToPayScreenState();
}

enum _TapPhase { ready, holding, success, failed }

class _TapToPayScreenState extends State<TapToPayScreen>
    with SingleTickerProviderStateMixin {
  static const _uuid = Uuid();

  late final AnimationController _pulseCtrl;
  final _terminalCtrl = TextEditingController(text: 'POS Terminal Algiers (Demo)');
  final _amountCtrl = TextEditingController(text: '1800');

  String? _selectedCardId;
  bool _unlocked = false;
  bool _simulateFailure = false;
  _TapPhase _phase = _TapPhase.ready;
  String? _resultDetail;
  AppTransaction? _lastTx;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _terminalCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  int get _amountCentimes => Money.parseToCentimes(_amountCtrl.text) ?? 0;

  Future<bool> _unlockWithPinOrBio(AppStore store) async {
    final ok = await showPasscodeVerificationSheet(
      context,
      onVerifyDetailed: store.verifyPinDetailed,
      onSetNewPin: store.setPin,
      requiresPinReset: store.requiresPinReset,
      isLocked: store.isPinLocked,
      lockRemaining: store.pinLockRemaining,
      biometricsAvailable: store.biometricsEnabled,
      onBiometricUnlock: () => store.authenticateWithBiometrics(
        reason: context.tr('biometric_reason'),
      ),
      title: context.tr('tap_unlock_title'),
    );
    if (ok && mounted) {
      setState(() => _unlocked = true);
    }
    return ok;
  }

  Future<void> _startSimulatedTap(AppStore store, PaymentCard card) async {
    final amt = _amountCentimes;
    if (amt <= 0) return;

    final dzd = Currency.byCode('DZD');
    if (amt > store.tapToPayLimitCentimes) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${context.tr('tap_exceeds_limit')} (${Money.format(store.tapToPayLimitCentimes, dzd)})',
          ),
        ),
      );
      return;
    }

    var verified = _unlocked;
    if (store.tapRequiresPin(amt) && !verified) {
      verified = await _unlockWithPinOrBio(store);
      if (!verified || !mounted) return;
    }

    setState(() {
      _phase = _TapPhase.holding;
      _resultDetail = null;
      _lastTx = null;
    });
    _pulseCtrl.repeat();

    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;

    final res = await store.executeSimulatedTapToPay(
      cardId: card.id,
      terminalName: _terminalCtrl.text.trim().isEmpty
          ? 'POS Terminal (Demo)'
          : _terminalCtrl.text.trim(),
      amountCentimes: amt,
      pinOrBiometricVerified: verified,
      idempotencyKey: _uuid.v4(),
      simulateFailure: _simulateFailure,
    );
    if (!mounted) return;
    _pulseCtrl.stop();

    setState(() {
      _unlocked = false; // Require fresh unlock for next high-value tap
      if (res.ledger.success && res.auth.approved) {
        _phase = _TapPhase.success;
        _lastTx = res.ledger.transaction;
        _resultDetail = res.auth.authCode ?? 'NFC-DEMO';
      } else {
        _phase = _TapPhase.failed;
        _resultDetail = res.ledger.refunded
            ? context.tr('bills_refunded_msg')
            : (res.auth.declineReason ??
                res.ledger.errorCode ??
                'terminal_declined_demo');
      }
    });
  }

  void _showLimitsSheet(AppStore store) {
    final limitCtrl = TextEditingController(
      text: Money.formatEditable(store.tapToPayLimitCentimes),
    );
    final pinCtrl = TextEditingController(
      text: Money.formatEditable(store.tapToPayPinThresholdCentimes),
    );
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('tap_limits_title'), style: AppText.title2),
              const SizedBox(height: 12),
              FinEaseInput(
                label: context.tr('tap_per_tap_limit'),
                controller: limitCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 12),
              FinEaseInput(
                label: context.tr('tap_pin_above'),
                controller: pinCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: context.tr('save'),
                onPressed: () async {
                  final lim = Money.parseToCentimes(limitCtrl.text);
                  final pin = Money.parseToCentimes(pinCtrl.text);
                  await store.updateTapToPayLimits(
                    perTapLimitCentimes: lim,
                    pinRequiredAboveCentimes: pin,
                  );
                  if (!ctx.mounted) return;
                  Navigator.of(ctx).pop();
                },
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      limitCtrl.dispose();
      pinCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final dzd = Currency.byCode('DZD');
    final usable = store.usablePaymentCards;
    final activeCard = usable
            .where((c) => c.id == _selectedCardId)
            .firstOrNull ??
        store.defaultPaymentCard ??
        usable.firstOrNull;

    final amt = _amountCentimes;
    final needsPin = store.tapRequiresPin(amt);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(
              title: context.tr('tap_title'),
              trailing: IconButton(
                onPressed: () => _showLimitsSheet(store),
                icon: const Icon(Icons.tune_rounded, color: AppColors.primary),
                tooltip: context.tr('tap_limits_title'),
              ),
            ),
            Expanded(
              child: activeCard == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          context.tr('cards_wallet_empty'),
                          style: AppText.footnote,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      children: [
                        // Demo notice banner
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.contactless_rounded,
                                color: AppColors.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  context.tr('tap_demo_notice'),
                                  style: AppText.caption1.copyWith(
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Card Preview
                        FinEaseCardWidget(card: activeCard),
                        const SizedBox(height: 10),

                        // Card Selector Chips
                        if (usable.length > 1)
                          SizedBox(
                            height: 40,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: usable.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (_, i) {
                                final c = usable[i];
                                final selected = c.id == activeCard.id;
                                return ChoiceChip(
                                  label: Text(
                                    '${c.displayName} ••${c.safeLast4}',
                                    style: AppText.caption1.copyWith(
                                      color: selected
                                          ? AppColors.white
                                          : AppColors.heading,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  selected: selected,
                                  selectedColor: AppColors.primary,
                                  backgroundColor: AppColors.white,
                                  onSelected: (_) =>
                                      setState(() => _selectedCardId = c.id),
                                );
                              },
                            ),
                          ),
                        const SizedBox(height: 14),

                        // Animated Contactless Stage Card
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 20,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.stroke),
                          ),
                          child: Column(
                            children: [
                              SizedBox(
                                width: 104,
                                height: 104,
                                child: AnimatedBuilder(
                                  animation: _pulseCtrl,
                                  builder: (_, _) {
                                    final t = _pulseCtrl.value;
                                    final iconColor = switch (_phase) {
                                      _TapPhase.success => AppColors.primary,
                                      _TapPhase.failed => AppColors.error,
                                      _ => AppColors.primary,
                                    };
                                    final iconData = switch (_phase) {
                                      _TapPhase.success =>
                                        Icons.check_circle_rounded,
                                      _TapPhase.failed =>
                                        Icons.cancel_rounded,
                                      _ => Icons.contactless_rounded,
                                    };
                                    return Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        if (_phase == _TapPhase.holding)
                                          Container(
                                            width: 64 + (40 * t),
                                            height: 64 + (40 * t),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: AppColors.primary
                                                  .withValues(
                                                alpha: (1 - t) * 0.28,
                                              ),
                                            ),
                                          ),
                                        Container(
                                          width: 64,
                                          height: 64,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: iconColor.withValues(
                                              alpha: 0.12,
                                            ),
                                          ),
                                          child: Icon(
                                            iconData,
                                            size: 34,
                                            color: iconColor,
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                switch (_phase) {
                                  _TapPhase.ready => _unlocked
                                      ? context.tr('tap_ready_unlocked')
                                      : context.tr('tap_hold_prompt'),
                                  _TapPhase.holding =>
                                    context.tr('tap_holding_now'),
                                  _TapPhase.success =>
                                    context.tr('tap_success_title'),
                                  _TapPhase.failed =>
                                    context.tr('tap_failed_title'),
                                },
                                style: AppText.heading,
                                textAlign: TextAlign.center,
                              ),
                              if (_resultDetail != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  _resultDetail!,
                                  style: AppText.caption1,
                                  textAlign: TextAlign.center,
                                ),
                              ],
                              if (_phase == _TapPhase.success &&
                                  _lastTx != null) ...[
                                const SizedBox(height: 12),
                                SecondaryButton(
                                  height: 40,
                                  label: context.tr('view_receipt'),
                                  leading: const Icon(
                                    Icons.receipt_long_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  onPressed: () => showTransactionReceiptSheet(
                                    context,
                                    _lastTx!,
                                    isDemoLedger: store.isDemoLedger,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Limits summary card
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.stroke),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.shield_outlined,
                                size: 18,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${context.tr('tap_per_tap_limit')}: ${Money.format(store.tapToPayLimitCentimes, dzd)} • ${context.tr('tap_pin_above')}: ${Money.format(store.tapToPayPinThresholdCentimes, dzd)}',
                                  style: AppText.caption1,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        FinEaseInput(
                          label: context.tr('tap_terminal_label'),
                          controller: _terminalCtrl,
                        ),
                        const SizedBox(height: 10),
                        FinEaseInput(
                          label: '${context.tr('amount')} (DZD)',
                          hint: '1800',
                          controller: _amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 10),
                        Material(
                          color: AppColors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: AppColors.stroke),
                          ),
                          child: SwitchListTile.adaptive(
                            activeThumbColor: AppColors.primary,
                            title: Text(
                              context.tr('bills_demo_fail_toggle'),
                              style: AppText.caption1.copyWith(
                                color: AppColors.heading,
                              ),
                            ),
                            value: _simulateFailure,
                            onChanged: (v) =>
                                setState(() => _simulateFailure = v),
                          ),
                        ),
                        const SizedBox(height: 14),

                        if (needsPin && !_unlocked) ...[
                          SecondaryButton(
                            label: context.tr('tap_unlock_btn'),
                            leading: const Icon(
                              Icons.lock_open_rounded,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            onPressed: () => _unlockWithPinOrBio(store),
                          ),
                          const SizedBox(height: 10),
                        ],
                        PrimaryButton(
                          label: context.tr('tap_simulate_cta'),
                          loading: _phase == _TapPhase.holding,
                          leading: const Icon(
                            Icons.contactless_rounded,
                            size: 18,
                            color: AppColors.white,
                          ),
                          onPressed: amt > 0 && _phase != _TapPhase.holding
                              ? () => _startSimulatedTap(store, activeCard)
                              : null,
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
