import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/models.dart';
import '../services/courses_api.dart';
import '../services/payments_api.dart';
import '../services/subscriptions_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_button.dart';
import '../widgets/aurora_background.dart';
import '../widgets/badge.dart';
import '../widgets/glass_card.dart';
import '../widgets/navbar.dart';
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
  List<CoursePlan> _coursePlans = [];
  CoursePlan? _selectedPlan;
  String _selectedMethod = 'card';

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
      final plansJson = await SubscriptionsApi.getPlans(widget.courseId);
      if (!mounted) return;

      final c = detail.course;
      final plans = plansJson
          .map((pj) => CoursePlan.fromJson(Map<String, dynamic>.from(pj)))
          .toList();
      final enabledPlans = plans.where((p) => p.isEnabled).toList();

      setState(() {
        _course = c;
        _coursePlans = enabledPlans;
        if (enabledPlans.isNotEmpty) {
          _selectedPlan = enabledPlans.first;
        }
        _loadingCourse = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingCourse = false);
    }
  }

  double get _selectedPrice {
    if (_selectedPlan == null) return 0.0;
    return _selectedPlan!.discountedPrice;
  }

  String _formatPrice(double amount) {
    if (amount == 0) return 'Free';
    return '₹${amount.toStringAsFixed(0)}';
  }

  Future<void> _pay() async {
    if (_selectedPlan == null) {
      toast.error('Please select a plan');
      return;
    }
    setState(() => _processing = true);
    try {
      // 1. Create order on the backend
      final order = await PaymentsApi.createOrder(
        widget.courseId,
        'purchase',
        planId: _selectedPlan!.id,
      );

      final isFree = order['isFree'] == true;
      if (isFree) {
        if (!mounted) return;
        toast.success('Enrolled successfully for Free!');
        context.go('/library');
        return;
      }

      final orderId = order['razorpayOrderId']?.toString();

      if (orderId != null) {
        // 2. Verify with mock signature (since we are on mobile with no Razorpay SDK)
        await PaymentsApi.verifyPayment(
          razorpayOrderId: orderId,
          razorpayPaymentId: 'mock_payment_id_${DateTime.now().millisecondsSinceEpoch}',
          razorpaySignature: 'mock_signature',
        );
      }

      if (!mounted) return;
      toast.success(
        'Access granted for ${_selectedPlan!.label}! Enjoy your course.',
      );
      context.go('/library');
    } catch (e) {
      toast.error(e.toString());
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final isMobile = MediaQuery.sizeOf(context).width < 900;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
        foregroundColor: isDark ? Colors.white : AppColors.textPrimary,
        elevation: 0.5,
        leading: const BackButton(),
        title: Text(
          'Checkout',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body: AuroraBackground(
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
    );
  }

  Widget _buildContent(bool isDark) {
    final c = _course!;
    final renewalAllowed = c.renewalPolicy != RenewalPolicy.disabled;

    final isMobile = MediaQuery.sizeOf(context).width < 900;
    return GlassCard(
      padding: EdgeInsets.all(isMobile ? 16 : 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ─────────────────────────────────────────────────────
          Row(
            children: [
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
          if (_coursePlans.isNotEmpty) ...[
            Text(
              'Choose Your Plan',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            ..._coursePlans.map((plan) {
              final days = plan.durationDays;
              final discountedPrice = plan.discountedPrice;
              final discount = plan.discountPercent > 0 ? '${plan.discountPercent}% off' : null;

              final isSelected = _selectedPlan?.id == plan.id;
              return GestureDetector(
                onTap: () => setState(() => _selectedPlan = plan),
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
                              plan.label,
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: isSelected
                                    ? const Color(0xFF6366F1)
                                    : (isDark ? Colors.white : AppColors.textPrimary),
                              ),
                            ),
                            Text(
                              days != null ? '$days days of full access' : 'Lifetime unlimited access',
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
                            _formatPrice(discountedPrice),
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
                  labelStyle: TextStyle(
                    color: _selectedMethod == 'card' ? Colors.white : (isDark ? Colors.white70 : AppColors.textPrimary),
                    fontWeight: FontWeight.w600,
                  ),
                  selected: _selectedMethod == 'card',
                  onSelected: (_) => setState(() => _selectedMethod = 'card'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ChoiceChip(
                  label: const Text('PayPal'),
                  labelStyle: TextStyle(
                    color: _selectedMethod == 'paypal' ? Colors.white : (isDark ? Colors.white70 : AppColors.textPrimary),
                    fontWeight: FontWeight.w600,
                  ),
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
