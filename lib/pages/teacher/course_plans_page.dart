import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/models.dart';
import '../../services/subscriptions_api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/aurora_background.dart';
import '../../widgets/spinner.dart';
import '../../widgets/toast.dart';

class CoursePlansPage extends StatefulWidget {
  final String courseId;
  const CoursePlansPage({super.key, required this.courseId});

  @override
  State<CoursePlansPage> createState() => _CoursePlansPageState();
}

class _CoursePlansPageState extends State<CoursePlansPage> {
  bool _loading = true;
  bool _saving = false;
  List<CoursePlan> _plans = [];

  // Controllers to manage state easily
  final Map<String, TextEditingController> _priceCtrls = {};
  final Map<String, TextEditingController> _discountCtrls = {};
  final Map<String, bool> _enabledState = {};

  @override
  void initState() {
    super.initState();
    _loadPlans();
  }

  @override
  void dispose() {
    for (final ctrl in _priceCtrls.values) {
      ctrl.dispose();
    }
    for (final ctrl in _discountCtrls.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _loadPlans() async {
    setState(() => _loading = true);
    try {
      final list = await SubscriptionsApi.getPlans(widget.courseId);
      final parsed = list
          .map((j) => CoursePlan.fromJson(Map<String, dynamic>.from(j)))
          .toList();

      for (final plan in parsed) {
        _priceCtrls[plan.durationKey] =
            TextEditingController(text: plan.price.toStringAsFixed(0));
        _discountCtrls[plan.durationKey] =
            TextEditingController(text: plan.discountPercent.toString());
        _enabledState[plan.durationKey] = plan.isEnabled;
      }

      setState(() {
        _plans = parsed;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      toast.error('Failed to load plans: $e');
    }
  }

  Future<void> _save() async {
    // 1. Validation
    final hasEnabled = _enabledState.values.any((e) => e);
    if (!hasEnabled) {
      toast.error('At least one plan tier must be enabled');
      return;
    }

    final List<Map<String, dynamic>> payload = [];
    for (final plan in _plans) {
      final key = plan.durationKey;
      final isEnabled = _enabledState[key] ?? false;

      final priceStr = _priceCtrls[key]?.text.trim() ?? '0';
      final priceVal = double.tryParse(priceStr);
      if (priceVal == null || priceVal < 0) {
        toast.error('Invalid price for ${plan.label}');
        return;
      }

      final discountStr = _discountCtrls[key]?.text.trim() ?? '0';
      final discountVal = int.tryParse(discountStr);
      if (discountVal == null || discountVal < 0 || discountVal > 100) {
        toast.error('Discount percent for ${plan.label} must be between 0 and 100');
        return;
      }

      payload.add({
        'durationKey': key,
        'pricePaise': (priceVal * 100).round(),
        'discountPercent': discountVal,
        'isEnabled': isEnabled,
      });
    }

    setState(() => _saving = true);
    try {
      await SubscriptionsApi.updatePlans(widget.courseId, payload);
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      setState(() => _saving = false);
      toast.error('Failed to save plans: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
        elevation: 0.5,
        title: Text(
          'Plans & Pricing',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: AuroraBackground(
        child: _loading
            ? const Center(child: Spinner(size: 32))
            : SafeArea(
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                        children: [
                          Text(
                            'Configure duration tiers, prices, and discounts. Enabled plans will be visible to students during checkout.',
                            style: GoogleFonts.inter(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ..._plans.map((p) => _buildPlanRow(p, isDark)),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: kBrandGradient,
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                        ),
                        child: ElevatedButton(
                          onPressed: _saving ? null : _save,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadius.lg),
                            ),
                          ),
                          child: _saving
                              ? const Spinner(size: 20, color: Colors.white)
                              : Text(
                                  'Save Plans',
                                  style: GoogleFonts.inter(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildPlanRow(CoursePlan plan, bool isDark) {
    final key = plan.durationKey;
    final isEnabled = _enabledState[key] ?? false;

    return StatefulBuilder(
      builder: (context, setStateRow) {
        double calcDiscounted() {
          final priceVal = double.tryParse(_priceCtrls[key]?.text ?? '0') ?? 0;
          final discountVal = int.tryParse(_discountCtrls[key]?.text ?? '0') ?? 0;
          return priceVal * (1 - discountVal / 100.0);
        }

        return Opacity(
          opacity: isEnabled ? 1.0 : 0.55,
          child: Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceOf(context) : Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                color: isEnabled
                    ? AppColors.primary
                    : AppColors.borderOf(context),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          plan.durationKey == 'lifetime'
                              ? Icons.all_inclusive_rounded
                              : Icons.calendar_today_rounded,
                          color: isEnabled ? AppColors.primary : AppColors.secondaryTextOf(context),
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          plan.label,
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: isEnabled
                                ? AppColors.primary
                                : (isDark ? Colors.white70 : AppColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                    Switch.adaptive(
                      value: isEnabled,
                      activeColor: AppColors.primary,
                      onChanged: (val) {
                        setState(() {
                          _enabledState[key] = val;
                        });
                        setStateRow(() {});
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _priceCtrls[key],
                        enabled: isEnabled,
                        decoration: InputDecoration(
                          labelText: 'Price (INR)',
                          prefixText: '₹',
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setStateRow(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _discountCtrls[key],
                        enabled: isEnabled,
                        decoration: InputDecoration(
                          labelText: 'Discount %',
                          suffixText: '%',
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setStateRow(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Effective price:',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        color: AppColors.secondaryTextOf(context),
                      ),
                    ),
                    Text(
                      '₹${calcDiscounted().toStringAsFixed(0)}',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: isEnabled ? const Color(0xFF10B981) : Colors.grey,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
