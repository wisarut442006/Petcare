import 'package:material_ui/material_ui.dart';

/// The app icon, for the sign-in and start-up screens. Decorative: the app
/// name is written next to it.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 96});
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * 0.22),
    child: Image.asset(
      'assets/images/app_logo.webp',
      width: size,
      height: size,
      excludeFromSemantics: true,
    ),
  );
}
