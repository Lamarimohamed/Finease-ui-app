import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/app_store.dart';
import '../../data/models.dart';
import '../../shared/widgets/finease_widgets.dart';

/// Physical Card ordering flow matching Figma (`72:15040`, `85:5609`).
class OrderPhysicalCardScreen extends StatefulWidget {
  const OrderPhysicalCardScreen({super.key});

  @override
  State<OrderPhysicalCardScreen> createState() =>
      _OrderPhysicalCardScreenState();
}

class _OrderPhysicalCardScreenState extends State<OrderPhysicalCardScreen> {
  late final TextEditingController _addressCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _postalCtrl;
  bool _ordering = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AppStore>().user;
    _addressCtrl =
        TextEditingController(text: user?.address ?? '420 Market Street');
    _cityCtrl = TextEditingController(text: user?.city ?? 'San Francisco');
    _postalCtrl = TextEditingController(text: user?.postalCode ?? '94105');
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    _postalCtrl.dispose();
    super.dispose();
  }

  Future<void> _order() async {
    if (_addressCtrl.text.trim().isEmpty) return;
    setState(() => _ordering = true);
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    final store = context.read<AppStore>();
    await store.orderPhysicalCard(
      deliveryAddress:
          '${_addressCtrl.text.trim()}, ${_cityCtrl.text.trim()} ${_postalCtrl.text.trim()}',
    );
    if (!mounted) return;
    setState(() => _ordering = false);

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.credit_card_rounded,
                  color: AppColors.primary, size: 32),
            ),
            const SizedBox(height: 16),
            const Text('Card ordered!', style: AppText.title2),
            const SizedBox(height: 6),
            const Text(
              'Your physical FinEase Visa card has been created and will arrive in 3–5 business days.',
              style: AppText.footnote,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'View my cards',
              onPressed: () {
                store.setTab(1);
                Navigator.of(ctx).pop();
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppStore>().user;
    final preview = PaymentCard(
      id: 'order_preview',
      kind: CardKind.physical,
      holder: user?.fullName ?? 'John Doe',
      token: 'tok_fin_preview',
      last4: '9012',
      expiry: '06/29',
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            const FinEaseTopBar(title: 'Order physical card'),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FinEaseCardWidget(card: preview),
                    const SizedBox(height: 20),
                    const Text('Delivery address',
                        style: AppText.footnoteSemibold),
                    const SizedBox(height: 10),
                    FinEaseInput(
                      label: 'Street address',
                      controller: _addressCtrl,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FinEaseInput(
                            label: 'City',
                            controller: _cityCtrl,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FinEaseInput(
                            label: 'Postal code',
                            controller: _postalCtrl,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.stroke),
                      ),
                      child: const Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Standard delivery (3–5 days)',
                                  style: AppText.footnote),
                              Text('Free', style: AppText.footnoteSemibold),
                            ],
                          ),
                          SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Annual fee', style: AppText.footnote),
                              Text('\$0.00', style: AppText.footnoteSemibold),
                            ],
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
                label: 'Confirm card order',
                loading: _ordering,
                onPressed: _order,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
