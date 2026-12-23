import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

class StoreException implements Exception {
  StoreException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract class LedgerStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class PrefsStorage implements LedgerStorage {
  @override
  Future<String?> read(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key);
  }

  @override
  Future<void> write(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }
}

class MemoryStorage implements LedgerStorage {
  final Map<String, String> _data = {};
  @override
  Future<String?> read(String key) async => _data[key];
  @override
  Future<void> write(String key, String value) async {
    _data[key] = value;
  }
}

String hashPassword(String password) => sha256.convert(utf8.encode('zaida-bank::$password')).toString();

String toAsciiDigits(String input) {
  const arabic = '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹';
  final out = StringBuffer();
  for (final rune in input.runes) {
    final ch = String.fromCharCode(rune);
    final idx = arabic.indexOf(ch);
    if (idx >= 0) {
      out.write(idx % 10);
    } else {
      out.write(ch);
    }
  }
  return out.toString();
}

String digitsOnly(String s) => toAsciiDigits(s).replaceAll(RegExp(r'[^0-9]'), '');

/// 6-digit account number stays as is; a phone number becomes 249XXXXXXXXX.
String normalizeIdentifier(String raw) {
  final d = digitsOnly(raw);
  if (d.length == 6) return d;
  var p = d;
  if (p.startsWith('00')) p = p.substring(2);
  if (p.startsWith('0')) p = '249${p.substring(1)}';
  if (p.length == 9) p = '249$p';
  return p;
}

String normalizePhone(String countryCode, String local) {
  final cc = digitsOnly(countryCode);
  var d = digitsOnly(local);
  if (d.startsWith('0')) d = d.substring(1);
  return '$cc$d';
}

const List<String> kIdTypes = ['جواز سفر', 'رقم وطني', 'رخصة قيادة', 'رقم قومي'];

/// رقم محفظة زايدة: 8 أرقام تبدأ بـ42
bool isZaidaWalletNo(String no) => RegExp(r'^42\d{6}$').hasMatch(no);
const List<String> kGenders = ['ذكر', 'أنثى'];

double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

/// Luhn checksum (used to generate a valid-looking VISA card number).
bool luhnValid(String number) {
  if (!RegExp(r'^\d+$').hasMatch(number)) return false;
  var sum = 0;
  var doubleIt = false;
  for (var i = number.length - 1; i >= 0; i--) {
    var d = int.parse(number[i]);
    if (doubleIt) {
      d *= 2;
      if (d > 9) d -= 9;
    }
    sum += d;
    doubleIt = !doubleIt;
  }
  return sum % 10 == 0;
}

class BankAccount {
  BankAccount({
    required this.number,
    required this.name,
    required this.phone,
    required this.email,
    required this.dob,
    required this.gender,
    required this.idType,
    required this.passwordHash,
    required this.balance,
    required this.createdAt,
    this.idNumber = '',
    this.idPhotoPath = '',
    this.facePhotoPath = '',
    this.faceId = '',
    this.liveness = 0,
    this.faceEnrolled = false,
    this.status = 'pending',
    this.frozen = false,
    this.topupApplied = 0,
    this.botSent = false,
  });

  final String number;
  String name;
  String phone;
  String email;
  String dob;
  String gender;
  String idType;
  String idNumber;
  String idPhotoPath;
  String facePhotoPath;
  String faceId;
  double liveness;
  bool faceEnrolled;
  String passwordHash;
  double balance;
  double topupApplied;
  String status; // pending | approved | rejected | banned
  bool frozen;
  bool botSent;
  final String createdAt;

  Map<String, dynamic> toJson() => {
        'number': number,
        'name': name,
        'phone': phone,
        'email': email,
        'dob': dob,
        'gender': gender,
        'idType': idType,
        'idNumber': idNumber,
        'idPhotoPath': idPhotoPath,
        'facePhotoPath': facePhotoPath,
        'faceId': faceId,
        'liveness': liveness,
        'faceEnrolled': faceEnrolled,
        'passwordHash': passwordHash,
        'balance': balance,
        'topupApplied': topupApplied,
        'status': status,
        'frozen': frozen,
        'botSent': botSent,
        'createdAt': createdAt,
      };

  factory BankAccount.fromJson(Map<String, dynamic> j) => BankAccount(
        number: j['number'] as String? ?? '',
        name: j['name'] as String? ?? '',
        phone: j['phone'] as String? ?? '',
        email: j['email'] as String? ?? '',
        dob: j['dob'] as String? ?? '',
        gender: j['gender'] as String? ?? '',
        idType: j['idType'] as String? ?? '',
        idNumber: j['idNumber'] as String? ?? '',
        idPhotoPath: j['idPhotoPath'] as String? ?? '',
        facePhotoPath: j['facePhotoPath'] as String? ?? '',
        faceId: j['faceId'] as String? ?? '',
        liveness: _d(j['liveness']),
        faceEnrolled: j['faceEnrolled'] == true,
        passwordHash: j['passwordHash'] as String? ?? '',
        balance: _d(j['balance']),
        topupApplied: _d(j['topupApplied']),
        status: j['status'] as String? ?? 'pending',
        frozen: j['frozen'] == true,
        botSent: j['botSent'] == true,
        createdAt: j['createdAt'] as String? ?? '',
      );
}

class Txn {
  Txn({
    required this.id,
    required this.account,
    required this.type,
    required this.title,
    required this.amount,
    required this.date,
    required this.reference,
  });

  final String id;
  final String account;
  final String type;
  final String title;
  final double amount;
  final String date;
  final String reference;

  Map<String, dynamic> toJson() => {
        'id': id,
        'account': account,
        'type': type,
        'title': title,
        'amount': amount,
        'date': date,
        'reference': reference,
      };

  factory Txn.fromJson(Map<String, dynamic> j) => Txn(
        id: j['id'] as String? ?? '',
        account: j['account'] as String? ?? '',
        type: j['type'] as String? ?? '',
        title: j['title'] as String? ?? '',
        amount: _d(j['amount']),
        date: j['date'] as String? ?? '',
        reference: j['reference'] as String? ?? '',
      );
}

class Beneficiary {
  Beneficiary({required this.id, required this.account, required this.name, required this.accountNumber, required this.bank});
  final String id;
  final String account;
  final String name;
  final String accountNumber;
  final String bank;
  Map<String, dynamic> toJson() => {'id': id, 'account': account, 'name': name, 'accountNumber': accountNumber, 'bank': bank};
  factory Beneficiary.fromJson(Map<String, dynamic> j) => Beneficiary(
        id: j['id'] as String? ?? '',
        account: j['account'] as String? ?? '',
        name: j['name'] as String? ?? '',
        accountNumber: j['accountNumber'] as String? ?? '',
        bank: j['bank'] as String? ?? '',
      );
}

class CardItem {
  CardItem({
    required this.id,
    required this.account,
    required this.label,
    required this.number,
    required this.expiry,
    required this.cvv,
    required this.holder,
    this.kind = 'VISA',
    this.frozen = false,
  });

  final String id;
  final String account;
  final String label;

  /// 16-digit VISA-style card number (starts with 4, Luhn valid).
  final String number;
  final String expiry; // MM/YY
  final String cvv; // 3 digits
  final String holder; // account holder name
  final String kind;
  bool frozen;

  String get last4 => number.length >= 4 ? number.substring(number.length - 4) : number;

  String get formattedNumber {
    if (number.length != 16) return number;
    return '${number.substring(0, 4)} ${number.substring(4, 8)} ${number.substring(8, 12)} ${number.substring(12, 16)}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'account': account,
        'label': label,
        'number': number,
        'last4': last4,
        'expiry': expiry,
        'cvv': cvv,
        'holder': holder,
        'kind': kind,
        'frozen': frozen,
      };

  factory CardItem.fromJson(Map<String, dynamic> j) => CardItem(
        id: j['id'] as String? ?? '',
        account: j['account'] as String? ?? '',
        label: j['label'] as String? ?? '',
        number: j['number'] as String? ?? '',
        expiry: j['expiry'] as String? ?? '',
        cvv: j['cvv'] as String? ?? '',
        holder: j['holder'] as String? ?? '',
        kind: j['kind'] as String? ?? 'VISA',
        frozen: j['frozen'] == true,
      );
}

class BillRecord {
  BillRecord({required this.id, required this.account, required this.category, required this.provider, required this.reference, required this.amount, required this.date, required this.status});
  final String id;
  final String account;
  final String category;
  final String provider;
  final String reference;
  final double amount;
  final String date;
  final String status;
  Map<String, dynamic> toJson() => {'id': id, 'account': account, 'category': category, 'provider': provider, 'reference': reference, 'amount': amount, 'date': date, 'status': status};
  factory BillRecord.fromJson(Map<String, dynamic> j) => BillRecord(
        id: j['id'] as String? ?? '',
        account: j['account'] as String? ?? '',
        category: j['category'] as String? ?? '',
        provider: j['provider'] as String? ?? '',
        reference: j['reference'] as String? ?? '',
        amount: _d(j['amount']),
        date: j['date'] as String? ?? '',
        status: j['status'] as String? ?? '',
      );
}

class DepositOrder {
  DepositOrder({required this.id, required this.account, required this.amount, required this.months, required this.rate, required this.start, required this.maturity, required this.status});
  final String id;
  final String account;
  final double amount;
  final int months;
  final double rate;
  final String start;
  final String maturity;
  final String status;
  Map<String, dynamic> toJson() => {'id': id, 'account': account, 'amount': amount, 'months': months, 'rate': rate, 'start': start, 'maturity': maturity, 'status': status};
  factory DepositOrder.fromJson(Map<String, dynamic> j) => DepositOrder(
        id: j['id'] as String? ?? '',
        account: j['account'] as String? ?? '',
        amount: _d(j['amount']),
        months: j['months'] is num ? (j['months'] as num).toInt() : 12,
        rate: _d(j['rate']),
        start: j['start'] as String? ?? '',
        maturity: j['maturity'] as String? ?? '',
        status: j['status'] as String? ?? '',
      );
}

class StandingOrder {
  StandingOrder({required this.id, required this.account, required this.title, required this.toAccount, required this.amount, required this.day, this.active = true});
  final String id;
  final String account;
  final String title;
  final String toAccount;
  final double amount;
  final int day;
  bool active;
  Map<String, dynamic> toJson() => {'id': id, 'account': account, 'title': title, 'toAccount': toAccount, 'amount': amount, 'day': day, 'active': active};
  factory StandingOrder.fromJson(Map<String, dynamic> j) => StandingOrder(
        id: j['id'] as String? ?? '',
        account: j['account'] as String? ?? '',
        title: j['title'] as String? ?? '',
        toAccount: j['toAccount'] as String? ?? '',
        amount: _d(j['amount']),
        day: j['day'] is num ? (j['day'] as num).toInt() : 1,
        active: j['active'] != false,
      );
}

class ServiceRequest {
  ServiceRequest({required this.id, required this.account, required this.title, required this.note, required this.status, required this.date});
  final String id;
  final String account;
  final String title;
  final String note;
  final String status;
  final String date;
  Map<String, dynamic> toJson() => {'id': id, 'account': account, 'title': title, 'note': note, 'status': status, 'date': date};
  factory ServiceRequest.fromJson(Map<String, dynamic> j) => ServiceRequest(
        id: j['id'] as String? ?? '',
        account: j['account'] as String? ?? '',
        title: j['title'] as String? ?? '',
        note: j['note'] as String? ?? '',
        status: j['status'] as String? ?? '',
        date: j['date'] as String? ?? '',
      );
}

class AppStore extends ChangeNotifier {
  AppStore({LedgerStorage? storage}) : _storage = storage ?? PrefsStorage();

  static const String stateKey = 'zaida_bank_state_v1';
  static const double welcomeBalance = 25000;
  static const int maxCardsPerAccount = 3;
  static const Duration sessionLength = Duration(minutes: 10);

  final LedgerStorage _storage;
  final Map<String, BankAccount> accounts = {};
  final List<Txn> txns = [];
  final List<Beneficiary> beneficiaries = [];
  final List<CardItem> cards = [];
  final List<BillRecord> bills = [];
  final List<DepositOrder> deposits = [];
  final List<StandingOrder> standingOrders = [];
  final List<ServiceRequest> requests = [];
  String? sessionAccount;
  String? sessionExpiresAt;
  bool sessionExpiredNotice = false;
  bool loaded = false;

  final Random _rand = Random();

  BankAccount? get account => sessionAccount == null ? null : accounts[sessionAccount];

  bool get sessionExpired {
    if (sessionAccount == null) return false;
    final exp = DateTime.tryParse(sessionExpiresAt ?? '');
    if (exp == null) return false;
    return DateTime.now().isAfter(exp);
  }

  List<Txn> myTxns() => txns.where((t) => t.account == sessionAccount).toList();
  List<Beneficiary> myBeneficiaries() => beneficiaries.where((b) => b.account == sessionAccount).toList();
  List<CardItem> myCards() => cards.where((c) => c.account == sessionAccount).toList();
  List<BillRecord> myBills() => bills.where((b) => b.account == sessionAccount).toList();
  List<DepositOrder> myDeposits() => deposits.where((d) => d.account == sessionAccount).toList();
  List<StandingOrder> myStandingOrders() => standingOrders.where((s) => s.account == sessionAccount).toList();
  List<ServiceRequest> myRequests() => requests.where((r) => r.account == sessionAccount).toList();

  Future<void> load() async {
    try {
      final raw = await _storage.read(stateKey);
      if (raw != null && raw.isNotEmpty) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        accounts.clear();
        final accs = j['accounts'] as Map<String, dynamic>? ?? {};
        accs.forEach((k, v) => accounts[k] = BankAccount.fromJson(v as Map<String, dynamic>));
        txns
          ..clear()
          ..addAll(((j['txns'] as List?) ?? []).map((e) => Txn.fromJson(e as Map<String, dynamic>)));
        beneficiaries
          ..clear()
          ..addAll(((j['beneficiaries'] as List?) ?? []).map((e) => Beneficiary.fromJson(e as Map<String, dynamic>)));
        cards.clear();
        for (final raw in ((j['cards'] as List?) ?? [])) {
          cards.add(_cardFromStored(raw as Map<String, dynamic>));
        }
        bills
          ..clear()
          ..addAll(((j['bills'] as List?) ?? []).map((e) => BillRecord.fromJson(e as Map<String, dynamic>)));
        deposits
          ..clear()
          ..addAll(((j['deposits'] as List?) ?? []).map((e) => DepositOrder.fromJson(e as Map<String, dynamic>)));
        standingOrders
          ..clear()
          ..addAll(((j['standingOrders'] as List?) ?? []).map((e) => StandingOrder.fromJson(e as Map<String, dynamic>)));
        requests
          ..clear()
          ..addAll(((j['requests'] as List?) ?? []).map((e) => ServiceRequest.fromJson(e as Map<String, dynamic>)));
        sessionAccount = j['session'] as String?;
        sessionExpiresAt = j['sessionExpiresAt'] as String?;
      }
      if (_repairCards()) {
        await _writeState();
      }
    } catch (_) {
      // ignore corrupt state
    }
    loaded = true;
    notifyListeners();
  }

  Future<void> _writeState() async {
    final j = <String, dynamic>{
      'accounts': accounts.map((k, v) => MapEntry(k, v.toJson())),
      'txns': txns.map((e) => e.toJson()).toList(),
      'beneficiaries': beneficiaries.map((e) => e.toJson()).toList(),
      'cards': cards.map((e) => e.toJson()).toList(),
      'bills': bills.map((e) => e.toJson()).toList(),
      'deposits': deposits.map((e) => e.toJson()).toList(),
      'standingOrders': standingOrders.map((e) => e.toJson()).toList(),
      'requests': requests.map((e) => e.toJson()).toList(),
      'session': sessionAccount,
      'sessionExpiresAt': sessionExpiresAt,
    };
    await _storage.write(stateKey, jsonEncode(j));
  }

  Future<void> _save() async {
    await _writeState();
    notifyListeners();
  }

  /// Builds a card from saved JSON, upgrading old cards (which only had
  /// last4) to a full fake VISA card keeping their last 4 digits.
  CardItem _cardFromStored(Map<String, dynamic> j) {
    final number = j['number'] as String? ?? '';
    final oldLast4 = j['last4'] as String? ?? '';
    final expiry = j['expiry'] as String? ?? '';
    final cvv = j['cvv'] as String? ?? '';
    final label = j['label'] as String? ?? '';
    final account = j['account'] as String? ?? '';
    final savedHolder = j['holder'] as String? ?? '';
    final ownerName = accounts[account]?.name ?? '';
    return CardItem(
      id: j['id'] as String? ?? '',
      account: account,
      label: label.isEmpty ? 'بطاقة فيزا' : label,
      number: RegExp(r'^4\d{15}$').hasMatch(number) ? number : _genCardNumber(ending: oldLast4),
      expiry: RegExp(r'^(0[1-9]|1[0-2])/\d{2}$').hasMatch(expiry) ? expiry : _genExpiry(),
      cvv: RegExp(r'^\d{3}$').hasMatch(cvv) ? cvv : _genCvv(),
      holder: savedHolder.isNotEmpty ? savedHolder : ownerName,
      kind: 'VISA',
      frozen: j['frozen'] == true,
    );
  }

  /// Gives any card still missing details a full fake VISA number, expiry,
  /// CVV and holder name.
  bool _repairCards() {
    var changed = false;
    for (var i = 0; i < cards.length; i++) {
      final c = cards[i];
      final okNumber = RegExp(r'^4\d{15}$').hasMatch(c.number);
      final okExpiry = RegExp(r'^(0[1-9]|1[0-2])/\d{2}$').hasMatch(c.expiry);
      final okCvv = RegExp(r'^\d{3}$').hasMatch(c.cvv);
      final ownerName = accounts[c.account]?.name ?? '';
      final holder = c.holder.isNotEmpty ? c.holder : ownerName;
      if (okNumber && okExpiry && okCvv && holder.isNotEmpty && c.kind == 'VISA') continue;
      cards[i] = CardItem(
        id: c.id,
        account: c.account,
        label: c.label.isEmpty ? 'بطاقة فيزا' : c.label,
        number: okNumber ? c.number : _genCardNumber(ending: c.last4),
        expiry: okExpiry ? c.expiry : _genExpiry(),
        cvv: okCvv ? c.cvv : _genCvv(),
        holder: holder,
        kind: 'VISA',
        frozen: c.frozen,
      );
      changed = true;
    }
    return changed;
  }

  String _genCardNumber({String ending = ''}) {
    final r = Random.secure();
    final tail = RegExp(r'^\d{4}$').hasMatch(ending) ? ending : '';
    for (var attempt = 0; attempt < 50; attempt++) {
      if (tail.isNotEmpty) {
        final head = StringBuffer('4');
        for (var i = 0; i < 10; i++) {
          head.write(r.nextInt(10));
        }
        for (var d = 0; d <= 9; d++) {
          final candidate = '$head$d$tail';
          if (luhnValid(candidate) && !cards.any((c) => c.number == candidate)) return candidate;
        }
      } else {
        final head = StringBuffer('4');
        for (var i = 0; i < 14; i++) {
          head.write(r.nextInt(10));
        }
        for (var d = 0; d <= 9; d++) {
          final candidate = '$head$d';
          if (luhnValid(candidate) && !cards.any((c) => c.number == candidate)) return candidate;
        }
      }
    }
    final rnd = Random.secure();
    return '4${List.generate(15, (_) => rnd.nextInt(10)).join()}';
  }

  String _genExpiry() {
    final r = Random.secure();
    final month = 1 + r.nextInt(12);
    final year = DateTime.now().year + 3 + r.nextInt(4);
    return '${month.toString().padLeft(2, '0')}/${year.toString().substring(2)}';
  }

  String _genCvv() {
    final r = Random.secure();
    return (100 + r.nextInt(900)).toString();
  }

  CardItem _newVisaCard(BankAccount owner, {required String label}) {
    return CardItem(
      id: _newId(),
      account: owner.number,
      label: label,
      number: _genCardNumber(),
      expiry: _genExpiry(),
      cvv: _genCvv(),
      holder: owner.name,
      kind: 'VISA',
    );
  }

  String _newId() => '${DateTime.now().microsecondsSinceEpoch}${_rand.nextInt(999)}';

  String _ref() {
    final r = Random.secure();
    final buf = StringBuffer('ZA');
    for (var i = 0; i < 8; i++) {
      buf.write(r.nextInt(10));
    }
    return buf.toString();
  }

  void _startSession(String number) {
    sessionAccount = number;
    sessionExpiresAt = DateTime.now().add(sessionLength).toIso8601String();
    sessionExpiredNotice = false;
  }

  Future<void> expireSession() async {
    sessionAccount = null;
    sessionExpiresAt = null;
    sessionExpiredNotice = true;
    await _save();
  }

  Future<void> logout() async {
    sessionAccount = null;
    sessionExpiresAt = null;
    sessionExpiredNotice = false;
    await _save();
  }

  Future<BankAccount> register({
    required String name,
    required String phone,
    required String password,
    required String email,
    required String dob,
    required String gender,
    required String idType,
    String idNumber = '',
    String idPhotoPath = '',
    String facePhotoPath = '',
    bool faceEnrolled = false,
    String faceId = '',
    double liveness = 0,
  }) async {
    final cleanName = name.trim();
    final cleanPhone = digitsOnly(phone);
    if (cleanName.length < 2) throw StoreException('اكتب الاسم الكامل');
    if (cleanPhone.length < 11) throw StoreException('رقم الموبايل غير صحيح');
    if (password.length < 4) throw StoreException('كلمة المرور لازم 4 خانات على الأقل');
    if (!email.contains('@') || !email.contains('.')) throw StoreException('اكتب إيميل صحيح');
    if (dob.trim().isEmpty) throw StoreException('اكتب تاريخ الميلاد');
    if (gender.isEmpty) throw StoreException('اختر الجنس');
    if (idType.isEmpty) throw StoreException('اختر نوع المستند');
    if (idPhotoPath.isEmpty) throw StoreException('ارفع صورة المستند');
    if (accounts.values.any((a) => a.phone == cleanPhone)) {
      throw StoreException('الرقم مسجّل من قبل — سجّل الدخول');
    }
    final rnd = Random.secure();
    String number;
    do {
      final sb = StringBuffer();
      sb.write(1 + rnd.nextInt(9));
      for (var i = 0; i < 5; i++) {
        sb.write(rnd.nextInt(10));
      }
      number = sb.toString();
    } while (accounts.containsKey(number));
    final acc = BankAccount(
      number: number,
      name: cleanName,
      phone: cleanPhone,
      email: email.trim(),
      dob: dob.trim(),
      gender: gender,
      idType: idType,
      idNumber: idNumber.trim(),
      idPhotoPath: idPhotoPath,
      facePhotoPath: facePhotoPath,
      faceId: faceId,
      liveness: liveness,
      faceEnrolled: faceEnrolled,
      passwordHash: hashPassword(password),
      balance: welcomeBalance,
      createdAt: DateTime.now().toIso8601String(),
    );
    accounts[number] = acc;
    txns.insert(
      0,
      Txn(
        id: _newId(),
        account: number,
        type: 'welcome',
        title: 'رصيد ترحيبي (بانتظار الموافقة)',
        amount: welcomeBalance,
        date: DateTime.now().toIso8601String(),
        reference: 'WELCOME',
      ),
    );
    cards.add(_newVisaCard(acc, label: 'بطاقة فيزا — رئيسية'));
    sessionAccount = null;
    sessionExpiresAt = null;
    await _save();
    return acc;
  }

  BankAccount? findAccount(String identifier) {
    final id = normalizeIdentifier(identifier);
    if (accounts.containsKey(id)) return accounts[id];
    for (final a in accounts.values) {
      if (a.phone == id) return a;
    }
    return null;
  }

  /// Verifies identifier + password locally and returns the account (no session yet).
  BankAccount verifyCredentials(String identifier, String password) {
    final acc = findAccount(identifier);
    if (acc == null) throw StoreException('ما لقينا حساب بهذا الرقم');
    if (acc.passwordHash != hashPassword(password)) throw StoreException('كلمة المرور غلط');
    return acc;
  }

  Future<BankAccount> login({required String identifier, required String password}) async {
    final acc = verifyCredentials(identifier, password);
    if (acc.status != 'approved') return acc; // caller checks status
    _startSession(acc.number);
    await _save();
    return acc;
  }

  Future<BankAccount?> loginAccount(String number) async {
    final acc = accounts[number];
    if (acc == null) return null;
    _startSession(acc.number);
    await _save();
    return acc;
  }

  Future<String> refreshStatus(String number) async {
    final acc = accounts[number];
    if (acc == null) return 'unknown';
    final res = await BankApi.status(number, passwordHash: acc.passwordHash);
    if (res['ok'] == true) {
      final st = res['status'];
      if (st is String && st.isNotEmpty) acc.status = st;
      final topup = res['topupTotal'];
      if (topup is num) _applyTopup(acc, topup.toDouble());
      acc.frozen = res['frozen'] == true;
      await _save();
    }
    return acc.status;
  }

  Future<Map<String, dynamic>> syncAccount(String number) async {
    final acc = accounts[number];
    if (acc == null) return {'ok': false};
    final mine = cards.where((c) => c.account == number).map((c) => c.toJson()).toList();
    final res = await BankApi.sync(account: number, passwordHash: acc.passwordHash, cards: mine);
    if (res['ok'] == true) {
      final st = res['status'];
      if (st is String && st.isNotEmpty) acc.status = st;
      final topup = res['topupTotal'];
      if (topup is num) _applyTopup(acc, topup.toDouble());
      acc.frozen = res['frozen'] == true;
      await _save();
    }
    return res;
  }

  void _applyTopup(BankAccount acc, double total) {
    final delta = total - acc.topupApplied;
    if (delta.abs() < 0.005) return;
    acc.topupApplied = total;
    acc.balance += delta;
    final pos = delta > 0;
    txns.insert(
      0,
      Txn(
        id: _newId(),
        account: acc.number,
        type: pos ? 'topup' : 'withdraw_to_zaida',
        title: pos ? 'شحن رصيد من الإدارة' : 'سحب إلى زائدة',
        amount: delta,
        date: DateTime.now().toIso8601String(),
        reference: pos ? 'TOPUP' : 'ZAIDA_OUT',
      ),
    );
  }

  Future<void> markBotSent(String number, bool wasSent) async {
    final acc = accounts[number];
    if (acc == null) return;
    acc.botSent = wasSent;
    await _save();
  }

  BankAccount _active() {
    final acc = account;
    if (acc == null) throw StoreException('سجّل الدخول أول');
    if (sessionExpired) {
      sessionAccount = null;
      sessionExpiresAt = null;
      sessionExpiredNotice = true;
      notifyListeners();
      throw StoreException('انتهت الجلسة — سجّل الدخول مرة ثانية');
    }
    if (acc.status == 'pending') throw StoreException('حسابك لسه ناطر موافقة المشرف');
    if (acc.status == 'rejected') throw StoreException('تم رفض طلب فتح الحساب');
    if (acc.status == 'banned') throw StoreException('تم حظر الحساب — تواصل مع الإدارة');
    if (acc.frozen) throw StoreException('الحساب موقوف — العمليات متوقفة حالياً');
    return acc;
  }

  void _checkAmount(BankAccount acc, double amount) {
    if (amount <= 0) throw StoreException('اكتب مبلغ صحيح');
    if (amount > acc.balance) throw StoreException('الرصيد ما يكفي');
  }

  Future<Txn> transferToExternalZaida({required String toNumber, required String toName, required double amount, String note = ''}) async {
    final me = _active();
    if (toNumber == me.number) throw StoreException('ما تقدر تحوّل لنفس الحساب');
    _checkAmount(me, amount);
    me.balance -= amount;
    final ref = _ref();
    final now = DateTime.now().toIso8601String();
    final who = toName.isEmpty ? toNumber : toName;
    final out = Txn(id: _newId(), account: me.number, type: 'transfer_out', title: 'تحويل إلى ' + who, amount: -amount, date: now, reference: ref);
    txns.insert(0, out);
    await _save();
    return out;
  }

  Future<Txn> transferToZaidaWallet({required String walletNo, required String walletName, required double amount, String note = ''}) async {
    final me = _active();
    final no = walletNo.replaceAll(RegExp(r'[^0-9]'), '');
    if (!isZaidaWalletNo(no)) throw StoreException('رقم المحفظة لازم 8 أرقام يبدأ بـ42');
    _checkAmount(me, amount);
    final ref = _ref();
    final res = await BankApi.walletDeposit(account: me.number, passwordHash: me.passwordHash, walletNo: no, sdg: amount, ref: ref);
    if (res['ok'] != true) {
      final e = (res['error'] ?? '').toString();
      if (e == 'insufficient_balance') throw StoreException('الرصيد ما يكفي');
      if (e == 'daily_limit') {
        final rem = res['remaining'];
        throw StoreException(rem is num ? 'تجاوزت الحد اليومي 3,000,000 ج.س — المتبقي اليوم ${rem.toStringAsFixed(0)} ج.س' : 'تجاوزت الحد اليومي 3,000,000 ج.س');
      }
      if (e == 'amount_too_large') throw StoreException('أقصى مبلغ للعملية الواحدة 3,000,000 ج.س');
      if (e == 'duplicate_ref') throw StoreException('نفس العملية اتسجلت — جرب رقم مرجع جديد');
      if (e == 'wallet_not_found' || e == 'not_found') throw StoreException('رقم المحفظة مش موجود');
      if (e == 'invalid_wallet') throw StoreException('رقم المحفظة لازم 8 أرقام يبدأ بـ42');
      if (e == 'amount_step') throw StoreException('المبلغ لازم يكون مضاعفات 10 ج.س (1 Z = 1000 ج.س)');
      if (e == 'wrong_password' || e == 'unauthorized') throw StoreException('انتهت الجلسة — سجّل الدخول مرة ثانية');
      if (e == 'account_not_active' || e == 'frozen') throw StoreException('الحساب موقوف — العمليات متوقفة حالياً');
      if (e == 'too_many_requests') throw StoreException('محاولات كثيرة — جرب بعد شوي');
      throw StoreException('ما قدرنا نكمل التحويل — جرب مرة ثانية');
    }
    final nb = res['balance'];
    if (nb is num) {
      me.balance = nb.toDouble();
    } else {
      me.balance -= amount;
    }
    final now = DateTime.now().toIso8601String();
    final who = walletName.isEmpty ? 'محفظة زايدة' : walletName;
    final out = Txn(id: _newId(), account: me.number, type: 'wallet_deposit', title: 'تحويل إلى محفظة زايدة — ' + who, amount: -amount, date: now, reference: ref);
    txns.insert(0, out);
    await _save();
    return out;
  }

  Future<Txn> transferToZaida({required String toNumber, required double amount, String note = ''}) async {
    final me = _active();
    if (toNumber == me.number) throw StoreException('ما تقدر تحوّل لنفس الحساب');
    final to = accounts[toNumber];
    if (to == null) throw StoreException('رقم الحساب غير موجود في بنك زايدة');
    _checkAmount(me, amount);
    me.balance -= amount;
    to.balance += amount;
    final ref = _ref();
    final now = DateTime.now().toIso8601String();
    final out = Txn(id: _newId(), account: me.number, type: 'transfer_out', title: 'تحويل إلى ${to.name}', amount: -amount, date: now, reference: ref);
    final inn = Txn(id: _newId(), account: to.number, type: 'transfer_in', title: 'تحويل من ${me.name}', amount: amount, date: now, reference: ref);
    txns.insert(0, out);
    txns.insert(0, inn);
    await _save();
    return out;
  }

  Future<Txn> transferOtherBank({required String cardNumber, required double amount}) async {
    final me = _active();
    _checkAmount(me, amount);
    final tail = cardNumber.length >= 4 ? cardNumber.substring(cardNumber.length - 4) : cardNumber;
    me.balance -= amount;
    final ref = _ref();
    final tx = Txn(id: _newId(), account: me.number, type: 'other_out', title: 'تحويل لبنك آخر • •••$tail', amount: -amount, date: DateTime.now().toIso8601String(), reference: ref);
    txns.insert(0, tx);
    await _save();
    return tx;
  }

  Future<Txn> mobilePayment({required String phone, required double amount}) async {
    final me = _active();
    _checkAmount(me, amount);
    me.balance -= amount;
    final ref = _ref();
    final tx = Txn(id: _newId(), account: me.number, type: 'mobile', title: 'دفع عبر الموبايل $phone', amount: -amount, date: DateTime.now().toIso8601String(), reference: ref);
    txns.insert(0, tx);
    await _save();
    return tx;
  }

  Future<Txn> payBill({required String category, required String provider, required String reference, required double amount}) async {
    final me = _active();
    _checkAmount(me, amount);
    me.balance -= amount;
    final ref = _ref();
    final now = DateTime.now().toIso8601String();
    bills.insert(0, BillRecord(id: _newId(), account: me.number, category: category, provider: provider, reference: reference, amount: amount, date: now, status: 'مدفوعة'));
    final tx = Txn(id: _newId(), account: me.number, type: 'bill', title: '$category — $provider', amount: -amount, date: now, reference: ref);
    txns.insert(0, tx);
    await _save();
    return tx;
  }

  Future<String> cardlessWithdraw(double amount) async {
    final me = _active();
    _checkAmount(me, amount);
    me.balance -= amount;
    final r = Random.secure();
    final code = List.generate(6, (_) => r.nextInt(10)).join();
    final ref = _ref();
    txns.insert(
      0,
      Txn(id: _newId(), account: me.number, type: 'withdraw', title: 'سحب بدون بطاقة', amount: -amount, date: DateTime.now().toIso8601String(), reference: ref),
    );
    await _save();
    return code;
  }

  Future<DepositOrder> createDeposit({required double amount, required int months}) async {
    final me = _active();
    _checkAmount(me, amount);
    final rate = months == 3 ? 12.0 : (months == 6 ? 15.0 : 18.0);
    me.balance -= amount;
    final now = DateTime.now();
    final maturity = now.add(Duration(days: months * 30));
    final order = DepositOrder(
      id: _newId(),
      account: me.number,
      amount: amount,
      months: months,
      rate: rate,
      start: now.toIso8601String(),
      maturity: maturity.toIso8601String(),
      status: 'نشطة',
    );
    deposits.insert(0, order);
    txns.insert(
      0,
      Txn(id: _newId(), account: me.number, type: 'deposit', title: 'وديعة استثمارية $months شهر', amount: -amount, date: now.toIso8601String(), reference: _ref()),
    );
    await _save();
    return order;
  }

  Future<Txn> ecommercePurchase({required String title, required double amount}) async {
    final me = _active();
    _checkAmount(me, amount);
    me.balance -= amount;
    final tx = Txn(id: _newId(), account: me.number, type: 'ecommerce', title: title, amount: -amount, date: DateTime.now().toIso8601String(), reference: _ref());
    txns.insert(0, tx);
    await _save();
    return tx;
  }

  Future<Txn> fxPurchase({required String currency, required double foreignAmount, required double rate}) async {
    final me = _active();
    final cost = foreignAmount * rate;
    _checkAmount(me, cost);
    me.balance -= cost;
    final tx = Txn(id: _newId(), account: me.number, type: 'fx', title: 'شراء $foreignAmount $currency', amount: -cost, date: DateTime.now().toIso8601String(), reference: _ref());
    txns.insert(0, tx);
    await _save();
    return tx;
  }

  Future<void> addBeneficiary({required String name, required String accountNumber, required String bank}) async {
    final me = _active();
    if (name.trim().isEmpty) throw StoreException('اكتب اسم المستفيد');
    if (days(accountNumber) < 6) throw StoreException('اكتب رقم حساب صحيح');
    beneficiaries.add(Beneficiary(id: _newId(), account: me.number, name: name.trim(), accountNumber: accountNumber, bank: bank));
    await _save();
  }

  int days(String x) => digitsOnly(x).length;

  Future<void> removeBeneficiary(String id) async {
    beneficiaries.removeWhere((b) => b.id == id);
    await _save();
  }

  Future<void> toggleCard(String id) async {
    for (final c in cards) {
      if (c.id == id) {
        c.frozen = !c.frozen;
        break;
      }
    }
    await _save();
  }

  Future<CardItem> addCard() async {
    final me = _active();
    final mine = myCards();
    if (mine.length >= maxCardsPerAccount) {
      throw StoreException('الحد الأقصى $maxCardsPerAccount بطاقات لكل حساب');
    }
    final card = _newVisaCard(
      me,
      label: mine.isEmpty ? 'بطاقة فيزا — رئيسية' : 'بطاقة فيزا — إضافية ${mine.length}',
    );
    cards.add(card);
    await _save();
    return card;
  }

  Future<void> addStandingOrder({required String title, required String toAccount, required double amount, required int day}) async {
    final me = _active();
    if (amount <= 0) throw StoreException('اكتب مبلغ صحيح');
    standingOrders.insert(0, StandingOrder(id: _newId(), account: me.number, title: title.trim().isEmpty ? 'أمر دفع دائم' : title.trim(), toAccount: toAccount, amount: amount, day: day.clamp(1, 28)));
    await _save();
  }

  Future<void> toggleStandingOrder(String id) async {
    for (final s in standingOrders) {
      if (s.id == id) {
        s.active = !s.active;
        break;
      }
    }
    await _save();
  }

  Future<void> addRequest({required String title, required String note}) async {
    final me = _active();
    if (title.trim().isEmpty) throw StoreException('اكتب عنوان الطلب');
    requests.insert(0, ServiceRequest(id: _newId(), account: me.number, title: title.trim(), note: note.trim(), status: 'قيد المراجعة', date: DateTime.now().toIso8601String()));
    await _save();
  }

  Future<void> changePassword({required String oldPassword, required String newPassword}) async {
    final me = _active();
    if (me.passwordHash != hashPassword(oldPassword)) throw StoreException('كلمة المرور الحالية غلط');
    if (newPassword.length < 4) throw StoreException('كلمة المرور الجديدة لازم 4 خانات على الأقل');
    me.passwordHash = hashPassword(newPassword);
    await _save();
  }

  Future<void> resetPassword({required String accountNumber, required String phone, required String newPassword}) async {
    final acc = accounts[accountNumber];
    if (acc == null) throw StoreException('رقم الحساب غير موجود');
    if (acc.phone != digitsOnly(phone)) throw StoreException('رقم الموبايل ما يطابق الحساب');
    if (newPassword.length < 4) throw StoreException('كلمة المرور الجديدة لازم 4 خانات على الأقل');
    acc.passwordHash = hashPassword(newPassword);
    await _save();
  }

  /// Recovery: send face photo + account to the owner through the bot.
  Future<Map<String, dynamic>> requestPasswordReset({required String accountNumber, required String facePhoto, String faceId = '', double liveness = 0}) {
    return BankApi.forgotPassword(account: accountNumber, facePhoto: facePhoto, faceId: faceId, liveness: liveness);
  }

  /// Recovery: set the new password once the owner approved (server enforces it).
  Future<void> applyNewPassword({required String accountNumber, required String newPassword}) async {
    if (newPassword.length < 4) throw StoreException('كلمة المرور الجديدة لازم 4 خانات على الأقل');
    final hash = hashPassword(newPassword);
    final res = await BankApi.resetPassword(account: accountNumber, passwordHash: hash);
    if (res['ok'] != true) {
      final e = res['error'];
      if (e == 'pending_approval') throw StoreException('الطلب لسا ناطر موافقة الإدارة');
      if (e == 'rejected') throw StoreException('الإدارة رفضت طلب الاستعادة');
      if (e == 'already_done') throw StoreException('تم تعيين كلمة المرور — سجّل الدخول');
      if (e == 'approval_expired') throw StoreException('مضى وقت الموافقة — اطلب الاستعادة من جديد');
      if (e == 'not_found') throw StoreException('رقم الحساب غير موجود');
      throw StoreException('ما قدرنا نحدد كلمة المرور — حاول مرة ثانية');
    }
    final acc = accounts[accountNumber];
    if (acc != null) {
      acc.passwordHash = hash;
      await _save();
    }
  }

  Future<void> markFaceEnrolled(String number, {String faceId = '', double liveness = 0, String facePhotoPath = ''}) async {
    final acc = accounts[number];
    if (acc == null) return;
    acc.faceEnrolled = true;
    if (faceId.isNotEmpty) acc.faceId = faceId;
    if (liveness > 0) acc.liveness = liveness;
    if (facePhotoPath.isNotEmpty) acc.facePhotoPath = facePhotoPath;
    await _save();
  }

  Future<void> resetAll() async {
    accounts.clear();
    txns.clear();
    beneficiaries.clear();
    cards.clear();
    bills.clear();
    deposits.clear();
    standingOrders.clear();
    requests.clear();
    sessionAccount = null;
    sessionExpiresAt = null;
    sessionExpiredNotice = false;
    await _storage.write(stateKey, '');
    notifyListeners();
  }
}
