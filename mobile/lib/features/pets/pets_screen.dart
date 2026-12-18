import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/widgets.dart';
import 'pet_avatar.dart';

class PetsScreen extends ConsumerWidget {
  const PetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final t = f.t;
    final pets = ref.watch(ownerPetsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(t.navPets)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/pet/new'),
        icon: const Icon(Icons.add),
        label: Text(t.addPet),
      ),
      body: AsyncView(
        value: pets,
        onRetry: () => ref.invalidate(ownerPetsProvider),
        data: (p) => RefreshList(
          provider: ownerPetsProvider,
          children: [
            for (final s in p.suggestions)
              SuggestionCard(suggestion: s, pets: p),
            if (p.groups.isEmpty)
              EmptyView(icon: Icons.pets, text: t.petsEmpty),
            for (final g in p.groups)
              ListTile(
                onTap: () => context.push('/pet/${g.key}'),
                leading: PetAvatar(g.species),
                title: Text(g.name),
                subtitle: Text(
                  [
                    f.species(g.species),
                    ...g.members.map(
                      (m) => m.isHome ? t.atHome : m.clinicName ?? '',
                    ),
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: g.members.any((m) => m.isDeceased)
                    ? Tag(
                        t.deceased,
                        color: Theme.of(context).colorScheme.outline,
                      )
                    : const Icon(Icons.chevron_right),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Same animal?" card: the owner confirms (records shown together) or dismisses.
class SuggestionCard extends ConsumerWidget {
  const SuggestionCard({
    super.key,
    required this.suggestion,
    required this.pets,
  });
  final LinkSuggestion suggestion;
  final OwnerPets pets;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Fmt(context).t;
    String label(String key) {
      final r = pets.ref(key);
      if (r == null) return key;
      return '${r.name} (${r.isHome ? t.atHome : r.clinicName})';
    }

    void changed() {
      ref.invalidate(ownerPetsProvider);
      ref.invalidate(petOverviewProvider);
    }

    final api = ref.read(portalApiProvider);
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.merge_type),
                const SizedBox(width: 8),
                Text(
                  t.suggestionTitle,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(t.suggestionBody(label(suggestion.a), label(suggestion.b))),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () async {
                    if (await runAction(
                      context,
                      () => api.dismissSuggestion(suggestion.a, suggestion.b),
                    )) {
                      changed();
                    }
                  },
                  child: Text(t.suggestionNo),
                ),
                FilledButton(
                  onPressed: () async {
                    final ok = await runAction(
                      context,
                      () => api.linkPets([
                        suggestion.a,
                        suggestion.b,
                      ], fromSuggestion: true),
                      done: t.linkedDone,
                    );
                    if (ok) changed();
                  },
                  child: Text(t.suggestionYes),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
