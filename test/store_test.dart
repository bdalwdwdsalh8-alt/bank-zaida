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
}
