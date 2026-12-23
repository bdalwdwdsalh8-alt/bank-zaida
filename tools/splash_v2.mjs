import fs from 'node:fs';

const F = 'lib/main.dart';
let s = fs.readFileSync(F, 'utf8');
const at = s.indexOf('class ZaidaSplash extends StatefulWidget');
if (at < 0) { console.log('SPLASH ANCHOR MISSING'); process.exit(2); }
s = s.slice(0, at);
const NEW = `class ZaidaSplash extends StatefulWidget {
  const ZaidaSplash({super.key});

  @override
  State<ZaidaSplash> createState() => _ZaidaSplashState();
}

class _ZaidaSplashState extends State<ZaidaSplash> {
  static const _letters = ['z', 'a', 'i', 'd', 'a'];
  int _shown = 0;
  bool _logo = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 200), () {
      if (mounted) setState(() => _logo = true);
    });
    Future<void>.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      _t = Timer.periodic(const Duration(milliseconds: 230), (t) {
        if (!mounted) return;
        if (_shown >= _letters.length) {
          t.cancel();
          return;
        }
        setState(() => _shown++);
      });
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
                  AnimatedOpacity(
                    opacity: _logo ? 1 : 0,
                    duration: const Duration(milliseconds: 450),
                    child: AnimatedScale(
                      scale: _logo ? 1 : 0.88,
                      duration: const Duration(milliseconds: 450),
                      child: zLogo(size: 118),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < _letters.length; i++)
                        AnimatedOpacity(
                          opacity: i < _shown ? 1 : 0,
                          duration: const Duration(milliseconds: 140),
                          child: AnimatedSlide(
                            offset: i < _shown ? Offset.zero : const Offset(0, 0.25),
                            duration: const Duration(milliseconds: 140),
                            child: Text(
                              _letters[i],
                              style: TextStyle(
                                color: i == _letters.length - 1 ? ZColors.gold : ZColors.greenDark,
                                fontSize: 46,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.5,
                                height: 1.05,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text('بنك زايدة', style: TextStyle(color: ZColors.greenDark, fontSize: 22, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            const Positioned(bottom: 14, right: 16, child: Text('v1.0.6', style: TextStyle(color: ZColors.grey, fontSize: 11))),
            const Positioned(
              bottom: 14,
              left: 0,
              right: 0,
              child: Center(
                child: Text('© 2026 بنك زايدة | بنك زايدة حساب', style: TextStyle(color: ZColors.grey, fontSize: 11)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
`;
fs.writeFileSync(F, s + NEW);

let p = fs.readFileSync('pubspec.yaml', 'utf8');
p = p.replace(/^version: .*$/m, 'version: 1.0.6+7');
fs.writeFileSync('pubspec.yaml', p);
console.log('splash replaced; version=' + (p.match(/^version: .*$/m) || [''])[0]);
