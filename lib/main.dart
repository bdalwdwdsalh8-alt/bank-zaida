import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/auth.dart';
import 'screens/home.dart';
import 'store.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore();
  await store.load();
  // No persisted session: every app start requires signing in again.
  await store.logout();
  runApp(ZaidaBankApp(store: store));
}

class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child}) : super(notifier: store);

  static AppStore of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
  static AppStore read(BuildContext context) => context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}

class ZaidaBankApp extends StatelessWidget {
  const ZaidaBankApp({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return StoreScope(
      store: store,
      child: MaterialApp(
        title: 'بنك زايدة',
        debugShowCheckedModeBanner: false,
        theme: zTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const RootGate(),
      ),
    );
  }
}

class RootGate extends StatefulWidget {
  const RootGate({super.key});

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> with WidgetsBindingObserver {
  Timer? _timer;
  bool _splashDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _splashDone = true);
    });
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      final s = StoreScope.read(context);
      if (s.sessionExpired) {
        s.expireSession();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      // App closed: drop the session so the next launch requires signing in again.
      StoreScope.read(context).expireSession();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    if (!_splashDone) return const ZaidaSplash();
    if (!store.loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (store.account == null) return const LoginScreen();
    return const HomeScreen();
  }
}

class ZaidaSplash extends StatefulWidget {
  const ZaidaSplash({super.key});

  @override
  State<ZaidaSplash> createState() => _ZaidaSplashState();
}

class _ZaidaSplashState extends State<ZaidaSplash> {
  static const _letters = ['z', 'a', 'i', 'd', 'a'];
  int _shown = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 260), (t) {
      if (!mounted) return;
      if (_shown >= _letters.length) {
        t.cancel();
        return;
      }
      setState(() => _shown++);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  zLogo(size: 104),
                  const SizedBox(height: 8),
                  const Text('بنك زايدة', style: TextStyle(color: ZColors.greenDark, fontSize: 28, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < _letters.length; i++)
                        AnimatedOpacity(
                          opacity: i < _shown ? 1 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: Text(
                            _letters[i],
                            style: const TextStyle(color: ZColors.gold, fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 2),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const Positioned(bottom: 14, right: 16, child: Text('v1.0.3', style: TextStyle(color: ZColors.grey, fontSize: 11))),
            const Positioned(bottom: 14, left: 0, right: 0, child: Center(child: Text('© 2026 بنك زايدة', style: TextStyle(color: ZColors.grey, fontSize: 11)))),
          ],
        ),
      ),
    );
  }
}
