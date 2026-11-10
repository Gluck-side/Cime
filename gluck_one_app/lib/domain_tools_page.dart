import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import 'responsive_dialog_body.dart';

class DomainToolsPage extends StatefulWidget {
  const DomainToolsPage({
    required this.apiBase,
    required this.workspaceId,
    required this.accessToken,
    required this.canWrite,
    super.key,
    this.client,
  });

  final String apiBase;
  final String workspaceId;
  final String accessToken;
  final bool canWrite;
  final http.Client? client;

  @override
  State<DomainToolsPage> createState() => _DomainToolsPageState();
}

class _DomainToolsPageState extends State<DomainToolsPage> {
  static const _pageSize = 20;
  late final http.Client _client = widget.client ?? http.Client();
  late final bool _ownsClient = widget.client == null;
  Map<String, dynamic>? _catalog;
  List<Map<String, dynamic>> _modules = [];
  List<Map<String, dynamic>> _records = [];
  List<Map<String, dynamic>> _contributionSources = [];
  String? _recordType;
  String? _error;
  int _offset = 0;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  bool _summaryLoading = false;

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  @override
  void dispose() {
    if (_ownsClient) _client.close();
    super.dispose();
  }

  Map<String, String> get _headers => {
        'Authorization': 'Bearer ${widget.accessToken}',
        'X-Workspace-ID': widget.workspaceId,
        'Accept': 'application/json',
      };

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = widget.apiBase.replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse(
      '$base/api/v1/domain$path',
    ).replace(queryParameters: query);
  }

  Future<void> _loadCatalog() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (widget.apiBase.trim().isEmpty || widget.accessToken.isEmpty) {
        throw const _DomainRequestException(
          'Le backend ou la session utilisateur n’est pas configuré.',
        );
      }
      final response = await _client.get(_uri('/catalog'), headers: _headers);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _DomainRequestException(_responseMessage(response));
      }
      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final modules = (payload['modules'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
        _catalog = payload;
        _modules = modules;
        _recordType = null;
      });
      await _loadRecords(reset: true);
      if (payload['domain'] == 'association') {
        await _loadAssociationSummary();
      }
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadAssociationSummary() async {
    setState(() => _summaryLoading = true);
    try {
      final response = await _client.get(_uri('/summary'), headers: _headers);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _DomainRequestException(_responseMessage(response));
      }
      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final rows = (payload['contributions_by_source'] as List<dynamic>? ?? [])
          .cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() => _contributionSources = rows);
    } catch (error) {
      if (mounted) _showError(_friendlyError(error));
    } finally {
      if (mounted) setState(() => _summaryLoading = false);
    }
  }

  Future<void> _loadRecords({required bool reset, bool more = false}) async {
    if (more) {
      if (_loadingMore || !_hasMore) return;
      setState(() => _loadingMore = true);
    } else if (reset) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final requestOffset = reset ? 0 : _offset;
    final query = <String, String>{
      'limit': '$_pageSize',
      'offset': '$requestOffset',
      if (_recordType != null) 'record_type': _recordType!,
    };
    try {
      final response = await _client.get(
        _uri('/records', query),
        headers: _headers,
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _DomainRequestException(_responseMessage(response));
      }
      final rows = (jsonDecode(response.body) as List<dynamic>)
          .cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
        _records = reset ? rows : [..._records, ...rows];
        _offset = requestOffset + rows.length;
        _hasMore = rows.length == _pageSize;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  String _responseMessage(http.Response response) {
    try {
      final body = jsonDecode(response.body);
      final detail = body is Map ? body['detail'] : null;
      if (detail is Map) {
        if (detail['code'] == 'plan_required') {
          if (detail['minimum_plan'] == 'basic') {
            return 'Cette fonction nécessite la formule Basique ou supérieure.';
          }
          return 'Cette fonction nécessite une formule Standard ou Complet.';
        }
        return (detail['message'] ?? detail['code'] ?? 'Requête refusée')
            .toString();
      }
      if (detail is String && detail.isNotEmpty) return detail;
    } catch (_) {
      // Use the status code when the server has no JSON error body.
    }
    if (response.statusCode == 401) {
      return 'Votre session a expiré. Reconnectez-vous.';
    }
    if (response.statusCode == 403) {
      return 'Votre rôle ou votre formule ne permet pas cette opération.';
    }
    return 'Requête refusée (${response.statusCode}).';
  }

  String _friendlyError(Object error) => error is _DomainRequestException
      ? error.message
      : 'Connexion impossible. Vérifiez le réseau puis réessayez.';

  Future<void> _newRecord(Map<String, dynamic> module) async {
    final draft = await showDialog<_DomainRecordDraft>(
      context: context,
      builder: (_) => _DomainRecordFormDialog(module: module),
    );
    if (draft == null || !mounted) return;
    try {
      final response = await _client.post(
        _uri('/records'),
        headers: {..._headers, 'Content-Type': 'application/json'},
        body: jsonEncode({
          'record_type': module['code'],
          'title': draft.title,
          'data': draft.data,
          'idempotency_key': const Uuid().v4(),
        }),
      );
      if (response.statusCode != 201) {
        throw _DomainRequestException(_responseMessage(response));
      }
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Fiche enregistrée.')));
      await _loadRecords(reset: true);
      if (_catalog?['domain'] == 'association') {
        await _loadAssociationSummary();
      }
    } catch (error) {
      if (mounted) _showError(_friendlyError(error));
    }
  }

  Future<void> _editRecord(
    Map<String, dynamic> record,
    Map<String, dynamic> module,
  ) async {
    final draft = await showDialog<_DomainRecordDraft>(
      context: context,
      builder: (_) => _DomainRecordFormDialog(
        module: module,
        initialTitle: record['title'] as String? ?? '',
        initialData: Map<String, dynamic>.from(
          record['data'] as Map? ?? const <String, dynamic>{},
        ),
      ),
    );
    if (draft == null || !mounted) return;
    try {
      final response = await _client.patch(
        _uri('/records/${record['id']}'),
        headers: {..._headers, 'Content-Type': 'application/json'},
        body: jsonEncode({
          'expected_revision': record['revision'],
          'title': draft.title,
          'data': draft.data,
        }),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _DomainRequestException(_responseMessage(response));
      }
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Fiche mise à jour.')));
      await _loadRecords(reset: true);
      if (_catalog?['domain'] == 'association') {
        await _loadAssociationSummary();
      }
    } catch (error) {
      if (mounted) _showError(_friendlyError(error));
    }
  }

  Future<void> _archiveRecord(Map<String, dynamic> record) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Archiver cette fiche ?'),
        content: const Text(
          'La fiche sera masquée des listes actives. Elle ne sera pas supprimée définitivement.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Archiver'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      final response = await _client.delete(
        _uri('/records/${record['id']}', {
          'expected_revision': '${record['revision']}',
        }),
        headers: _headers,
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _DomainRequestException(_responseMessage(response));
      }
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Fiche archivée.')));
      await _loadRecords(reset: true);
      if (_catalog?['domain'] == 'association') {
        await _loadAssociationSummary();
      }
    } catch (error) {
      if (mounted) _showError(_friendlyError(error));
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  String _recordLabel(String code) {
    final matches = _modules.where((item) => item['code'] == code);
    return matches.isEmpty ? code : matches.first['label']?.toString() ?? code;
  }

  String _summary(Map<String, dynamic> data) {
    final allocations = data['allocations'];
    if (allocations is List && allocations.isNotEmpty) {
      final currency = data['currency_code']?.toString() ?? 'XOF';
      return allocations
          .whereType<Map>()
          .map(
            (item) =>
                '${item['participant_name']}: ${item['amount']} $currency (${item['percentage']} % )',
          )
          .join(' · ');
    }
    if (data.containsKey('collected_amount')) {
      final currency = data['currency_code']?.toString() ?? 'XOF';
      return 'Bénéficiaire : ${data['recipient_name']} · '
          'Collecté : ${data['collected_amount']} / ${data['expected_amount']} $currency';
    }
    final entries = data.entries
        .where(
          (entry) => entry.value != null && entry.value.toString().isNotEmpty,
        )
        .take(3)
        .map((entry) => '${_fieldLabel(entry.key)} : ${entry.value}')
        .join(' · ');
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final label = _catalog?['label']?.toString() ?? 'Outils métier';
    final description = _catalog?['description']?.toString();
    final selectedModules = _modules.where(
      (module) => module['code'] == _recordType,
    );
    final selectedModule = selectedModules.isEmpty
        ? null
        : selectedModules.first;
    return Scaffold(
      appBar: AppBar(
        title: Text(label),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _loading ? null : _loadCatalog,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading && _catalog == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadCatalog,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (description != null && description.isNotEmpty)
                    Text(
                      description,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  if (_catalog?['domain'] == 'association')
                    Card(
                      margin: const EdgeInsets.only(top: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Cotisations et revenus par source',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            if (_summaryLoading)
                              const LinearProgressIndicator(),
                            if (!_summaryLoading &&
                                _contributionSources.isEmpty)
                              const Padding(
                                padding: EdgeInsets.only(top: 8),
                                child: Text('Aucune cotisation enregistrée.'),
                              ),
                            for (final source in _contributionSources)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  _enumLabel(
                                    source['category']?.toString() ?? 'other',
                                  ),
                                ),
                                subtitle: Text(
                                  '${source['entries']} enregistrement(s)',
                                ),
                                trailing: Text(
                                  '${source['amount']} ${source['currency_code']}',
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (_modules.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DropdownButtonFormField<String?>(
                            key: const ValueKey('domain-record-type-filter'),
                            initialValue: _recordType,
                            decoration: const InputDecoration(
                              labelText: 'Type de fiche',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Toutes les fiches'),
                              ),
                              ..._modules.map(
                                (module) => DropdownMenuItem<String?>(
                                  value: module['code'] as String,
                                  child: Text(
                                    module['label']?.toString() ??
                                        module['code'].toString(),
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (value) {
                              setState(() => _recordType = value);
                              _loadRecords(reset: true);
                            },
                          ),
                          if (selectedModule != null && widget.canWrite)
                            Align(
                              alignment: Alignment.centerRight,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: FilledButton.icon(
                                  onPressed: () => _newRecord(selectedModule),
                                  icon: const Icon(Icons.add),
                                  label: const Text('Ajouter une fiche'),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (_modules.isEmpty && !_loading)
                    const Padding(
                      padding: EdgeInsets.only(top: 24),
                      child: Text(
                        'Aucun outil métier n’est disponible pour cet espace.',
                      ),
                    ),
                  if (!widget.canWrite && _modules.isNotEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Text(
                        'Consultation uniquement. Votre rôle ne permet pas de modifier ces fiches.',
                      ),
                    ),
                  if (_error != null)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.error_outline),
                        title: Text(_error!),
                        trailing: TextButton(
                          onPressed: () => _loadRecords(reset: true),
                          child: const Text('Réessayer'),
                        ),
                      ),
                    ),
                  if (_loading && _catalog != null)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  if (!_loading && _error == null && _records.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 24),
                      child: Text('Aucune fiche pour le moment.'),
                    ),
                  for (final record in _records)
                    Card(
                      margin: const EdgeInsets.only(top: 10),
                      child: ListTile(
                        title: Text(record['title']?.toString() ?? 'Fiche'),
                        subtitle: Text(
                          [
                            _recordLabel(
                              record['record_type']?.toString() ?? '',
                            ),
                            _summary(
                              Map<String, dynamic>.from(
                                record['data'] as Map? ?? const {},
                              ),
                            ),
                          ].where((part) => part.isNotEmpty).join('\n'),
                        ),
                        isThreeLine: _summary(
                          Map<String, dynamic>.from(
                            record['data'] as Map? ?? const {},
                          ),
                        ).isNotEmpty,
                        trailing: widget.canWrite
                            ? PopupMenuButton<String>(
                                tooltip: 'Actions sur la fiche',
                                onSelected: (action) {
                                  final matches = _modules.where(
                                    (item) =>
                                        item['code'] == record['record_type'],
                                  );
                                  final module = matches.isEmpty
                                      ? null
                                      : matches.first;
                                  if (action == 'edit' && module != null) {
                                    _editRecord(record, module);
                                  } else if (action == 'archive') {
                                    _archiveRecord(record);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Modifier'),
                                  ),
                                  PopupMenuItem(
                                    value: 'archive',
                                    child: Text('Archiver'),
                                  ),
                                ],
                              )
                            : null,
                      ),
                    ),
                  if (_hasMore)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: OutlinedButton(
                        onPressed: _loadingMore
                            ? null
                            : () => _loadRecords(reset: false, more: true),
                        child: _loadingMore
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Charger plus'),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _DomainRecordFormDialog extends StatefulWidget {
  const _DomainRecordFormDialog({
    required this.module,
    this.initialTitle = '',
    this.initialData,
  });

  final Map<String, dynamic> module;
  final String initialTitle;
  final Map<String, dynamic>? initialData;

  @override
  State<_DomainRecordFormDialog> createState() =>
      _DomainRecordFormDialogState();
}

class _DomainRecordFormDialogState extends State<_DomainRecordFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController = TextEditingController(
    text: widget.initialTitle,
  );
  late final Map<String, dynamic> _data = _copyMap(widget.initialData ?? {});
  String? _formError;

  Map<String, dynamic> get _rootSchema =>
      Map<String, dynamic>.from(widget.module['schema'] as Map? ?? const {});

  Map<String, dynamic> get _definitions =>
      Map<String, dynamic>.from(_rootSchema[r'$defs'] as Map? ?? const {});

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Map<String, dynamic> _copyMap(Map<String, dynamic> value) =>
      (jsonDecode(jsonEncode(value)) as Map).cast<String, dynamic>();

  Map<String, dynamic> _resolve(Map<String, dynamic> schema) {
    final variants = schema['anyOf'];
    if (variants is List) {
      final nonNullVariants = variants
          .whereType<Map>()
          .cast<Map<String, dynamic>>()
          .where((variant) => variant['type'] != 'null');
      final nonNull = nonNullVariants.isEmpty ? null : nonNullVariants.first;
      if (nonNull != null) {
        return {
          ...nonNull,
          if (schema['title'] != null) 'title': schema['title'],
        };
      }
    }
    final ref = schema[r'$ref'];
    if (ref is String && ref.startsWith(r'#/$defs/')) {
      final definition = _definitions[ref.split('/').last];
      if (definition is Map) {
        return {
          ...Map<String, dynamic>.from(definition),
          if (schema['title'] != null) 'title': schema['title'],
        };
      }
    }
    return schema;
  }

  dynamic _valueAt(List<Object> path) {
    dynamic value = _data;
    for (final part in path) {
      if (part is String && value is Map) {
        value = value[part];
      } else if (part is int && value is List && part < value.length) {
        value = value[part];
      } else {
        return null;
      }
    }
    return value;
  }

  void _setValue(List<Object> path, dynamic value) {
    if (path.isEmpty) return;
    dynamic parent = _data;
    for (final part in path.take(path.length - 1)) {
      if (part is String && parent is Map) {
        parent = parent[part];
      } else if (part is int && parent is List && part < parent.length) {
        parent = parent[part];
      } else {
        return;
      }
    }
    final last = path.last;
    if (last is String && parent is Map) {
      parent[last] = value;
    } else if (last is int && parent is List && last < parent.length) {
      parent[last] = value;
    }
  }

  dynamic _defaultValue(Map<String, dynamic> schema) {
    final resolved = _resolve(schema);
    if (resolved.containsKey('default')) return resolved['default'];
    if (resolved['type'] == 'array') return <dynamic>[];
    if (resolved['type'] == 'object') return <String, dynamic>{};
    return null;
  }

  Map<String, dynamic> _emptyObject(Map<String, dynamic> schema) {
    final result = <String, dynamic>{};
    final properties = _resolve(schema)['properties'];
    if (properties is Map) {
      for (final entry in properties.entries) {
        final field = Map<String, dynamic>.from(entry.value as Map);
        final value = _defaultValue(field);
        if (value != null) result[entry.key.toString()] = value;
      }
    }
    return result;
  }

  String? _missingRequired(
    Map<String, dynamic> schema,
    dynamic value, [
    String prefix = '',
  ]) {
    final resolved = _resolve(schema);
    if (resolved['type'] == 'object' && resolved['properties'] is Map) {
      final properties = Map<String, dynamic>.from(
        resolved['properties'] as Map,
      );
      final required = (resolved['required'] as List<dynamic>? ?? [])
          .cast<String>();
      final object = value is Map ? value : const <String, dynamic>{};
      for (final entry in properties.entries) {
        final name = entry.key;
        final childSchema = Map<String, dynamic>.from(entry.value as Map);
        final childValue = object[name];
        if (required.contains(name) &&
            (childValue == null ||
                childValue is String && childValue.trim().isEmpty ||
                childValue is List &&
                    childValue.length <
                        (_resolve(childSchema)['minItems'] as int? ?? 0))) {
          return 'Le champ « ${_fieldLabel(name)} » est requis.';
        }
        if (childValue == null && !required.contains(name)) continue;
        final nestedError = _missingRequired(
          childSchema,
          childValue,
          '$prefix${_fieldLabel(name)} · ',
        );
        if (nestedError != null) return nestedError;
      }
    } else if (resolved['type'] == 'array' && value is List) {
      final minimum = resolved['minItems'] as int? ?? 0;
      if (value.length < minimum) {
        return 'Ajoutez au moins $minimum élément(s) dans « $prefix ».'.trim();
      }
      final itemSchema = resolved['items'];
      if (itemSchema is Map) {
        for (var index = 0; index < value.length; index++) {
          final error = _missingRequired(
            Map<String, dynamic>.from(itemSchema),
            value[index],
            '$prefix${index + 1} · ',
          );
          if (error != null) return error;
        }
      }
    }
    return null;
  }

  Widget _fields(Map<String, dynamic> schema, List<Object> path) {
    final resolved = _resolve(schema);
    final properties = resolved['properties'];
    if (properties is! Map) return const SizedBox.shrink();
    final required = (resolved['required'] as List<dynamic>? ?? [])
        .cast<String>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: properties.entries.map((entry) {
        final name = entry.key.toString();
        final childSchema = Map<String, dynamic>.from(entry.value as Map);
        final childPath = [...path, name];
        if (_valueAt(childPath) == null) {
          final initial = _defaultValue(childSchema);
          if (initial != null) _setValue(childPath, initial);
        }
        return _field(name, childSchema, childPath, required.contains(name));
      }).toList(),
    );
  }

  Widget _field(
    String name,
    Map<String, dynamic> schema,
    List<Object> path,
    bool required,
  ) {
    final resolved = _resolve(schema);
    final label = _fieldLabel(name);
    final description = resolved['description']?.toString();
    final type = resolved['type']?.toString();
    final value = _valueAt(path);
    final enumValues = resolved['enum'];
    if (enumValues is List && enumValues.isNotEmpty) {
      final options = enumValues.map((item) => item.toString()).toList();
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<String>(
          key: ValueKey('domain-field-${path.join('.')}'),
          initialValue: value?.toString(),
          decoration: InputDecoration(
            labelText: label,
            helperText: description,
            border: const OutlineInputBorder(),
          ),
          items: options
              .map(
                (item) => DropdownMenuItem(
                  value: item,
                  child: Text(_enumLabel(item)),
                ),
              )
              .toList(),
          validator: (item) => required && item == null ? 'Champ requis' : null,
          onChanged: (item) => setState(() => _setValue(path, item)),
          onSaved: (item) => _setValue(path, item),
        ),
      );
    }
    if (type == 'boolean') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<bool?>(
          key: ValueKey('domain-field-${path.join('.')}'),
          initialValue: value as bool?,
          decoration: InputDecoration(
            labelText: required ? '$label *' : label,
            helperText: description,
            border: const OutlineInputBorder(),
          ),
          items: [
            const DropdownMenuItem<bool?>(
              value: null,
              child: Text('Choisir une réponse'),
            ),
            const DropdownMenuItem<bool?>(value: true, child: Text('Oui')),
            const DropdownMenuItem<bool?>(value: false, child: Text('Non')),
          ],
          validator: (answer) =>
              required && answer == null ? 'Choisissez Oui ou Non' : null,
          onChanged: (answer) => setState(() => _setValue(path, answer)),
          onSaved: (answer) => _setValue(path, answer),
        ),
      );
    }
    if (type == 'object') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: ExpansionTile(
          title: Text(label),
          subtitle: description == null ? null : Text(description),
          initiallyExpanded: true,
          children: [_fields(resolved, path)],
        ),
      );
    }
    if (type == 'array') {
      final itemSchemaRaw = resolved['items'];
      final itemSchema = itemSchemaRaw is Map
          ? Map<String, dynamic>.from(itemSchemaRaw)
          : <String, dynamic>{'type': 'string'};
      final itemResolved = _resolve(itemSchema);
      final current = _valueAt(path) is List
          ? List<dynamic>.from(_valueAt(path) as List)
          : <dynamic>[];
      if (itemResolved['type'] == 'object') {
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (description != null) Text(description),
                for (var index = 0; index < current.length; index++)
                  Card(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text('$label ${index + 1}')),
                              IconButton(
                                tooltip: 'Retirer',
                                onPressed: () => setState(() {
                                  current.removeAt(index);
                                  _setValue(path, current);
                                }),
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                            ],
                          ),
                          _fields(itemResolved, [...path, index]),
                        ],
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() {
                      current.add(_emptyObject(itemResolved));
                      _setValue(path, current);
                    }),
                    icon: const Icon(Icons.add),
                    label: Text('Ajouter un élément à $label'),
                  ),
                ),
              ],
            ),
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          key: ValueKey('domain-field-${path.join('.')}'),
          initialValue: current.map((item) => item.toString()).join('\n'),
          minLines: 1,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: label,
            helperText: description ?? 'Une valeur par ligne',
            border: const OutlineInputBorder(),
          ),
          validator: (text) => required && (text == null || text.trim().isEmpty)
              ? 'Champ requis'
              : null,
          onSaved: (text) {
            final items = (text ?? '')
                .split('\n')
                .map((item) => item.trim())
                .where((item) => item.isNotEmpty)
                .toList();
            _setValue(path, items);
          },
        ),
      );
    }
    final format = resolved['format']?.toString();
    final numeric = type == 'integer' || type == 'number';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        key: ValueKey('domain-field-${path.join('.')}'),
        initialValue: value?.toString() ?? '',
        keyboardType: numeric
            ? TextInputType.numberWithOptions(
                decimal: type == 'number',
                signed: true,
              )
            : format == 'date' || format == 'date-time'
                ? TextInputType.datetime
                : TextInputType.text,
        minLines: type == 'string' && (resolved['maxLength'] as int? ?? 0) > 500
            ? 2
            : 1,
        maxLines: type == 'string' && (resolved['maxLength'] as int? ?? 0) > 500
            ? 4
            : 1,
        decoration: InputDecoration(
          labelText: required ? '$label *' : label,
          helperText:
              description ??
              (format == 'date'
                  ? 'Format AAAA-MM-JJ'
                  : format == 'date-time'
                      ? 'Format AAAA-MM-JJTHH:MM:SSZ'
                      : null),
          border: const OutlineInputBorder(),
        ),
        validator: (text) {
          final input = text?.trim() ?? '';
          if (required && input.isEmpty) return 'Champ requis';
          if (numeric &&
              input.isNotEmpty &&
              (type == 'integer'
                  ? int.tryParse(input) == null
                  : num.tryParse(input) == null)) {
            return 'Saisissez un nombre valide';
          }
          final minimum = resolved['minLength'] as int? ?? 0;
          if (input.isNotEmpty && input.length < minimum) {
            return 'Saisissez au moins $minimum caractères';
          }
          return null;
        },
        onSaved: (text) {
          final input = text?.trim() ?? '';
          if (input.isEmpty) {
            _setValue(path, null);
          } else if (type == 'integer') {
            _setValue(path, int.tryParse(input));
          } else if (type == 'number') {
            _setValue(path, num.tryParse(input));
          } else {
            _setValue(path, input);
          }
        },
      ),
    );
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();
    final missing = _missingRequired(_rootSchema, _data);
    if (missing != null) {
      setState(() => _formError = missing);
      return;
    }
    final title = _titleController.text.trim();
    if (title.isEmpty) return;
    Navigator.pop(context, _DomainRecordDraft(title: title, data: _data));
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.module['label']?.toString() ?? 'Fiche métier';
    return AlertDialog(
      title: Text(
        widget.initialTitle.isEmpty ? 'Nouvelle fiche' : 'Modifier la fiche',
      ),
      content: ResponsiveDialogBody(
        maxWidth: 560,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                TextFormField(
                  key: const ValueKey('domain-record-title'),
                  controller: _titleController,
                  maxLength: 160,
                  decoration: const InputDecoration(
                    labelText: 'Titre de la fiche *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Le titre est requis'
                      : null,
                ),
                _fields(_rootSchema, const []),
                if (_formError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _formError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Enregistrer')),
      ],
    );
  }
}

class _DomainRecordDraft {
  const _DomainRecordDraft({required this.title, required this.data});
  final String title;
  final Map<String, dynamic> data;
}

class _DomainRequestException implements Exception {
  const _DomainRequestException(this.message);
  final String message;
}

String _fieldLabel(String key) =>
    const {
      'display_name': 'Nom / dénomination',
      'participant_name': 'Participant',
      'phone_number': 'Téléphone',
      'joined_on': 'Date d’adhésion',
      'category': 'Catégorie / source',
      'amount': 'Montant',
      'paid_on': 'Payé le',
      'period_start': 'Début de période',
      'period_end': 'Fin de période',
      'cycle_code': 'Code du cycle',
      'period_number': 'Numéro de période',
      'mode': 'Mode de désignation',
      'contribution_amount': 'Cotisation par participant',
      'frequency': 'Fréquence',
      'starts_on': 'Début du cycle',
      'total_periods': 'Nombre de périodes',
      'members': 'Participants du cycle',
      'beneficiary_order': 'Ordre des bénéficiaires',
      'recipient_name': 'Bénéficiaire',
      'payout_amount': 'Montant du versement',
      'expected_amount': 'Pot attendu',
      'collected_amount': 'Cotisations reçues',
      'rule_name': 'Nom de la formule',
      'method': 'Formule de partage',
      'reserve_percentage': 'Part mise en réserve (%)',
      'custom_shares': 'Parts personnalisées',
      'percentage': 'Pourcentage',
      'profit_amount': 'Bénéfice à répartir',
      'occurred_at': 'Date du bénéfice',
      'allocations': 'Parts calculées',
      'distributed_amount': 'Montant distribué',
      'reserve_amount': 'Montant en réserve',
      'status': 'Statut',
      'notes': 'Notes',
      'note': 'Note',
      'planned_amount': 'Montant prévu',
      'currency_code': 'Devise',
      'assigned_member_id': 'Membre assigné',
      'due_at': 'Échéance',
      'company_name': 'Entreprise',
      'email': 'E-mail',
      'plot_id': 'Parcelle',
      'crop_cycle_id': 'Cycle de culture',
      'sowing_date': 'Date de semis',
      'expected_harvest_date': 'Récolte prévue',
      'harvested_at': 'Date de récolte',
      'species_code': 'Code espèce',
      'species_name': 'Espèce',
      'identification': 'Identifiant',
      'birth_date': 'Date de naissance',
      'acquired_date': 'Date d’acquisition',
      'parent_ids': 'Parents (un identifiant par ligne)',
      'observed_at': 'Date d’observation',
      'checked_at': 'Date du contrôle',
      'animal_id': 'Animal',
      'group_id': 'Lot',
      'room_id': 'Chambre',
      'arrival_date': 'Date d’arrivée',
      'departure_date': 'Date de départ',
      'guest_name': 'Nom du client',
      'nightly_rate': 'Tarif par nuit',
      'customer_name': 'Nom du client',
      'customer_phone': 'Téléphone du client',
      'pickup_address': 'Adresse de prise en charge',
      'delivery_address': 'Adresse de livraison',
      'package_description': 'Contenu ou description du colis',
      'delivery_fee': 'Frais de livraison',
      'scheduled_for': 'Livraison prévue le',
      'delivered_at': 'Livrée le',
      'courier_name': 'Nom du livreur',
      'courier_phone': 'Téléphone du livreur',
      'shipping_method': 'Mode de transport',
      'origin_country': 'Pays de départ (code ISO)',
      'destination_country': 'Pays de destination (code ISO)',
      'shipment_id': 'Expédition',
      'exchange_rate_to_xof': 'Taux vers XOF saisi',
      'incurred_at': 'Date du coût',
      'storage_reference': 'Référence du document stocké',
      'quantity': 'Quantité',
      'unit': 'Unité',
      'price': 'Prix',
      'title': 'Titre',
      'reference': 'Référence',
    }[key] ??
    key
        .replaceAll('_', ' ')
        .replaceFirstMapped(
          RegExp(r'^[a-z]'),
          (match) => match.group(0)!.toUpperCase(),
        );

String _enumLabel(String value) =>
    const {
      'membership_fee': 'Droit d’adhésion',
      'regular': 'Cotisation régulière',
      'special': 'Cotisation spéciale',
      'tontine': 'Cotisation de tontine',
      'fixed_order': 'Ordre fixe',
      'choose_each_period': 'Choix à chaque période',
      'weekly': 'Hebdomadaire',
      'monthly': 'Mensuelle',
      'equal': 'Part égale',
      'contribution_weighted': 'Selon les cotisations',
      'custom_percentages': 'Pourcentages personnalisés',
      'inactive': 'Inactif',
      'active': 'Actif',
      'planned': 'Prévu',
      'paid': 'Versé',
      'completed': 'Terminé',
      'cancelled': 'Annulé',
      'chores': 'Tâches ménagères',
      'shopping': 'Courses',
      'maintenance': 'Entretien',
      'care': 'Soins',
      'other': 'Autre',
      'open': 'Ouvert',
      'in_progress': 'En cours',
      'done': 'Terminé',
      'harvested': 'Récolté',
      'female': 'Femelle',
      'male': 'Mâle',
      'unknown': 'Inconnu',
      'available': 'Disponible',
      'out_of_service': 'Hors service',
      'urgent': 'Urgent',
      'low': 'Faible',
      'normal': 'Normal',
      'high': 'Élevé',
      'import': 'Importation',
      'export': 'Exportation',
      'road': 'Route',
      'air': 'Aérien',
      'sea': 'Maritime',
      'rail': 'Ferroviaire',
      'confirmed': 'Confirmé',
      'pending': 'À préparer',
      'assigned': 'Affectée',
      'picked_up': 'Récupérée',
      'in_transit': 'En transit',
      'delivered': 'Livré',
    }[value] ??
    value.replaceAll('_', ' ');
