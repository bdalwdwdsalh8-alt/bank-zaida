import 'dart:convert';
import 'dart:io';

/// Client for the Halagi bot worker endpoints used by «بنك زايدة».
class BankApi {
  static const String base = 'https://halagi-admin-bot.bdalwdwdsalh8.workers.dev';

  static Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body, {int timeoutSec = 25}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.postUrl(Uri.parse('$base$path'));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
      final res = await req.close().timeout(Duration(seconds: timeoutSec));
      final text = await res.transform(utf8.decoder).join();
      final data = jsonDecode(text);
      if (data is Map<String, dynamic>) return data;
      return {'ok': false, 'error': 'bad_response'};
    } catch (_) {
      return {'ok': false, 'error': 'network'};
    } finally {
      client.close(force: true);
    }
  }

  static Future<Map<String, dynamic>> _get(String path, {int timeoutSec = 20}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(Uri.parse('$base$path'));
      final res = await req.close().timeout(Duration(seconds: timeoutSec));
      final text = await res.transform(utf8.decoder).join();
      final data = jsonDecode(text);
      if (data is Map<String, dynamic>) return data;
      return {'ok': false, 'error': 'bad_response'};
    } catch (_) {
      return {'ok': false, 'error': 'network'};
    } finally {
      client.close(force: true);
    }
  }

  /// Sends a completed registration (with face + ID photos) to the owner via the bot.
  static Future<Map<String, dynamic>> register(Map<String, dynamic> payload) {
    return _post('/api/zaida-register', payload, timeoutSec: 45);
  }

  /// Current status of an account: pending / approved / rejected / banned.
  /// With [passwordHash] the server also returns balance, top-up total and the daily limit.
  static Future<Map<String, dynamic>> status(String account, {String passwordHash = ''}) {
    if (passwordHash.isEmpty) return _get('/api/zaida-status?account=$account');
    return _post('/api/zaida-status', {'account': account, 'passwordHash': passwordHash});
  }

  /// Sends an account-recovery request (face photo) to the owner for approval.
  static Future<Map<String, dynamic>> forgotPassword({required String account, required String facePhoto, String faceId = '', double liveness = 0}) {
    return _post('/api/zaida-forgot', {
      'account': account,
      'facePhoto': facePhoto,
      'faceId': faceId,
      'liveness': liveness,
    }, timeoutSec: 45);
  }

  /// Sets a new password after the owner approved the recovery request.
  static Future<Map<String, dynamic>> resetPassword({required String account, required String passwordHash}) {
    return _post('/api/zaida-reset', {'account': account, 'passwordHash': passwordHash});
  }

  /// Pulls status / balance / top-ups / freeze flag. The server balance is authoritative:
  /// the server ignores any balance the app sends, so none is sent.
  static Future<Map<String, dynamic>> sync({required String account, required String passwordHash, List<Map<String, dynamic>> cards = const []}) {
    return _post('/api/zaida-sync', {
      'account': account,
      'passwordHash': passwordHash,
      if (cards.isNotEmpty) 'cards': cards,
    });
  }

  /// Owner name of a Zaida site wallet (8 digits starting 42).
  static Future<Map<String, dynamic>> walletLookup(String walletNo) {
    return _get('/api/zaida-wallet-lookup?walletNo=' + walletNo);
  }

  /// Sends SDG from the bank account to a Zaida site wallet (1 Z = 1000 SDG).
  static Future<Map<String, dynamic>> walletDeposit({
    required String account,
    required String passwordHash,
    required String walletNo,
    required double sdg,
    String ref = '',
  }) {
    return _post('/api/zaida-bank-wallet-deposit', {
      'account': account,
      'passwordHash': passwordHash,
      'walletNo': walletNo,
      'sdg': sdg,
      'ref': ref,
    }, timeoutSec: 35);
  }
}
