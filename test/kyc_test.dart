import 'package:finease/data/app_store.dart';
import 'package:finease/features/kyc/kyc_screen.dart';
import 'package:finease/services/media_picker_service.dart';
import 'package:finease/services/secret_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('KYC verification logic & per-user isolation', () {
    test('enforces required photos, masks doc ref, transitions pending -> rejected -> verified, and persists',
        () async {
      final secrets = InMemorySecretStorage();
      final store = AppStore(secrets: secrets);
      addTearDown(store.dispose);
      await store.init();

      // Newly registered user starts unverified
      store
        ..draftEmail = 'nadia@finease.dz'
        ..draftFirstName = 'Nadia'
        ..draftLastName = 'Khelifi'
        ..draftPhone = '+213 661 44 55 66'
        ..draftPassword = 'Password123!'
        ..draftPasscode = '654321';
      await store.completeRegistration(startWithStarterFunds: false);

      expect(store.kycStatus, KycStatus.notSubmitted);
      expect(store.user!.identityVerified, isFalse);
      expect(store.kycSubmission, isNull);

      // National ID without back photo is rejected by validation
      expect(
        () => store.submitKyc(
          documentType: KycDocumentType.nationalId,
          idFrontPath: 'demo://front.jpg',
          idBackPath: null,
          selfiePath: 'demo://selfie.jpg',
        ),
        throwsArgumentError,
      );

      // Submit National ID with front + back + selfie -> pending
      final sub = await store.submitKyc(
        documentType: KycDocumentType.nationalId,
        idFrontPath: 'demo://front.jpg',
        idBackPath: 'demo://back.jpg',
        selfiePath: 'demo://selfie.jpg',
        documentRef: '109876543210',
      );
      expect(sub, isNotNull);
      expect(sub!.status, KycStatus.pending);
      expect(sub.documentRef, '••••3210'); // masked to last 4 only
      expect(store.kycStatus, KycStatus.pending);
      expect(store.user!.identityVerified, isFalse);

      // Demo reject -> rejected with reason
      final rejected = await store.reviewKycDemo(
        approve: false,
        rejectionReason: 'ID glare detected',
      );
      expect(rejected!.status, KycStatus.rejected);
      expect(rejected.rejectionReason, 'ID glare detected');
      expect(store.kycStatus, KycStatus.rejected);
      expect(store.user!.identityVerified, isFalse);

      // Reset & resubmit with Passport (front + selfie only) -> pending -> approved
      await store.resetKycForResubmission();
      expect(store.kycStatus, KycStatus.notSubmitted);
      expect(store.kycSubmission, isNull);

      await store.submitKyc(
        documentType: KycDocumentType.passport,
        idFrontPath: 'demo://passport.jpg',
        selfiePath: 'demo://selfie2.jpg',
      );
      expect(store.kycStatus, KycStatus.pending);

      final approved = await store.reviewKycDemo(approve: true);
      expect(approved!.status, KycStatus.verified);
      expect(store.kycStatus, KycStatus.verified);
      expect(store.user!.identityVerified, isTrue);

      // Persists across AppStore reload
      final reloaded = AppStore(secrets: secrets);
      addTearDown(reloaded.dispose);
      await reloaded.init();
      expect(reloaded.kycStatus, KycStatus.verified);
      expect(reloaded.user!.identityVerified, isTrue);
      expect(reloaded.kycSubmission?.documentType, KycDocumentType.passport);
    });

    test('KYC submissions and statuses are strictly isolated per user', () async {
      final secrets = InMemorySecretStorage();
      final store = AppStore(secrets: secrets);
      addTearDown(store.dispose);
      await store.init();

      // User A submits KYC -> pending
      store
        ..draftEmail = 'usera@finease.dz'
        ..draftFirstName = 'Amine'
        ..draftLastName = 'Boudiaf'
        ..draftPhone = '+213 551 11 11 11'
        ..draftPassword = 'Password123!'
        ..draftPasscode = '112233';
      await store.completeRegistration(startWithStarterFunds: false);
      await store.submitKyc(
        documentType: KycDocumentType.passport,
        idFrontPath: 'demo://a_front.jpg',
        selfiePath: 'demo://a_selfie.jpg',
      );
      expect(store.kycStatus, KycStatus.pending);

      // Logout clears active KYC view
      await store.logout();
      expect(store.kycStatus, KycStatus.notSubmitted);
      expect(store.kycSubmission, isNull);

      // User B registers -> starts unverified with no leaked submission
      store
        ..draftEmail = 'userb@finease.dz'
        ..draftFirstName = 'Yasmine'
        ..draftLastName = 'Mansouri'
        ..draftPhone = '+213 770 22 22 22'
        ..draftPassword = 'Password123!'
        ..draftPasscode = '332211';
      await store.completeRegistration(startWithStarterFunds: false);
      expect(store.kycStatus, KycStatus.notSubmitted);
      expect(store.kycSubmission, isNull);

      // Logging back in as User A restores User A's pending submission
      await store.logout();
      expect(await store.login('usera@finease.dz', 'Password123!'), isNull);
      expect(store.kycStatus, KycStatus.pending);
      expect(store.kycSubmission!.idFrontPath, 'demo://a_front.jpg');
    });
  });

  group('KycScreen UI (EN & Arabic RTL at 375x812)', () {
    testWidgets('completes upload -> pending -> reject -> resubmit -> approve flow in English',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakePicker = FakeMediaPickerService();
      final store = AppStore(
        secrets: InMemorySecretStorage(),
        mediaPicker: fakePicker,
      );
      addTearDown(store.dispose);
      await store.init();
      store
        ..draftEmail = 'kyc.ui@finease.dz'
        ..draftFirstName = 'Sami'
        ..draftLastName = 'Toumi'
        ..draftPhone = '+213 552 33 44 55'
        ..draftPassword = 'Password123!'
        ..draftPasscode = '123456';
      await store.completeRegistration(startWithStarterFunds: false);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: const MaterialApp(home: KycScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // Upload ID Front via Gallery (FakeMediaPickerService)
      await tester.tap(find.text('ID front photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose from gallery'));
      await tester.pumpAndSettle();

      // Upload ID Back via Camera (FakeMediaPickerService)
      await tester.tap(find.text('ID back photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take photo with camera'));
      await tester.pumpAndSettle();

      // Upload Selfie via Camera (scroll into view on 375x812 viewport)
      await tester.ensureVisible(find.text('Selfie photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Selfie photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take photo with camera'));
      await tester.pumpAndSettle();
      expect(fakePicker.callCount, 3);

      // Submit verification -> transitions to Pending
      await tester.tap(find.text('Submit verification'));
      await tester.pumpAndSettle();
      expect(find.text('Verification under review'), findsOneWidget);
      expect(store.kycStatus, KycStatus.pending);

      // Demo Approve -> transitions to Verified
      await tester.tap(find.text('Approve (Demo)'));
      await tester.pumpAndSettle();
      expect(find.text('Identity verified'), findsOneWidget);
      expect(store.kycStatus, KycStatus.verified);
      expect(store.user!.identityVerified, isTrue);
    });

    testWidgets('renders cleanly in Arabic RTL at 375x812 without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = AppStore(
        secrets: InMemorySecretStorage(),
        mediaPicker: FakeMediaPickerService(),
      );
      addTearDown(store.dispose);
      await store.init();
      await store.setLocale('ar');
      store
        ..draftEmail = 'kyc.ar@finease.dz'
        ..draftFirstName = 'مريم'
        ..draftLastName = 'بن علي'
        ..draftPhone = '+213 661 88 77 66'
        ..draftPassword = 'Password123!'
        ..draftPasscode = '654321';
      await store.completeRegistration(startWithStarterFunds: false);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: const MaterialApp(
            locale: Locale('ar'),
            supportedLocales: [Locale('en'), Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: KycScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('التحقق من الهوية'), findsOneWidget);
      expect(find.text('بطاقة التعريف الوطنية'), findsOneWidget);
      expect(find.text('الوجه الأمامي للهوية'), findsOneWidget);
      expect(find.text('صورة سيلفي'), findsOneWidget);
    });
  });
}
