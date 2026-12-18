import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';

/// The pet's first letter on its own pastel (photos come later, with media storage).
class PetAvatar extends StatelessWidget {
  const PetAvatar(
    this.name, {
    super.key,
    this.seed,
    this.radius = 22,
    this.ring = false,
  });
  final String name;

  /// What picks the colour; defaults to the name.
  final String? seed;
  final double radius;

  /// White disc, for avatars that sit on their own pastel (a pet's header).
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = AppColors.pastelFor(seed ?? name);
    final letter = name.trim().isEmpty ? '?' : name.trim().characters.first;
    return Container(
      width: radius * 2,
      height: radius * 2,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ring ? Colors.white : bg,
        shape: BoxShape.circle,
        border: ring ? Border.all(color: bg, width: 3) : null,
      ),
      child: Text(
        letter,
        style: TextStyle(
          color: fg,
          fontSize: radius * 0.85,
          fontWeight: FontWeight.w600,
          height: 1.1,
        ),
      ),
    );
  }
}
