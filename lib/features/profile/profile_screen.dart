import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../shared/widgets/finease_widgets.dart';
import '../home/home_screen.dart';

/// Profile screen faithfully matching Figma `Profile Screen` (`188:12566`):
/// Sections: Profile (Personal details, Account details, Transactions history, Documents),
/// General (Settings, Languages, Help and support),
/// Legal (Terms & conditions, Privacy policy, Close account, Log out).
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
            const Text('Profile', style: AppText.largeTitle),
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
                          '${(user?.accountType ?? 'personal').toUpperCase()} ACCOUNT',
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
            const _SectionLabel('Profile'),
            _MenuGroup(
              items: [
                _MenuItem(
                  icon: Icons.person_outline_rounded,
                  title: 'Personal details',
                  subtitle: user?.phone ?? '',
                  onTap: () => _showPersonalDetailsSheet(context, store),
                ),
                _MenuItem(
                  icon: Icons.account_balance_outlined,
                  title: 'Account details',
                  subtitle: 'Account • ${user?.accountNumber ?? '167894264852'}',
                  onTap: () => _showAccountDetailsSheet(context, store),
                ),
                _MenuItem(
                  icon: Icons.receipt_long_outlined,
                  title: 'Transactions history',
                  subtitle: '${store.transactions.length} records',
                  onTap: () => _showHistorySheet(context, store),
                ),
                _MenuItem(
                  icon: Icons.description_outlined,
                  title: 'Documents',
                  subtitle: 'Monthly statements & certificates',
                  onTap: () => _showInfoDialog(
                    context,
                    'Account Statements',
                    'Your monthly statement for ${DateFormat('MMMM yyyy').format(DateTime.now())} is ready. Balance: ${store.currencyObj.symbol}${NumberFormat('#,##0.00').format(store.currentBalance)}.',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),
            const _SectionLabel('General'),
            _MenuGroup(
              items: [
                _MenuItem(
                  icon: Icons.settings_outlined,
                  title: 'Settings',
                  subtitle: 'Notifications, security & demo data',
                  onTap: () => _showSettingsSheet(context, store),
                ),
                _MenuItem(
                  icon: Icons.language_rounded,
                  title: 'Languages',
                  subtitle: 'English (US)',
                  onTap: () => _showInfoDialog(
                    context,
                    'Language',
                    'English (US) is currently active for the MVP.',
                  ),
                ),
                _MenuItem(
                  icon: Icons.help_outline_rounded,
                  title: 'Help and support',
                  subtitle: '24/7 FinEase support',
                  onTap: () => _showInfoDialog(
                    context,
                    'Help & Support',
                    'Need help with a transfer or card? Contact support@finease.app or chat with our 24/7 team.',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),
            const _SectionLabel('Legal'),
            _MenuGroup(
              items: [
                _MenuItem(
                  icon: Icons.gavel_outlined,
                  title: 'Terms & conditions',
                  onTap: () => _showInfoDialog(
                    context,
                    'Terms & Conditions',
                    'FinEase provides multi-currency digital wallets, P2P transfers, and virtual/physical Visa cards.',
                  ),
                ),
                _MenuItem(
                  icon: Icons.privacy_tip_outlined,
                  title: 'Privacy policy',
                  onTap: () => _showInfoDialog(
                    context,
                    'Privacy Policy',
                    'All MVP data is stored locally on your device using SharedPreferences. No data leaves your device.',
                  ),
                ),
                _MenuItem(
                  icon: Icons.logout_rounded,
                  title: 'Log out',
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

  void _showPersonalDetailsSheet(BuildContext context, AppStore store) {
    final u = store.user;
    final firstCtrl = TextEditingController(text: u?.firstName ?? '');
    final lastCtrl = TextEditingController(text: u?.lastName ?? '');
    final phoneCtrl = TextEditingController(text: u?.phone ?? '');
    final addrCtrl = TextEditingController(text: u?.address ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            18,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Personal details', style: AppText.title2),
              const SizedBox(height: 14),
              FinEaseInput(label: 'First name', controller: firstCtrl),
              const SizedBox(height: 10),
              FinEaseInput(label: 'Last name', controller: lastCtrl),
              const SizedBox(height: 10),
              FinEaseInput(label: 'Phone', controller: phoneCtrl),
              const SizedBox(height: 10),
              FinEaseInput(label: 'Address', controller: addrCtrl),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Save changes',
                onPressed: () {
                  store.updateProfile(
                    firstName: firstCtrl.text.trim(),
                    lastName: lastCtrl.text.trim(),
                    phone: phoneCtrl.text.trim(),
                    address: addrCtrl.text.trim(),
                  );
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Profile updated')),
                  );
                },
              ),
            ],
          ),
        ),
      ),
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
              const Text('Account details', style: AppText.title2),
              const SizedBox(height: 14),
              _CopyTile('Beneficiary', u?.fullName ?? 'John Doe'),
              _CopyTile('Account number', accNum),
              _CopyTile('IBAN', 'US64 FINE $accNum'),
              const _CopyTile('SWIFT / BIC', 'FINEUS33XXX'),
              const SizedBox(height: 10),
              const Text('Wallet balances', style: AppText.footnoteSemibold),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: Currency.all.map((c) {
                  final b = store.balances[c.code] ?? 0;
                  return Chip(
                    backgroundColor: AppColors.background,
                    side: const BorderSide(color: AppColors.stroke),
                    label: Text(
                      '${c.code}: ${c.symbol}${NumberFormat('#,##0.##').format(b)}',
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

  void _showHistorySheet(BuildContext context, AppStore store) {
    final txs = store.allTransactionsSorted;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.94,
        builder: (_, scrollCtrl) => Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 18, 16, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Transactions history', style: AppText.title2),
              ),
            ),
            Expanded(
              child: txs.isEmpty
                  ? const Center(
                      child: Text('No transactions yet', style: AppText.footnote),
                    )
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: txs.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (_, i) => TransactionTile(
                        tx: txs[i],
                        onTap: () => showTransactionDetailSheet(context, txs[i]),
                      ),
                    ),
            ),
          ],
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
                const Text('Settings', style: AppText.title2),
                const SizedBox(height: 12),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.primary,
                  title: const Text('Push notifications',
                      style: AppText.subheadingSemibold),
                  value: s.notificationsEnabled,
                  onChanged: (v) => s.setPreferences(notifications: v),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppColors.primary,
                  title: const Text('Biometric unlock',
                      style: AppText.subheadingSemibold),
                  value: s.biometricsEnabled,
                  onChanged: (v) => s.setPreferences(biometrics: v),
                ),
                const SizedBox(height: 12),
                SecondaryButton(
                  label: 'Reset demo data',
                  onPressed: () async {
                    await s.resetDemoData();
                    if (!ctx.mounted) return;
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Demo data restored')),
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
