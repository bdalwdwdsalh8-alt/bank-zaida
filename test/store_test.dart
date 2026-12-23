import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:bank_zaida/store.dart';

void main() {
  test('register, approval gate, login, transfer, bill, deposit', () async {
    final store = AppStore(storage: MemoryStorage());
    await store.load();
    final a = await store.register(
      name: 'عبدالودود صالح',
      phone: '249912345678',
      password: '1234',
      email: 'a@b.com',
      dob: '2000-01-01',
      gender: 'ذكر',
      idType: 'جواز سفر',
      idPhotoPath: '/tmp/x.jpg',
    );
    expect(a.number.length, 6);
    expect(a.status, 'pending');
    final pending = await store.login(identifier: a.number, password: '1234');
    expect(pending.status, 'pending');
    expect(store.account, isNull);
    a.status = 'approved';
    final logged = await store.login(identifier: '249912345678', password: '1234');
    expect(logged.number, a.number);
    expect(store.account, isNotNull);

    final b = await store.register(
      name: 'محمد أحمد',
      phone: '249900000001',
      password: '5678',
      email: 'b@b.com',
      dob: '1999-01-01',
      gender: 'ذكر',
      idType: 'رقم وطني',
      idPhotoPath: '/tmp/y.jpg',
    );
    expect(b.number.length, 6);
    b.status = 'approved';
    await store.loginAccount(a.number);
    final tx = await store.transferToZaida(toNumber: b.number, amount: 5000);
    expect(tx.amount, -5000);
    expect(store.account!.balance, AppStore.welcomeBalance - 5000);
    expect(store.accounts[b.number]!.balance, AppStore.welcomeBalance + 5000);
    await store.payBill(category: 'شراء الكهرباء', provider: 'شركة سوداني للكهرباء', reference: '123', amount: 1000);
    expect(store.account!.balance, AppStore.welcomeBalance - 6000);
    await store.createDeposit(amount: 2000, months: 6);
    expect(store.account!.balance, AppStore.welcomeBalance - 8000);
    expect(store.myDeposits().length, 1);
    expect(store.myTxns().isNotEmpty, true);
  });

  test('insufficient balance and frozen account are rejected', () async {
    final store = AppStore(storage: MemoryStorage());
    await store.load();
    final a = await store.register(
      name: 'تجربة',
      phone: '249900000009',
      password: '1234',
      email: 't@t.com',
      dob: '2000-01-01',
      gender: 'أنثى',
      idType: 'جواز سفر',
      idPhotoPath: '/tmp/z.jpg',
    );
    a.status = 'approved';
    await store.loginAccount(a.number);
    await expectLater(
      store.transferOtherBank(cardNumber: '1234567890123456', amount: 9999999),
      throwsA(isA<StoreException>()),
    );
    a.frozen = true;
    await expectLater(
      store.mobilePayment(phone: '249912345678', amount: 10),
      throwsA(isA<StoreException>()),
    );
  });

  test('session expires after 10 minutes', () async {
    final store = AppStore(storage: MemoryStorage());
    await store.load();
    final a = await store.register(
      name: 'تجربة',
      phone: '249900000010',
      password: '1234',
      email: 't@t.com',
      dob: '2000-01-01',
      gender: 'ذكر',
      idType: 'جواز سفر',
      idPhotoPath: '/tmp/z.jpg',
    );
    a.status = 'approved';
    await store.loginAccount(a.number);
    expect(store.sessionExpired, false);
    store.sessionExpiresAt = DateTime.now().subtract(const Duration(minutes: 1)).toIso8601String();
    expect(store.sessionExpired, true);
  });

  test('zaida wallet number format (8 digits starting 42)', () async {
    expect(isZaidaWalletNo('42123456'), true);
    expect(isZaidaWalletNo('42000001'), true);
    expect(isZaidaWalletNo('4212345'), false);
    expect(isZaidaWalletNo('52123456'), false);
    expect(isZaidaWalletNo('421234567'), false);
  });

  test('virtual VISA cards: visible details, max 3, freeze, persistence', () async {
    final storage = MemoryStorage();
    final store = AppStore(storage: storage);
    await store.load();
    final a = await store.register(
      name: 'عبدالودود صالح',
      phone: '249912345679',
      password: '1234',
      email: 'c@d.com',
      dob: '2000-01-01',
      gender: 'ذكر',
      idType: 'جواز سفر',
      idPhotoPath: '/tmp/c.jpg',
    );
    a.status = 'approved';
    await store.loginAccount(a.number);
    expect(store.myCards().length, 1);
    final first = store.myCards().first;
    expect(first.number.length, 16);
    expect(first.number.startsWith('4'), true);
    expect(luhnValid(first.number), true);
    expect(RegExp(r'^\d{16}$').hasMatch(first.number), true);
    expect(RegExp(r'^\d{3}$').hasMatch(first.cvv), true);
    expect(RegExp(r'^(0[1-9]|1[0-2])/\d{2}$').hasMatch(first.expiry), true);
    expect(first.holder, 'عبدالودود صالح');
    expect(first.kind, 'VISA');
    expect(first.last4, first.number.substring(12));
    expect(
      first.formattedNumber,
      '${first.number.substring(0, 4)} ${first.number.substring(4, 8)} ${first.number.substring(8, 12)} ${first.number.substring(12, 16)}',
    );

    await store.addCard();
    await store.addCard();
    expect(store.myCards().length, 3);
    expect(store.myCards().map((c) => c.number).toSet().length, 3);
    for (final c in store.myCards()) {
      expect(c.number.startsWith('4'), true);
      expect(luhnValid(c.number), true);
      expect(c.holder, 'عبدالودود صالح');
      expect(c.cvv.length, 3);
    }
    await expectLater(store.addCard(), throwsA(isA<StoreException>()));
    expect(store.myCards().length, AppStore.maxCardsPerAccount);

    final frozenId = store.myCards().first.id;
    await store.toggleCard(frozenId);
    expect(store.myCards().firstWhere((c) => c.id == frozenId).frozen, true);

    final store2 = AppStore(storage: storage);
    await store2.load();
    final reloaded = store2.myCards();
    expect(reloaded.length, 3);
    expect(reloaded.first.number, first.number);
    expect(reloaded.first.cvv, first.cvv);
    expect(reloaded.first.expiry, first.expiry);
    expect(reloaded.first.holder, first.holder);
    expect(reloaded.first.frozen, true);
  });

  test('legacy card saved with last4 only is upgraded to a full VISA card', () async {
    final storage = MemoryStorage();
    final legacy = {
      'accounts': {
        '820544': {
          'number': '820544',
          'name': 'عبدالودود صالح',
          'phone': '249900000055',
          'email': 'x@y.com',
          'dob': '2000-01-01',
          'gender': 'ذكر',
          'idType': 'جواز سفر',
          'passwordHash': 'x',
          'balance': 25000,
          'status': 'approved',
          'createdAt': '2026-12-23T00:00:00.000',
        },
      },
      'cards': [
        {
          'id': 'c1',
          'account': '820544',
          'label': 'بطاقة بنك زايدة — رئيسية',
          'last4': '3652',
          'expiry': '12/30',
          'kind': 'خصم مباشر',
          'frozen': false,
        },
      ],
    };
    await storage.write(AppStore.stateKey, jsonEncode(legacy));
    final store = AppStore(storage: storage);
    await store.load();
    final acc = store.accounts['820544']!;
    expect(acc.name, 'عبدالودود صالح');
    final c = store.cards.first;
    expect(c.number.length, 16);
    expect(c.number.startsWith('4'), true);
    expect(c.number.endsWith('3652'), true);
    expect(luhnValid(c.number), true);
    expect(c.cvv.length, 3);
    expect(c.expiry, '12/30');
    expect(c.holder, 'عبدالودود صالح');
    expect(c.kind, 'VISA');
  });
}
