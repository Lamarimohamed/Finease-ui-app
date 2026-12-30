import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../shared/widgets/finease_widgets.dart';
import 'signup_flow_screen.dart';

/// Log in flow matching Figma (`32:2552` & `34:8439`).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  int _step = 0; // 0 = email, 1 = password
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  bool get _emailValid =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_emailCtrl.text.trim());

  Future<void> _continue() async {
    setState(() => _error = null);
    if (_step == 0) {
      if (!_emailValid) {
        setState(() => _error = 'Please enter a valid email address.');
        return;
      }
      setState(() => _step = 1);
      return;
    }

    final store = context.read<AppStore>();
    final err = await store.login(_emailCtrl.text, _passwordCtrl.text);
    if (!mounted) return;
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Future<void> _demoLogin() async {
    await context.read<AppStore>().loginAsDemo();
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final canProceed =
        _step == 0 ? _emailValid : _passwordCtrl.text.length >= 6;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(
              progress: _step == 0 ? 0.5 : 1.0,
              onBack: () {
                if (_step == 1) {
                  setState(() {
                    _step = 0;
                    _error = null;
                  });
                } else {
                  Navigator.of(context).maybePop();
                }
              },
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _step == 0
                          ? context.tr('log_in')
                          : context.tr('enter_password'),
                      style: AppText.largeTitle,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _step == 0
                          ? context.tr('login_email_sub')
                          : '${context.tr('enter_password')} (${_emailCtrl.text.trim()})',
                      style: AppText.footnote.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 24),
                    if (_step == 0)
                      FinEaseInput(
                        label: context.tr('email_address'),
                        hint: 'john.doe@finease.com',
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        prefix: const Icon(
                          Icons.mail_outline_rounded,
                          color: AppColors.heading,
                          size: 20,
                        ),
                        errorText: _error,
                        onChanged: (_) => setState(() => _error = null),
                      )
                    else
                      FinEaseInput(
                        label: context.tr('password'),
                        hint: context.tr('enter_password'),
                        controller: _passwordCtrl,
                        obscureText: _obscure,
                        prefix: const Icon(
                          Icons.lock_outline_rounded,
                          color: AppColors.heading,
                          size: 20,
                        ),
                        suffix: GestureDetector(
                          onTap: () => setState(() => _obscure = !_obscure),
                          child: Icon(
                            _obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: AppColors.body,
                            size: 20,
                          ),
                        ),
                        errorText: _error,
                        onChanged: (_) => setState(() => _error = null),
                      ),
                    const SizedBox(height: 20),
                    Center(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            context.tr('no_account'),
                            style: AppText.footnoteSemibold,
                          ),
                          GestureDetector(
                            onTap: () => Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (_) => const SignUpFlowScreen(),
                              ),
                            ),
                            child: Text(
                              context.tr('sign_up'),
                              style: AppText.footnoteSemibold.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    // Quick demo credentials card for instant MVP testing
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.stroke),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryLight,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.bolt_rounded,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr('quick_demo'),
                                  style: AppText.footnoteSemibold,
                                ),
                                Text(
                                  'john.doe@finease.com • Password123!',
                                  style: AppText.caption1.copyWith(
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: _demoLogin,
                            child: Text(
                              context.tr('demo'),
                              style: AppText.footnoteSemibold.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: PrimaryButton(
                label: _step == 0
                    ? context.tr('continue')
                    : context.tr('log_in'),
                onPressed: canProceed ? _continue : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
