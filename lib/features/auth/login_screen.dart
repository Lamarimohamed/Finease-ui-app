import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../shared/widgets/finease_widgets.dart';
import 'signup_flow_screen.dart';

/// Log in flow matching Figma (`32:2552` & `34:8439`).
///
/// Supports both Email + Password (original flow) and Phone + OTP (extra option
/// backed by [OtpService], clearly labeled Demo when using mock SMS).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _usePhoneOtp = false;
  int _step = 0; // 0 = email or phone, 1 = password or OTP
  bool _obscure = true;
  bool _busy = false;
  String? _error;
  OtpChallenge? _activeChallenge;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  bool get _emailValid =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_emailCtrl.text.trim());

  bool get _phoneValid => OtpService.isValidPhone(_phoneCtrl.text);

  void _switchMode(bool usePhone) {
    if (_usePhoneOtp == usePhone) return;
    setState(() {
      _usePhoneOtp = usePhone;
      _step = 0;
      _error = null;
      _activeChallenge = null;
      _otpCtrl.clear();
    });
  }

  Future<void> _sendOtp() async {
    if (!_phoneValid) {
      setState(() => _error = context.tr('invalid_phone_err'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final store = context.read<AppStore>();
    final challenge = await store.requestPhoneLoginOtp(_phoneCtrl.text);
    if (!mounted) return;
    if (challenge == null) {
      setState(() {
        _busy = false;
        _error = context.tr('phone_not_found_err');
      });
      return;
    }
    setState(() {
      _busy = false;
      _activeChallenge = challenge;
      _step = 1;
      _otpCtrl.clear();
    });
  }

  Future<void> _continue() async {
    if (_busy) return;
    setState(() => _error = null);

    if (_usePhoneOtp) {
      if (_step == 0) {
        await _sendOtp();
        return;
      }
      final challenge = _activeChallenge;
      if (challenge == null) {
        setState(() => _step = 0);
        return;
      }
      setState(() => _busy = true);
      final store = context.read<AppStore>();
      final errCode = await store.verifyPhoneLoginOtp(
        rawPhone: _phoneCtrl.text,
        challengeId: challenge.challengeId,
        code: _otpCtrl.text,
      );
      if (!mounted) return;
      if (errCode != null) {
        String msg;
        switch (errCode) {
          case 'otp_expired':
            msg = context.tr('otp_expired_err');
            break;
          case 'otp_too_many':
            msg = context.tr('otp_too_many_err');
            break;
          case 'phone_not_found':
            msg = context.tr('phone_not_found_err');
            break;
          default:
            msg = context.tr('otp_invalid_err');
        }
        setState(() {
          _busy = false;
          _error = msg;
        });
        return;
      }
      Navigator.of(context).popUntil((r) => r.isFirst);
      return;
    }

    // Email + password flow (preserved)
    if (_step == 0) {
      if (!_emailValid) {
        setState(() => _error = 'Please enter a valid email address.');
        return;
      }
      setState(() => _step = 1);
      return;
    }

    setState(() => _busy = true);
    final store = context.read<AppStore>();
    final err = await store.login(_emailCtrl.text, _passwordCtrl.text);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _busy = false;
        _error = err;
      });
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
    final store = context.watch<AppStore>();
    final canProceed = !_busy &&
        (_usePhoneOtp
            ? (_step == 0 ? _phoneValid : _otpCtrl.text.trim().length == 6)
            : (_step == 0 ? _emailValid : _passwordCtrl.text.length >= 6));

    final headingText = _usePhoneOtp
        ? (_step == 0 ? context.tr('log_in') : context.tr('enter_otp'))
        : (_step == 0 ? context.tr('log_in') : context.tr('enter_password'));

    final subtitleText = _usePhoneOtp
        ? (_step == 0
            ? context.tr('login_phone_sub')
            : '${context.tr('otp_sent_sub')} ${_activeChallenge?.normalizedPhone ?? _phoneCtrl.text.trim()}')
        : (_step == 0
            ? context.tr('login_email_sub')
            : '${context.tr('enter_password')} (${_emailCtrl.text.trim()})');

    final buttonLabel = _usePhoneOtp
        ? (_step == 0 ? context.tr('send_otp') : context.tr('log_in'))
        : (_step == 0 ? context.tr('continue') : context.tr('log_in'));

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
                    if (store.sessionTimedOut) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.stroke),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.timer_off_outlined,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                context.tr('session_timed_out'),
                                style: AppText.caption1.copyWith(
                                  color: AppColors.heading,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    Text(headingText, style: AppText.largeTitle),
                    const SizedBox(height: 8),
                    Text(
                      subtitleText,
                      style: AppText.footnote.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 18),

                    // Mode toggle: Email + Password | Phone + OTP
                    if (_step == 0) ...[
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.stroke),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _ModeTab(
                                label: context.tr('email_login_tab'),
                                active: !_usePhoneOtp,
                                onTap: () => _switchMode(false),
                              ),
                            ),
                            Expanded(
                              child: _ModeTab(
                                label: context.tr('phone_otp_tab'),
                                active: _usePhoneOtp,
                                onTap: () => _switchMode(true),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],

                    if (!_usePhoneOtp) ...[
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
                    ] else ...[
                      if (_step == 0)
                        FinEaseInput(
                          label: context.tr('phone_number'),
                          hint: '+213 555 23 45 67',
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          prefix: const Icon(
                            Icons.phone_outlined,
                            color: AppColors.heading,
                            size: 20,
                          ),
                          errorText: _error,
                          onChanged: (_) => setState(() => _error = null),
                        )
                      else ...[
                        if (_activeChallenge?.demoCode != null) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 14),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.stroke),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.sms_outlined,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${context.tr('demo_otp_banner')} ${_activeChallenge!.demoCode}',
                                    style: AppText.caption1.copyWith(
                                      color: AppColors.heading,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        FinEaseInput(
                          label: context.tr('otp_code'),
                          hint: '000000',
                          controller: _otpCtrl,
                          keyboardType: TextInputType.number,
                          prefix: const Icon(
                            Icons.password_rounded,
                            color: AppColors.heading,
                            size: 20,
                          ),
                          errorText: _error,
                          onChanged: (v) {
                            final digits = v.replaceAll(RegExp(r'\D'), '');
                            final clipped = digits.length > 6
                                ? digits.substring(0, 6)
                                : digits;
                            if (clipped != v) {
                              _otpCtrl.value = TextEditingValue(
                                text: clipped,
                                selection: TextSelection.collapsed(
                                  offset: clipped.length,
                                ),
                              );
                            }
                            setState(() => _error = null);
                          },
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton(
                            onPressed: _busy ? null : _sendOtp,
                            child: Text(
                              context.tr('resend_otp'),
                              style: AppText.footnoteSemibold.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],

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
                                  _usePhoneOtp
                                      ? '+213 555 23 45 67 • OTP (Demo)'
                                      : 'john.doe@finease.com • Password123!',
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
                label: buttonLabel,
                onPressed: canProceed ? _continue : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ModeTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: AppText.footnoteSemibold.copyWith(
            color: active ? Colors.white : AppColors.body,
          ),
        ),
      ),
    );
  }
}
