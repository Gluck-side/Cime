import 'package:flutter/material.dart';

/// A local, non-networked presentation of the planned CIME assistant, VIGIE.
class DemoVigiePage extends StatelessWidget {
  const DemoVigiePage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('VIGIE · assistant de CIME')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            color: theme.colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.auto_awesome,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'VIGIE',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Décrivez une opération avec vos mots. VIGIE vous aide à en préparer les informations avant que vous les vérifiiez.',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Exemple de saisie',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          const Text('« J’ai vendu 5 sacs de riz à 25 000 francs l’unité. »'),
          const SizedBox(height: 14),
          const _ProposalField(label: 'Type d’opération', value: 'Vente'),
          const _ProposalField(label: 'Produit', value: 'Riz local'),
          const _ProposalField(label: 'Quantité', value: '5 sacs'),
          const _ProposalField(label: 'Prix unitaire', value: '25 000 F CFA'),
          const _ProposalField(
            label: 'Montant total proposé',
            value: '125 000 F CFA',
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: null,
            icon: const Icon(Icons.lock_outline),
            label: const Text(
              'Enregistrement désactivé dans cette présentation',
            ),
          ),
          const SizedBox(height: 22),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Aujourd’hui et ensuite',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Le traitement actuellement livré repose sur des règles de lecture et de validation. La future évolution de VIGIE pourra intégrer un moteur d’intelligence artificielle interchangeable, avec confirmation obligatoire avant toute opération.',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Cette page est un exemple préparé pour la présentation. Elle ne transcrit pas la voix, ne contacte aucun service et n’enregistre aucune donnée.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProposalField extends StatelessWidget {
  const _ProposalField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        dense: true,
        title: Text(label),
        trailing: Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
