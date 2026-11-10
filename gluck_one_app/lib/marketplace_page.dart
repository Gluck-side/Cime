import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class MarketplacePage extends StatefulWidget {
  const MarketplacePage({
    required this.apiBase,
    required this.workspaceId,
    required this.accessToken,
    required this.canManageListings,
    required this.canManageDirectory,
    required this.workspaceName,
    this.httpClient,
    super.key,
  });

  final String apiBase;
  final String workspaceId;
  final String accessToken;
  final bool canManageListings;
  final bool canManageDirectory;
  final String workspaceName;
  final http.Client? httpClient;

  @override
  State<MarketplacePage> createState() => _MarketplacePageState();
}

class _MarketplacePageState extends State<MarketplacePage> {
  late final http.Client _httpClient;
  bool _ownsHttpClient = false;
  final _search = TextEditingController();
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _services = [];
  List<Map<String, dynamic>> _clients = [];
  Map<String, dynamic>? _profile;
  List<Map<String, dynamic>> _mine = [];
  List<Map<String, dynamic>> _conversations = [];
  int _section = 0;
  bool _loading = true;
  String? _error;

  String get _base => widget.apiBase.replaceFirst(RegExp(r'/+$'), '');
  List<String> get _sectionKeys => <String>[
    'products',
    'services',
    if (widget.canManageListings) 'mine',
    if (widget.canManageDirectory) 'clients',
    'messages',
  ];

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final request =
        http.Request(method, Uri.parse('$_base/api/v1/marketplace$path'))
          ..headers.addAll({
            'Authorization': 'Bearer ${widget.accessToken}',
            'X-Workspace-ID': widget.workspaceId,
            if (body != null) 'Content-Type': 'application/json',
          });
    if (body != null) request.body = jsonEncode(body);
    final streamed = await _httpClient.send(request);
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      var message = 'Le marché est momentanément indisponible.';
      try {
        final error = jsonDecode(response.body);
        if (error is Map && error['detail'] is String) {
          message = error['detail'] as String;
        } else if (response.statusCode == 403) {
          message = 'Votre rôle ne permet pas cette action.';
        }
      } catch (_) {}
      throw StateError(message);
    }
    return response.body.isEmpty ? null : jsonDecode(response.body);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final search = _search.text.trim().isEmpty
          ? ''
          : '&q=${Uri.encodeQueryComponent(_search.text.trim())}';
      final results = await Future.wait<dynamic>([
        _request('GET', '/listings?listing_kind=product$search'),
        _request('GET', '/listings?listing_kind=service$search'),
        _request('GET', '/conversations'),
        if (widget.canManageListings) _request('GET', '/my-listings'),
        if (widget.canManageDirectory) _request('GET', '/directory/me'),
        if (widget.canManageDirectory)
          _request('GET', '/directory/businesses$search'),
      ]);
      if (!mounted) return;
      setState(() {
        _products = (results[0] as List).cast<Map<String, dynamic>>();
        _services = (results[1] as List).cast<Map<String, dynamic>>();
        _conversations = (results[2] as List).cast<Map<String, dynamic>>();
        var cursor = 3;
        if (widget.canManageListings) {
          _mine = (results[cursor++] as List).cast<Map<String, dynamic>>();
        }
        if (widget.canManageDirectory) {
          _profile = results[cursor++] as Map<String, dynamic>?;
          _clients = (results[cursor] as List).cast<Map<String, dynamic>>();
        }
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Bad state: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _httpClient = widget.httpClient ?? http.Client();
    _ownsHttpClient = widget.httpClient == null;
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    if (_ownsHttpClient) _httpClient.close();
    super.dispose();
  }

  Future<void> _createListing() async {
    final form = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => const _ListingFormDialog(),
    );
    if (form == null) return;
    try {
      await _request('POST', '/listings', body: form);
      await _load();
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _saveBusinessProfile() async {
    final current = _profile;
    final name = TextEditingController(
      text: current?['public_name']?.toString() ?? widget.workspaceName,
    );
    final category = TextEditingController(
      text: current?['category']?.toString() ?? '',
    );
    final description = TextEditingController(
      text: current?['description']?.toString() ?? '',
    );
    var accepts = current?['accepts_service_offers'] == true;
    final form = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Profil public de l’entreprise'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: 'Nom public'),
                ),
                TextField(
                  controller: category,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Secteur d’activité',
                  ),
                ),
                TextField(
                  controller: description,
                  maxLength: 1000,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: accepts,
                  onChanged: (value) => setDialog(() => accepts = value),
                  title: const Text(
                    'Accepter des propositions de prestataires',
                  ),
                  subtitle: const Text(
                    'Votre profil apparaitra dans le répertoire des clients potentiels. Vous pourrez désactiver cette option à tout moment.',
                  ),
                ),
                const Text(
                  'Le répertoire ne montre ni téléphone, ni e-mail, ni données de vente ou de clientèle.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, {
                'public_name': name.text.trim(),
                'category': category.text.trim().isEmpty
                    ? null
                    : category.text.trim(),
                'description': description.text.trim().isEmpty
                    ? null
                    : description.text.trim(),
                'accepts_service_offers': accepts,
              }),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    category.dispose();
    description.dispose();
    if (form == null) return;
    try {
      _profile =
          await _request('PUT', '/directory/me', body: form)
              as Map<String, dynamic>;
      await _load();
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _contactBusiness(Map<String, dynamic> business) async {
    try {
      final conversation =
          await _request(
                'POST',
                '/directory/businesses/${business['workspace_id']}/contact',
              )
              as Map<String, dynamic>;
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _MarketplaceChatPage(
            title:
                conversation['title']?.toString() ??
                'Proposition de prestation',
            apiBase: widget.apiBase,
            workspaceId: widget.workspaceId,
            accessToken: widget.accessToken,
            conversationId: conversation['id'] as String,
            httpClient: _httpClient,
          ),
        ),
      );
      await _load();
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _setListingStatus(Map<String, dynamic> listing) async {
    final status = listing['status'] == 'active' ? 'paused' : 'active';
    try {
      await _request(
        'PATCH',
        '/listings/${listing['id']}',
        body: {'status': status},
      );
      await _load();
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _contactSeller(Map<String, dynamic> listing) async {
    try {
      final conversation =
          await _request(
                'POST',
                '/conversations',
                body: {'listing_id': listing['id']},
              )
              as Map<String, dynamic>;
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _MarketplaceChatPage(
            title: listing['title']?.toString() ?? 'Conversation',
            apiBase: widget.apiBase,
            workspaceId: widget.workspaceId,
            accessToken: widget.accessToken,
            conversationId: conversation['id'] as String,
            httpClient: _httpClient,
          ),
        ),
      );
      await _load();
    } catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _openChat(Map<String, dynamic> conversation) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _MarketplaceChatPage(
          title: conversation['title']?.toString() ?? 'Conversation',
          apiBase: widget.apiBase,
          workspaceId: widget.workspaceId,
          accessToken: widget.accessToken,
          conversationId: conversation['id'] as String,
          httpClient: _httpClient,
        ),
      ),
    );
    await _load();
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error.toString().replaceFirst('Bad state: ', ''))),
    );
  }

  String _formatPrice(Map<String, dynamic> item) {
    final price = (item['price'] as num?)?.toInt() ?? 0;
    final digits = price.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ' ',
    );
    return '$digits ${item['currency_code'] ?? 'XOF'} / ${item['unit'] ?? 'unité'}';
  }

  @override
  Widget build(BuildContext context) {
    final sections = _sectionKeys;
    final labels = <String, String>{
      'products': 'Produits',
      'services': 'Prestations',
      'mine': 'Mes annonces',
      'clients': 'Clients',
      'messages': 'Messages',
    };
    final sectionIndex = _section.clamp(0, sections.length - 1);
    final section = sections[sectionIndex];
    final searchable = {'products', 'services', 'clients'}.contains(section);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Marché GLUCK ONE'),
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualiser',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < sections.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(labels[sections[i]]!),
                      selected: sectionIndex == i,
                      onSelected: (_) => setState(() => _section = i),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (searchable)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _load(),
                decoration: InputDecoration(
                  hintText: switch (section) {
                    'clients' =>
                      'Rechercher une entreprise qui accepte les offres',
                    'services' => 'Rechercher une prestation ou un secteur',
                    _ => 'Rechercher un produit ou une catégorie',
                  },
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    onPressed: _load,
                    icon: const Icon(Icons.arrow_forward),
                  ),
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _buildSection(section),
                  ),
          ),
        ],
      ),
      floatingActionButton: section == 'mine' && widget.canManageListings
          ? FloatingActionButton.extended(
              onPressed: _createListing,
              icon: const Icon(Icons.add),
              label: const Text('Publier une annonce'),
            )
          : section == 'clients' && widget.canManageDirectory
          ? FloatingActionButton.extended(
              onPressed: _saveBusinessProfile,
              icon: const Icon(Icons.tune),
              label: const Text('Mon profil public'),
            )
          : null,
    );
  }

  Widget _buildSection(String section) {
    if (section == 'products') return _buildListings(_products);
    if (section == 'services') return _buildListings(_services, services: true);
    if (section == 'mine') return _buildListings(_mine, mine: true);
    if (section == 'clients') return _buildClients();
    if (section == 'messages') {
      return _conversations.isEmpty
          ? const _EmptyMarketState(
              text: 'Vos conversations avec les commerçants apparaîtront ici.',
            )
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                for (final conversation in _conversations)
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.chat_bubble_outline),
                      ),
                      title: Text(conversation['title']?.toString() ?? ''),
                      subtitle: Text(
                        'Avec ${conversation['counterpart_name'] ?? 'commerçant'}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openChat(conversation),
                    ),
                  ),
              ],
            );
    }
    return const SizedBox.shrink();
  }

  Widget _buildClients() {
    final hasActiveService = _mine.any(
      (item) => item['listing_kind'] == 'service' && item['status'] == 'active',
    );
    if (!hasActiveService) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 24),
          Card(
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Publiez d’abord une prestation'),
              subtitle: const Text(
                'Les prestataires avec une offre active peuvent rechercher les entreprises qui acceptent d’être contactées.',
              ),
              trailing: TextButton(
                onPressed: () =>
                    setState(() => _section = _sectionKeys.indexOf('mine')),
                child: const Text('Mes annonces'),
              ),
            ),
          ),
        ],
      );
    }
    if (_clients.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 24),
          if (_profile?['accepts_service_offers'] != true)
            Card(
              child: ListTile(
                leading: const Icon(Icons.visibility_outlined),
                title: const Text(
                  'Votre entreprise n’est pas visible comme cliente',
                ),
                subtitle: const Text(
                  'Activez cette option si vous acceptez des propositions de prestataires.',
                ),
                trailing: TextButton(
                  onPressed: _saveBusinessProfile,
                  child: const Text('Configurer'),
                ),
              ),
            ),
          const _EmptyMarketState(
            text: 'Aucune entreprise visible ne correspond à cette recherche.',
          ),
        ],
      );
    }
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(12),
      itemCount: _clients.length,
      itemBuilder: (context, index) {
        final business = _clients[index];
        return Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.business_outlined)),
            title: Text(business['public_name']?.toString() ?? 'Entreprise'),
            subtitle: Text(
              [
                if (business['category'] != null)
                  business['category'].toString(),
                if (business['description'] != null)
                  business['description'].toString(),
              ].join('\n'),
            ),
            isThreeLine: business['description'] != null,
            trailing: IconButton(
              tooltip: 'Proposer une prestation dans GLUCK ONE',
              icon: const Icon(Icons.chat_outlined),
              onPressed: () => _contactBusiness(business),
            ),
          ),
        );
      },
    );
  }

  Widget _buildListings(
    List<Map<String, dynamic>> listings, {
    bool mine = false,
    bool services = false,
  }) {
    if (listings.isEmpty) {
      return _EmptyMarketState(
        text: mine
            ? 'Aucune annonce pour le moment. Choisissez les produits que vous souhaitez proposer.'
            : services
            ? 'Aucune prestation trouvée. Réessayez avec un autre mot-clé.'
            : 'Aucun produit trouvé. Réessayez avec un autre mot-clé.',
      );
    }
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
      itemCount: listings.length,
      itemBuilder: (context, index) {
        final listing = listings[index];
        final active = listing['status'] == 'active';
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        listing['title']?.toString() ?? '',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (mine)
                      PopupMenuButton<String>(
                        tooltip: 'Gérer l’annonce',
                        onSelected: (value) {
                          if (value == 'toggle') _setListingStatus(listing);
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'toggle',
                            child: Text(
                              active ? 'Mettre en pause' : 'Réactiver',
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                if (listing['category'] != null)
                  Text(
                    listing['category'].toString(),
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                const SizedBox(height: 8),
                Text(_formatPrice(listing)),
                if (!mine)
                  Text('Vendeur : ${listing['seller_name'] ?? 'Commerçant'}'),
                if (listing['description']?.toString().isNotEmpty == true) ...[
                  const SizedBox(height: 8),
                  Text(listing['description'].toString()),
                ],
                if (mine && !active)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Annonce en pause',
                      style: TextStyle(color: Colors.orange),
                    ),
                  ),
                if (!mine) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: () => _contactSeller(listing),
                      icon: const Icon(Icons.chat_outlined),
                      label: const Text('Contacter'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ListingFormDialog extends StatefulWidget {
  const _ListingFormDialog();

  @override
  State<_ListingFormDialog> createState() => _ListingFormDialogState();
}

class _ListingFormDialogState extends State<_ListingFormDialog> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _category = TextEditingController();
  final _unit = TextEditingController(text: 'unité');
  final _price = TextEditingController();
  String _kind = 'product';
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _category.dispose();
    _unit.dispose();
    _price.dispose();
    super.dispose();
  }

  void _submit() {
    final price = int.tryParse(_price.text.trim());
    if (_title.text.trim().isEmpty ||
        _unit.text.trim().isEmpty ||
        price == null ||
        price < 0) {
      setState(
        () => _error =
            'Renseignez un produit, une unité et un prix entier valide.',
      );
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      'listing_kind': _kind,
      'title': _title.text.trim(),
      'description': _description.text.trim().isEmpty
          ? null
          : _description.text.trim(),
      'category': _category.text.trim().isEmpty ? null : _category.text.trim(),
      'unit': _unit.text.trim(),
      'price': price,
      'currency_code': 'XOF',
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Publier une annonce'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _kind,
            decoration: const InputDecoration(labelText: 'Type d’annonce'),
            items: const [
              DropdownMenuItem(value: 'product', child: Text('Produit')),
              DropdownMenuItem(
                value: 'service',
                child: Text('Prestation de service'),
              ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _kind = value);
            },
          ),
          TextField(
            controller: _title,
            maxLength: 120,
            decoration: InputDecoration(
              labelText: _kind == 'service'
                  ? 'Nom de la prestation'
                  : 'Nom du produit',
            ),
          ),
          TextField(
            controller: _category,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'Catégorie (facultatif)',
            ),
          ),
          TextField(
            controller: _description,
            maxLength: 2000,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Description (facultatif)',
            ),
          ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _price,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Prix en FCFA'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _unit,
                  maxLength: 32,
                  decoration: const InputDecoration(labelText: 'Unité'),
                ),
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            'Seules ces informations seront visibles. Le stock et les coûts internes restent privés.',
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Publier')),
    ],
  );
}

class _MarketplaceChatPage extends StatefulWidget {
  const _MarketplaceChatPage({
    required this.title,
    required this.apiBase,
    required this.workspaceId,
    required this.accessToken,
    required this.conversationId,
    required this.httpClient,
  });
  final String title;
  final String apiBase;
  final String workspaceId;
  final String accessToken;
  final String conversationId;
  final http.Client httpClient;

  @override
  State<_MarketplaceChatPage> createState() => _MarketplaceChatPageState();
}

class _MarketplaceChatPageState extends State<_MarketplaceChatPage> {
  final _text = TextEditingController();
  List<Map<String, dynamic>> _messages = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  String get _base => widget.apiBase.replaceFirst(RegExp(r'/+$'), '');

  Future<dynamic> _request(String method, {Map<String, dynamic>? body}) async {
    final request =
        http.Request(
            method,
            Uri.parse(
              '$_base/api/v1/marketplace/conversations/${widget.conversationId}/messages',
            ),
          )
          ..headers.addAll({
            'Authorization': 'Bearer ${widget.accessToken}',
            'X-Workspace-ID': widget.workspaceId,
            if (body != null) 'Content-Type': 'application/json',
          });
    if (body != null) request.body = jsonEncode(body);
    final streamed = await widget.httpClient.send(request);
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'La conversation n’est plus accessible (${response.statusCode}).',
      );
    }
    return response.body.isEmpty ? null : jsonDecode(response.body);
  }

  Future<void> _load() async {
    try {
      final result = await _request('GET') as List;
      if (mounted) {
        setState(() => _messages = result.cast<Map<String, dynamic>>());
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final message = _text.text.trim();
    if (message.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await _request('POST', body: {'body': message});
      _text.clear();
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: Column(
      children: [
        if (_error != null)
          Padding(padding: const EdgeInsets.all(8), child: Text(_error!)),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _messages.isEmpty
              ? const Center(
                  child: Text('Démarrez la discussion avec un message.'),
                )
              : ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final message = _messages[_messages.length - 1 - index];
                    final mine = message['mine'] == true;
                    return Align(
                      alignment: mine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * .78,
                        ),
                        child: Card(
                          color: mine
                              ? Theme.of(context).colorScheme.primaryContainer
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  mine
                                      ? 'Vous'
                                      : message['sender_name']?.toString() ??
                                            'Commerçant',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                                const SizedBox(height: 4),
                                Text(message['body']?.toString() ?? ''),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _text,
                    maxLength: 2000,
                    minLines: 1,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText: 'Votre message',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _EmptyMarketState extends StatelessWidget {
  const _EmptyMarketState({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    children: [
      const SizedBox(height: 100),
      Icon(
        Icons.storefront_outlined,
        size: 56,
        color: Theme.of(context).colorScheme.primary,
      ),
      const SizedBox(height: 16),
      Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Text(text, textAlign: TextAlign.center),
        ),
      ),
    ],
  );
}
