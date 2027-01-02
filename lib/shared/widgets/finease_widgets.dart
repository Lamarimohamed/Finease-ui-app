import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../data/models.dart';

/// Full-width primary teal CTA button (Figma height: 48, radius: 8).
class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Widget? leading;
  final double height;
  final bool loading;

  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leading,
    this.height = 48,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Material(
        color: enabled ? AppColors.primary : AppColors.disabled,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(8),
          child: Center(
            child: loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.white,
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (leading != null) ...[
                          leading!,
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: (height <= 40
                                    ? AppText.footnoteMedium
                                    : AppText.subheadingSemibold)
                                .copyWith(
                              color: enabled
                                  ? AppColors.white
                                  : AppColors.disabledText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Outlined / white secondary button matching Figma.
class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Widget? leading;
  final Color? borderColor;
  final Color? textColor;
  final double height;

  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leading,
    this.borderColor,
    this.textColor,
    this.height = 48,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: Material(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: borderColor ?? AppColors.primary),
        ),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(8),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (leading != null) ...[
                    leading!,
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.subheadingSemibold.copyWith(
                        color: textColor ?? AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// FinEase labeled input field matching Figma (white surface, #E7EBEB 1px border, radius 8,
/// teal floating label inside the box as seen on Transfer & Registration screens).
class FinEaseInput extends StatefulWidget {
  final String label;
  final String? hint;
  final TextEditingController? controller;
  final TextInputType keyboardType;
  final bool obscureText;
  final Widget? prefix;
  final Widget? suffix;
  final ValueChanged<String>? onChanged;
  final String? errorText;
  final bool readOnly;
  final VoidCallback? onTap;
  final int maxLines;

  const FinEaseInput({
    super.key,
    required this.label,
    this.hint,
    this.controller,
    this.keyboardType = TextInputType.text,
    this.obscureText = false,
    this.prefix,
    this.suffix,
    this.onChanged,
    this.errorText,
    this.readOnly = false,
    this.onTap,
    this.maxLines = 1,
  });

  @override
  State<FinEaseInput> createState() => _FinEaseInputState();
}

class _FinEaseInputState extends State<FinEaseInput> {
  final _focus = FocusNode();
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (mounted) setState(() => _hasFocus = _focus.hasFocus);
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasError = widget.errorText != null && widget.errorText!.isNotEmpty;
    final borderColor = hasError
        ? AppColors.error
        : (_hasFocus ? AppColors.primary : AppColors.stroke);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor, width: _hasFocus ? 1.5 : 1),
          ),
          child: Row(
            children: [
              if (widget.prefix != null) ...[
                widget.prefix!,
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.label,
                      style: AppText.caption1.copyWith(
                        color: hasError
                            ? AppColors.error
                            : (_hasFocus ? AppColors.primary : AppColors.primary),
                      ),
                    ),
                    const SizedBox(height: 2),
                    TextField(
                      focusNode: _focus,
                      controller: widget.controller,
                      keyboardType: widget.keyboardType,
                      obscureText: widget.obscureText,
                      readOnly: widget.readOnly,
                      onTap: widget.onTap,
                      onChanged: widget.onChanged,
                      maxLines: widget.maxLines,
                      style: AppText.subheading.copyWith(color: AppColors.heading),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        hintText: widget.hint,
                        hintStyle: AppText.subheading.copyWith(color: AppColors.body),
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.suffix != null) ...[
                const SizedBox(width: 8),
                widget.suffix!,
              ],
            ],
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 4),
          Text(
            widget.errorText!,
            style: AppText.caption1.copyWith(color: AppColors.error),
          ),
        ],
      ],
    );
  }
}

/// Top navigation bar matching Figma ("TOP nav") with back arrow and optional title or step progress bar.
class FinEaseTopBar extends StatelessWidget {
  final String? title;
  final double? progress; // 0..1 when shown in onboarding/auth wizards
  final VoidCallback? onBack;
  final Widget? trailing;

  const FinEaseTopBar({
    super.key,
    this.title,
    this.progress,
    this.onBack,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          if (onBack != null || canPop)
            InkWell(
              onTap: onBack ?? () => Navigator.of(context).maybePop(),
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Transform.flip(
                  flipX: Directionality.of(context) == TextDirection.rtl,
                  child: SvgPicture.asset(
                    'assets/figma/common/ic_back_arrow.svg',
                    width: 18,
                    height: 16,
                    colorFilter: const ColorFilter.mode(
                      AppColors.primary,
                      BlendMode.srcIn,
                    ),
                  ),
                ),
              ),
            )
          else
            const SizedBox(width: 34),
          Expanded(
            child: Center(
              child: progress != null
                  ? SizedBox(
                      width: 160,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(100),
                        child: LinearProgressIndicator(
                          value: progress!.clamp(0.0, 1.0),
                          minHeight: 4,
                          backgroundColor: AppColors.stroke,
                          valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                        ),
                      ),
                    )
                  : (title != null
                      ? Text(
                          title!,
                          style: AppText.heading,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        )
                      : const SizedBox.shrink()),
            ),
          ),
          trailing ?? const SizedBox(width: 34),
        ],
      ),
    );
  }
}

/// iOS-style SegmentedPicker matching Figma (height 36, light gray background, white active tab).
class FinEaseSegmentedPicker extends StatelessWidget {
  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const FinEaseSegmentedPicker({
    super.key,
    required this.options,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.stroke,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: List.generate(options.length, (i) {
          final active = i == selectedIndex;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? AppColors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: active
                      ? const [
                          BoxShadow(
                            color: Color(0x140C2527),
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  options[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.footnoteSemibold.copyWith(
                    color: active ? AppColors.heading : AppColors.body,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Renders a crisp 20×15 (or scaled) country flag SVG for a [Currency].
class CurrencyFlag extends StatelessWidget {
  final Currency currency;
  final double width;
  final double height;

  const CurrencyFlag({
    super.key,
    required this.currency,
    this.width = 20,
    this.height = 15,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(2.5),
      child: SvgPicture.asset(
        currency.flagAsset,
        width: width,
        height: height,
        fit: BoxFit.cover,
      ),
    );
  }
}

/// FinEase Visa debit card matching Figma (`Mock Up / Credit Card` in Home & Cards screens).
class FinEaseCardWidget extends StatelessWidget {
  final PaymentCard card;
  final bool revealDetails;
  final bool mini;

  const FinEaseCardWidget({
    super.key,
    required this.card,
    this.revealDetails = false,
    this.mini = false,
  });

  @override
  Widget build(BuildContext context) {
    final isPhysical = card.kind == CardKind.physical;
    final isLinked = card.kind == CardKind.linked;
    final gradient = isPhysical
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0C2527), Color(0xFF1F3B3D), Color(0xFF2D5959)],
          )
        : isLinked
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1C3D40), Color(0xFF245456), Color(0xFF2B6F71)],
              )
            : AppColors.cardGradient;

    final topRightMark = isLinked ? card.networkLabel : 'Finease';
    final cardTypeSubtitle = isLinked
        ? (card.bankName?.isNotEmpty == true
            ? card.bankName!.toUpperCase()
            : card.networkLabel)
        : (isPhysical ? 'PHYSICAL CARD' : 'VIRTUAL CARD');

    if (mini) {
      return Container(
        width: 74,
        height: 44,
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(6),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40204C4D),
              blurRadius: 3,
              offset: Offset(0, 1),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: Opacity(
                opacity: 0.22,
                child: SvgPicture.asset(
                  'assets/figma/common/card_graphic_1.svg',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        isLinked ? card.networkLabel : 'FinEase',
                        style: const TextStyle(
                          fontFamily: 'Satoshi',
                          fontSize: 5.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerEnd,
                          child: Text(
                            topRightMark,
                            style: const TextStyle(
                              fontFamily: 'Satoshi',
                              fontSize: 4.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '•••• ${card.safeLast4}',
                        style: const TextStyle(
                          fontFamily: 'Satoshi',
                          fontSize: 5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        card.nickname?.isNotEmpty == true
                            ? card.nickname!
                            : card.holder,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Satoshi',
                          fontSize: 4,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return AspectRatio(
      aspectRatio: 343 / 203,
      child: Container(
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x331E4243),
              blurRadius: 16,
              offset: Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned(
              left: -30,
              right: -20,
              bottom: -20,
              top: 40,
              child: Opacity(
                opacity: 0.2,
                child: SvgPicture.asset(
                  'assets/figma/common/card_graphic_1.svg',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Positioned(
              left: -40,
              right: -10,
              bottom: -15,
              top: 50,
              child: Opacity(
                opacity: 0.18,
                child: SvgPicture.asset(
                  'assets/figma/common/card_graphic_2.svg',
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                card.nickname?.isNotEmpty == true
                                    ? card.nickname!
                                    : (isLinked ? card.networkLabel : 'FinEase'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Satoshi',
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            SvgPicture.asset(
                              'assets/figma/common/contactless.svg',
                              width: 18,
                              height: 18,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 64,
                        height: 17,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            topRightMark,
                            style: const TextStyle(
                              fontFamily: 'Satoshi',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.maskedNumber,
                        style: const TextStyle(
                          fontFamily: 'Satoshi',
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cardTypeSubtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'GeneralSans',
                                    fontSize: 9,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white70,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  card.holder,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Satoshi',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Row(
                            children: [
                              const Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'VALID',
                                    style: TextStyle(
                                      fontFamily: 'GeneralSans',
                                      fontSize: 7,
                                      height: 1.1,
                                      color: Colors.white70,
                                    ),
                                  ),
                                  Text(
                                    'THRU',
                                    style: TextStyle(
                                      fontFamily: 'GeneralSans',
                                      fontSize: 7,
                                      height: 1.1,
                                      color: Colors.white70,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 6),
                              Text(
                                card.expiry,
                                style: const TextStyle(
                                  fontFamily: 'Satoshi',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (card.isFrozen)
              Positioned.fill(
                child: Container(
                  color: const Color(0xAA0C2527),
                  alignment: Alignment.center,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(100),
                      border: Border.all(color: Colors.white38),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.ac_unit, color: Colors.white, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          context.tr('card_frozen'),
                          style: const TextStyle(
                            fontFamily: 'GeneralSans',
                            fontFamilyFallback: ['ArabicSans'],
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (card.isLost)
              Positioned.fill(
                child: Container(
                  color: const Color(0xCC0C2527),
                  alignment: Alignment.center,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.report_problem_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          context.tr('card_lost_badge'),
                          style: const TextStyle(
                            fontFamily: 'GeneralSans',
                            fontFamilyFallback: ['ArabicSans'],
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Bottom navigation bar matching Figma (`NAV Bar container` with centered circular Transfers CTA).
class FinEaseBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const FinEaseBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xF5F8F9FA),
        border: Border(top: BorderSide(color: AppColors.stroke)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _NavTab(
                  label: context.tr('nav_home'),
                  iconAsset: currentIndex == 0
                      ? 'assets/figma/common/ic_home_active.svg'
                      : 'assets/figma/common/ic_home.svg',
                  active: currentIndex == 0,
                  onTap: () => onTap(0),
                ),
                _NavTab(
                  label: context.tr('nav_cards'),
                  iconAsset: 'assets/figma/common/ic_card.svg',
                  active: currentIndex == 1,
                  onTap: () => onTap(1),
                ),
                // Center circular Transfer button (Figma TabBar/Transfers)
                GestureDetector(
                  onTap: () => onTap(2),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(
                            alpha: currentIndex == 2 ? 0.45 : 0.25,
                          ),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: SvgPicture.asset(
                      'assets/figma/common/ic_transfer_arrows.svg',
                      width: 22,
                      height: 19,
                    ),
                  ),
                ),
                _NavTab(
                  label: context.tr('nav_insights'),
                  iconAsset: 'assets/figma/common/ic_insights.svg',
                  active: currentIndex == 3,
                  onTap: () => onTap(3),
                ),
                _NavTab(
                  label: context.tr('nav_profile'),
                  iconAsset: 'assets/figma/common/ic_user.svg',
                  active: currentIndex == 4,
                  onTap: () => onTap(4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  final String label;
  final String iconAsset;
  final bool active;
  final VoidCallback onTap;

  const _NavTab({
    required this.label,
    required this.iconAsset,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : AppColors.heading;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 64,
        height: 64,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset(
              iconAsset,
              width: 24,
              height: 24,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption2.copyWith(color: color),
            ),
            const SizedBox(height: 3),
            Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active ? AppColors.primary : Colors.transparent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive 6-digit transaction PIN verification modal (never displays or logs the stored PIN).
///
/// Supports:
/// - 6-digit PIN entry (same sheet style).
/// - 3-attempt lockout reporting via [onVerifyDetailed], [isLocked], and [lockRemaining].
/// - Optional biometric unlock button when [biometricsAvailable] is true and not locked.
/// - Setting a new 6-digit PIN when [requiresPinReset] is true.
Future<bool> showPasscodeVerificationSheet(
  BuildContext context, {
  Future<bool> Function(String code)? onVerify,
  Future<PinVerifyResult> Function(String code)? onVerifyDetailed,
  Future<bool> Function(String newPin)? onSetNewPin,
  bool requiresPinReset = false,
  bool isLocked = false,
  Duration? lockRemaining,
  bool biometricsAvailable = false,
  Future<bool> Function()? onBiometricUnlock,
  String? title,
  String? subtitle,
}) async {
  assert(
    onVerify != null || onVerifyDetailed != null || requiresPinReset,
    'Provide either onVerify or onVerifyDetailed',
  );
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _PasscodeSheet(
      title: requiresPinReset
          ? ctx.tr('set_new_pin')
          : (title ?? ctx.tr('enter_pin')),
      subtitle: requiresPinReset
          ? ctx.tr('set_new_pin_sub')
          : (subtitle ?? ctx.tr('enter_pin_sub')),
      onVerify: onVerify,
      onVerifyDetailed: onVerifyDetailed,
      onSetNewPin: onSetNewPin,
      requiresPinReset: requiresPinReset,
      initialLocked: isLocked,
      initialLockRemaining: lockRemaining,
      biometricsAvailable: biometricsAvailable,
      onBiometricUnlock: onBiometricUnlock,
    ),
  );
  return result == true;
}

class _PasscodeSheet extends StatefulWidget {
  final String title;
  final String subtitle;
  final Future<bool> Function(String code)? onVerify;
  final Future<PinVerifyResult> Function(String code)? onVerifyDetailed;
  final Future<bool> Function(String newPin)? onSetNewPin;
  final bool requiresPinReset;
  final bool initialLocked;
  final Duration? initialLockRemaining;
  final bool biometricsAvailable;
  final Future<bool> Function()? onBiometricUnlock;

  const _PasscodeSheet({
    required this.title,
    required this.subtitle,
    this.onVerify,
    this.onVerifyDetailed,
    this.onSetNewPin,
    this.requiresPinReset = false,
    this.initialLocked = false,
    this.initialLockRemaining,
    this.biometricsAvailable = false,
    this.onBiometricUnlock,
  });

  @override
  State<_PasscodeSheet> createState() => _PasscodeSheetState();
}

class _PasscodeSheetState extends State<_PasscodeSheet> {
  static const int _pinLen = 6;
  String _code = '';
  String? _error;
  bool _checking = false;
  late bool _locked = widget.initialLocked;
  late Duration? _lockRemaining = widget.initialLockRemaining;

  String _formatLockMessage(BuildContext context, Duration? remaining) {
    final secs = (remaining?.inSeconds ?? 300).clamp(1, 3600);
    if (secs >= 60) {
      final mins = (secs + 59) ~/ 60;
      return '${context.tr('pin_locked_msg')} $mins ${context.tr('pin_minutes_short')}.';
    }
    return '${context.tr('pin_locked_msg')} $secs ${context.tr('pin_seconds_short')}.';
  }

  Future<void> _tapDigit(String d) async {
    if (_checking || _locked || _code.length >= _pinLen) return;
    setState(() {
      _error = null;
      _code += d;
    });
    if (_code.length == _pinLen) {
      setState(() => _checking = true);
      if (widget.requiresPinReset && widget.onSetNewPin != null) {
        final saved = await widget.onSetNewPin!(_code);
        if (!mounted) return;
        if (saved) {
          Navigator.of(context).pop(true);
        } else {
          setState(() {
            _checking = false;
            _error = context.tr('incorrect_pin');
            _code = '';
          });
        }
        return;
      }

      if (widget.onVerifyDetailed != null) {
        final res = await widget.onVerifyDetailed!(_code);
        if (!mounted) return;
        if (res.success) {
          Navigator.of(context).pop(true);
        } else if (res.locked) {
          setState(() {
            _checking = false;
            _locked = true;
            _lockRemaining = res.lockRemaining;
            _error = _formatLockMessage(context, res.lockRemaining);
            _code = '';
          });
        } else {
          setState(() {
            _checking = false;
            _error =
                '${context.tr('pin_attempts_left')} ${res.attemptsRemaining}';
            _code = '';
          });
        }
        return;
      }

      final ok = await widget.onVerify!(_code);
      if (!mounted) return;
      if (ok) {
        Navigator.of(context).pop(true);
      } else {
        setState(() {
          _checking = false;
          _error = context.tr('incorrect_pin');
          _code = '';
        });
      }
    }
  }

  Future<void> _tapBiometrics() async {
    if (_checking || _locked || widget.onBiometricUnlock == null) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    final ok = await widget.onBiometricUnlock!();
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _checking = false;
        _error = context.tr('biometric_failed');
      });
    }
  }

  void _backspace() {
    if (_checking || _locked || _code.isEmpty) return;
    setState(() => _code = _code.substring(0, _code.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final showBiometrics = widget.biometricsAvailable &&
        !widget.requiresPinReset &&
        !_locked &&
        widget.onBiometricUnlock != null;
    final errorDisplay = _locked
        ? (_error ?? _formatLockMessage(context, _lockRemaining))
        : _error;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.stroke,
                borderRadius: BorderRadius.circular(100),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _locked ? context.tr('pin_locked_title') : widget.title,
              style: AppText.title2,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              widget.subtitle,
              style: AppText.footnote,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_pinLen, (i) {
                final filled = i < _code.length;
                return Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 7),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? AppColors.primary : Colors.transparent,
                    border: Border.all(
                      color: errorDisplay != null
                          ? AppColors.error
                          : (filled ? AppColors.primary : AppColors.muted),
                      width: 2,
                    ),
                  ),
                );
              }),
            ),
            if (errorDisplay != null) ...[
              const SizedBox(height: 10),
              Text(
                errorDisplay,
                style: AppText.caption1.copyWith(color: AppColors.error),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 24),
            Opacity(
              opacity: _locked ? 0.45 : 1.0,
              child: _NumPad(
                onDigit: _tapDigit,
                onBackspace: _backspace,
                onBiometric: showBiometrics ? _tapBiometrics : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NumPad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback? onBiometric;

  const _NumPad({
    required this.onDigit,
    required this.onBackspace,
    this.onBiometric,
  });

  @override
  Widget build(BuildContext context) {
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['bio', '0', 'back'],
    ];
    return Column(
      children: rows.map((row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: row.map((key) {
              if (key == 'bio') {
                if (onBiometric == null) {
                  return const SizedBox(width: 72, height: 54);
                }
                return SizedBox(
                  width: 72,
                  height: 54,
                  child: InkWell(
                    onTap: onBiometric,
                    borderRadius: BorderRadius.circular(12),
                    child: const Center(
                      child: Icon(
                        Icons.fingerprint_rounded,
                        color: AppColors.primary,
                        size: 28,
                      ),
                    ),
                  ),
                );
              }
              if (key == 'back') {
                return SizedBox(
                  width: 72,
                  height: 54,
                  child: InkWell(
                    onTap: onBackspace,
                    borderRadius: BorderRadius.circular(12),
                    child: const Center(
                      child: Icon(
                        Icons.backspace_outlined,
                        color: AppColors.heading,
                        size: 22,
                      ),
                    ),
                  ),
                );
              }
              return SizedBox(
                width: 72,
                height: 54,
                child: Material(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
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
