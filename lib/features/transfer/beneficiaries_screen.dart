import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../shared/widgets/finease_widgets.dart';
import 'transfer_form_screen.dart';

/// Beneficiaries management screen (per-user isolated):
/// Add, edit, delete saved contacts, and send money in one tap.
class BeneficiariesScreen extends StatefulWidget {
  const BeneficiariesScreen({super.key});

  @override
  State<BeneficiariesScreen> createState() => _BeneficiariesScreenState();
}

class _BeneficiariesScreenState extends State<BeneficiariesScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openEditor(AppStore store, {Contact? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final accCtrl = TextEditingController(text: existing?.accountNumber ?? '');
    final bankCtrl = TextEditingController(
      text: existing?.bank ?? 'Finease Demo',
    );
    String? error;

    final saved = await showModalBottomSheet<bool>(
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
                Text(
                  existing == null
                      ? context.tr('ben_add_title')
                      : context.tr('ben_edit_title'),
                  style: AppText.title2,
                ),
                const SizedBox(height: 12),
                FinEaseInput(
                  label: context.tr('ben_name_label'),
                  hint: 'Yasmine Mansouri',
                  controller: nameCtrl,
                  errorText: error,
                ),
                const SizedBox(height: 10),
                FinEaseInput(
                  label: context.tr('ben_account_label'),
                  hint: '0661223344 / 160098765432',
                  controller: accCtrl,
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 10),
                FinEaseInput(
                  label: context.tr('ben_bank_label'),
                  hint: 'Finease / CCP / BEA',
                  controller: bankCtrl,
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: context.tr('save'),
                  onPressed: () {
                    if (nameCtrl.text.trim().isEmpty ||
                        accCtrl.text.trim().isEmpty) {
                      setSheet(() => error = context.tr('ben_invalid'));
                      return;
                    }
                    Navigator.of(ctx).pop(true);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final name = nameCtrl.text.trim();
    final acc = accCtrl.text.trim();
    final bank = bankCtrl.text.trim();
    nameCtrl.dispose();
    accCtrl.dispose();
    bankCtrl.dispose();

    if (saved != true || !mounted) return;
    if (existing == null) {
      await store.addContact(name: name, accountNumber: acc, bank: bank);
    } else {
      await store.updateContact(
        id: existing.id,
        name: name,
        accountNumber: acc,
        bank: bank,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final q = _searchCtrl.text.trim().toLowerCase();
    final list = store.contacts.where((c) {
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.accountNumber.toLowerCase().contains(q) ||
          (c.bank ?? '').toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(
              title: context.tr('ben_title'),
              trailing: IconButton(
                onPressed: () => _openEditor(store),
                icon: const Icon(
                  Icons.person_add_alt_1_rounded,
                  color: AppColors.primary,
                ),
                tooltip: context.tr('ben_add_title'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Container(
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.stroke),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search_rounded, size: 18, color: AppColors.body),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        style: AppText.subheading,
                        decoration: InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          hintText: context.tr('search_contacts'),
                          hintStyle: AppText.footnote,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: const BoxDecoration(
                                color: AppColors.primaryLight,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.people_outline_rounded,
                                color: AppColors.primary,
                                size: 28,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              context.tr('ben_empty'),
                              style: AppText.footnote,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            PrimaryButton(
                              label: context.tr('ben_add_title'),
                              leading: const Icon(
                                Icons.person_add_alt_1_rounded,
                                size: 18,
                                color: AppColors.white,
                              ),
                              onPressed: () => _openEditor(store),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final c = list[i];
                        return Material(
                          color: AppColors.white,
                          clipBehavior: Clip.antiAlias,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: const BorderSide(color: AppColors.stroke),
                          ),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppColors.primaryLight,
                              child: Text(
                                c.initials,
                                style: AppText.footnoteSemibold.copyWith(
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            title: Text(
                              c.name,
                              style: AppText.subheadingSemibold,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${c.accountNumber}${c.bank != null ? ' • ${c.bank}' : ''}',
                              style: AppText.caption1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 34,
                                    minHeight: 34,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(
                                    Icons.send_rounded,
                                    size: 18,
                                    color: AppColors.primary,
                                  ),
                                  tooltip: context.tr('send'),
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          TransferFormScreen(initialContact: c),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 34,
                                    minHeight: 34,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                    color: AppColors.body,
                                  ),
                                  onPressed: () =>
                                      _openEditor(store, existing: c),
                                ),
                                IconButton(
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 34,
                                    minHeight: 34,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: AppColors.error,
                                  ),
                                  onPressed: () => store.deleteContact(c.id),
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
      ),
    );
  }
}
