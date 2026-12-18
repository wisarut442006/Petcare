import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';

class PetAvatar extends StatelessWidget {
  const PetAvatar(this.species, {super.key, this.radius = 22});
  final String? species;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      child: Text(speciesEmoji(species), style: TextStyle(fontSize: radius)),
    );
  }
}
