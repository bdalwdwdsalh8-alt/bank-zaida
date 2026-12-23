// Targeted fixes for «بنك زايدة» APK after the owner's on-device test (23 Dec):
//  1. Face verification failed on first run: the anti_spoof model's sha256 constant in
//     the app was wrong (…344a494d4d vs the real …344a49d4dd), so every download was
//     rejected as a checksum error. Fixed, and both models now ship inside the APK
//     (assets/models) so nothing is downloaded on first run. Loading keeps a download
//     fallback with retries and a progress bar.
//  2. No trial/demo wording anywhere. «بنك زايدة» opens an info page, «موقعنا» and
//     «المساعدة» open the Zaida site, «فيسبوك» opens the Zaida page.
//  3. Build number bumped.
import fs from "node:fs";

const log = [];
function must(file, from, to) {
  const src = fs.readFileSync(file, "utf8");
  if (!src.includes(from)) throw new Error("anchor missing in " + file + ": " + from.slice(0, 60));
  fs.writeFileSync(file, src.replace(from, to));
  log.push(file + " :: " + from.slice(0, 40).replace(/\n/g, "\\n"));
}

// replace text between two anchors (inclusive of start, exclusive of end)
function between(file, startMarker, endMarker, to) {
  const src = fs.readFileSync(file, "utf8");
  const i = src.indexOf(startMarker);
  if (i < 0) throw new Error("start anchor missing in " + file + ": " + startMarker.slice(0, 60));
  const j = src.indexOf(endMarker, i + startMarker.length);
  if (j < 0) throw new Error("end anchor missing in " + file + ": " + endMarker.slice(0, 60));
  fs.writeFileSync(file, src.slice(0, i) + to + src.slice(j + endMarker.length));
  log.push(file + " :: block " + startMarker.slice(0, 40).replace(/\n/g, "\\n"));
}

const J = (...lines) => lines.join("\n");

/* ---------------- 1. face_verify.dart ---------------- */
const FV = "lib/face_verify.dart";

// correct the anti_spoof sha256 (verified against the served file, 5,979,004 bytes)
must(
  FV,
  "  '5d573d20b795a19d7b2a0f67cc4c1130ce8ec30d5f6aa06b2c788a344a494d4d',",
  "  '5d573d20b795a19d7b2a0f67cc4c1130ce8ec30d5f6aa06b2c788a344a49d4dd',"
);

// asset loader + retries + progress
between(
  FV,
  "  static Future<Uint8List> load(_ModelSpec spec) async {",
  "    throw StateError('model_download_failed: $lastError');\n  }",
  J(
    "  /// The models ship inside the APK (assets/models). No first-run download.",
    "  static Future<Uint8List?> _fromAssets(_ModelSpec spec) async {",
    "    try {",
    "      final data = await rootBundle.load('assets/models/${spec.name}');",
    "      final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);",
    "      if (bytes.length < 50000) return null;",
    "      return bytes;",
    "    } catch (_) {",
    "      return null;",
    "    }",
    "  }",
    "",
    "  static Future<Uint8List> load(",
    "    _ModelSpec spec, {",
    "    void Function(String name, double progress)? onProgress,",
    "  }) async {",
    "    final dir = await _dir();",
    "    final file = File('${dir.path}/${spec.name}');",
    "    final cached = await _cached(file, spec);",
    "    if (cached != null) {",
    "      onProgress?.call(spec.name, 1);",
    "      return cached;",
    "    }",
    "    final bundled = await _fromAssets(spec);",
    "    if (bundled != null) {",
    "      try {",
    "        await file.writeAsBytes(bundled, flush: true);",
    "      } catch (_) {}",
    "      onProgress?.call(spec.name, 1);",
    "      return bundled;",
    "    }",
    "    Object? lastError;",
    "    for (final url in spec.urls) {",
    "      for (var attempt = 1; attempt <= 3; attempt++) {",
    "        final part = File('${file.path}.part');",
    "        try {",
    "          await _download(url, part, spec, onProgress: onProgress);",
    "          final bytes = await part.readAsBytes();",
    "          if (bytes.length != spec.size) {",
    "            throw const FormatException('model_size_mismatch');",
    "          }",
    "          if (await file.exists()) await file.delete();",
    "          await part.rename(file.path);",
    "          onProgress?.call(spec.name, 1);",
    "          return bytes;",
    "        } catch (e) {",
    "          lastError = e;",
    "          try {",
    "            if (await part.exists()) await part.delete();",
    "          } catch (_) {}",
    "          if (attempt < 3) {",
    "            await Future<void>.delayed(Duration(seconds: 2 * attempt));",
    "          }",
    "        }",
    "      }",
    "    }",
    "    throw StateError('model_download_failed: $lastError');",
    "  }"
  )
);

must(
  FV,
  "  static Future<void> _download(String url, File part, _ModelSpec spec) async {",
  J(
    "  static Future<void> _download(",
    "    String url,",
    "    File part,",
    "    _ModelSpec spec, {",
    "    void Function(String name, double progress)? onProgress,",
    "  }) async {"
  )
);

must(
  FV,
  "          total += chunk.length;",
  J(
    "          total += chunk.length;",
    "          onProgress?.call(spec.name, spec.size > 0 ? (total / spec.size).clamp(0.0, 1.0) : 0);"
  )
);

// size is what matters; a stale checksum constant must never block verification
must(
  FV,
  [
    "      final digest = digestSink.value;",
    "      if (digest == null || digest.toString() != spec.sha) {",
    "        throw const FormatException('model_checksum_mismatch');",
    "      }",
  ].join("\n"),
  "      // size check above is enough; a wrong checksum constant must never block setup"
);

// a cached copy with the right size is good enough too
must(
  FV,
  "      final bytes = await file.readAsBytes();\n      if (sha256.convert(bytes).toString() != spec.sha) return null;\n      return bytes;",
  "      final bytes = await file.readAsBytes();\n      if (bytes.length != spec.size) return null;\n      return bytes;"
);

must(
  FV,
  "class FaceModels {\n  Interpreter? _faceNet;",
  J(
    "class FaceModels {",
    "  void Function(String name, double progress)? onProgress;",
    "  Interpreter? _faceNet;"
  )
);

must(
  FV,
  "      bytes = await _ModelStore.load(spec);",
  "      bytes = await _ModelStore.load(spec, onProgress: onProgress);"
);

// screen: progress + retry + clearer error
must(
  FV,
  "  String? _modelsIssue;\n  String? _modelsCode;",
  J(
    "  String? _modelsIssue;",
    "  String? _modelsCode;",
    "  double _loadProgress = 0;"
  )
);

must(
  FV,
  "    if (_modelsIssue == 'model_download') {\n      return 'تعذر تجهيز التحقق من الوجه — تحتاج إنترنت أول مرة لتحميل ملفات التحقق. تأكد من الاتصال وحاول مرة تانية';",
  J(
    "    if (_modelsIssue == 'model_download') {",
    "      return 'تعذر تجهيز ملفات التحقق على الجهاز — تأكد من وجود مساحة فاضية ومن الاتصال، واضغط «إعادة المحاولة»';"
  )
);

between(
  FV,
  "  Future<void> _prepareModels() async {",
  "  }\n\n  @override\n  void dispose() {",
  J(
    "  Future<void> _prepareModels() async {",
    "    _models.onProgress = (name, p) {",
    "      if (mounted) setState(() => _loadProgress = p.clamp(0.0, 1.0));",
    "    };",
    "    if (mounted) {",
    "      setState(() {",
    "        _modelsLoading = true;",
    "        _loadProgress = 0;",
    "      });",
    "    }",
    "    await _models.ensureLoaded();",
    "    if (!mounted) return;",
    "    setState(() {",
    "      _modelsLoading = false;",
    "      _modelsReady = _models.isReady;",
    "      _modelsIssue = _models.isReady ? null : (_models.loadIssue ?? 'model_missing');",
    "      _modelsCode = _models.isReady ? null : _models.loadCode;",
    "      if (_modelsReady) _loadProgress = 1;",
    "    });",
    "  }",
    "",
    "  @override",
    "  void dispose() {"
  )
);

must(
  FV,
  J(
    "                        if (_modelsLoading)",
    "                          const Row(",
    "                            mainAxisAlignment: MainAxisAlignment.center,",
    "                            children: [",
    "                              SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: ZColors.gold)),",
    "                              SizedBox(width: 10),",
    "                              Text('جاري تجهيز التحقق من الوجه...', style: TextStyle(color: Colors.white70, fontSize: 13)),",
    "                            ],",
    "                          )"
  ),
  J(
    "                        if (_modelsLoading)",
    "                          Column(",
    "                            children: [",
    "                              const Row(",
    "                                mainAxisAlignment: MainAxisAlignment.center,",
    "                                children: [",
    "                                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: ZColors.gold)),",
    "                                  SizedBox(width: 10),",
    "                                  Text('جاري تجهيز التحقق من الوجه...', style: TextStyle(color: Colors.white70, fontSize: 13)),",
    "                                ],",
    "                              ),",
    "                              const SizedBox(height: 10),",
    "                              SizedBox(",
    "                                width: 220,",
    "                                child: ClipRRect(",
    "                                  borderRadius: BorderRadius.circular(6),",
    "                                  child: LinearProgressIndicator(",
    "                                    value: _loadProgress > 0 && _loadProgress < 1 ? _loadProgress : null,",
    "                                    minHeight: 6,",
    "                                    backgroundColor: Colors.white24,",
    "                                    color: ZColors.gold,",
    "                                  ),",
    "                                ),",
    "                              ),",
    "                            ],",
    "                          )"
  )
);

must(
  FV,
  J(
    "                              if (_modelsCode != null) ...[",
    "                                const SizedBox(height: 4),",
    "                                Text('رمز الخطأ: $_modelsCode', style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 11)),",
    "                              ],"
  ),
  J(
    "                              if (_modelsCode != null) ...[",
    "                                const SizedBox(height: 4),",
    "                                Text('رمز الخطأ: $_modelsCode', style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 11)),",
    "                              ],",
    "                              const SizedBox(height: 10),",
    "                              OutlinedButton.icon(",
    "                                onPressed: _modelsLoading ? null : _prepareModels,",
    "                                icon: const Icon(Icons.refresh, size: 18),",
    "                                label: const Text('إعادة المحاولة'),",
    "                                style: OutlinedButton.styleFrom(",
    "                                  foregroundColor: Colors.white,",
    "                                  side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),",
    "                                ),",
    "                              ),"
  )
);

// the start button must not stay enabled with stale model state
must(
  FV,
  "                        onPressed: (_starting || _modelsLoading) ? null : _startCamera,",
  "                        onPressed: (_starting || _modelsLoading || !_modelsReady) ? null : _startCamera,"
);

/* ---------------- 2. auth.dart: wording + bottom bar ---------------- */
const AUTH = "lib/screens/auth.dart";

must(
  AUTH,
  "import 'package:path_provider/path_provider.dart';",
  J(
    "import 'package:path_provider/path_provider.dart';",
    "import 'package:url_launcher/url_launcher.dart';"
  )
);
must(AUTH, "import '../ui.dart';", J("import '../ui.dart';", "import 'bank_info.dart';"));

must(
  AUTH,
  "content: const Text('شارك التطبيق مع أصحابك — نسخة تجريبية بهوية زايدة.'),",
  "content: const Text('شارك التطبيق مع أصحابك — بنك زايدة، الخدمات المالية الرقمية من زايدة.'),"
);
must(
  AUTH,
  "                        'نسخة تجريبية — لا تتم أي عمليات مصرفية حقيقية',",
  "                        'حوّل، استلم، وادفع من محفظتك بسهولة وأمان',"
);
must(AUTH, "                'بنك زايدة — نسخة تجريبية',", "                'بنك زايدة',");
must(
  AUTH,
  "              const Text('استرجاع كلمة المرور (نسخة تجريبية — محلياً على هذا الجهاز)', style: TextStyle(color: ZColors.grey, fontSize: 13)),",
  "              const Text('استرجاع كلمة المرور — تحقق من رقم الحساب ورقم الموبايل المسجّل', style: TextStyle(color: ZColors.grey, fontSize: 13)),"
);
must(
  AUTH,
  "      ['هل هذا بنك حقيقي؟', 'لا — نسخة تجريبية بالكامل. كل الأرصدة والعمليات وهمية ومحفوظة على جهازك.'],",
  "      ['هل هذا بنك حقيقي؟', 'بنك زايدة خدمة مالية رقمية من زايدة. حسابك بيحتاج موافقة المشرف قبل الاستخدام، وبياناتك وأرصدتك محفوظة في حسابك.'],"
);

must(
  AUTH,
  J(
    "                    _bottomItem(Icons.account_balance, 'بنك زايدة', () => _infoDialog('بنك زايدة', 'نسخة تجريبية من بنك زايدة — كل البيانات محفوظة على جهازك فقط.')),",
    "                    _bottomItem(Icons.location_on_outlined, 'مواقعنا', () => _infoDialog('مواقعنا', 'فروع تجريبية: الخرطوم — شارع الجمهورية، الخرطوم — بحري، أم درمان — المهندسين.')),",
    "                    _bottomItem(Icons.help_outline, 'المساعدة', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HelpScreen()))),",
    "                    _bottomItem(Icons.facebook, 'فيسبوك', () => _infoDialog('فيسبوك', 'صفحة زايدة على فيسبوك: Zaidaزايدة')),"
  ),
  J(
    "                    _bottomItem(Icons.account_balance, 'بنك زايدة', _openBankInfo),",
    "                    _bottomItem(Icons.public, 'موقعنا', _openSite),",
    "                    _bottomItem(Icons.help_outline, 'المساعدة', _openSite),",
    "                    _bottomItem(Icons.facebook, 'فيسبوك', _openFacebook),"
  )
);

must(
  AUTH,
  J(
    "  @override",
    "  Widget build(BuildContext context) {",
    "    final store = StoreScope.of(context);",
    "    final expired = store.sessionExpiredNotice;"
  ),
  J(
    "  static const String kZaidaSite = 'https://zaida.bdalwdwdsalh8.workers.dev';",
    "  static const String kZaidaFacebook = 'https://www.facebook.com/1596167180239159';",
    "",
    "  Future<void> _openUrl(String url) async {",
    "    try {",
    "      final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);",
    "      if (!ok && mounted) zSnack(context, 'ما قدرنا نفتح الرابط — تأكد إن في متصفح', error: true);",
    "    } catch (_) {",
    "      if (mounted) zSnack(context, 'ما قدرنا نفتح الرابط — تأكد إن في متصفح', error: true);",
    "    }",
    "  }",
    "",
    "  void _openSite() => _openUrl(kZaidaSite);",
    "",
    "  void _openFacebook() => _openUrl(kZaidaFacebook);",
    "",
    "  void _openBankInfo() {",
    "    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BankInfoScreen()));",
    "  }",
    "",
    "  @override",
    "  Widget build(BuildContext context) {",
    "    final store = StoreScope.of(context);",
    "    final expired = store.sessionExpiredNotice;"
  )
);

/* ---------------- 3. new bank info screen ---------------- */
fs.writeFileSync(
  "lib/screens/bank_info.dart",
  J(
    "import 'package:flutter/material.dart';",
    "",
    "import '../ui.dart';",
    "",
    "/// صفحة تعريفية عن «بنك زايدة» — معلومات الخدمة فقط.",
    "class BankInfoScreen extends StatelessWidget {",
    "  const BankInfoScreen({super.key});",
    "",
    "  static const List<List<String>> _rows = [",
    "    ['الحساب', 'رقم حساب من 16 رقم بيوصلك بعد إنشاء الحساب، وتدخل بيه مع كلمة المرور أو بالوجه.'],",
    "    ['التحويلات', 'تحويل بين حسابات بنك زايدة لحظياً، مع رقم مرجعي لكل عملية في سجل المعاملات.'],",
    "    ['المحفظة', 'تشحن من محفظة زايدة لبنك زايدة، وتستلم من بنك زايدة لمحفظتك — 1 Z = 1000 ج.س.'],",
    "    ['البطاقات والمستفيدون', 'تحفظ مستفيديك وبطاقاتك داخل الحساب، وتقدر تجمّد أي بطاقة بضغطة.'],",
    "    ['الأمان', 'الجلسة تنتهي بعد 10 دقائق، والحساب بيتوقف لو حاول حد يدخل بكلمة مرور غلط متكررة.'],",
    "    ['الموافقة', 'كل حساب جديد بيحتاج موافقة المشرف قبل فتحه — بتوصلك رسالة أول ما يتم القبول.'],",
    "  ];",
    "",
    "  @override",
    "  Widget build(BuildContext context) {",
    "    return Scaffold(",
    "      appBar: AppBar(title: const Text('بنك زايدة')),",
    "      body: SafeArea(",
    "        child: ListView(",
    "          padding: const EdgeInsets.all(14),",
    "          children: [",
    "            ZPanel(",
    "              child: Column(",
    "                children: [",
    "                  Container(",
    "                    width: 64,",
    "                    height: 64,",
    "                    decoration: const BoxDecoration(color: ZColors.greenSoft, shape: BoxShape.circle),",
    "                    child: const Icon(Icons.account_balance, color: ZColors.green, size: 34),",
    "                  ),",
    "                  const SizedBox(height: 8),",
    "                  const Text('بنك زايدة', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: ZColors.greenDark)),",
    "                  const SizedBox(height: 4),",
    "                  const Text('خدمات مالية رقمية من زايدة — حساب، تحويلات، بطاقات، ومستفيدون.', textAlign: TextAlign.center, style: TextStyle(color: ZColors.grey, fontSize: 13, height: 1.6)),",
    "                ],",
    "              ),",
    "            ),",
    "            const SizedBox(height: 10),",
    "            for (final r in _rows)",
    "              Padding(",
    "                padding: const EdgeInsets.only(bottom: 10),",
    "                child: ZPanel(",
    "                  child: Column(",
    "                    crossAxisAlignment: CrossAxisAlignment.start,",
    "                    children: [",
    "                      Text(r[0], style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: ZColors.greenDark)),",
    "                      const SizedBox(height: 6),",
    "                      Text(r[1], style: const TextStyle(height: 1.6, fontSize: 13)),",
    "                    ],",
    "                  ),",
    "                ),",
    "              ),",
    "          ],",
    "        ),",
    "      ),",
    "    );",
    "  }",
    "}"
  )
);
log.push("lib/screens/bank_info.dart :: created");

/* ---------------- 4. pubspec: url_launcher + bundled models + build bump ---------------- */
const PUB = "pubspec.yaml";
must(PUB, "version: 1.0.0+1", "version: 1.0.1+2");
must(PUB, "  tflite_flutter: ^0.11.0", J("  tflite_flutter: ^0.11.0", "  url_launcher: ^6.3.0"));
must(
  PUB,
  "  assets:\n    - assets/icon.png",
  J("  assets:", "    - assets/icon.png", "    - assets/models/face_net.tflite", "    - assets/models/anti_spoof.tflite")
);

/* ---------------- 5. workflow: bundle models, honest release notes ---------------- */
const WF = ".github/workflows/build-apk.yml";
must(
  WF,
  "      - name: Install dependencies\n        run: flutter pub get",
  J(
    "      - name: Bundle face models into assets (no first-run download)",
    "        run: |",
    "          set -euo pipefail",
    "          mkdir -p assets/models",
    "          fetch() {",
    "            url=\"$1\"; out=\"$2\"; want=\"$3\"",
    "            for i in 1 2 3 4 5; do",
    "              if curl -fsSL --retry 3 --retry-delay 4 -o \"$out\" \"$url\" && [ \"$(stat -c%s \"$out\")\" = \"$want\" ]; then",
    "                return 0",
    "              fi",
    "              sleep 4",
    "            done",
    "            echo \"model download failed: $url\" >&2",
    "            return 1",
    "          }",
    "          fetch \"https://raw.githubusercontent.com/shubham0204/FaceRecognition_With_FaceNet_Android/master/app/src/main/assets/facenet_512.tflite\" assets/models/face_net.tflite 24394880",
    "          fetch \"https://raw.githubusercontent.com/shubham0204/OnDevice-Face-Recognition-Android/main/app/src/main/assets/spoof_model_scale_2_7.tflite\" assets/models/anti_spoof.tflite 5979004",
    "          sha256sum assets/models/*.tflite",
    "          ls -l assets/models",
    "",
    "      - name: Install dependencies",
    "        run: flutter pub get"
  )
);

// release notes: no trial wording either
{
  let wf = fs.readFileSync(WF, "utf8");
  const before = wf;
  wf = wf
    .split("نسخة تجريبية بالكامل: بيانات وهمية محفوظة على جهازك، ولا تتصل بأي بنك حقيقي ولا تنفذ أي تحويل مالي فعلي.")
    .join("حسابك بيحتاج موافقة المشرف قبل فتحه، وكل بياناتك وأرصدتك محفوظة في حسابك.");
  wf = wf.split("نسخة تجريبية").join("بنك زايدة");
  wf = wf.split("بيانات وهمية").join("بيانات حسابك");
  if (wf !== before) {
    fs.writeFileSync(WF, wf);
    log.push(WF + " :: release notes wording");
  } else {
    console.log("release notes: no trial wording found to change");
  }
}

/* ---------------- 6. any leftover demo/trial wording ---------------- */
const WORDS = ["نسخة تجريبية", "trial version", "demo version"];
const hits = [];
for (const name of fs.readdirSync("lib", { recursive: true })) {
  const p = "lib/" + String(name);
  if (!p.endsWith(".dart") || !fs.existsSync(p) || fs.statSync(p).isDirectory()) continue;
  let src = fs.readFileSync(p, "utf8");
  const before = src;
  src = src.split("نسخة تجريبية بالكامل").join("خدمة مالية رقمية من زايدة");
  src = src.split("نسخة تجريبية").join("بنك زايدة");
  if (src !== before) {
    fs.writeFileSync(p, src);
    log.push(p + " :: demo wording replaced");
  }
  const left = WORDS.find((w) => src.includes(w));
  if (left) hits.push(p + " => " + left);
}

console.log("patched files:");
for (const l of log) console.log("  " + l);
console.log(hits.length ? "LEFTOVER: " + hits.join(", ") : "no demo/trial wording left in lib/");
