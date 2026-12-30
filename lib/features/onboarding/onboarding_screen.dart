import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../shared/widgets/finease_widgets.dart';
import '../auth/login_screen.dart';
import '../auth/signup_flow_screen.dart';

class _OnboardingSlide {
  final String eyebrowKey;
  final String titleKey;
  final String imageAsset;

  const _OnboardingSlide({
    required this.eyebrowKey,
    required this.titleKey,
    required this.imageAsset,
  });
}

/// 3-page Onboarding flow matching Figma (`9:10619`, `19:10592`, `19:11409`)
/// with live English / Arabic toggle.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  int _page = 0;

  static const _slides = [
    _OnboardingSlide(
      eyebrowKey: 'onb_eyebrow_1',
      titleKey: 'onb_title_1',
      imageAsset: 'assets/figma/onboarding/illus_1.png',
    ),
    _OnboardingSlide(
      eyebrowKey: 'onb_eyebrow_2',
      titleKey: 'onb_title_2',
      imageAsset: 'assets/figma/onboarding/illus_2.png',
    ),
    _OnboardingSlide(
      eyebrowKey: 'onb_eyebrow_3',
      titleKey: 'onb_title_3',
      imageAsset: 'assets/figma/onboarding/illus_3.png',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _openSignUp() {
    context.read<AppStore>().completeOnboarding();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SignUpFlowScreen()),
    );
  }

  void _openLogin() {
    context.read<AppStore>().completeOnboarding();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final isAr = store.localeCode == 'ar';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Language switcher pill at top-end
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  GestureDetector(
                    onTap: () => store.setLocale(isAr ? 'en' : 'ar'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(100),
                        border: Border.all(color: AppColors.stroke),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.language_rounded,
                            size: 16,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isAr ? 'English' : 'العربية',
                            style: AppText.footnoteSemibold.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, index) {
                  final slide = _slides[index];
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(slide.eyebrowKey),
                          style: AppText.footnoteMedium.copyWith(
                            color: AppColors.body,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          context.tr(slide.titleKey),
                          style: AppText.largeTitle.copyWith(
                            fontSize: 28,
                            height: 1.25,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Expanded(
                          child: Center(
                            child: Image.asset(
                              slide.imageAsset,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_slides.length, (i) {
                final active = i == _page;
                return GestureDetector(
                  onTap: () => _pageController.animateToPage(
                    i,
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOut,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 32 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active
                          ? AppColors.primary
                          : AppColors.primary.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Column(
                children: [
                  PrimaryButton(
                    label: context.tr('sign_up'),
                    onPressed: _openSignUp,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: Material(
                      color: AppColors.primaryLight.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        onTap: _openLogin,
                        borderRadius: BorderRadius.circular(8),
                        child: Center(
                          child: Text(
                            context.tr('log_in'),
                            style: AppText.subheadingSemibold.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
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
