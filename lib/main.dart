import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

const Color _brandPrimary = Color(0xFF5F11D1);
const Color _brandBackground = Color(0xFFEFEBF7);
const Color _brandSurface = Color(0xFFF6F1FF);
const Color _brandOnSurface = Color(0xFF24183D);

void main() {
  runApp(const FrasesLocasApp());
}

class FrasesLocasApp extends StatelessWidget {
  const FrasesLocasApp({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: _brandPrimary,
      brightness: Brightness.light,
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Frases Locas',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: _brandBackground,
        appBarTheme: const AppBarTheme(
          backgroundColor: _brandPrimary,
          foregroundColor: Colors.white,
        ),
        cardTheme: const CardThemeData(
          color: _brandSurface,
          elevation: 1.2,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _brandPrimary,
            foregroundColor: Colors.white,
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(),
        ),
        chipTheme: const ChipThemeData(
          backgroundColor: _brandSurface,
          side: BorderSide(color: Color(0xFFB8A9D6)),
          labelStyle: TextStyle(color: _brandOnSurface),
          deleteIconColor: Color(0xFF5E4A86),
        ),
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: _brandPrimary,
          linearTrackColor: Color(0xFFD7CCE9),
        ),
      ),
      home: const FrasesLocasHomePage(),
    );
  }
}

enum _InputStage { names, verbs, adverbs, places, ready }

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
    final dynamic phrasesRaw = json['phrases'];
    final List<String> parsedPhrases = phrasesRaw is List
        ? phrasesRaw.whereType<String>().toList()
        : <String>[];

    return BatchHistoryItem(
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      phrases: parsedPhrases,
    );
  }
}

class _VerbSpec {
  const _VerbSpec({required this.verbText, required this.link});

  final String verbText;
  final String link;
}

class FrasesLocasHomePage extends StatefulWidget {
  const FrasesLocasHomePage({super.key});

  @override
  State<FrasesLocasHomePage> createState() => _FrasesLocasHomePageState();
}

class _FrasesLocasHomePageState extends State<FrasesLocasHomePage> {
  static const String _historyKey = 'frases_locas_history_v1';
  static const int _maxHistoryItems = 20;

  final TextEditingController _inputController = TextEditingController();
  final stt.SpeechToText _speechToText = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  int _phraseCount = 2;
  List<String> _names = <String>[];
  List<String> _verbs = <String>[];
  List<String> _adverbs = <String>[];
  List<String> _places = <String>[];

  List<String> _phrases = <String>[];
  int _currentPhraseIndex = 0;

  bool _speechEnabled = false;
  bool _isListening = false;
  bool _historyLoaded = false;
  List<BatchHistoryItem> _history = <BatchHistoryItem>[];

  int get _requiredNames => _phraseCount * 2;

  _InputStage get _inputStage {
    if (_names.length < _requiredNames) {
      return _InputStage.names;
    }
    if (_verbs.length < _phraseCount) {
      return _InputStage.verbs;
    }
    if (_adverbs.length < _phraseCount) {
      return _InputStage.adverbs;
    }
    if (_places.length < _phraseCount) {
      return _InputStage.places;
    }
    return _InputStage.ready;
  }

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _initSpeech();
    _initTts();
  }

  @override
  void dispose() {
    _stopListening();
    _tts.stop();
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _initSpeech() async {
    final bool enabled = await _speechToText.initialize(
      onStatus: (String status) {
        if (!mounted) {
          return;
        }
        if (status == 'done' || status == 'notListening') {
          setState(() {
            _isListening = false;
          });
        }
      },
      onError: (_) {
        if (!mounted) {
          return;
        }
        setState(() {
          _isListening = false;
        });
      },
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _speechEnabled = enabled;
    });
  }

  Future<void> _initTts() async {
    await _tts.setLanguage('es-ES');
    await _tts.setSpeechRate(0.45);
    await _tts.setPitch(1.0);
  }

  Future<void> _startListening() async {
    if (!_speechEnabled || _isListening) {
      return;
    }
    setState(() {
      _isListening = true;
    });
    await _speechToText.listen(
      localeId: 'es_ES',
      listenFor: const Duration(seconds: 20),
      pauseFor: const Duration(seconds: 3),
      partialResults: true,
      onResult: (result) {
        if (!mounted || !_isListening) {
          return;
        }
        setState(() {
          _inputController.text = result.recognizedWords;
          _inputController.selection = TextSelection.fromPosition(
            TextPosition(offset: _inputController.text.length),
          );
          if (result.finalResult) {
            _isListening = false;
          }
        });
      },
    );
  }

  Future<void> _stopListening() async {
    if (!_isListening) {
      return;
    }
    if (mounted) {
      setState(() {
        _isListening = false;
      });
    }
    await _speechToText.stop();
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
        throw const FormatException('History must be a list');
      }
      final List<BatchHistoryItem> parsed = decoded
          .whereType<Map>()
          .map(
            (Map item) => BatchHistoryItem.fromJson(
              item.map(
                (dynamic key, dynamic value) =>
                    MapEntry<String, dynamic>(key.toString(), value),
              ),
            ),
          )
          .where((BatchHistoryItem item) => item.phrases.isNotEmpty)
          .toList();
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

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _stripDiacritics(String input) {
    const Map<String, String> replacements = <String, String>{
      'á': 'a',
      'à': 'a',
      'ä': 'a',
      'â': 'a',
      'é': 'e',
      'è': 'e',
      'ë': 'e',
      'ê': 'e',
      'í': 'i',
      'ì': 'i',
      'ï': 'i',
      'î': 'i',
      'ó': 'o',
      'ò': 'o',
      'ö': 'o',
      'ô': 'o',
      'ú': 'u',
      'ù': 'u',
      'ü': 'u',
      'û': 'u',
    };
    String result = input;
    replacements.forEach((String key, String value) {
      result = result.replaceAll(key, value);
    });
    return result;
  }

  String _normalize(String value) {
    final String collapsed = value.toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    return _stripDiacritics(collapsed).trim();
  }

  List<String> _allInputTokens() {
    return <String>[..._names, ..._verbs, ..._adverbs, ..._places];
  }

  String _sanitizeByStage(_InputStage stage, String rawValue) {
    switch (stage) {
      case _InputStage.names:
        return _formatName(rawValue);
      case _InputStage.verbs:
        return _sanitizeVerbInput(rawValue);
      case _InputStage.adverbs:
        return _sanitizeAdverbInput(rawValue);
      case _InputStage.places:
        return _sanitizePlaceInput(rawValue);
      case _InputStage.ready:
        return rawValue.trim();
    }
  }

  String _stripTrailingPunctuation(String value) {
    return value.replaceAll(RegExp(r'[.,;:!?]+$'), '').trim();
  }

  String _sanitizeVerbInput(String rawValue) {
    String value = _normalize(_stripTrailingPunctuation(rawValue));
    if (value.isEmpty) {
      return value;
    }

    final Set<String> links = <String>{'a', 'con', 'de', 'para', 'sin'};
    final List<String> tokens = value.split(' ');
    while (tokens.length > 1 && links.contains(tokens.last)) {
      tokens.removeLast();
    }
    value = tokens.join(' ').trim();
    if (value.isEmpty) {
      return value;
    }

    final List<String> parts = value.split(' ');
    if (_isReflexivePronoun(parts.first) && parts.length > 1) {
      final int verbIdx = _findVerbTokenIndex(parts, start: 1);
      if (verbIdx != -1) {
        final String infinitive = _guessInfinitiveFromForm(parts[verbIdx]);
        final List<String> tail = parts.sublist(verbIdx + 1);
        if (tail.isEmpty) {
          return '${infinitive}se';
        }
        return '${infinitive}se ${tail.join(' ')}';
      }
    }

    if (_looksInfinitive(value)) {
      return value;
    }

    return _guessInfinitiveFromForm(value);
  }

  String _sanitizeAdverbInput(String rawValue) {
    final String value = _stripTrailingPunctuation(rawValue).trim();
    return value.toLowerCase();
  }

  String _sanitizePlaceInput(String rawValue) {
    String value = _stripTrailingPunctuation(rawValue).trim();
    if (value.isEmpty) {
      return value;
    }

    final String normalized = _normalize(value);
    if (_startsWithPlaceLocution(normalized)) {
      return value.toLowerCase();
    }

    if (_startsWithAny(normalized, <String>[
      'donde ',
      'adonde ',
      'dondequiera ',
    ])) {
      return value.toLowerCase();
    }

    if (normalized.startsWith('en ') && normalized.length > 3) {
      value = value.substring(3).trim();
    }

    return value.toLowerCase();
  }

  Future<void> _addCurrentInput() async {
    await _stopListening();

    final _InputStage stage = _inputStage;
    if (stage == _InputStage.ready) {
      _showError('Ya tienes todos los datos para generar la tanda.');
      return;
    }

    final String rawValue = _inputController.text.trim();
    if (rawValue.isEmpty) {
      _showError('Escribe o dicta un valor antes de anadir.');
      return;
    }

    final String finalValue = _sanitizeByStage(stage, rawValue);
    if (finalValue.isEmpty) {
      _showError('No se pudo usar esa entrada. Prueba con otra.');
      return;
    }

    final String normalized = _normalize(finalValue);
    final List<String> targetList = _listByStage(stage);
    final bool duplicateInCategory = targetList.any(
      (String token) => _normalize(token) == normalized,
    );
    if (duplicateInCategory) {
      _showError('Ese valor ya existe en esta categoria.');
      return;
    }

    final bool collisionWithOtherCategory = _allInputTokens().any(
      (String token) => _normalize(token) == normalized,
    );
    if (collisionWithOtherCategory) {
      _showError('Ese texto ya existe en otra categoria.');
      return;
    }

    setState(() {
      targetList.add(finalValue);
      _inputController.clear();
    });
  }

  List<String> _listByStage(_InputStage stage) {
    switch (stage) {
      case _InputStage.names:
        return _names;
      case _InputStage.verbs:
        return _verbs;
      case _InputStage.adverbs:
        return _adverbs;
      case _InputStage.places:
        return _places;
      case _InputStage.ready:
        return <String>[];
    }
  }

  String _stagePromptTitle() {
    switch (_inputStage) {
      case _InputStage.names:
        return 'Introduce nombre ${_names.length + 1} de $_requiredNames';
      case _InputStage.verbs:
        return 'Introduce verbo ${_verbs.length + 1} de $_phraseCount';
      case _InputStage.adverbs:
        return 'Introduce adverbio ${_adverbs.length + 1} de $_phraseCount';
      case _InputStage.places:
        return 'Introduce lugar ${_places.length + 1} de $_phraseCount';
      case _InputStage.ready:
        return 'Datos completos para generar';
    }
  }

  String _stagePromptHint() {
    switch (_inputStage) {
      case _InputStage.names:
        return 'Ejemplo: Raquel, Marcos, Almudena...';
      case _InputStage.verbs:
        return 'Puedes decir "se divierte con" y la app lo normaliza.';
      case _InputStage.adverbs:
        return 'Ejemplo: despacio, con prisa, rapidamente...';
      case _InputStage.places:
        return 'La app limpia prefijos redundantes tipo "en ...".';
      case _InputStage.ready:
        return 'Pulsa "Generar tanda".';
    }
  }

  void _removeToken(_InputStage stage, int index) {
    final List<String> list = _listByStage(stage);
    if (index < 0 || index >= list.length) {
      return;
    }
    setState(() {
      list.removeAt(index);
    });
  }

  void _resetInputs() {
    setState(() {
      _names = <String>[];
      _verbs = <String>[];
      _adverbs = <String>[];
      _places = <String>[];
      _phrases = <String>[];
      _currentPhraseIndex = 0;
      _inputController.clear();
    });
  }

  void _changePhraseCount(int delta) {
    final int next = _phraseCount + delta;
    if (next < 1) {
      return;
    }
    setState(() {
      _phraseCount = next;
      _names = <String>[];
      _verbs = <String>[];
      _adverbs = <String>[];
      _places = <String>[];
      _phrases = <String>[];
      _currentPhraseIndex = 0;
      _inputController.clear();
    });
  }

  _VerbSpec _buildVerbSpec(String rawVerb) {
    final String normalized = _normalize(rawVerb);
    if (normalized.isEmpty) {
      return const _VerbSpec(verbText: '', link: 'con');
    }

    final List<String> tokens = normalized.split(' ');
    final Set<String> links = <String>{'a', 'con', 'de', 'para', 'sin'};
    String explicitLink = '';
    if (tokens.length > 1 && links.contains(tokens.last)) {
      explicitLink = tokens.removeLast();
    }
    final String coreInput = tokens.join(' ').trim();
    if (coreInput.isEmpty) {
      return const _VerbSpec(verbText: '', link: 'con');
    }

    final List<String> coreTokens = coreInput.split(' ');
    if (coreTokens.length > 1 && _looksInfinitive(coreTokens.first)) {
      final String firstToken = coreTokens.first;
      final List<String> remainder = coreTokens.sublist(1);
      final bool firstIsPronominal =
          firstToken.endsWith('arse') ||
          firstToken.endsWith('erse') ||
          firstToken.endsWith('irse');
      final String base = firstIsPronominal
          ? firstToken.substring(0, firstToken.length - 2)
          : firstToken;
      final String conjugated = _conjugateCoreVerb(base);
      final String verbHead = firstIsPronominal ? 'se $conjugated' : conjugated;
      final String verbText = '$verbHead ${remainder.join(' ')}'.trim();
      final String link = explicitLink.isNotEmpty
          ? explicitLink
          : _linkForBaseVerb(base, firstIsPronominal);
      return _VerbSpec(verbText: verbText, link: link);
    }

    final bool looksConjugatedPhrase =
        coreTokens.length > 1 &&
        _isReflexivePronoun(coreTokens.first) &&
        !_looksInfinitive(coreTokens.last);
    final bool looksSingleConjugated =
        coreTokens.length == 1 && !_looksInfinitive(coreTokens.first);

    if (looksConjugatedPhrase || looksSingleConjugated) {
      final String inferredLink = explicitLink.isNotEmpty
          ? explicitLink
          : _inferLinkFromConjugated(coreInput);
      return _VerbSpec(verbText: coreInput, link: inferredLink);
    }

    final bool pronominal =
        coreInput.endsWith('arse') ||
        coreInput.endsWith('erse') ||
        coreInput.endsWith('irse');
    final String baseInfinitive = pronominal
        ? coreInput.substring(0, coreInput.length - 2)
        : coreInput;

    final String conjugated = _conjugateCoreVerb(baseInfinitive);
    final String verbText = pronominal ? 'se $conjugated' : conjugated;
    final String link = explicitLink.isNotEmpty
        ? explicitLink
        : _linkForBaseVerb(baseInfinitive, pronominal);

    return _VerbSpec(verbText: verbText, link: link);
  }

  bool _isReflexivePronoun(String token) {
    const Set<String> pronouns = <String>{'me', 'te', 'se', 'nos', 'os'};
    return pronouns.contains(token);
  }

  bool _isCliticPronoun(String token) {
    const Set<String> pronouns = <String>{
      'me',
      'te',
      'se',
      'nos',
      'os',
      'lo',
      'la',
      'los',
      'las',
      'le',
      'les',
    };
    return pronouns.contains(token);
  }

  int _findVerbTokenIndex(List<String> tokens, {int start = 0}) {
    for (int i = start; i < tokens.length; i++) {
      final String token = tokens[i];
      if (_isCliticPronoun(token)) {
        continue;
      }
      return i;
    }
    return -1;
  }

  bool _looksInfinitive(String token) {
    return token.endsWith('ar') ||
        token.endsWith('er') ||
        token.endsWith('ir') ||
        token.endsWith('arse') ||
        token.endsWith('erse') ||
        token.endsWith('irse');
  }

  String _inferLinkFromConjugated(String conjugatedInput) {
    final String normalized = _normalize(conjugatedInput);
    final List<String> parts = normalized.split(' ');
    final String head = parts.isEmpty ? normalized : parts.first;
    String candidateInfinitive = normalized;

    if (_isReflexivePronoun(head) && parts.length > 1) {
      final int verbIdx = _findVerbTokenIndex(parts, start: 1);
      if (verbIdx == -1) {
        return 'con';
      }
      final String stem = parts[verbIdx];
      candidateInfinitive = _guessInfinitiveFromForm(stem);
      candidateInfinitive = '${candidateInfinitive}se';
    } else {
      candidateInfinitive = _guessInfinitiveFromForm(head);
    }

    final bool pronominal = candidateInfinitive.endsWith('se');
    final String base = pronominal
        ? candidateInfinitive.substring(0, candidateInfinitive.length - 2)
        : candidateInfinitive;
    return _linkForBaseVerb(base, pronominal);
  }

  String _guessInfinitiveFromForm(String form) {
    final String w = _normalize(form);
    if (_looksInfinitive(w)) {
      return w;
    }

    const Map<String, String> knownForms = <String, String>{
      'disfruta': 'disfrutar',
      'miente': 'mentir',
      'divierte': 'divertir',
      'rie': 'reir',
      'sonrie': 'sonreir',
      'puede': 'poder',
      'quiere': 'querer',
      'vuelve': 'volver',
      'piensa': 'pensar',
      'cuenta': 'contar',
      'dice': 'decir',
      'hace': 'hacer',
      'tiene': 'tener',
      'pone': 'poner',
      'sale': 'salir',
      'duerme': 'dormir',
      'juega': 'jugar',
    };
    if (knownForms.containsKey(w)) {
      return knownForms[w]!;
    }

    if (w.endsWith('a') && w.length > 2) {
      return '${w.substring(0, w.length - 1)}ar';
    }
    if (w.endsWith('e') && w.length > 2) {
      return '${w.substring(0, w.length - 1)}er';
    }
    return w;
  }

  String _conjugateCoreVerb(String infinitive) {
    const Map<String, String> irregular = <String, String>{
      'ser': 'es',
      'ir': 'va',
      'estar': 'esta',
      'haber': 'ha',
      'hacer': 'hace',
      'tener': 'tiene',
      'venir': 'viene',
      'decir': 'dice',
      'poder': 'puede',
      'querer': 'quiere',
      'poner': 'pone',
      'saber': 'sabe',
      'ver': 've',
      'dar': 'da',
      'oir': 'oye',
      'caer': 'cae',
      'salir': 'sale',
      'dormir': 'duerme',
      'jugar': 'juega',
      'reir': 'rie',
      'sonreir': 'sonrie',
      'freir': 'frie',
      'mentir': 'miente',
      'sentir': 'siente',
      'preferir': 'prefiere',
      'pedir': 'pide',
      'servir': 'sirve',
      'medir': 'mide',
      'morir': 'muere',
      'volver': 'vuelve',
      'contar': 'cuenta',
      'pensar': 'piensa',
      'cerrar': 'cierra',
      'empezar': 'empieza',
    };

    if (irregular.containsKey(infinitive)) {
      return irregular[infinitive]!;
    }

    final String stem = infinitive.length > 2
        ? infinitive.substring(0, infinitive.length - 2)
        : infinitive;
    final String ending = infinitive.length > 2
        ? infinitive.substring(infinitive.length - 2)
        : '';

    const Set<String> eToIe = <String>{
      'acertar',
      'calentar',
      'cerrar',
      'comenzar',
      'confesar',
      'despertar',
      'empezar',
      'entender',
      'fregar',
      'gobernar',
      'helar',
      'merendar',
      'negar',
      'pensar',
      'perder',
      'preferir',
      'querer',
      'recomendar',
      'sentar',
      'sentir',
      'venir',
      'mentir',
    };

    const Set<String> eToI = <String>{
      'pedir',
      'repetir',
      'seguir',
      'servir',
      'medir',
      'vestir',
    };

    const Set<String> oToUe = <String>{
      'contar',
      'doler',
      'dormir',
      'encontrar',
      'llover',
      'morder',
      'mostrar',
      'morir',
      'poder',
      'probar',
      'recordar',
      'sonar',
      'volver',
      'volar',
    };

    String applyLastVowelChange(String source, String from, String to) {
      final int idx = source.lastIndexOf(from);
      if (idx < 0) {
        return source;
      }
      return '${source.substring(0, idx)}$to${source.substring(idx + from.length)}';
    }

    if (eToIe.contains(infinitive) && stem.contains('e')) {
      final String newStem = applyLastVowelChange(stem, 'e', 'ie');
      return ending == 'ar' ? '${newStem}a' : '${newStem}e';
    }

    if (eToI.contains(infinitive) && stem.contains('e')) {
      final String newStem = applyLastVowelChange(stem, 'e', 'i');
      return ending == 'ar' ? '${newStem}a' : '${newStem}e';
    }

    if (oToUe.contains(infinitive) && stem.contains('o')) {
      final String newStem = applyLastVowelChange(stem, 'o', 'ue');
      return ending == 'ar' ? '${newStem}a' : '${newStem}e';
    }

    if (infinitive.endsWith('ar') && infinitive.length > 2) {
      return '${infinitive.substring(0, infinitive.length - 2)}a';
    }
    if ((infinitive.endsWith('er') || infinitive.endsWith('ir')) &&
        infinitive.length > 2) {
      return '${infinitive.substring(0, infinitive.length - 2)}e';
    }
    return infinitive;
  }

  String _linkForBaseVerb(String baseVerb, bool isPronominal) {
    const Set<String> requiresDe = <String>{
      'disfrutar',
      'gozar',
      'acordar',
      'acordarse',
      'alegrar',
      'alegrarse',
      'quejarse',
    };

    if (requiresDe.contains(baseVerb) || requiresDe.contains('${baseVerb}se')) {
      return 'de';
    }

    if (isPronominal) {
      return 'con';
    }

    const Set<String> intransitive = <String>{
      'correr',
      'nadar',
      'caminar',
      'saltar',
      'bailar',
      'viajar',
      'dormir',
      'volar',
      'pasear',
      'hablar',
      'reir',
      'sonreir',
      'jugar',
    };
    const Set<String> transitive = <String>{
      'abrazar',
      'besar',
      'mirar',
      'ayudar',
      'acompanar',
      'invitar',
      'visitar',
      'perseguir',
      'amar',
      'odiar',
      'molestar',
      'empujar',
      'saludar',
      'reventar',
      'divertir',
    };

    if (intransitive.contains(baseVerb)) {
      return 'con';
    }
    if (transitive.contains(baseVerb)) {
      return 'a';
    }
    return 'a';
  }

  String _toAdverb(String raw) {
    final String value = raw.trim();
    if (value.isEmpty) {
      return value;
    }
    return value.toLowerCase();
  }

  bool _startsWithAny(String value, List<String> prefixes) {
    for (final String prefix in prefixes) {
      if (value.startsWith(prefix)) {
        return true;
      }
    }
    return false;
  }

  bool _startsWithArticle(String value) {
    return _startsWithAny(value, <String>[
      'el ',
      'la ',
      'los ',
      'las ',
      'un ',
      'una ',
      'unos ',
      'unas ',
    ]);
  }

  bool _startsWithPlaceLocution(String value) {
    return _startsWithAny(value, <String>[
      'debajo de ',
      'debajo del ',
      'debajo de la ',
      'encima de ',
      'encima del ',
      'encima de la ',
      'delante de ',
      'delante del ',
      'delante de la ',
      'detras de ',
      'detras del ',
      'detras de la ',
      'frente a ',
      'cerca de ',
      'lejos de ',
      'al lado de ',
      'junto a ',
      'dentro de ',
      'fuera de ',
      'entre ',
      'sobre ',
      'bajo ',
      'bajo el ',
      'bajo la ',
    ]);
  }

  bool _startsWithDeterminerPhrase(String value) {
    return _startsWithAny(value, <String>[
      'cualquier ',
      'cualesquiera ',
      'algun ',
      'alguna ',
      'algunos ',
      'algunas ',
      'ningun ',
      'ninguna ',
      'ningunos ',
      'ningunas ',
      'todo ',
      'toda ',
      'todos ',
      'todas ',
      'cada ',
      'mi ',
      'mis ',
      'tu ',
      'tus ',
      'su ',
      'sus ',
      'nuestro ',
      'nuestra ',
      'nuestros ',
      'nuestras ',
      'vuestro ',
      'vuestra ',
      'vuestros ',
      'vuestras ',
      'este ',
      'esta ',
      'estos ',
      'estas ',
      'ese ',
      'esa ',
      'esos ',
      'esas ',
      'aquel ',
      'aquella ',
      'aquellos ',
      'aquellas ',
      'otro ',
      'otra ',
      'otros ',
      'otras ',
      'mismo ',
      'misma ',
      'mismos ',
      'mismas ',
      'primer ',
      'primera ',
      'segundo ',
      'segunda ',
      'tercer ',
      'tercera ',
    ]);
  }

  String _guessArticle(String place) {
    final String p = _normalize(place);
    if (p.endsWith('as') || p.endsWith('ciones') || p.endsWith('dades')) {
      return 'las';
    }
    if (p.endsWith('os')) {
      return 'los';
    }
    if (p.endsWith('a') ||
        p.endsWith('cion') ||
        p.endsWith('sion') ||
        p.endsWith('dad') ||
        p.endsWith('tad') ||
        p.endsWith('tud') ||
        p.endsWith('umbre') ||
        p.endsWith('ie')) {
      return 'la';
    }
    return 'el';
  }

  String _formatPlace(String rawPlace) {
    final String placeRaw = rawPlace.trim();
    final String placeNormalized = _normalize(placeRaw);
    if (placeRaw.isEmpty) {
      return placeRaw;
    }

    final bool looksProperNoun =
        placeRaw.isNotEmpty && placeRaw[0] == placeRaw[0].toUpperCase();
    if (looksProperNoun) {
      return 'en $placeRaw';
    }

    if (_startsWithPlaceLocution(placeNormalized)) {
      return placeRaw.toLowerCase();
    }

    if (_startsWithAny(placeNormalized, <String>[
      'en ',
      'al ',
      'a la ',
      'a los ',
      'a las ',
      'del ',
      'de la ',
      'de los ',
      'de las ',
      'sobre ',
      'bajo ',
      'junto a ',
      'donde ',
      'adonde ',
      'dondequiera ',
    ])) {
      return placeRaw.toLowerCase();
    }

    if (_startsWithArticle(placeNormalized)) {
      return 'en ${placeRaw.toLowerCase()}';
    }

    if (_startsWithDeterminerPhrase(placeNormalized) ||
        RegExp(r'^\d+\b').hasMatch(placeNormalized)) {
      return 'en ${placeRaw.toLowerCase()}';
    }

    const Set<String> noArticle = <String>{'casa'};
    if (noArticle.contains(placeNormalized)) {
      return 'en ${placeRaw.toLowerCase()}';
    }

    final String article = _guessArticle(placeRaw);
    return 'en $article ${placeRaw.toLowerCase()}';
  }

  String _cleanupPhrase(String rawPhrase) {
    String phrase = rawPhrase.replaceAll(RegExp(r'\s+'), ' ').trim();
    phrase = phrase.replaceAll(' a el ', ' al ');
    phrase = phrase.replaceAll(' de el ', ' del ');
    phrase = phrase.replaceAll(' en en ', ' en ');
    phrase = _applySpanishSurfaceFixes(phrase);
    phrase = phrase.replaceAll('..', '.');
    if (!phrase.endsWith('.')) {
      phrase = '$phrase.';
    }
    return phrase[0].toUpperCase() + phrase.substring(1);
  }

  String _applySpanishSurfaceFixes(String phrase) {
    // Evita "en el cualquier ..." y variantes similares.
    phrase = phrase.replaceAll(
      RegExp(
        r'\ben (el|la|los|las) '
        r'(cualquier|cualesquiera|alg[úu]n|alguna|algunos|algunas|'
        r'ning[úu]n|ninguna|ningunos|ningunas|todo|toda|todos|todas|'
        r'mi|mis|tu|tus|su|sus|nuestro|nuestra|nuestros|nuestras|'
        r'vuestro|vuestra|vuestros|vuestras|'
        r'este|esta|estos|estas|ese|esa|esos|esas|aquel|aquella|aquellos|aquellas|'
        r'otro|otra|otros|otras|mismo|misma|mismos|mismas)\b',
        caseSensitive: false,
      ),
      'en \$2',
    );

    // Evita dobles enlaces frecuentes.
    phrase = phrase.replaceAll(RegExp(r'\b(con|de|a)\s+(con|de|a)\b'), '\$2');
    return phrase;
  }

  String _formatName(String rawName) {
    final String input = rawName.trim();
    if (input.isEmpty) {
      return input;
    }
    final List<String> parts = input.split(RegExp(r'\s+'));
    final List<String> titleParts = parts.map((String part) {
      if (part.isEmpty) {
        return part;
      }
      return '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}';
    }).toList();
    return titleParts.join(' ');
  }

  void _generateBatch() {
    if (_inputStage != _InputStage.ready) {
      _showError('Completa todos los datos antes de generar.');
      return;
    }

    final Random random = Random();
    final List<String> shuffledNames = List<String>.from(_names)
      ..shuffle(random);
    final List<String> shuffledVerbs = List<String>.from(_verbs)
      ..shuffle(random);
    final List<String> shuffledAdverbs = List<String>.from(_adverbs)
      ..shuffle(random);
    final List<String> shuffledPlaces = List<String>.from(_places)
      ..shuffle(random);

    final List<String> generated = <String>[];
    for (int i = 0; i < _phraseCount; i++) {
      final String n1 = _formatName(shuffledNames[i * 2]);
      final String n2 = _formatName(shuffledNames[i * 2 + 1]);
      final _VerbSpec verbSpec = _buildVerbSpec(shuffledVerbs[i]);
      final String adverb = _toAdverb(shuffledAdverbs[i]);
      final String place = _formatPlace(shuffledPlaces[i]);
      generated.add(
        _cleanupPhrase(
          '$n1 ${verbSpec.verbText} ${verbSpec.link} $n2 $adverb $place',
        ),
      );
    }

    setState(() {
      _phrases = generated;
      _currentPhraseIndex = 0;
    });
    _addBatchToHistory(generated);
  }

  Future<void> _speakCurrentPhrase() async {
    if (_phrases.isEmpty) {
      return;
    }
    await _tts.stop();
    await _tts.speak(_phrases[_currentPhraseIndex]);
  }

  void _nextPhrase() {
    if (_phrases.isEmpty) {
      return;
    }
    if (_currentPhraseIndex < _phrases.length - 1) {
      setState(() {
        _currentPhraseIndex++;
      });
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Fin de la tanda.')));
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

  String _formatDateTime(DateTime dateTime) {
    final String day = dateTime.day.toString().padLeft(2, '0');
    final String month = dateTime.month.toString().padLeft(2, '0');
    final String year = dateTime.year.toString();
    final String hour = dateTime.hour.toString().padLeft(2, '0');
    final String minute = dateTime.minute.toString().padLeft(2, '0');
    return '$day/$month/$year $hour:$minute';
  }

  Widget _buildProgressRow(String label, int current, int total) {
    final double progress = total == 0 ? 0 : (current / total).clamp(0, 1);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('$label: $current/$total'),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: progress),
        ],
      ),
    );
  }

  Widget _buildTokensSection({
    required String title,
    required List<String> values,
    required _InputStage stage,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            if (values.isEmpty)
              const Text('Sin datos aun.')
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: values.asMap().entries.map((MapEntry<int, String> e) {
                  return InputChip(
                    label: Text(e.value),
                    onDeleted: () => _removeToken(stage, e.key),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPromptCard() {
    final bool ready = _inputStage == _InputStage.ready;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              _stagePromptTitle(),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(_stagePromptHint()),
            if (!ready) ...<Widget>[
              const SizedBox(height: 12),
              TextField(
                controller: _inputController,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: 'Entrada actual',
                  suffixIcon: IconButton(
                    tooltip: _isListening ? 'Detener dictado' : 'Dictar',
                    onPressed: _speechEnabled
                        ? () {
                            if (_isListening) {
                              _stopListening();
                            } else {
                              _startListening();
                            }
                          }
                        : null,
                    icon: Icon(_isListening ? Icons.mic : Icons.mic_none),
                  ),
                ),
                onSubmitted: (_) => _addCurrentInput(),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _addCurrentInput,
                      icon: const Icon(Icons.add),
                      label: const Text('Anadir'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _resetInputs,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reiniciar'),
                    ),
                  ),
                ],
              ),
            ],
          ],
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
    return Scaffold(
      appBar: AppBar(title: const Text('Frases Locas')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'La app solicita cada dato en orden y puedes usar voz para dictar.',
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
                                ? () => _changePhraseCount(-1)
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Text(
                            '$_phraseCount',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          IconButton(
                            onPressed: () => _changePhraseCount(1),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                      Text(
                        'Necesitas: $_requiredNames nombres, '
                        '$_phraseCount verbos, '
                        '$_phraseCount adverbios y '
                        '$_phraseCount lugares.',
                      ),
                      const SizedBox(height: 12),
                      _buildProgressRow(
                        'Nombres',
                        _names.length,
                        _requiredNames,
                      ),
                      _buildProgressRow('Verbos', _verbs.length, _phraseCount),
                      _buildProgressRow(
                        'Adverbios',
                        _adverbs.length,
                        _phraseCount,
                      ),
                      _buildProgressRow(
                        'Lugares',
                        _places.length,
                        _phraseCount,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _buildPromptCard(),
              const SizedBox(height: 12),
              _buildTokensSection(
                title: 'Nombres',
                values: _names,
                stage: _InputStage.names,
              ),
              _buildTokensSection(
                title: 'Verbos',
                values: _verbs,
                stage: _InputStage.verbs,
              ),
              _buildTokensSection(
                title: 'Adverbios',
                values: _adverbs,
                stage: _InputStage.adverbs,
              ),
              _buildTokensSection(
                title: 'Lugares',
                values: _places,
                stage: _InputStage.places,
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _inputStage == _InputStage.ready
                      ? _generateBatch
                      : null,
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
                  child: FilledButton.icon(
                    onPressed: _speakCurrentPhrase,
                    icon: const Icon(Icons.volume_up_outlined),
                    label: const Text('Leer frase'),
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
