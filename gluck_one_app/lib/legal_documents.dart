import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';

enum LegalDocumentKind { privacy, terms }

class LegalDocumentSection {
  const LegalDocumentSection(this.title, this.body);

  final String title;
  final String body;
}

class LegalDocumentsPage extends StatelessWidget {
  const LegalDocumentsPage({this.apiBase = '', super.key});

  final String apiBase;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Informations légales')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Consultez le projet de conditions d’utilisation et la politique de confidentialité de Cime.',
        ),
        const SizedBox(height: 12),
        ListTile(
          leading: const Icon(Icons.description_outlined),
          title: const Text('Conditions d’utilisation'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _open(context, LegalDocumentKind.terms),
        ),
        ListTile(
          leading: const Icon(Icons.privacy_tip_outlined),
          title: const Text('Politique de confidentialité'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _open(context, LegalDocumentKind.privacy),
        ),
      ],
    ),
  );

  void _open(BuildContext context, LegalDocumentKind kind) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LegalDocumentPage(kind: kind, apiBase: apiBase),
      ),
    );
  }
}

class LegalDocumentPage extends StatefulWidget {
  const LegalDocumentPage({required this.kind, this.apiBase = '', super.key});

  final LegalDocumentKind kind;
  final String apiBase;

  @override
  State<LegalDocumentPage> createState() => _LegalDocumentPageState();
}

class _LegalDocumentPageState extends State<LegalDocumentPage> {
  String? _remoteTitle;
  String? _remoteContent;
  DateTime? _remoteUpdatedAt;

  String get _title => switch (widget.kind) {
    LegalDocumentKind.privacy => 'Politique de confidentialité',
    LegalDocumentKind.terms => 'Conditions d’utilisation',
  };

  List<LegalDocumentSection> get _sections => switch (widget.kind) {
    LegalDocumentKind.privacy => _privacySections,
    LegalDocumentKind.terms => _termsSections,
  };

  @override
  void initState() {
    super.initState();
    _loadPublishedDocument();
  }

  Future<void> _loadPublishedDocument() async {
    final base = widget.apiBase.replaceFirst(RegExp(r'/+$'), '');
    if (base.isEmpty) return;
    try {
      final response = await http
          .get(Uri.parse('$base/api/v1/legal-documents/${widget.kind.name}'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return;
      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final content = payload['content'] as String?;
      if (!mounted || content == null || content.trim().isEmpty) return;
      setState(() {
        _remoteTitle = payload['title'] as String?;
        _remoteContent = content;
        _remoteUpdatedAt = DateTime.tryParse(
          payload['updated_at']?.toString() ?? '',
        );
      });
    } catch (_) {
      // Keep the bundled legal draft available if the API is offline.
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_title)),
    body: SelectionArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _remoteTitle ?? _title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                if (_remoteContent == null) ...[
                  const Text('Projet du 9 novembre 2026 · Cime'),
                  const SizedBox(height: 16),
                  Card(
                    color: Theme.of(context).colorScheme.tertiaryContainer,
                    child: const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Projet de document : les coordonnées de contact, les durées de conservation et les formalités applicables doivent être complétées et validées par un juriste au Burkina Faso avant toute commercialisation.',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final section in _sections) ...[
                    Text(
                      section.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(section.body),
                    const SizedBox(height: 18),
                  ],
                ] else ...[
                  if (_remoteUpdatedAt != null)
                    Text(
                      'Version mise à jour le ${_remoteUpdatedAt!.toLocal()}',
                    ),
                  const SizedBox(height: 16),
                  Text(_remoteContent!),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

const _privacySections = <LegalDocumentSection>[
  LegalDocumentSection(
    '1. Responsable et contact',
    'Cime est éditée à titre individuel par Emmanuel Bénaja Yempabou TINDANO, personne physique, et non par une société ou un groupe. Adresse postale et adresse e-mail pour les demandes relatives aux données : à compléter avant publication. Les demandes peuvent porter sur l’accès, la rectification, l’effacement, l’opposition ou la portabilité, dans les limites prévues par les règles applicables.',
  ),
  LegalDocumentSection(
    '2. Données utilisées',
    'Selon les fonctions que vous utilisez, Cime traite l’identifiant de connexion (numéro de téléphone ou e-mail), l’e-mail de récupération que vous choisissez d’ajouter, le profil, les informations sur votre activité, produits, ventes, achats, stocks, dépenses, rapports, espaces de travail, abonnements, annonces et messages de la place de marché. Les demandes d’assistance et les informations techniques nécessaires au fonctionnement et à la sécurité peuvent aussi être traitées.',
  ),
  LegalDocumentSection(
    '3. Utilisation hors connexion et synchronisation',
    'Les opérations de gestion peuvent être enregistrées dans la base locale de l’application sur votre appareil, puis synchronisées avec le service lorsque la connexion est disponible. Les données locales restent sur l’appareil jusqu’à leur suppression par l’application, la désinstallation ou l’effacement des données de l’appareil. Protégez l’accès à votre téléphone ou ordinateur et à votre mot de passe. La procédure de sauvegarde et d’effacement définitive doit être confirmée avant publication.',
  ),
  LegalDocumentSection(
    '4. Hébergement et prestataires',
    'Le projet actuellement configuré utilise Supabase pour l’authentification et PostgreSQL en région eu-central-1 (Francfort, Allemagne), ainsi qu’un backend Render dont le service vérifié est en région Oregon (États-Unis). Ces prestataires hébergent ou traitent des données pour fournir le service. Les transferts internationaux et formalités associés doivent être validés par un conseil local et l’autorité compétente avant le lancement.',
  ),
  LegalDocumentSection(
    '5. Saisie vocale et texte',
    'La saisie vocale s’appuie sur le service de reconnaissance vocale disponible sur votre appareil. Cime transmet au backend le texte reconnu afin de proposer une opération; dans ce parcours, le fichier audio brut n’est pas envoyé par l’application au backend Cime. Vérifiez et corrigez toujours la proposition avant de l’enregistrer. Le traitement de texte actuel utilise des règles déterministes et n’envoie pas les données à un modèle d’intelligence artificielle externe.',
  ),
  LegalDocumentSection(
    '6. Place de marché et rapports',
    'Les annonces et profils que vous publiez sont visibles par les utilisateurs autorisés de Cime; les messages sont accessibles aux participants de la conversation et aux personnes habilitées à administrer l’espace concerné. Les rapports PDF sont générés à votre demande pour être enregistrés ou partagés depuis l’appareil. Évitez d’y inclure ou de les partager avec des personnes non autorisées.',
  ),
  LegalDocumentSection(
    '7. Paiements',
    'Les paiements de Cime sont actuellement configurés en mode PayDunya Sandbox : aucun paiement réel n’est encaissé par ce parcours. Lorsqu’un prestataire est activé pour des paiements réels après validation, ses propres conditions et sa politique de confidentialité s’appliquent au traitement des informations de paiement qu’il reçoit. Cime ne demande pas votre code secret Mobile Money.',
  ),
  LegalDocumentSection(
    '8. Conservation et droits',
    'Les données sont conservées pendant l’utilisation du compte et aussi longtemps que nécessaire pour fournir le service, traiter les demandes, assurer la sécurité et respecter les obligations applicables. Les durées précises, les délais d’effacement des sauvegardes et le processus de clôture du compte doivent encore être définis avant publication. Pour exercer vos droits ou demander la suppression, écrivez à l’adresse de contact à compléter. Vous pouvez aussi saisir l’autorité de contrôle compétente selon les règles en vigueur.',
  ),
  LegalDocumentSection(
    '9. Sécurité et changements',
    'Des contrôles d’accès et des connexions HTTPS sont utilisés pour les échanges réseau. Aucun système ne peut garantir une sécurité absolue; ne partagez pas vos identifiants et signalez toute activité suspecte. Cette notice sera mise à jour si les fonctionnalités, les prestataires, les régions d’hébergement ou les règles applicables changent.',
  ),
];

const _termsSections = <LegalDocumentSection>[
  LegalDocumentSection(
    '1. Éditeur',
    'Cime est conçue et proposée à titre individuel par Emmanuel Bénaja Yempabou TINDANO, personne physique, et non par une entreprise ou un groupe. Adresse et moyen de contact : à compléter avant publication. La présente version est un projet à faire vérifier avant son entrée en vigueur.',
  ),
  LegalDocumentSection(
    '2. Objet et compte',
    'Cime aide les commerçants et petites activités à suivre leurs opérations et leur organisation. Vous êtes responsable de la confidentialité de vos identifiants, de l’exactitude des informations saisies et de l’autorisation des personnes que vous invitez. Utilisez une adresse de récupération à laquelle vous avez accès et signalez sans délai la perte ou l’usage non autorisé de votre compte.',
  ),
  LegalDocumentSection(
    '3. Fonctionnalités et limites',
    'Les fonctions disponibles dépendent de la formule Basic, Standard ou Complète et des réglages affichés dans l’application. Les données et rapports sont des outils de gestion; ils ne constituent pas une certification comptable, fiscale, juridique ou financière. Vérifiez les calculs, les montants, les stocks et les rapports avant de prendre une décision ou de communiquer ces éléments à un tiers.',
  ),
  LegalDocumentSection(
    '4. Données et sauvegardes',
    'Certaines fonctions restent disponibles hors connexion et se synchronisent lorsque le réseau revient. Une synchronisation ne remplace pas une sauvegarde indépendante. Avant d’utiliser Cime pour des données importantes, assurez-vous de pouvoir accéder à votre compte et exporter les rapports dont vous avez besoin. Les règles définitives de restitution et de suppression des données doivent être précisées avant commercialisation.',
  ),
  LegalDocumentSection(
    '5. Abonnements',
    'Les prix, fonctions, limites et durée sont affichés avant la demande de paiement. Le choix annuel couvre douze mois au prix de dix mensualités, soit deux mois offerts par rapport au tarif mensuel affiché. L’abonnement ne devient actif qu’après confirmation du paiement par le système prévu. Le renouvellement automatique n’est pas activé dans la version actuelle; les règles de résiliation, de remboursement et de changement de formule doivent être finalisées avant l’ouverture commerciale.',
  ),
  LegalDocumentSection(
    '6. Paiements',
    'PayDunya est actuellement en mode Sandbox. Ce mode sert aux essais et ne permet pas d’encaisser un paiement réel avec l’application actuelle. Tout passage à un prestataire en mode réel fera l’objet d’une information et d’une validation distinctes. N’envoyez jamais votre code PIN Mobile Money à Cime ou à une autre personne.',
  ),
  LegalDocumentSection(
    '7. Place de marché',
    'Les annonces de produits et de services, les profils et les messages sont publiés par les utilisateurs. Vous devez disposer des droits nécessaires et fournir des informations exactes. Les utilisateurs conviennent directement du prix, de la qualité, de la livraison et du règlement. Cime fournit un espace de mise en relation et ne garantit pas l’identité, la disponibilité, la qualité ou l’exécution d’une annonce, d’une livraison ou d’un service. Les règles de signalement et de modération doivent être complétées avant l’ouverture publique.',
  ),
  LegalDocumentSection(
    '8. Usage et disponibilité',
    'N’utilisez pas Cime pour enfreindre la loi, tromper d’autres utilisateurs, accéder à un espace sans autorisation ou perturber le service. Une maintenance, une panne de réseau ou un incident chez un prestataire peut rendre certaines fonctions indisponibles. Nous informerons les utilisateurs des changements importants par les moyens disponibles.',
  ),
  LegalDocumentSection(
    '9. Responsabilité et réclamations',
    'Dans les limites permises par la loi, vous restez responsable de vos décisions commerciales et des engagements que vous prenez avec vos clients ou partenaires. Aucune clause ne vise à écarter un droit impératif accordé aux utilisateurs. Pour une réclamation, utilisez les coordonnées de l’éditeur à compléter avant publication.',
  ),
  LegalDocumentSection(
    '10. Droit applicable et entrée en vigueur',
    'Le droit applicable et les règles de compétence territoriale seront confirmés avec un conseil au Burkina Faso avant publication. Les présentes conditions ne prennent effet qu’après validation du texte final et présentation de sa version à l’utilisateur avant son acceptation.',
  ),
];
