import 'dart:io';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../shared/widgets/finease_widgets.dart';

/// KYC identity verification screen (ID upload + selfie, pending / verified / rejected)
/// reusing FinEase theme, cards, inputs, and buttons.
class KycScreen extends StatefulWidget {
  const KycScreen({super.key});

  @override
  State<KycScreen> createState() => _KycScreenState();
}

class _KycScreenState extends State<KycScreen> {
  final _docRefCtrl = TextEditingController();
  KycDocumentType _docType = KycDocumentType.nationalId;
  PickedMedia? _idFront;
  PickedMedia? _idBack;
  PickedMedia? _selfie;
  bool _submitting = false;

  @override
  void dispose() {
    _docRefCtrl.dispose();
    super.dispose();
  }

  bool get _needsBack => _docType != KycDocumentType.passport;

  bool get _canSubmit =>
      !_submitting &&
      _idFront != null &&
      _selfie != null &&
      (!_needsBack || _idBack != null);

  Future<void> _pickMedia({
    required String slot,
    required bool preferFrontCamera,
    required ValueChanged<PickedMedia> onPicked,
  }) async {
    final store = context.read<AppStore>();
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ctx.tr(slot), style: AppText.title2),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: const Icon(
                  Icons.photo_camera_outlined,
                  color: AppColors.primary,
                ),
                title: Text(
                  ctx.tr('kyc_take_photo'),
                  style: AppText.subheadingSemibold,
                ),
                onTap: () => Navigator.of(ctx).pop('camera'),
              ),
              const Divider(),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.primary,
                ),
                title: Text(
                  ctx.tr('kyc_choose_gallery'),
                  style: AppText.subheadingSemibold,
                ),
                onTap: () => Navigator.of(ctx).pop('gallery'),
              ),
              if (store.isDemoKyc) ...[
                const Divider(),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  leading: const Icon(
                    Icons.bolt_rounded,
                    color: AppColors.primary,
                  ),
                  title: Text(
                    ctx.tr('kyc_use_demo_sample'),
                    style: AppText.subheadingSemibold,
                  ),
                  onTap: () => Navigator.of(ctx).pop('demo'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;

    if (choice == 'demo') {
      onPicked(
        PickedMedia(
          path: 'demo://$slot.jpg',
          name: '$slot (Demo)',
          isDemoSample: true,
        ),
      );
      return;
    }

    final picked = await store.mediaPicker.pickImage(
      source: choice == 'camera' ? MediaSource.camera : MediaSource.gallery,
      preferFrontCamera: preferFrontCamera,
    );
    if (!mounted) return;
    if (picked != null) {
      onPicked(picked);
    }
  }

  Future<void> _submit(AppStore store) async {
    if (!_canSubmit) return;
    setState(() => _submitting = true);
    try {
      await store.submitKyc(
        documentType: _docType,
        idFrontPath: _idFront!.path,
        idBackPath: _needsBack ? _idBack?.path : null,
        selfiePath: _selfie!.path,
        documentRef: _docRefCtrl.text,
      );
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _promptRejectDemo(AppStore store) async {
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(ctx.tr('kyc_reject_demo'), style: AppText.heading),
        content: TextField(
          controller: reasonCtrl,
          decoration: InputDecoration(
            hintText: ctx.tr('kyc_reject_reason_hint'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(ctx.tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(reasonCtrl.text.trim()),
            child: Text(
              ctx.tr('kyc_reject_demo'),
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    reasonCtrl.dispose();
    if (reason == null || !mounted) return;
    await store.reviewKycDemo(
      approve: false,
      rejectionReason: reason.isEmpty ? null : reason,
    );
  }

  String _docLabel(BuildContext context, KycDocumentType t) {
    switch (t) {
      case KycDocumentType.nationalId:
        return context.tr('kyc_doc_national_id');
      case KycDocumentType.passport:
        return context.tr('kyc_doc_passport');
      case KycDocumentType.driverLicense:
        return context.tr('kyc_doc_driver_license');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final status = store.kycStatus;
    final submission = store.kycSubmission;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(
              title: context.tr('kyc_title'),
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  _StatusHeaderCard(status: status),
                  const SizedBox(height: 16),
                  if (status == KycStatus.notSubmitted) ...[
                    Text(
                      context.tr('kyc_subtitle'),
                      style: AppText.footnote.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      context.tr('kyc_doc_type'),
                      style: AppText.footnoteSemibold,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: KycDocumentType.values.map((t) {
                        return ChoiceChip(
                          label: Text(_docLabel(context, t)),
                          selected: _docType == t,
                          selectedColor: AppColors.primaryLight,
                          onSelected: (_) => setState(() {
                            _docType = t;
                            if (t == KycDocumentType.passport) {
                              _idBack = null;
                            }
                          }),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    FinEaseInput(
                      label: context.tr('kyc_doc_ref_label'),
                      hint: context.tr('kyc_doc_ref_hint'),
                      controller: _docRefCtrl,
                      prefix: const Icon(
                        Icons.badge_outlined,
                        color: AppColors.heading,
                        size: 20,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _UploadSlotCard(
                      icon: Icons.credit_card_outlined,
                      title: context.tr('kyc_id_front'),
                      media: _idFront,
                      onTap: () => _pickMedia(
                        slot: 'kyc_id_front',
                        preferFrontCamera: false,
                        onPicked: (m) => setState(() => _idFront = m),
                      ),
                    ),
                    if (_needsBack) ...[
                      const SizedBox(height: 12),
                      _UploadSlotCard(
                        icon: Icons.flip_to_back_outlined,
                        title: context.tr('kyc_id_back'),
                        media: _idBack,
                        onTap: () => _pickMedia(
                          slot: 'kyc_id_back',
                          preferFrontCamera: false,
                          onPicked: (m) => setState(() => _idBack = m),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    _UploadSlotCard(
                      icon: Icons.face_retouching_natural_outlined,
                      title: context.tr('kyc_selfie'),
                      media: _selfie,
                      onTap: () => _pickMedia(
                        slot: 'kyc_selfie',
                        preferFrontCamera: true,
                        onPicked: (m) => setState(() => _selfie = m),
                      ),
                    ),
                  ] else if (status == KycStatus.pending) ...[
                    _SubmissionSummaryCard(
                      submission: submission,
                      docLabel: submission != null
                          ? _docLabel(context, submission.documentType)
                          : null,
                    ),
                    if (store.isDemoKyc) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.stroke),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('kyc_demo_review_title'),
                              style: AppText.heading,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              context.tr('kyc_demo_review_desc'),
                              style: AppText.caption1,
                            ),
                            const SizedBox(height: 14),
                            PrimaryButton(
                              label: context.tr('kyc_approve_demo'),
                              onPressed: () =>
                                  store.reviewKycDemo(approve: true),
                            ),
                            const SizedBox(height: 10),
                            SecondaryButton(
                              label: context.tr('kyc_reject_demo'),
                              onPressed: () => _promptRejectDemo(store),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ] else if (status == KycStatus.verified) ...[
                    if (submission != null)
                      _SubmissionSummaryCard(
                        submission: submission,
                        docLabel: _docLabel(context, submission.documentType),
                      ),
                  ] else if (status == KycStatus.rejected) ...[
                    if (submission?.rejectionReason != null)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('kyc_rejected_reason'),
                              style: AppText.footnoteSemibold.copyWith(
                                color: AppColors.error,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              submission!.rejectionReason!,
                              style: AppText.footnote.copyWith(
                                color: AppColors.heading,
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 16),
                    PrimaryButton(
                      label: context.tr('kyc_resubmit'),
                      onPressed: () async {
                        await store.resetKycForResubmission();
                        if (!mounted) return;
                        setState(() {
                          _idFront = null;
                          _idBack = null;
                          _selfie = null;
                          _docRefCtrl.clear();
                        });
                      },
                    ),
                  ],
                ],
              ),
            ),
            if (status == KycStatus.notSubmitted)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: PrimaryButton(
                  label: context.tr('kyc_submit'),
                  onPressed: _canSubmit ? () => _submit(store) : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusHeaderCard extends StatelessWidget {
  final KycStatus status;

  const _StatusHeaderCard({required this.status});

  @override
  Widget build(BuildContext context) {
    late final Color accent;
    late final IconData icon;
    late final String title;
    late final String desc;

    switch (status) {
      case KycStatus.verified:
        accent = AppColors.success;
        icon = Icons.verified_user_rounded;
        title = context.tr('kyc_verified_title');
        desc = context.tr('kyc_verified_desc');
        break;
      case KycStatus.pending:
        accent = AppColors.primary;
        icon = Icons.hourglass_top_rounded;
        title = context.tr('kyc_pending_title');
        desc = context.tr('kyc_pending_desc');
        break;
      case KycStatus.rejected:
        accent = AppColors.error;
        icon = Icons.error_outline_rounded;
        title = context.tr('kyc_rejected_title');
        desc = context.tr('kyc_subtitle');
        break;
      case KycStatus.notSubmitted:
        accent = AppColors.primary;
        icon = Icons.shield_outlined;
        title = context.tr('kyc_status_not_submitted');
        desc = context.tr('kyc_subtitle');
        break;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: accent, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.heading),
                const SizedBox(height: 2),
                Text(desc, style: AppText.caption1),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UploadSlotCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final PickedMedia? media;
  final VoidCallback onTap;

  const _UploadSlotCard({
    required this.icon,
    required this.title,
    required this.media,
    required this.onTap,
  });

  Widget _buildLeading() {
    if (media != null && !media!.isDemoSample && !media!.path.startsWith('demo://')) {
      final file = File(media!.path);
      if (file.existsSync()) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.file(
            file,
            width: 44,
            height: 44,
            fit: BoxFit.cover,
          ),
        );
      }
    }
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: media != null
            ? AppColors.success.withValues(alpha: 0.12)
            : AppColors.primaryLight,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        media != null ? Icons.check_circle_rounded : icon,
        color: media != null ? AppColors.success : AppColors.primary,
        size: 22,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: media != null ? AppColors.primary : AppColors.stroke,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: _buildLeading(),
        title: Text(title, style: AppText.subheadingSemibold),
        subtitle: Text(
          media != null
              ? '${context.tr('kyc_uploaded')} • ${media!.name}'
              : context.tr('kyc_upload_tap'),
          style: AppText.caption1,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: AppColors.body,
        ),
        onTap: onTap,
      ),
    );
  }
}

class _SubmissionSummaryCard extends StatelessWidget {
  final KycSubmission? submission;
  final String? docLabel;

  const _SubmissionSummaryCard({
    required this.submission,
    required this.docLabel,
  });

  @override
  Widget build(BuildContext context) {
    final s = submission;
    if (s == null) return const SizedBox.shrink();
    final df = DateFormat('MMM d, yyyy • HH:mm');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.stroke),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (docLabel != null)
            _SummaryRow(label: context.tr('kyc_doc_type'), value: docLabel!),
          if (s.documentRef != null)
            _SummaryRow(
              label: context.tr('kyc_doc_ref_label'),
              value: s.documentRef!,
            ),
          _SummaryRow(
            label: context.tr('kyc_id_front'),
            value: context.tr('kyc_uploaded'),
          ),
          if (s.idBackPath != null)
            _SummaryRow(
              label: context.tr('kyc_id_back'),
              value: context.tr('kyc_uploaded'),
            ),
          _SummaryRow(
            label: context.tr('kyc_selfie'),
            value: context.tr('kyc_uploaded'),
          ),
          _SummaryRow(
            label: context.tr('kyc_submitted_at'),
            value: df.format(s.submittedAt),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppText.caption1)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              style: AppText.footnoteSemibold,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
