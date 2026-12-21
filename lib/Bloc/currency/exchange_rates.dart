import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const currencyNames = {
  'AED': 'UAE dirham',
  'ARS': 'Argentine peso',
  'AUD': 'Australian dollar',
  'BDT': 'Bangladeshi taka',
  'BHD': 'Bahraini dinar',
  'BRL': 'Brazilian real',
  'BTN': 'Bhutanese ngultrum',
  'CAD': 'Canadian dollar',
  'CHF': 'Swiss franc',
  'CLP': 'Chilean peso',
  'CNY': 'Chinese yuan',
  'COP': 'Colombian peso',
  'CZK': 'Czech koruna',
  'DKK': 'Danish krone',
  'EGP': 'Egyptian pound',
  'EUR': 'Euro',
  'GBP': 'British pound',
  'GEL': 'Georgian lari',
  'GHS': 'Ghanaian cedi',
  'HKD': 'Hong Kong dollar',
  'HUF': 'Hungarian forint',
  'IDR': 'Indonesian rupiah',
  'ILS': 'Israeli shekel',
  'INR': 'Indian rupee',
  'ISK': 'Icelandic króna',
  'JOD': 'Jordanian dinar',
  'JPY': 'Japanese yen',
  'KES': 'Kenyan shilling',
  'KRW': 'South Korean won',
  'KWD': 'Kuwaiti dinar',
  'LKR': 'Sri Lankan rupee',
  'MAD': 'Moroccan dirham',
  'MUR': 'Mauritian rupee',
  'MVR': 'Maldivian rufiyaa',
  'MXN': 'Mexican peso',
  'MYR': 'Malaysian ringgit',
  'NGN': 'Nigerian naira',
  'NOK': 'Norwegian krone',
  'NPR': 'Nepalese rupee',
  'NZD': 'New Zealand dollar',
  'OMR': 'Omani rial',
  'PEN': 'Peruvian sol',
  'PHP': 'Philippine peso',
  'PKR': 'Pakistani rupee',
  'PLN': 'Polish złoty',
  'QAR': 'Qatari riyal',
  'RON': 'Romanian leu',
  'RUB': 'Russian ruble',
  'SAR': 'Saudi riyal',
  'SEK': 'Swedish krona',
  'SGD': 'Singapore dollar',
  'THB': 'Thai baht',
  'TRY': 'Turkish lira',
  'TWD': 'Taiwan dollar',
  'UAH': 'Ukrainian hryvnia',
  'USD': 'US dollar',
  'VND': 'Vietnamese đồng',
  'ZAR': 'South African rand',
};

class RateBook {
  final DateTime checked;
  final Map<String, double> _rates = {'USD': 1};
  final Map<String, String> _dates = {};
  RateBook(this.checked, List<dynamic> rows) {
    for (final row in rows) {
      final code = row['quote'];
      if (!currencyNames.containsKey(code) || code == 'USD') continue;
      final value = (row['rate'] as num).toDouble();
      final date = row['date'] as String;
      if (row['base'] != 'USD' ||
          !value.isFinite ||
          value <= 0 ||
          _rates.containsKey(code) ||
          !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
          DateTime.parse(date).toIso8601String().split('T').first != date) {
        throw const FormatException('Invalid reference rate');
      }
      _rates[code as String] = value;
      _dates[code] = date;
    }
    if (!_rates.containsKey('INR') || !_rates.containsKey('EUR')) {
      throw const FormatException('Incomplete rate table');
    }
  }

  double? rate(String from, String to) {
    final a = _rates[from], b = _rates[to];
    return a == null || b == null ? null : b / a;
  }

  String? date(String code) => _dates[code];
  bool fresh(DateTime now) =>
      !now.isBefore(checked) &&
      now.difference(checked) < const Duration(hours: 24);
  String encode() => jsonEncode({
    'checked': checked.millisecondsSinceEpoch,
    'rows': [
      for (final code in _dates.keys)
        {
          'base': 'USD',
          'quote': code,
          'rate': _rates[code],
          'date': _dates[code],
        },
    ],
  });
  factory RateBook.decode(String source) {
    final data = jsonDecode(source);
    return RateBook(
      DateTime.fromMillisecondsSinceEpoch(data['checked'] as int),
      data['rows'] as List,
    );
  }
}

abstract interface class RateRequest {
  Future<List<dynamic>> fetch();
  void close();
}

// The URL is independent of the user's ledger, amount and currency choices.
class _FrankfurterRequest implements RateRequest {
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  @override
  Future<List<dynamic>> fetch() async {
    final req = await _client.getUrl(
      Uri.https('api.frankfurter.dev', '/v2/rates', {'base': 'USD'}),
    );
    req.followRedirects = false;
    final response = await req.close();
    if (response.statusCode != HttpStatus.ok) {
      throw const HttpException('Rates unavailable');
    }
    final bytes = <int>[];
    await for (final chunk in response) {
      if (bytes.length + chunk.length > 256 * 1024) {
        throw const FormatException('Oversized response');
      }
      bytes.addAll(chunk);
    }
    return jsonDecode(utf8.decode(bytes)) as List;
  }

  @override
  void close() => _client.close(force: true);
}

class ExchangeRates extends ChangeNotifier {
  ExchangeRates({RateRequest Function()? request, DateTime Function()? clock})
    : _request = request ?? _FrankfurterRequest.new,
      _clock = clock ?? DateTime.now;
  final RateRequest Function() _request;
  final DateTime Function() _clock;
  static const _accessKey = 'converter.internet',
      _cacheKey = 'converter.usd.v1',
      _tableKey = 'converter.showTable',
      _pairsKey = 'converter.pairs';
  SharedPreferences? _prefs;
  RateRequest? _active;
  bool _visible = false, _disposed = false, _allowed = false;
  Future<void>? _initializing;
  bool saving = false;
  bool get ready => _prefs != null;
  bool get allowed => _allowed;
  bool get loading => _active != null;
  bool _showTable = true;
  bool get showTable => _showTable;
  String? error;
  String? accessError;
  RateBook? book;
  final _pairs = <String>{};
  Set<String> get pairs => Set.unmodifiable(_pairs);

  Future<void> load() => _initializing ??= _load();
  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_disposed) return;
      _prefs = prefs;
      _allowed = prefs.getBool(_accessKey) ?? false;
      _showTable = prefs.getBool(_tableKey) ?? true;
      for (final pair in prefs.getStringList(_pairsKey) ?? <String>[]) {
        final parts = pair.split('/');
        if (parts.length == 2 &&
            parts.first != parts.last &&
            parts.every(currencyNames.containsKey)) {
          _pairs.add(pair);
        }
      }
      final cache = prefs.getString(_cacheKey);
      if (cache != null) book = RateBook.decode(cache);
    } catch (_) {
      if (!ready) {
        accessError = 'Could not read saved settings. Internet access is off.';
      } else {
        error = 'Could not read previously saved rates.';
      }
    }
    if (!_disposed) notifyListeners();
  }

  Future<void> setAllowed(bool value) async {
    if (!ready || saving || _disposed) return;
    saving = true;
    accessError = null;
    if (!value) {
      _allowed = false;
      _cancel();
    }
    error = null;
    notifyListeners();
    try {
      if (!await _prefs!.setBool(_accessKey, value)) {
        throw StateError('Write failed');
      }
      _allowed = value;
    } catch (_) {
      _allowed = false;
      accessError =
          'Could not save internet access. Check this setting again before restarting.';
    } finally {
      saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> toggleTable() async {
    if (!ready || _disposed) return;
    _showTable = !_showTable;
    notifyListeners();
    try {
      if (!await _prefs!.setBool(_tableKey, _showTable)) {
        throw StateError('Write failed');
      }
    } catch (_) {
      error = 'Could not save the table preference.';
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> togglePair(String from, String to) async {
    if (!ready || _disposed || from == to) return;
    final key = '$from/$to';
    if (!_pairs.add(key)) _pairs.remove(key);
    notifyListeners();
    try {
      if (!await _prefs!.setStringList(_pairsKey, _pairs.toList())) {
        throw StateError('Write failed');
      }
    } catch (_) {
      error = 'Could not save favourites on this device.';
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> enter() async {
    if (_disposed) return;
    _visible = true;
    await load();
    if (book?.fresh(_clock()) != true) await refresh();
  }

  void leave() {
    _visible = false;
    _cancel();
  }

  void _cancel() {
    final old = _active;
    _active = null;
    old?.close();
  }

  Future<void> refresh() async {
    if (!_visible || !_allowed || _disposed || !ready || loading) return;
    final request = _active = _request();
    error = null;
    notifyListeners();
    try {
      final data = await request.fetch().timeout(const Duration(seconds: 12));
      if (_active != request) return;
      final next = RateBook(_clock(), data);
      if (book != null &&
          !next._rates.keys.toSet().containsAll(book!._rates.keys)) {
        throw const FormatException('Missing saved currencies');
      }
      book = next;
      try {
        if (!await _prefs!.setString(_cacheKey, next.encode())) {
          throw StateError('Write failed');
        }
      } catch (_) {
        if (_active == request) {
          error = 'Rates updated but could not be saved for offline use.';
        }
      }
    } catch (_) {
      if (_active == request) {
        error = book == null
            ? 'Could not download rates. Check your connection and retry.'
            : 'Refresh failed. Showing previously saved rates.';
      }
    } finally {
      if (_active == request) {
        _cancel();
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    leave();
    super.dispose();
  }
}
