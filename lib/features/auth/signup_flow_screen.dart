import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../shared/widgets/finease_widgets.dart';
import 'login_screen.dart';

/// Multi-step registration wizard faithful to FinEase Figma:
/// 0. Email (`23:147`)
/// 1. Email OTP (`34:4228`)
/// 2. Account Type (`40:3004`)
/// 3. Country & Phone (`43:1034`, `43:4602`)
/// 4. Password (`47:2345`)
/// 5. Personal Information (`52:2236`)
/// 6. Passcode (`174:9898`)
/// 7. Welcome to FinEase (`40:2119`)
class SignUpFlowScreen extends StatefulWidget {
  const SignUpFlowScreen({super.key});

  @override
  State<SignUpFlowScreen> createState() => _SignUpFlowScreenState();
}

class _SignUpFlowScreenState extends State<SignUpFlowScreen> {
  static const _totalSteps = 8;
  int _step = 0;

  final _emailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _dobCtrl = TextEditingController(text: '1996-05-14');
  final _addressCtrl = TextEditingController();

  String _accountType = 'personal';
  String _country = 'United States';
  String _passcode = '';
  bool _obscurePassword = true;
  bool _starterFunds = true;

  static const _countries = [
    'United States',
    'United Kingdom',
    'France',
    'Germany',
    'Algeria',
    'Canada',
    'Spain',
    'Switzerland',
    'Japan',
  ];

  @override
  void dispose() {
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _dobCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  bool get _passwordHasLength => _passwordCtrl.text.length >= 8;
  bool get _passwordHasLetter => RegExp(r'[A-Za-z]').hasMatch(_passwordCtrl.text);
  bool get _passwordHasNumber => RegExp(r'[0-9]').hasMatch(_passwordCtrl.text);

  bool get _canContinue {
    switch (_step) {
      case 0:
        return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
            .hasMatch(_emailCtrl.text.trim());
      case 1:
        return _otpCtrl.text.trim().length == 6;
      case 2:
        return true;
      case 3:
        return _phoneCtrl.text.trim().length >= 6;
      case 4:
        return _passwordHasLength && _passwordHasLetter && _passwordHasNumber;
      case 5:
        return _firstNameCtrl.text.trim().isNotEmpty &&
            _lastNameCtrl.text.trim().isNotEmpty;
      case 6:
        return _passcode.length == 4;
      case 7:
        return true;
      default:
        return false;
    }
  }

  Future<void> _next() async {
    if (_step < _totalSteps - 1) {
      setState(() => _step++);
      return;
    }
    final store = context.read<AppStore>();
    store
      ..draftEmail = _emailCtrl.text.trim()
      ..draftAccountType = _accountType
      ..draftCountry = _country
      ..draftPhone = _phoneCtrl.text.trim()
      ..draftPassword = _passwordCtrl.text
      ..draftFirstName = _firstNameCtrl.text.trim()
      ..draftLastName = _lastNameCtrl.text.trim()
      ..draftDob = _dobCtrl.text.trim()
      ..draftAddress = _addressCtrl.text.trim()
      ..draftPasscode = _passcode.isEmpty ? '1234' : _passcode;
    await store.completeRegistration(startWithStarterFunds: _starterFunds);
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  void _back() {
    if (_step > 0 && _step < 7) {
      setState(() => _step--);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_step == 7) {
      return _buildWelcomeStep();
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            FinEaseTopBar(
              progress: (_step + 1) / (_totalSteps - 1),
              onBack: _back,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: _buildStepBody(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_step == 0) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text.rich(
                        TextSpan(
                          style: AppText.caption1.copyWith(
                            fontWeight: FontWeight.w400,
                            color: AppColors.body,
                          ),
                          children: const [
                            TextSpan(text: 'By registering, you accept our '),
                            TextSpan(
                              text: 'Terms & Conditions',
                              style: TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(text: ' and '),
                            TextSpan(
                              text: 'Privacy policy',
                              style: TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(
                              text:
                                  '. Your data will be securely encrypted with TLS. 🔒',
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                  PrimaryButton(
                    label: 'Continue',
                    onPressed: _canContinue ? _next : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepBody() {
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("What's your email?", style: AppText.largeTitle),
            const SizedBox(height: 8),
            Text(
              "Enter the email address you'd like to use to sign in to FinEase.",
              style: AppText.footnote.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 24),
            FinEaseInput(
              label: 'Email address',
              hint: 'you@example.com',
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              prefix: const Icon(
                Icons.mail_outline_rounded,
                color: AppColors.heading,
                size: 20,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 20),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Have an account? ', style: AppText.footnoteSemibold),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    ),
                    child: Text(
                      'Login here',
                      style: AppText.footnoteSemibold.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Confirm your email', style: AppText.largeTitle),
            const SizedBox(height: 8),
            Text(
              'We sent a 6-digit verification code to ${_emailCtrl.text.trim()}. Enter any 6 digits (e.g. 123456) to continue.',
              style: AppText.footnote.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 24),
            FinEaseInput(
              label: '6-digit verification code',
              hint: '123456',
              controller: _otpCtrl,
              keyboardType: TextInputType.number,
              onChanged: (v) {
                if (v.length > 6) {
                  _otpCtrl.text = v.substring(0, 6);
                  _otpCtrl.selection = const TextSelection.collapsed(offset: 6);
                }
                setState(() {});
              },
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () {
                _otpCtrl.text = '123456';
                setState(() {});
              },
              child: Text(
                'Auto-fill demo code (123456)',
                style: AppText.footnoteSemibold.copyWith(color: AppColors.primary),
              ),
            ),
          ],
        );

      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Choose account type', style: AppText.largeTitle),
            const SizedBox(height: 8),
            Text(
              'Select the account that best fits how you plan to use FinEase.',
              style: AppText.footnote.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 24),
            _AccountTypeTile(
              icon: Icons.person_outline_rounded,
              title: 'Personal account',
              subtitle: 'Spend, send and receive money around the world',
              selected: _accountType == 'personal',
              onTap: () => setState(() => _accountType = 'personal'),
            ),
            const SizedBox(height: 12),
            _AccountTypeTile(
              icon: Icons.business_center_outlined,
              title: 'Business account',
              subtitle:
                  'Collect invoices, do business and freelance work internationally',
              selected: _accountType == 'business',
              onTap: () => setState(() => _accountType = 'business'),
            ),
          ],
        );

      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Country & phone', style: AppText.largeTitle),
            const SizedBox(height: 8),
            Text(
              'Select your country of residence and enter your mobile number.',
              style: AppText.footnote.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.stroke),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _country,
                  isExpanded: true,
                  style: AppText.subheading,
                  items: _countries
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _country = v);
                  },
                ),
              ),
            ),
            const SizedBox(height: 14),
            FinEaseInput(
              label: 'Phone number',
              hint: '+1 (555) 234-5678',
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              onChanged: (_) => setState(() {}),
            ),
          ],
        );

      case 4:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Create password', style: AppText.largeTitle),
            const SizedBox(height: 8),
            Text(
              'Choose a strong password to protect your FinEase account.',
              style: AppText.footnote.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 24),
            FinEaseInput(
              label: 'Password',
              hint: 'At least 8 characters',
              controller: _passwordCtrl,
              obscureText: _obscurePassword,
              suffix: GestureDetector(
                onTap: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                child: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: AppColors.body,
                  size: 20,
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            _RuleRow(label: 'At least 8 characters', ok: _passwordHasLength),
            const SizedBox(height: 6),
            _RuleRow(label: 'Contains a letter', ok: _passwordHasLetter),
            const SizedBox(height: 6),
            _RuleRow(label: 'Contains a number', ok: _passwordHasNumber),
          ],
        );

      case 5:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Personal information', style: AppText.largeTitle),
            const SizedBox(height: 8),
            Text(
              'Tell us a bit about yourself to verify your account.',
              style: AppText.footnote.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 24),
            FinEaseInput(
              label: 'First name',
              hint: 'John',
              controller: _firstNameCtrl,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            FinEaseInput(
              label: 'Last name',
              hint: 'Doe',
              controller: _lastNameCtrl,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            FinEaseInput(
              label: 'Date of birth',
              hint: 'YYYY-MM-DD',
              controller: _dobCtrl,
            ),
            const SizedBox(height: 12),
            FinEaseInput(
              label: 'Home address',
              hint: '420 Market Street, San Francisco',
              controller: _addressCtrl,
            ),
          ],
        );

      case 6:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Create passcode', style: AppText.largeTitle),
            const SizedBox(height: 8),
            Text(
              'Set a 4-digit passcode to confirm transfers and reveal your card details.',
              style: AppText.footnote.copyWith(fontSize: 14),
            ),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(4, (i) {
                final filled = i < _passcode.length;
                return Container(
                  width: 18,
                  height: 18,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? AppColors.primary : Colors.transparent,
                    border: Border.all(
                      color: filled ? AppColors.primary : AppColors.muted,
                      width: 2,
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 28),
            _InlinePasscodePad(
              onDigit: (d) {
                if (_passcode.length < 4) {
                  setState(() => _passcode += d);
                }
              },
              onBackspace: () {
                if (_passcode.isNotEmpty) {
                  setState(
                    () => _passcode = _passcode.substring(0, _passcode.length - 1),
                  );
                }
              },
            ),
          ],
        );

      default:
        return const SizedBox.shrink();
    }
  }

  /// Welcome screen matching Figma (`40:2119`).
  Widget _buildWelcomeStep() {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 32, 16, 24),
          child: Column(
            children: [
              const Spacer(),
              Image.asset(
                'assets/figma/onboarding/illus_welcome.png',
                width: 310,
                height: 310,
                fit: BoxFit.contain,
              ),
              const Spacer(),
              const Text(
                'Welcome to FinEase',
                style: AppText.display,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                'Your money is safe with us. Spend, save and manage it in one place',
                style: AppText.footnoteMedium.copyWith(fontSize: 14),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              SwitchListTile.adaptive(
                value: _starterFunds,
                onChanged: (v) => setState(() => _starterFunds = v),
                activeThumbColor: AppColors.primary,
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Include \$250 demo starter balance',
                  style: AppText.footnoteSemibold,
                ),
                subtitle: const Text(
                  'Turn off to start with \$0 like the empty Home state',
                  style: AppText.caption1,
                ),
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Continue',
                onPressed: _next,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountTypeTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _AccountTypeTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.stroke,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: selected ? AppColors.primaryLight : AppColors.background,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: selected ? AppColors.primary : AppColors.heading,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.heading),
                  const SizedBox(height: 4),
                  Text(subtitle, style: AppText.footnote),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: selected ? AppColors.primary : AppColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}

class _RuleRow extends StatelessWidget {
  final String label;
  final bool ok;

  const _RuleRow({required this.label, required this.ok});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          ok ? Icons.check_circle_rounded : Icons.circle_outlined,
          size: 16,
          color: ok ? AppColors.primary : AppColors.muted,
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: AppText.footnote.copyWith(
            color: ok ? AppColors.heading : AppColors.body,
          ),
        ),
      ],
    );
  }
}

class _InlinePasscodePad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;

  const _InlinePasscodePad({
    required this.onDigit,
    required this.onBackspace,
  });

  @override
  Widget build(BuildContext context) {
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', 'back'],
    ];
    return Column(
      children: rows.map((row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: row.map((key) {
              if (key.isEmpty) return const SizedBox(width: 78, height: 56);
              if (key == 'back') {
                return SizedBox(
                  width: 78,
                  height: 56,
                  child: InkWell(
                    onTap: onBackspace,
                    borderRadius: BorderRadius.circular(12),
                    child: const Center(
                      child: Icon(Icons.backspace_outlined,
                          color: AppColors.heading),
                    ),
                  ),
                );
              }
              return SizedBox(
                width: 78,
                height: 56,
                child: Material(
                  color: AppColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: AppColors.stroke),
                  ),
                  child: InkWell(
                    onTap: () => onDigit(key),
                    borderRadius: BorderRadius.circular(12),
                    child: Center(
                      child: Text(
                        key,
                        style: const TextStyle(
                          fontFamily: 'Satoshi',
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.heading,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }
}
