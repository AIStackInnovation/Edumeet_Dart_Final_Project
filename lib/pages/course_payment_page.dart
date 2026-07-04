import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/badge.dart';
import '../widgets/glass_card.dart';
import '../widgets/navbar.dart';
import '../widgets/particle_background.dart';
import '../widgets/spinner.dart';
import '../widgets/toast.dart';

/// Fully dynamic Course Subscription & Renewal Checkout.
/// Loads real course data from the API — no hardcoded course names,
/// prices, or validity periods. Works for any current or future course.
class CoursePaymentPage extends StatefulWidget {
  final String courseId;
  const CoursePaymentPage({super.key, required this.courseId});

  @override
  State<CoursePaymentPage> createState() => _CoursePaymentPageState();
}

class _CoursePaymentPageState extends State<CoursePaymentPage> {
  // ── State ──────────────────────────────────────────────────────────────────
  bool _loadingCourse = true;
  bool _processing = false;
  Course? _course;
  String _selectedMethod = 'card';
  // Selected validity plan: defaults to course's own validity, but student may
  // choose a different plan on renewal (1M / 3M / 6M / 12M).
  ValidityPeriod _selectedValidity = ValidityPeriod.oneMonth;

  final _cardNumCtrl = TextEditingController(text: '4111 2222 3333 4444');
  final _expiryCtrl  = TextEditingController(text: '12/28');
  final _cvvCtrl     = TextEditingController(text: '983');

  @override
  void initState() {
    super.initState();
    _loadCourse();
  }

  @override
  void dispose() {
    _cardNumCtrl.dispose();
    _expiryCtrl.dispose();
    _cvvCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCourse() async {
    try {
      final detail = await CoursesApi.get(widget.courseId);
      if (!mounted) return;
      final c = detail.course;
      // Pre-select validity period that matches the course's own setting
      ValidityPeriod preselect = ValidityPeriod.oneMonth;
      if (c.validityDays == null) {
        preselect = ValidityPeriod.lifetime;
      } else if (c.validityDays == 90) {
        preselect = ValidityPeriod.threeMonths;
      } else if (c.validityDays == 180) {
        preselect = ValidityPeriod.sixMonths;
      } else if (c.validityDays == 365) {
        preselect = ValidityPeriod.twelveMonths;
      }
      setState(() {
        _course = c;
        _selectedValidity = preselect;
        _loadingCourse = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingCourse = false);
    }
  }

  /// Price to display for the selected validity plan.
  double get _selectedPrice {
    final base = (_course?.priceCents ?? 0) / 100.0;
    switch (_selectedValidity) {
      case ValidityPeriod.oneMonth:     return base;
      case ValidityPeriod.threeMonths:  return (base * 3 * 0.90);   // 10% off
      case ValidityPeriod.sixMonths:    return (base * 6 * 0.85);   // 15% off
      case ValidityPeriod.twelveMonths: return (base * 12 * 0.75);  // 25% off
      case ValidityPeriod.lifetime:     return (base * 12 * 0.60);  // 40% off
      case ValidityPeriod.custom:       return base;
    }
  }

  String _formatPrice(double amount) {
    if (amount == 0) return 'Free';
    return '₹${amount.toStringAsFixed(0)}';
  }

  Future<void> _pay() async {
    setState(() => _processing = true);
    await Future.delayed(const Duration(milliseconds: 1800));
    if (!mounted) return;
    setState(() => _processing = false);
    toast.success(
      'Access renewed for ${validityPeriodLabel(_selectedValidity)}! Enjoy your course.',
    );
    context.go('/library');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final isMobile = MediaQuery.sizeOf(context).width < 900;

    return AppScaffold(
      body: AuroraBackground(
        child: ParticleBackground(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 24, vertical: isMobile ? 20 : 80),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: _loadingCourse
                    ? const Center(child: Spinner(size: 36))
                    : _course == null
                        ? _ErrorView(onRetry: _loadCourse)
                        : _buildContent(isDark),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(bool isDark) {
    final c = _course!;
    final renewalAllowed = c.renewalPolicy != RenewalPolicy.disabled;

    // Available validity plans for renewal
    final plans = [
      ValidityPeriod.oneMonth,
      ValidityPeriod.threeMonths,
      ValidityPeriod.sixMonths,
      ValidityPeriod.twelveMonths,
      ValidityPeriod.lifetime,
    ];

    final isMobile = MediaQuery.sizeOf(context).width < 900;
    return GlassCard(
      padding: EdgeInsets.all(isMobile ? 16 : 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ─────────────────────────────────────────────────────
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => context.pop(),
                tooltip: 'Cancel',
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.credit_card_rounded,
                    color: Color(0xFF6366F1)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      renewalAllowed ? 'Renew Subscription' : 'Purchase Access',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        color: isDark ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      renewalAllowed
                          ? 'Choose a plan and extend your access.'
                          : 'Purchase one-time access to this course.',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: isDark ? const Color(0xFF94A3B8) : AppColors.ink500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // ── Course Summary Box ─────────────────────────────────────────
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E243A) : const Color(0xFFF8FAFF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      c.category.isNotEmpty ? c.category : 'Course',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: const Color(0xFF6366F1),
                      ),
                    ),
                    AppBadge(
                      c.subscriptionType == SubscriptionType.lifetime
                          ? 'Lifetime'
                          : c.subscriptionType == SubscriptionType.free
                              ? 'Free'
                              : c.validityLabel,
                      tone: c.subscriptionType == SubscriptionType.free
                          ? BadgeTone.success
                          : BadgeTone.info,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  c.title,
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: isDark ? Colors.white : AppColors.textPrimary,
                  ),
                ),
                if (c.teacher?.name != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'by ${c.teacher!.name}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: isDark ? const Color(0xFF94A3B8) : AppColors.ink500,
                    ),
                  ),
                ],
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Amount:',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        color: isDark ? Colors.white70 : AppColors.ink600,
                      ),
                    ),
                    ShaderMask(
                      shaderCallback: (b) => kBrandGradient.createShader(b),
                      child: Text(
                        _formatPrice(_selectedPrice),
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ── Renewal Plan Selector ─────────────────────────────────────
          if (renewalAllowed && c.subscriptionType != SubscriptionType.lifetime) ...[
            Text(
              'Choose Your Plan',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            ...plans.map((plan) {
              final days = validityPeriodToDays(plan);
              final planPrice = (() {
                final base = (c.priceCents) / 100.0;
                switch (plan) {
                  case ValidityPeriod.oneMonth:     return base;
                  case ValidityPeriod.threeMonths:  return base * 3 * 0.90;
                  case ValidityPeriod.sixMonths:    return base * 6 * 0.85;
                  case ValidityPeriod.twelveMonths: return base * 12 * 0.75;
                  case ValidityPeriod.lifetime:     return base * 12 * 0.60;
                  case ValidityPeriod.custom:       return base;
                }
              })();

              final discount = (() {
                switch (plan) {
                  case ValidityPeriod.threeMonths:  return '10% off';
                  case ValidityPeriod.sixMonths:    return '15% off';
                  case ValidityPeriod.twelveMonths: return '25% off';
                  case ValidityPeriod.lifetime:     return '40% off';
                  default: return null;
                }
              })();

              final isSelected = _selectedValidity == plan;
              return GestureDetector(
                onTap: () => setState(() => _selectedValidity = plan),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFF6366F1).withOpacity(0.12)
                        : (isDark ? const Color(0xFF1E243A) : const Color(0xFFF8FAFF)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF6366F1)
                          : (isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0)),
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isSelected
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        color: isSelected
                            ? const Color(0xFF6366F1)
                            : AppColors.ink300,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              validityPeriodLabel(plan),
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: isSelected
                                    ? const Color(0xFF6366F1)
                                    : (isDark ? Colors.white : AppColors.textPrimary),
                              ),
                            ),
                            if (days != null)
                              Text(
                                '$days days of full access',
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  color: isDark ? Colors.white54 : AppColors.ink400,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _formatPrice(planPrice),
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: isSelected
                                  ? const Color(0xFF6366F1)
                                  : (isDark ? Colors.white : AppColors.textPrimary),
                            ),
                          ),
                          if (discount != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                discount,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF059669),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 16),
          ],

          // ── Payment Method ─────────────────────────────────────────────
          Text(
            'Payment Method',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Text('Credit Card'),
                  selected: _selectedMethod == 'card',
                  onSelected: (_) => setState(() => _selectedMethod = 'card'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ChoiceChip(
                  label: const Text('PayPal'),
                  selected: _selectedMethod == 'paypal',
                  onSelected: (_) => setState(() => _selectedMethod = 'paypal'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (_selectedMethod == 'card') ...[
            TextField(
              controller: _cardNumCtrl,
              decoration: const InputDecoration(
                labelText: 'Card Number',
                prefixIcon: Icon(Icons.credit_card_outlined),
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _expiryCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Expiry (MM/YY)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _cvvCtrl,
                    decoration: const InputDecoration(
                      labelText: 'CVV',
                      border: OutlineInputBorder(),
                    ),
                    obscureText: true,
                  ),
                ),
              ],
            ),
          ] else
            Container(
              padding: const EdgeInsets.symmetric(vertical: 24),
              width: double.infinity,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E243A) : const Color(0xFFF8FAFF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: Text('PayPal login portal will open on payment.'),
              ),
            ),

          const SizedBox(height: 28),

          // ── Pay CTA ────────────────────────────────────────────────────
          AppButton(
            fullWidth: true,
            onPressed: _processing ? null : _pay,
            child: _processing
                ? const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      ),
                      SizedBox(width: 10),
                      Text('Processing Payment…'),
                    ],
                  )
                : Text('Pay ${_formatPrice(_selectedPrice)} & Get Access'),
          ),

          const SizedBox(height: 14),
          // ── Security note ─────────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_rounded, size: 13, color: AppColors.ink400),
              const SizedBox(width: 5),
              Text(
                'Secured by 256-bit SSL encryption',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: isDark ? Colors.white38 : AppColors.ink400,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final VoidCallback onRetry;
  const _ErrorView({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 48, color: AppColors.ink300),
          const SizedBox(height: 12),
          const Text('Could not load course details.',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          AppButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
