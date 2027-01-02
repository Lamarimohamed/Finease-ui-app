import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/money/money.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../shared/widgets/finease_widgets.dart';
import '../kyc/kyc_screen.dart';
import 'help_screen.dart';
import '../wallet/transaction_history_screen.dart';

/// Profile screen faithfully matching Figma `Profile Screen` (`188:12566`),
/// now with interactive English / Arabic language switching.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final user = store.user;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Text(context.tr('profile'), style: AppText.largeTitle),
            const SizedBox(height: 16),

            // User header card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.stroke),
              ),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.primary, width: 2),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Image.asset(
                      'assets/figma/common/avatar.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                user?.fullName ?? 'John Doe',
                                style: AppText.heading,
                              ),
                            ),
                            if (user?.identityVerified == true) ...[
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.verified_rounded,
                                size: 18,
                                color: AppColors.primary,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user?.email ?? 'john.doe@finease.com',
                          style: AppText.footnote,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          (user?.accountType ?? 'personal') == 'business'
                              ? context.tr('business_account').toUpperCase()
                              : context.tr('personal_account').toUpperCase(),
                          style: AppText.caption2
                              .copyWith(color: AppColors.primary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            _SectionLabel(context.tr('profile')),
            _MenuGroup(
              items: [
                _MenuItem(
                  icon: Icons.person_outline_rounded,
                  title: context.tr('personal_details'),
                  subtitle: user?.phone ?? '',
                  onTap: () => _showPersonalDetailsSheet(context, store),
                ),
                _MenuItem(
                  icon: Icons.account_balance_outlined,
                  title: context.tr('account_details'),
                  subtitle: user?.accountNumber ?? '167894264852',
                  onTap: () => _showAccountDetailsSheet(context, store),
                ),
                _MenuItem(
                  icon: Icons.receipt_long_outlined,
                  title: context.tr('tx_history'),
                  subtitle: '${store.transactions.length}',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const TransactionHistoryScreen(),
                    ),
                  ),
                ),
                _MenuItem(
                  icon: Icons.verified_user_outlined,
                  title: context.tr('kyc_title'),
                  subtitle: _kycStatusLabel(context, store.kycStatus),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const KycScreen()),
                  ),
                ),
                _MenuItem(
                  icon: Icons.description_outlined,
                  title: context.tr('documents'),
                  onTap: () => _showInfoDialog(
                    context,
                    context.tr('documents'),
                    '${DateFormat('MMMM yyyy').format(DateTime.now())} — ${Money.format(store.currentBalanceCentimes, store.currencyObj)}',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),
            _SectionLabel(context.tr('general')),
            _MenuGroup(
              items: [
                _MenuItem(
                  icon: Icons.settings_outlined,
                  title: context.tr('settings'),
                  onTap: () => _showSettingsSheet(context, store),
                ),
                _MenuItem(
                  icon: Icons.language_rounded,
                  title: context.tr('languages'),
                  subtitle: store.localeCode == 'ar'
                      ? context.tr('lang_ar')
                      : context.tr('lang_en'),
                  onTap: () => _showLanguageSheet(context, store),
                ),
                _MenuItem(
                  icon: Icons.help_outline_rounded,
                  title: context.tr('help_support'),
                  subtitle: '24/7 FinEase',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const HelpScreen()),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),
            _SectionLabel(context.tr('legal')),
            _MenuGroup(
              items: [
                _MenuItem(
                  icon: Icons.gavel_outlined,
                  title: context.tr('terms'),
                  onTap: () => _showInfoDialog(
                    context,
                    context.tr('terms'),
                    'FinEase multi-currency digital wallet & Visa card terms.',
                  ),
                ),
                _MenuItem(
                  icon: Icons.privacy_tip_outlined,
                  title: context.tr('privacy'),
                  onTap: () => _showInfoDialog(
                    context,
                    context.tr('privacy'),
                    'All MVP data is stored locally on your device.',
                  ),
                ),
                _MenuItem(
                  icon: Icons.logout_rounded,
                  title: context.tr('log_out'),
                  isDestructive: true,
                  onTap: () async {
                    await store.logout();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _kycStatusLabel(BuildContext context, KycStatus status) {
    switch (status) {
      case KycStatus.verified:
        return context.tr('kyc_status_verified');
      case KycStatus.pending:
        return context.tr('kyc_status_pending');
      case KycStatus.rejected:
        return context.tr('kyc_status_rejected');
      case KycStatus.notSubmitted:
        return context.tr('kyc_status_not_submitted');
    }
  }

  void _showLanguageSheet(BuildContext context, AppStore store) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('select_language'), style: AppText.title2),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: const Text('🇺🇸', style: TextStyle(fontSize: 24)),
                title: const Text('English (US)', style: AppText.subheadingSemibold),
                subtitle: const Text('Left-to-Right (LTR)', style: AppText.caption1),
                trailing: store.localeCode == 'en'
                    ? const Icon(Icons.check_circle, color: AppColors.primary)
                    : null,
                onTap: () {
                  store.setLocale('en');
                  Navigator.of(ctx).pop();
                },
              ),
              const Divider(),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: const Text('🇩🇿', style: TextStyle(fontSize: 24)),
                title: const Text('العربية', style: AppText.subheadingSemibold),
                subtitle: const Text('من اليمين إلى اليسار (RTL)', style: AppText.caption1),
                trailing: store.localeCode == 'ar'
                    ? const Icon(Icons.check_circle, color: AppColors.primary)
                    : null,
                onTap: () {
                  store.setLocale('ar');
                  Navigator.of(ctx).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showPersonalDetailsSheet(BuildContext context, AppStore store) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PersonalDetailsSheet(store: store),
    );
  }

  void _showAccountDetailsSheet(BuildContext context, AppStore store) {
    final u = store.user;
    final accNum = u?.accountNumber ?? '167894264852';
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('account_details'), style: AppText.title2),
              const SizedBox(height: 14),
              _CopyTile('Beneficiary', u?.fullName ?? 'John Doe'),
              _CopyTile('Account number', accNum),
              _CopyTile('IBAN', 'DZ64 FINE $accNum'),
              const _CopyTile('SWIFT / BIC', 'FINEDZALXXX'),
              const SizedBox(height: 10),
              Text(context.tr('your_wallets'), style: AppText.footnoteSemibold),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: Currency.all.map((c) {
                  final b = store.balancesCentimes[c.code] ?? 0;
                  return Chip(
                    backgroundColor: AppColors.background,
                    side: const BorderSide(color: AppColors.stroke),
                    label: Text(
                      '${c.code}: ${Money.format(b, c, compactWhole: true)}',
                      style: AppText.caption1.copyWith(color: AppColors.heading),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSettingsSheet(BuildContext context, AppStore store) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Consumer<AppStore>(
        builder: (_, s, _) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ctx.tr('settings'), style: AppText.title2),
                const SizedBox(height: 12),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.primary,
                  title: Text(
                    ctx.tr('push_notifications'),
                    style: AppText.subheadingSemibold,
                  ),
                  value: s.notificationsEnabled,
                  onChanged: (v) => s.setPreferences(notifications: v),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.primary,
                  title: Text(
                    ctx.tr('biometric_unlock'),
                    style: AppText.subheadingSemibold,
                  ),
                  subtitle: s.isDemoBiometrics
                      ? Text(
                          ctx.tr('biometric_demo_sub'),
                          style: AppText.caption1,
                        )
                      : null,
                  value: s.biometricsEnabled,
                  onChanged: (v) async {
                    await s.toggleBiometrics(
                      v,
                      reason: ctx.tr('biometric_reason'),
                    );
                  },
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ctx.tr('auto_logout_title'),
                        style: AppText.subheadingSemibold,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [1, 5, 15, 0].map((mins) {
                          final selected = s.autoLogoutMinutes == mins;
                          final label = mins == 0
                              ? ctx.tr('auto_logout_off')
                              : '$mins ${ctx.tr('auto_logout_min')}';
                          return ChoiceChip(
                            label: Text(label),
                            selected: selected,
                            selectedColor: AppColors.primaryLight,
                            onSelected: (_) => s.setAutoLogoutMinutes(mins),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.pin_outlined,
                    color: AppColors.primary,
                  ),
                  title: Text(
                    ctx.tr('change_pin_title'),
                    style: AppText.subheadingSemibold,
                  ),
                  subtitle: Text(
                    ctx.tr('change_pin_sub'),
                    style: AppText.caption1,
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showChangePinSheet(context, s);
                  },
                ),
                const SizedBox(height: 12),
                SecondaryButton(
                  label: ctx.tr('reset_demo'),
                  onPressed: () async {
                    await s.resetDemoData();
                    if (!ctx.mounted) return;
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(context.tr('demo_data_restored')),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showChangePinSheet(BuildContext context, AppStore store) {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? error;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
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
                Text(ctx.tr('change_pin_title'), style: AppText.title2),
                const SizedBox(height: 12),
                FinEaseInput(
                  label: ctx.tr('change_pin_current'),
                  hint: '••••••',
                  controller: currentCtrl,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  errorText: error,
                ),
                const SizedBox(height: 10),
                FinEaseInput(
                  label: ctx.tr('change_pin_new'),
                  hint: '••••••',
                  controller: newCtrl,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                ),
                const SizedBox(height: 10),
                FinEaseInput(
                  label: ctx.tr('change_pin_confirm'),
                  hint: '••••••',
                  controller: confirmCtrl,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: ctx.tr('save'),
                  onPressed: () async {
                    final nextPin = newCtrl.text.trim();
                    if (!RegExp(r'^\d{6}$').hasMatch(nextPin)) {
                      setSheet(() => error = ctx.tr('change_pin_6_digits'));
                      return;
                    }
                    if (nextPin != confirmCtrl.text.trim()) {
                      setSheet(() => error = ctx.tr('change_pin_mismatch'));
                      return;
                    }
                    final res = await store.changePin(
                      currentPin: currentCtrl.text.trim(),
                      newPin: nextPin,
                    );
                    if (!ctx.mounted) return;
                    if (!res.success) {
                      setSheet(
                        () => error = res.locked
                            ? ctx.tr('pin_locked_msg')
                            : ctx.tr('change_pin_wrong'),
                      );
                      return;
                    }
                    Navigator.of(ctx).pop();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(context.tr('change_pin_success'))),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() {
      currentCtrl.dispose();
      newCtrl.dispose();
      confirmCtrl.dispose();
    });
  }

  void _showInfoDialog(BuildContext context, String title, String body) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: AppText.heading),
        content: Text(body, style: AppText.footnote),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: AppText.footnoteSemibold),
    );
  }
}

class _MenuItem {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool isDestructive;

  const _MenuItem({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.isDestructive = false,
  });
}

class _MenuGroup extends StatelessWidget {
  final List<_MenuItem> items;
  const _MenuGroup({required this.items});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.stroke),
      ),
      child: Column(
        children: items.asMap().entries.map((e) {
          final item = e.value;
          final isLast = e.key == items.length - 1;
          final color =
              item.isDestructive ? AppColors.error : AppColors.heading;
          return Column(
            children: [
              ListTile(
                leading: Icon(
                  item.icon,
                  color: item.isDestructive
                      ? AppColors.error
                      : AppColors.primary,
                  size: 22,
                ),
                title: Text(
                  item.title,
                  style: AppText.subheadingSemibold.copyWith(color: color),
                ),
                subtitle: item.subtitle != null && item.subtitle!.isNotEmpty
                    ? Text(item.subtitle!, style: AppText.caption1)
                    : null,
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: item.isDestructive ? AppColors.error : AppColors.body,
                ),
                onTap: item.onTap,
              ),
              if (!isLast) const Divider(indent: 54, endIndent: 12),
            ],
          );
        }).toList(),
      ),
    );
  }
}

class _CopyTile extends StatelessWidget {
  final String label;
  final String value;
  const _CopyTile(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppText.footnote),
          InkWell(
            onTap: () {
              Clipboard.setData(ClipboardData(text: value));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('$label copied')),
              );
            },
            child: Row(
              children: [
                Text(value, style: AppText.footnoteSemibold),
                const SizedBox(width: 6),
                const Icon(Icons.copy, size: 14, color: AppColors.primary),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonalDetailsSheet extends StatefulWidget {
  final AppStore store;
  const _PersonalDetailsSheet({required this.store});

  @override
  State<_PersonalDetailsSheet> createState() => _PersonalDetailsSheetState();
}

class _PersonalDetailsSheetState extends State<_PersonalDetailsSheet> {
  late final TextEditingController _firstCtrl;
  late final TextEditingController _lastCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addrCtrl;

  @override
  void initState() {
    super.initState();
    final u = widget.store.user;
    _firstCtrl = TextEditingController(text: u?.firstName ?? '');
    _lastCtrl = TextEditingController(text: u?.lastName ?? '');
    _phoneCtrl = TextEditingController(text: u?.phone ?? '');
    _addrCtrl = TextEditingController(text: u?.address ?? '');
  }

  @override
  void dispose() {
    _firstCtrl.dispose();
    _lastCtrl.dispose();
    _phoneCtrl.dispose();
    _addrCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          18,
          16,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('personal_details'), style: AppText.title2),
            const SizedBox(height: 14),
            FinEaseInput(
              label: context.tr('first_name'),
              controller: _firstCtrl,
            ),
            const SizedBox(height: 10),
            FinEaseInput(
              label: context.tr('last_name'),
              controller: _lastCtrl,
            ),
            const SizedBox(height: 10),
            FinEaseInput(
              label: context.tr('phone_number'),
              controller: _phoneCtrl,
            ),
            const SizedBox(height: 10),
            FinEaseInput(
              label: context.tr('home_address'),
              controller: _addrCtrl,
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: context.tr('save_changes'),
              onPressed: () {
                widget.store.updateProfile(
                  firstName: _firstCtrl.text.trim(),
                  lastName: _lastCtrl.text.trim(),
                  phone: _phoneCtrl.text.trim(),
                  address: _addrCtrl.text.trim(),
                );
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Profile updated')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
