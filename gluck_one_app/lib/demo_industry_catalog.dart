import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'l10n/generated/app_localizations.dart';
import 'launch_scope.dart';

/// Read-only showcase catalog for the local prototype. These sheets mirror the
/// backend catalog; demo visitors can inspect them without connecting to a
/// server or writing business data.
class DemoIndustrySheet {
  const DemoIndustrySheet({
    required this.domain,
    required this.title,
    required this.description,
    required this.fields,
    this.minimumPlan = DemoIndustryPlan.basic,
  });

  final String domain;
  final String title;
  final String description;
  final List<String> fields;
  final DemoIndustryPlan minimumPlan;

  String get id => '$domain::$title';
}

enum DemoIndustryPlan { basic, standard, complete }

extension DemoIndustryPlanLabel on DemoIndustryPlan {
  String get label => switch (this) {
    DemoIndustryPlan.basic => 'Basique',
    DemoIndustryPlan.standard => 'Standard',
    DemoIndustryPlan.complete => 'Complet',
  };

  int get rank => switch (this) {
    DemoIndustryPlan.basic => 0,
    DemoIndustryPlan.standard => 1,
    DemoIndustryPlan.complete => 2,
  };
}

const demoIndustrySheets = <DemoIndustrySheet>[
  DemoIndustrySheet(
    domain: 'Famille',
    title: 'Budget familial',
    description: 'Prévoir et suivre les dépenses du foyer.',
    fields: ['Période', 'Catégorie', 'Montant prévu', 'Devise', 'Note'],
  ),
  DemoIndustrySheet(
    domain: 'Famille',
    title: 'Tâche familiale',
    description: 'Organiser une tâche et son échéance.',
    fields: ['Catégorie', 'Échéance', 'Membre responsable', 'État', 'Note'],
  ),
  DemoIndustrySheet(
    domain: 'Entreprise',
    title: 'Contact commercial',
    description: 'Garder les coordonnées d’un client ou partenaire.',
    fields: [
      'Type de contact',
      'Nom',
      'Entreprise',
      'Téléphone',
      'E-mail',
      'Note',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Entreprise',
    title: 'Devis',
    description: 'Préparer une proposition chiffrée pour un client.',
    fields: [
      'Client',
      'Date limite',
      'Articles',
      'Quantités',
      'Prix',
      'Remarques',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Association / tontine',
    title: 'Participant',
    description: 'Tenir la liste des membres et leur statut.',
    fields: ['Nom', 'Téléphone', 'Date d’adhésion', 'Statut', 'Note'],
  ),
  DemoIndustrySheet(
    domain: 'Association / tontine',
    title: 'Cotisation ou revenu du groupe',
    description: 'Noter une contribution et sa source.',
    fields: ['Participant', 'Source', 'Montant', 'Date', 'Période', 'Note'],
  ),
  DemoIndustrySheet(
    domain: 'Association / tontine',
    title: 'Cycle de tontine',
    description: 'Choisir un ordre fixe ou un bénéficiaire à chaque période.',
    fields: [
      'Code du cycle',
      'Mode de passage',
      'Montant',
      'Fréquence',
      'Membres',
      'Dates',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Association / tontine',
    title: 'Période et bénéficiaire',
    description: 'Suivre le tour prévu et le versement déclaré.',
    fields: [
      'Cycle',
      'Numéro de période',
      'Bénéficiaire',
      'Montant',
      'Date',
      'Statut',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Association / tontine',
    title: 'Règle de partage du bénéfice',
    description:
        'Définir un partage égal, selon les contributions ou par pourcentages.',
    fields: [
      'Nom de la règle',
      'Méthode',
      'Réserve',
      'Parts personnalisées',
      'Note',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Association / tontine',
    title: 'Bénéfice à répartir',
    description: 'Répartir un bénéfice déclaré selon la règle choisie.',
    fields: [
      'Règle',
      'Montant déclaré',
      'Date',
      'Participants',
      'Parts calculées',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Agriculture',
    title: 'Parcelle',
    description: 'Repérer une parcelle et ses caractéristiques.',
    fields: ['Nom', 'Surface', 'Unité', 'Localisation', 'Note'],
  ),
  DemoIndustrySheet(
    domain: 'Agriculture',
    title: 'Cycle de culture',
    description: 'Suivre une culture de la préparation à la récolte.',
    fields: [
      'Parcelle',
      'Culture',
      'Variété',
      'Dates',
      'Surface cultivée',
      'Statut',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Agriculture',
    title: 'Activité agricole',
    description: 'Consigner un travail réalisé sur une culture.',
    fields: [
      'Culture concernée',
      'Type de travail',
      'Date',
      'Quantité',
      'Coût',
      'Note',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Agriculture',
    title: 'Récolte',
    description: 'Noter la quantité récoltée et son unité.',
    fields: ['Culture', 'Date', 'Quantité', 'Unité', 'Qualité', 'Note'],
  ),
  DemoIndustrySheet(
    domain: 'Élevage',
    title: 'Animal',
    description: 'Créer une fiche d’identification et de suivi.',
    fields: [
      'Identifiant',
      'Espèce',
      'Nom',
      'Sexe',
      'Date de naissance',
      'Usage',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Élevage',
    title: 'Lot d’élevage',
    description: 'Suivre un groupe d’animaux.',
    fields: ['Nom du lot', 'Espèce', 'Effectif', 'Date de début', 'Statut'],
  ),
  DemoIndustrySheet(
    domain: 'Élevage',
    title: 'Lot de volailles',
    description: 'Suivre l’effectif et les étapes d’un lot de volailles.',
    fields: [
      'Nom du lot',
      'Type de volaille',
      'Effectif initial',
      'Date',
      'Pertes',
      'Note',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Élevage',
    title: 'Lot d’éclosion',
    description: 'Noter les œufs incubés et les éclosions observées.',
    fields: [
      'Identifiant du lot',
      'Date de mise',
      'Œufs incubés',
      'Œufs fertiles',
      'Éclosions',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Élevage',
    title: 'Observation de santé',
    description: 'Consigner un signe observé et le suivi effectué.',
    fields: [
      'Animal ou lot',
      'Date',
      'Signes observés',
      'Niveau de gravité',
      'Action',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Élevage',
    title: 'Contrôle de bien-être',
    description: 'Consigner l’eau, l’alimentation, l’abri et l’espace.',
    fields: [
      'Animal ou lot',
      'Date',
      'Eau',
      'Alimentation',
      'Abri',
      'Espace',
      'Suivi',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Élevage',
    title: 'Événement de reproduction',
    description: 'Suivre un événement de reproduction et son résultat.',
    fields: [
      'Animal parent',
      'Date',
      'Méthode',
      'Résultat',
      'Naissances prévues',
      'Note',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Élevage',
    title: 'Suivi de l’alimentation',
    description: 'Noter les aliments distribués et les quantités.',
    fields: ['Animal ou lot', 'Date', 'Aliment', 'Quantité', 'Unité', 'Note'],
  ),
  DemoIndustrySheet(
    domain: 'Élevage',
    title: 'Production animale',
    description: 'Suivre une production, par exemple le lait ou les œufs.',
    fields: [
      'Animal ou lot',
      'Type de production',
      'Date',
      'Quantité',
      'Unité',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Livraison',
    title: 'Course de livraison',
    description:
        'Noter un colis, les adresses, les frais et l’état de la course.',
    fields: [
      'Client',
      'Téléphone',
      'Adresse de départ',
      'Adresse de livraison',
      'Frais',
      'Livreur',
      'Statut',
    ],
  ),
  DemoIndustrySheet(
    domain: 'Restauration',
    title: 'Article du menu',
    description: 'Présenter un plat, son prix et sa disponibilité.',
    fields: ['Nom', 'Catégorie', 'Prix', 'Allergènes', 'Disponible', 'Note'],
    minimumPlan: DemoIndustryPlan.standard,
  ),
  DemoIndustrySheet(
    domain: 'Restauration',
    title: 'Recette',
    description: 'Décrire les ingrédients et le rendement d’une recette.',
    fields: [
      'Ingrédients',
      'Quantités',
      'Rendement',
      'Unité',
      'Allergènes',
      'Préparation',
    ],
    minimumPlan: DemoIndustryPlan.standard,
  ),
  DemoIndustrySheet(
    domain: 'Restauration',
    title: 'Commande de service',
    description: 'Suivre une commande sur place, à emporter ou à livrer.',
    fields: [
      'Type de commande',
      'Table',
      'Articles',
      'Statut',
      'Vente associée',
      'Note',
    ],
    minimumPlan: DemoIndustryPlan.standard,
  ),
  DemoIndustrySheet(
    domain: 'Restauration',
    title: 'Contrôle d’hygiène consigné',
    description: 'Noter un contrôle et les éventuelles mesures correctives.',
    fields: [
      'Date',
      'Zone contrôlée',
      'Température',
      'Nettoyage',
      'Mesure corrective',
    ],
    minimumPlan: DemoIndustryPlan.standard,
  ),
  DemoIndustrySheet(
    domain: 'Hôtellerie',
    title: 'Chambre ou unité',
    description: 'Tenir les informations utiles sur une chambre ou une unité.',
    fields: [
      'Code',
      'Type',
      'Capacité',
      'Tarif par nuit',
      'Disponibilité',
      'Note',
    ],
    minimumPlan: DemoIndustryPlan.standard,
  ),
  DemoIndustrySheet(
    domain: 'Hôtellerie',
    title: 'Réservation',
    description: 'Enregistrer les dates prévues et les coordonnées du client.',
    fields: [
      'Chambre',
      'Nom du client',
      'Contact',
      'Arrivée',
      'Départ',
      'Statut',
    ],
    minimumPlan: DemoIndustryPlan.standard,
  ),
  DemoIndustrySheet(
    domain: 'Hôtellerie',
    title: 'Intervention de maintenance',
    description: 'Suivre une réparation ou une intervention prévue.',
    fields: [
      'Chambre',
      'Type de travail',
      'Priorité',
      'Dates',
      'Coût',
      'Statut',
    ],
    minimumPlan: DemoIndustryPlan.standard,
  ),
  DemoIndustrySheet(
    domain: 'Import-export',
    title: 'Expédition',
    description: 'Suivre une expédition, ses étapes et ses références.',
    fields: [
      'Référence',
      'Origine',
      'Destination',
      'Dates prévues',
      'Devise',
      'Statut',
    ],
    minimumPlan: DemoIndustryPlan.standard,
  ),
  DemoIndustrySheet(
    domain: 'Import-export',
    title: 'Coût d’expédition',
    description: 'Consigner un coût et son estimation en francs CFA.',
    fields: [
      'Expédition',
      'Type de coût',
      'Montant',
      'Devise',
      'Taux saisi',
      'Estimation CFA',
    ],
    minimumPlan: DemoIndustryPlan.standard,
  ),
  DemoIndustrySheet(
    domain: 'Import-export',
    title: 'Référence de document commercial',
    description: 'Garder la référence d’un document lié à l’expédition.',
    fields: ['Expédition', 'Type de document', 'Référence', 'Date', 'Remarque'],
    minimumPlan: DemoIndustryPlan.standard,
  ),
];

/// Keep the showcase aligned with the first commercial release scope while
/// retaining the full catalog in source for later sector releases.
List<DemoIndustrySheet> get visibleDemoIndustrySheets => commercialLaunchEdition
    ? demoIndustrySheets
          .where((sheet) => commercialIndustryDomains.contains(sheet.domain))
          .toList(growable: false)
    : demoIndustrySheets;

/// Local-only access rules for the presentation prototype. The real product
/// uses the backend subscription feature catalog; this controller never calls
/// the API and exists only to demonstrate Super Admin configuration.
class DemoIndustryAccess extends ChangeNotifier {
  DemoIndustryAccess._()
    : _access = {
        for (final sheet in demoIndustrySheets)
          sheet.id: {
            for (final plan in DemoIndustryPlan.values)
              if (plan.rank >= sheet.minimumPlan.rank) plan,
          },
      };

  static final DemoIndustryAccess instance = DemoIndustryAccess._();

  Map<String, Set<DemoIndustryPlan>> _access;
  DemoIndustryPlan selectedPlan = DemoIndustryPlan.basic;

  void selectPlan(DemoIndustryPlan plan) {
    selectedPlan = plan;
    notifyListeners();
  }

  bool isAvailable(DemoIndustrySheet sheet, DemoIndustryPlan plan) =>
      _access[sheet.id]?.contains(plan) ?? false;

  void setAvailable(
    DemoIndustrySheet sheet,
    DemoIndustryPlan plan,
    bool available,
  ) {
    final next = Map<String, Set<DemoIndustryPlan>>.from(_access);
    final levels = Set<DemoIndustryPlan>.from(next[sheet.id] ?? const {});
    if (available) {
      levels.add(plan);
    } else {
      levels.remove(plan);
    }
    next[sheet.id] = levels;
    _access = next;
    notifyListeners();
  }

  void reset() {
    selectedPlan = DemoIndustryPlan.basic;
    _access = {
      for (final sheet in demoIndustrySheets)
        sheet.id: {
          for (final plan in DemoIndustryPlan.values)
            if (plan.rank >= sheet.minimumPlan.rank) plan,
        },
    };
    notifyListeners();
  }
}

class DemoPlanOffer {
  const DemoPlanOffer({
    required this.tier,
    required this.monthlyPrice,
    required this.maxProducts,
    required this.maxOperations,
    required this.maxCredits,
    required this.maxMembers,
    required this.highlights,
  });

  final DemoIndustryPlan tier;
  final int monthlyPrice;
  final int maxProducts;
  final int maxOperations;
  final int maxCredits;
  final int maxMembers;
  final List<String> highlights;
}

String _localizedDemoPlanLabel(AppLocalizations? l10n, DemoIndustryPlan plan) =>
    switch (plan) {
      DemoIndustryPlan.basic => l10n?.planBasic ?? plan.label,
      DemoIndustryPlan.standard => l10n?.planStandard ?? plan.label,
      DemoIndustryPlan.complete => l10n?.planComplete ?? plan.label,
    };

String _demoLocalizedText(
  String locale,
  String fr,
  String en,
  String de,
  String it,
  String es,
  String pt,
) => switch (locale) {
  'en' => en,
  'de' => de,
  'it' => it,
  'es' => es,
  'pt' => pt,
  _ => fr,
};

/// Presentation values mirror the local backend defaults. The real Admin
/// catalog remains the source of truth after connection; nothing is purchased
/// or persisted from this offline presentation page.
const demoPlanOffers = <DemoPlanOffer>[
  DemoPlanOffer(
    tier: DemoIndustryPlan.basic,
    monthlyPrice: 3000,
    maxProducts: 25,
    maxOperations: 150,
    maxCredits: 15,
    maxMembers: 2,
    highlights: [
      'Fiches Famille, Entreprise, Agriculture et Élevage',
      'Association / tontine et livraison',
      'Rapports de base et gestion hors connexion',
    ],
  ),
  DemoPlanOffer(
    tier: DemoIndustryPlan.standard,
    monthlyPrice: 7500,
    maxProducts: 60,
    maxOperations: 500,
    maxCredits: 25,
    maxMembers: 5,
    highlights: [
      'Tout le catalogue Basique',
      'Restauration, Hôtellerie et Import-export',
      'Analyses, exports et rapports détaillés',
    ],
  ),
  DemoPlanOffer(
    tier: DemoIndustryPlan.complete,
    monthlyPrice: 15000,
    maxProducts: 150,
    maxOperations: 1500,
    maxCredits: 50,
    maxMembers: 10,
    highlights: [
      'Tous les métiers disponibles dans Standard',
      'Prévisions et outils avancés activables',
      'Aucun métier exclusif Complet n’est déclaré par défaut',
    ],
  ),
];

class DemoSubscriptionCatalogPage extends StatefulWidget {
  const DemoSubscriptionCatalogPage({super.key});

  @override
  State<DemoSubscriptionCatalogPage> createState() =>
      _DemoSubscriptionCatalogPageState();
}

class _DemoSubscriptionCatalogPageState
    extends State<DemoSubscriptionCatalogPage> {
  bool _annual = false;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: DemoIndustryAccess.instance,
    builder: (context, _) {
      final access = DemoIndustryAccess.instance;
      final theme = Theme.of(context);
      final l10n = AppLocalizations.of(context);
      final locale = Localizations.localeOf(context).languageCode;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            l10n?.subscription ?? 'Abonnement',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            l10n?.demoSubscriptionNotice ??
                'La démo locale ne contacte pas le backend et ne crée aucun paiement.',
          ),
          const SizedBox(height: 8),
          Text('Formules CIME', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                label: Text(l10n?.monthlyOne ?? 'Mensuel · 1 mensualité'),
              ),
              ButtonSegment(
                value: true,
                label: Text(
                  l10n?.annualTenMonths ??
                      'Annuel · 10 mensualités (2 offertes)',
                ),
              ),
            ],
            selected: {_annual},
            onSelectionChanged: (selection) =>
                setState(() => _annual = selection.single),
          ),
          if (_annual)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                l10n?.annualDiscountInfo ??
                    'Paiement annuel : 10 mensualités pour 12 mois d’accès.',
              ),
            ),
          const SizedBox(height: 12),
          for (final offer in demoPlanOffers)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _localizedDemoPlanLabel(l10n, offer.tier),
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (access.selectedPlan == offer.tier)
                          const Chip(label: Text('Choisie pour la démo')),
                      ],
                    ),
                    Text(
                      '${NumberFormat.decimalPattern(locale).format(_annual ? offer.monthlyPrice * 10 : offer.monthlyPrice)} FCFA · ${_annual ? '12 ${l10n?.monthUnit ?? 'mois'}' : l10n?.monthUnit ?? 'mois'}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (final limit in [
                      '${offer.maxProducts} produits',
                      '${offer.maxOperations} opérations par mois',
                      '${offer.maxCredits} créances ouvertes',
                      '${offer.maxMembers} membres, propriétaire inclus',
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text('• $limit'),
                      ),
                    const Divider(height: 20),
                    for (final highlight in offer.highlights)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text('✓ $highlight'),
                      ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonal(
                        onPressed: () => access.selectPlan(offer.tier),
                        child: Text(
                          access.selectedPlan == offer.tier
                              ? _demoLocalizedText(
                                  locale,
                                  'Formule sélectionnée',
                                  'Plan selected',
                                  'Tarif ausgewählt',
                                  'Piano selezionato',
                                  'Plan seleccionado',
                                  'Plano selecionado',
                                )
                              : _demoLocalizedText(
                                  locale,
                                  'Choisir pour la démonstration',
                                  'Choose for demo',
                                  'Für die Demo auswählen',
                                  'Scegli per la demo',
                                  'Elegir para la demostración',
                                  'Escolher para demonstração',
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Text(
            l10n?.demoSubscriptionNotice ??
                'Tarifs et limites affichés à titre de démonstration; aucun paiement n’est déclenché ici.',
          ),
        ],
      );
    },
  );
}

class DemoIndustryCatalogPage extends StatefulWidget {
  const DemoIndustryCatalogPage({super.key});

  @override
  State<DemoIndustryCatalogPage> createState() =>
      _DemoIndustryCatalogPageState();
}

class _DemoIndustryCatalogPageState extends State<DemoIndustryCatalogPage> {
  String _query = '';
  String _filter = 'Tous';

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: DemoIndustryAccess.instance,
      builder: (context, _) {
        final theme = Theme.of(context);
        final query = _query.trim().toLowerCase();
        final selectedPlan = DemoIndustryAccess.instance.selectedPlan;
        final sheets = visibleDemoIndustrySheets
            .where((sheet) {
              final accessible = DemoIndustryAccess.instance.isAvailable(
                sheet,
                selectedPlan,
              );
              final matchesText =
                  query.isEmpty ||
                  '${sheet.domain} ${sheet.title} ${sheet.description}'
                      .toLowerCase()
                      .contains(query);
              final matchesAccess =
                  _filter == 'Tous' ||
                  (_filter == 'Ouverts' && accessible) ||
                  (_filter == 'Verrouillés' && !accessible);
              return matchesText && matchesAccess;
            })
            .toList(growable: false);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Fiches métier CIME'),
            actions: [
              IconButton(
                tooltip: 'Contrôler les accès par formule (démo)',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const DemoPlanControlPage(),
                  ),
                ),
                icon: const Icon(Icons.tune),
              ),
              IconButton(
                tooltip: 'Rechercher une fiche',
                onPressed: () => showSearch<void>(
                  context: context,
                  delegate: _IndustrySearchDelegate(onSelected: _showSheet),
                ),
                icon: const Icon(Icons.search),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              Card(
                color: theme.colorScheme.secondaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '34 fiches pour les activités du quotidien',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Par défaut, 24 fiches sont accessibles dès Basique et 10 à partir de Standard. Complet reprend les métiers de Standard avec ses propres plafonds; la grille actuelle ne déclare pas de métier réservé à Complet.',
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Prototype local : choisissez une formule puis ouvrez le réglage pour simuler les accès. Rien n’est enregistré ni envoyé.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Formule de démonstration',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final plan in DemoIndustryPlan.values)
                    ChoiceChip(
                      label: Text(plan.label),
                      selected: selectedPlan == plan,
                      onSelected: (_) =>
                          DemoIndustryAccess.instance.selectPlan(plan),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Rechercher un métier ou une fiche',
                  border: OutlineInputBorder(),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  for (final filter in const ['Tous', 'Ouverts', 'Verrouillés'])
                    ChoiceChip(
                      label: Text(filter),
                      selected: _filter == filter,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${sheets.length} fiche${sheets.length == 1 ? '' : 's'} · formule ${selectedPlan.label}',
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              if (sheets.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      'Aucune fiche ne correspond à cette recherche.',
                    ),
                  ),
                )
              else
                for (final sheet in sheets) _sheetCard(context, sheet),
            ],
          ),
        );
      },
    );
  }

  Widget _sheetCard(BuildContext context, DemoIndustrySheet sheet) {
    final theme = Theme.of(context);
    final access = DemoIndustryAccess.instance;
    final available = access.isAvailable(sheet, access.selectedPlan);
    final levels = DemoIndustryPlan.values
        .where((plan) => access.isAvailable(sheet, plan))
        .map((plan) => plan.label)
        .join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _showSheet(sheet),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: available
                    ? theme.colorScheme.primaryContainer
                    : theme.colorScheme.surfaceContainerHighest,
                child: Icon(
                  available ? _iconFor(sheet.domain) : Icons.lock_outline,
                  color: available
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sheet.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${sheet.domain} · ${available ? 'Ouvert' : 'Verrouillé'} · ${levels.isEmpty ? 'aucune formule' : levels}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: available
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(sheet.description, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }

  void _showSheet(DemoIndustrySheet sheet) {
    if (!mounted) return;
    final available = DemoIndustryAccess.instance.isAvailable(
      sheet,
      DemoIndustryAccess.instance.selectedPlan,
    );
    showDialog<void>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        final plans = DemoIndustryPlan.values
            .where(
              (plan) => DemoIndustryAccess.instance.isAvailable(sheet, plan),
            )
            .map((plan) => plan.label)
            .join(', ');
        return AlertDialog(
          title: Text(sheet.title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sheet.description),
                const SizedBox(height: 14),
                Text(
                  available
                      ? 'Ouverte avec la formule ${DemoIndustryAccess.instance.selectedPlan.label}'
                      : 'Verrouillée avec la formule ${DemoIndustryAccess.instance.selectedPlan.label}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: available
                        ? theme.colorScheme.primary
                        : theme.colorScheme.error,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Formules autorisées : ${plans.isEmpty ? 'aucune' : plans}',
                ),
                if (!available) ...[
                  const SizedBox(height: 8),
                  const Text('Aucun paiement n’est lancé dans ce prototype.'),
                ],
                const SizedBox(height: 14),
                Text(
                  'Informations prévues',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                for (final field in sheet.fields)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_outline, size: 18),
                        const SizedBox(width: 8),
                        Expanded(child: Text(field)),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'Aperçu uniquement : aucune fiche n’est créée ni transmise.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fermer'),
            ),
          ],
        );
      },
    );
  }

  IconData _iconFor(String domain) => switch (domain) {
    'Famille' => Icons.home_outlined,
    'Entreprise' => Icons.storefront_outlined,
    'Association / tontine' => Icons.groups_outlined,
    'Agriculture' => Icons.grass_outlined,
    'Élevage' => Icons.pets_outlined,
    'Livraison' => Icons.local_shipping_outlined,
    'Restauration' => Icons.restaurant_outlined,
    'Hôtellerie' => Icons.hotel_outlined,
    'Import-export' => Icons.inventory_2_outlined,
    _ => Icons.category_outlined,
  };
}

class DemoPlanControlPage extends StatelessWidget {
  const DemoPlanControlPage({super.key});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: DemoIndustryAccess.instance,
    builder: (context, _) {
      final theme = Theme.of(context);
      final domains = visibleDemoIndustrySheets
          .map((sheet) => sheet.domain)
          .toSet();
      return Scaffold(
        appBar: AppBar(
          title: const Text('Contrôle des formules · Démo'),
          actions: [
            TextButton.icon(
              onPressed: DemoIndustryAccess.instance.reset,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Réinitialiser'),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Card(
              color: theme.colorScheme.tertiaryContainer,
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Salle de contrôle de démonstration'),
                    SizedBox(height: 6),
                    Text(
                      'Ouvrez ou verrouillez chaque fiche pour Basique, Standard ou Complet. Le catalogue se met à jour immédiatement. Ces réglages restent temporaires dans cette démonstration et ne changent aucun abonnement réel.',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            for (final domain in domains)
              ExpansionTile(
                title: Text(domain),
                subtitle: Text(
                  '${visibleDemoIndustrySheets.where((sheet) => sheet.domain == domain).length} fiches métier',
                ),
                children: [
                  for (final sheet in visibleDemoIndustrySheets.where(
                    (item) => item.domain == domain,
                  ))
                    Card(
                      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sheet.title,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final plan in DemoIndustryPlan.values)
                                  FilterChip(
                                    avatar: Icon(
                                      DemoIndustryAccess.instance.isAvailable(
                                            sheet,
                                            plan,
                                          )
                                          ? Icons.lock_open_outlined
                                          : Icons.lock_outline,
                                      size: 18,
                                    ),
                                    label: Text(plan.label),
                                    selected: DemoIndustryAccess.instance
                                        .isAvailable(sheet, plan),
                                    onSelected: (value) => DemoIndustryAccess
                                        .instance
                                        .setAvailable(sheet, plan, value),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      );
    },
  );
}

class _IndustrySearchDelegate extends SearchDelegate<void> {
  _IndustrySearchDelegate({required this.onSelected});

  final void Function(DemoIndustrySheet) onSelected;

  @override
  List<Widget>? buildActions(BuildContext context) => [
    IconButton(
      onPressed: query.isEmpty ? null : () => query = '',
      icon: const Icon(Icons.clear),
    ),
  ];

  @override
  Widget? buildLeading(BuildContext context) => IconButton(
    onPressed: () => close(context, null),
    icon: const Icon(Icons.arrow_back),
  );

  @override
  Widget buildResults(BuildContext context) => _results(context);

  @override
  Widget buildSuggestions(BuildContext context) => _results(context);

  Widget _results(BuildContext context) {
    final matches = visibleDemoIndustrySheets.where(
      (sheet) => '${sheet.title} ${sheet.domain} ${sheet.description}'
          .toLowerCase()
          .contains(query.toLowerCase()),
    );
    return ListView(
      children: [
        for (final sheet in matches)
          ListTile(
            title: Text(sheet.title),
            subtitle: Text(
              '${sheet.domain} · ${sheet.minimumPlan == DemoIndustryPlan.basic ? 'Basique+' : 'Standard+'}',
            ),
            onTap: () {
              close(context, null);
              onSelected(sheet);
            },
          ),
      ],
    );
  }
}
