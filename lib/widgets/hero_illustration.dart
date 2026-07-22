import 'package:flutter/material.dart';
import 'app_logo.dart';

class HeroIllustration extends StatelessWidget {
  const HeroIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: AppLogo(size: 72),
    );
  }
}
