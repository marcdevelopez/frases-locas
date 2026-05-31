import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const FrasesLocasApp());
}

class FrasesLocasApp extends StatelessWidget {
  const FrasesLocasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Frases Locas',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const FrasesLocasHomePage(),
    );
  }
}

class BatchHistoryItem {
  BatchHistoryItem({required this.createdAt, required this.phrases});

  final DateTime createdAt;
  final List<String> phrases;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'createdAt': createdAt.toIso8601String(),
      'phrases': phrases,
    };
  }

  factory BatchHistoryItem.fromJson(Map<String, dynamic> json) {
    final String createdAtRaw = json['createdAt']?.toString() ?? '';
    final dynamic phrasesRaw = json['phrases'];
    final List<String> phrases = phrasesRaw is List
        ? phrasesRaw.whereType<String>().toList()
        : <String>[];

    return BatchHistoryItem(
      createdAt: DateTime.tryParse(createdAtRaw) ?? DateTime.now(),
      phrases: phrases,
    );
  }
}

class FrasesLocasHomePage extends StatefulWidget {
  const FrasesLocasHomePage({super.key});

  @override
  State<FrasesLocasHomePage> createState() => _FrasesLocasHomePageState();
}

class _FrasesLocasHomePageState extends State<FrasesLocasHomePage> {
  static const String _historyKey = 'frases_locas_history_v1';
  static const int _maxHistoryItems = 20;

  final TextEditingController _namesController = TextEditingController();
  final TextEditingController _verbsController = TextEditingController();
  final TextEditingController _adverbsController = TextEditingController();
  final TextEditingController _placesController = TextEditingController();

  int _phraseCount = 3;
  List<String> _phrases = <String>[];
  int _currentPhraseIndex = 0;
  List<BatchHistoryItem> _history = <BatchHistoryItem>[];
  bool _historyLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _namesController.dispose();
    _verbsController.dispose();
    _adverbsController.dispose();
    _placesController.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_historyKey);

    if (raw == null || raw.isEmpty) {
      if (!mounted) {
        return;
      }
      setState(() {
        _historyLoaded = true;
      });
      return;
    }

    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! List) {
        throw const FormatException('History must be a list.');
      }

      final List<BatchHistoryItem> parsed = <BatchHistoryItem>[];
      for (final dynamic item in decoded) {
        if (item is Map) {
          final Map<String, dynamic> mapped = item.map(
            (dynamic key, dynamic value) =>
                MapEntry<String, dynamic>(key.toString(), value),
          );
          final BatchHistoryItem entry = BatchHistoryItem.fromJson(mapped);
          if (entry.phrases.isNotEmpty) {
            parsed.add(entry);
          }
        }
      }

      if (!mounted) {
        return;
      }
      setState(() {
        _history = parsed;
        _historyLoaded = true;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _history = <BatchHistoryItem>[];
        _historyLoaded = true;
      });
    }
  }

  Future<void> _persistHistory() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String payload = jsonEncode(
      _history.map((BatchHistoryItem item) => item.toJson()).toList(),
    );
    await prefs.setString(_historyKey, payload);
  }

  Future<void> _clearHistory() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyKey);
    if (!mounted) {
      return;
    }
    setState(() {
      _history = <BatchHistoryItem>[];
    });
  }

  void _addBatchToHistory(List<String> generatedPhrases) {
    final BatchHistoryItem item = BatchHistoryItem(
      createdAt: DateTime.now(),
      phrases: generatedPhrases,
    );

    final List<BatchHistoryItem> updated = <BatchHistoryItem>[
      item,
      ..._history,
    ];
    if (updated.length > _maxHistoryItems) {
      updated.removeRange(_maxHistoryItems, updated.length);
    }

    setState(() {
      _history = updated;
    });
    _persistHistory();
  }

  List<String> _tokenize(String raw) {
    return raw
        .split(RegExp(r'[\n,;]+'))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();
  }

  String _normalize(String value) {
    return value.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  bool _hasDuplicates(List<String> values) {
    final Set<String> seen = <String>{};
    for (final String value in values) {
      final String normalized = _normalize(value);
      if (!seen.add(normalized)) {
        return true;
      }
    }
    return false;
  }

  bool _hasCrossCategoryCollisions(List<List<String>> groups) {
    final Set<String> seen = <String>{};
    for (final List<String> group in groups) {
      for (final String value in group) {
        final String normalized = _normalize(value);
        if (!seen.add(normalized)) {
          return true;
        }
      }
    }
    return false;
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _generateBatch() {
    final List<String> names = _tokenize(_namesController.text);
    final List<String> verbs = _tokenize(_verbsController.text);
    final List<String> adverbs = _tokenize(_adverbsController.text);
    final List<String> places = _tokenize(_placesController.text);

    final int expectedNames = _phraseCount * 2;

    if (names.length != expectedNames ||
        verbs.length != _phraseCount ||
        adverbs.length != _phraseCount ||
        places.length != _phraseCount) {
      _showError(
        'Necesitas $expectedNames nombres, '
        '${_phraseCount} verbos, '
        '${_phraseCount} adverbios y '
        '${_phraseCount} lugares.',
      );
      return;
    }

    if (_hasDuplicates(names) ||
        _hasDuplicates(verbs) ||
        _hasDuplicates(adverbs) ||
        _hasDuplicates(places)) {
      _showError('No puede haber elementos repetidos dentro de una categoria.');
      return;
    }

    if (_hasCrossCategoryCollisions(<List<String>>[
      names,
      verbs,
      adverbs,
      places,
    ])) {
      _showError('No puede repetirse el mismo texto entre categorias.');
      return;
    }

    final Random random = Random();
    final List<String> shuffledNames = List<String>.from(names)
      ..shuffle(random);
    final List<String> shuffledVerbs = List<String>.from(verbs)
      ..shuffle(random);
    final List<String> shuffledAdverbs = List<String>.from(adverbs)
      ..shuffle(random);
    final List<String> shuffledPlaces = List<String>.from(places)
      ..shuffle(random);

    final List<String> generated = <String>[];
    for (int i = 0; i < _phraseCount; i++) {
      final String n1 = shuffledNames[i * 2];
      final String n2 = shuffledNames[i * 2 + 1];
      final String verb = shuffledVerbs[i];
      final String adverb = shuffledAdverbs[i];
      final String place = shuffledPlaces[i];
      generated.add(_formatPhrase(n1, verb, n2, adverb, place));
    }

    setState(() {
      _phrases = generated;
      _currentPhraseIndex = 0;
    });
    _addBatchToHistory(generated);
  }

  String _formatPhrase(
    String n1,
    String verb,
    String n2,
    String adverb,
    String place,
  ) {
    final String phrase = '$n1 $verb a $n2 $adverb en $place.'.replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    return phrase[0].toUpperCase() + phrase.substring(1).trim();
  }

  String _formatDateTime(DateTime dateTime) {
    final String day = dateTime.day.toString().padLeft(2, '0');
    final String month = dateTime.month.toString().padLeft(2, '0');
    final String year = dateTime.year.toString();
    final String hour = dateTime.hour.toString().padLeft(2, '0');
    final String minute = dateTime.minute.toString().padLeft(2, '0');
    return '$day/$month/$year $hour:$minute';
  }

  void _restoreBatch(BatchHistoryItem item) {
    setState(() {
      _phrases = List<String>.from(item.phrases);
      _currentPhraseIndex = 0;
      _phraseCount = item.phrases.length;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tanda cargada desde historial.')),
    );
  }

  void _nextPhrase() {
    if (_phrases.isEmpty) {
      return;
    }
    if (_currentPhraseIndex < _phrases.length - 1) {
      setState(() {
        _currentPhraseIndex++;
      });
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Fin de la tanda.')));
    }
  }

  Widget _buildCategoryField({
    required String title,
    required String helper,
    required TextEditingController controller,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        minLines: 3,
        maxLines: 5,
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          labelText: title,
          helperText: helper,
        ),
      ),
    );
  }

  Widget _buildHistorySection() {
    if (!_historyLoaded) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Historial local',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextButton(
                  onPressed: _history.isEmpty ? null : _clearHistory,
                  child: const Text('Limpiar'),
                ),
              ],
            ),
            if (_history.isEmpty)
              const Text('Todavia no hay tandas guardadas.')
            else
              ..._history.map((BatchHistoryItem item) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Tanda de ${item.phrases.length} frases'),
                  subtitle: Text(_formatDateTime(item.createdAt)),
                  trailing: TextButton(
                    onPressed: () => _restoreBatch(item),
                    child: const Text('Cargar'),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int requiredNames = _phraseCount * 2;

    return Scaffold(
      appBar: AppBar(title: const Text('Frases Locas')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'MVP rapido: carga los datos, genera y avanza frase por frase.',
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Cantidad de frases (N)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Row(
                        children: <Widget>[
                          IconButton(
                            onPressed: _phraseCount > 1
                                ? () {
                                    setState(() {
                                      _phraseCount--;
                                    });
                                  }
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Text(
                            '$_phraseCount',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          IconButton(
                            onPressed: () {
                              setState(() {
                                _phraseCount++;
                              });
                            },
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                      Text(
                        'Necesitas: $requiredNames nombres, '
                        '$_phraseCount verbos, '
                        '$_phraseCount adverbios y '
                        '$_phraseCount lugares.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _buildCategoryField(
                title: 'Nombres',
                helper: 'Uno por linea (total: $requiredNames).',
                controller: _namesController,
              ),
              _buildCategoryField(
                title: 'Verbos',
                helper: 'Uno por linea (total: $_phraseCount).',
                controller: _verbsController,
              ),
              _buildCategoryField(
                title: 'Adverbios',
                helper: 'Uno por linea (total: $_phraseCount).',
                controller: _adverbsController,
              ),
              _buildCategoryField(
                title: 'Lugares',
                helper: 'Uno por linea (total: $_phraseCount).',
                controller: _placesController,
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _generateBatch,
                  icon: const Icon(Icons.casino_outlined),
                  label: const Text('Generar tanda'),
                ),
              ),
              const SizedBox(height: 16),
              _buildHistorySection(),
              if (_phrases.isNotEmpty) ...<Widget>[
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 12),
                Text(
                  'Frase ${_currentPhraseIndex + 1}/${_phrases.length}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      _phrases[_currentPhraseIndex],
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _nextPhrase,
                    child: const Text('Siguiente'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
