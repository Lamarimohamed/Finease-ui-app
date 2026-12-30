import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../shared/widgets/finease_widgets.dart';
import '../auth/login_screen.dart';
import '../auth/signup_flow_screen.dart';

class _OnboardingSlide {
  final String eyebrow;
  final String title;
  final String imageAsset;

  const _OnboardingSlide({
    required this.eyebrow,
    required this.title,
    required this.imageAsset,
  });
}

/// 3-page Onboarding flow matching Figma (`9:10619`, `19:10592`, `19:11409`).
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
      eyebrow: 'Welcome to FinEase',
      title: 'Your all-in-one\nsolution for effortless\nmoney management',
      imageAsset: 'assets/figma/onboarding/illus_1.png',
    ),
    _OnboardingSlide(
      eyebrow: 'Track Your Spending with Ease',
      title: 'Track spending with\nclear charts and\ninsights',
      imageAsset: 'assets/figma/onboarding/illus_2.png',
    ),
    _OnboardingSlide(
      eyebrow: 'Exchange Money Instantly',
      title: 'Fast, secure currency\nexchange at\ncompetitive rates',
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
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, index) {
                  final slide = _slides[index];
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          slide.eyebrow,
                          style: AppText.footnoteMedium.copyWith(
                            color: AppColors.body,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          slide.title,
                          style: AppText.largeTitle.copyWith(
                            fontSize: 30,
                            height: 1.2,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 20),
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
            // Stepper dots matching Figma (`19:4791`: 32x8 active pill, 8x8 inactive)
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
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Column(
                children: [
                  PrimaryButton(
                    label: 'Sign up',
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
                            'Log in',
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
