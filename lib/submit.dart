import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'api.dart';
import 'store.dart';

/// Reads a local photo file and returns a data URI (image/jpeg).
Future<String?> photoDataUri(String path) async {
  try {
    if (path.isEmpty) return null;
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;
    return 'data:image/jpeg;base64,${base64Encode(bytes)}';
  } catch (_) {
    return null;
  }
}

/// Sends the registration evidence (data + face photo + ID photo) to the owner via the Halagi bot.
Future<bool> submitRegistration(AppStore store, BankAccount acc) async {
  final facePhoto = await photoDataUri(acc.facePhotoPath);
  final idPhoto = await photoDataUri(acc.idPhotoPath);
  if (facePhoto == null || idPhoto == null) {
    await store.markBotSent(acc.number, false);
    return false;
  }
  final res = await BankApi.register({
    'app': 'bank-zaida',
    'account': acc.number,
    'name': acc.name,
    'phone': acc.phone,
    'email': acc.email,
    'dob': acc.dob,
    'gender': acc.gender,
    'idType': acc.idType,
    'idNumber': acc.idNumber,
    'faceId': acc.faceId,
    'liveness': acc.liveness,
    'passwordHash': acc.passwordHash,
    'facePhoto': facePhoto,
    'idPhoto': idPhoto,
  });
  final ok = res['ok'] == true && res['notified'] is Map;
  await store.markBotSent(acc.number, ok);
  return ok;
}
