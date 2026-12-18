import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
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
      appBar: AppBar(
        toolbarHeight: 68,
        title: Text(
          t.navPets,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
      ),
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
              AppCard(
                onTap: () => context.push('/pet/${g.key}'),
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    PetAvatar(g.name, seed: g.key, radius: 26),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            g.name,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            [
                              f.species(g.species),
                              if (f.age(g.members.first.birthDate) != null)
                                f.age(g.members.first.birthDate)!,
                            ].join(' · '),
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              for (final m in g.members)
                                m.isHome
                                    ? Tag(
                                        t.atHome,
                                        color: AppColors.sageDark,
                                        bg: AppColors.sageTint,
                                      )
                                    : Tag(m.clinicName ?? ''),
                              if (g.members.any((m) => m.isDeceased))
                                Tag(t.deceased, color: AppColors.muted),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.muted,
                    ),
                  ],
                ),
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
      margin: const EdgeInsets.fromLTRB(20, 6, 20, 6),
      color: AppColors.card,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.merge_type_rounded, color: AppColors.sage),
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
