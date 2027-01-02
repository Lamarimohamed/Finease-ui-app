import 'package:uuid/uuid.dart';

import '../data/models.dart';

/// Abstraction for KYC identity document & selfie verification.
///
/// Replace [MockKycService] with a real backend/eKYC provider without changing
/// [AppStore] or UI screens.
abstract class KycService {
  bool get isDemo;

  /// Submits ID photos and selfie for verification, returning a [KycSubmission]
  /// in [KycStatus.pending] state.
  Future<KycSubmission> submit({
    required String userId,
    required KycDocumentType documentType,
    required String idFrontPath,
    String? idBackPath,
    required String selfiePath,
    String? documentRef,
  });

  /// Simulates back-office KYC approval or rejection in Demo mode.
  Future<KycSubmission> reviewDemo({
    required KycSubmission submission,
    required bool approve,
    String? rejectionReason,
  });
}

/// On-device DEMO KYC verification service (no external KYC API called).
class MockKycService implements KycService {
  static const _uuid = Uuid();
  final DateTime Function() _now;

  MockKycService({DateTime Function()? now}) : _now = now ?? DateTime.now;

  @override
  bool get isDemo => true;

  @override
  Future<KycSubmission> submit({
    required String userId,
    required KycDocumentType documentType,
    required String idFrontPath,
    String? idBackPath,
    required String selfiePath,
    String? documentRef,
  }) async {
    if (userId.trim().isEmpty) {
      throw ArgumentError('userId is required');
    }
    if (idFrontPath.trim().isEmpty || selfiePath.trim().isEmpty) {
      throw ArgumentError('ID front photo and selfie photo are required');
    }
    if (documentType != KycDocumentType.passport &&
        (idBackPath == null || idBackPath.trim().isEmpty)) {
      throw ArgumentError('ID back photo is required for this document type');
    }

    return KycSubmission(
      id: 'kyc_${_uuid.v4()}',
      userId: userId,
      documentType: documentType,
      documentRef: _maskDocumentRef(documentRef),
      idFrontPath: idFrontPath.trim(),
      idBackPath: idBackPath?.trim().isEmpty == true ? null : idBackPath?.trim(),
      selfiePath: selfiePath.trim(),
      status: KycStatus.pending,
      submittedAt: _now(),
    );
  }

  @override
  Future<KycSubmission> reviewDemo({
    required KycSubmission submission,
    required bool approve,
    String? rejectionReason,
  }) async {
    return submission.copyWith(
      status: approve ? KycStatus.verified : KycStatus.rejected,
      reviewedAt: _now(),
      rejectionReason: approve
          ? null
          : (rejectionReason?.trim().isNotEmpty == true
              ? rejectionReason!.trim()
              : 'Document photo was blurry or unreadable. Please retake clearly.'),
      clearRejectionReason: approve,
    );
  }

  /// Keeps only the last 4 characters of any optional document reference.
  static String? _maskDocumentRef(String? raw) {
    if (raw == null) return null;
    final cleaned = raw.trim().replaceAll(RegExp(r'\s+'), '');
    if (cleaned.isEmpty) return null;
    if (cleaned.length <= 4) return cleaned;
    return '••••${cleaned.substring(cleaned.length - 4)}';
  }
}
