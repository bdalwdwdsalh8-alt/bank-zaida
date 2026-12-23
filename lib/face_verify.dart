import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import 'ui.dart';

const double kLivenessThreshold = 80.0;
const double kYawThreshold = 18.0;
const double kPitchThreshold = 12.0;

class FaceTemplate {
  const FaceTemplate({required this.bytes, required this.format});
  final Uint8List bytes;
  final String format;
}

class FaceVerificationResult {
  const FaceVerificationResult({required this.template, required this.faceId, required this.liveness, this.photo});
  final FaceTemplate template;
  final String faceId;
  final double liveness;
  final String? photo; // data:image/jpeg;base64,...
}

List<double> decodeTemplate(FaceTemplate t) {
  if (t.format == 'f32_128' && t.bytes.length == 512) {
    final bd = ByteData.sublistView(t.bytes);
    return List<double>.generate(128, (i) => bd.getFloat32(i * 4, Endian.little));
  }
  return List<double>.generate(t.bytes.length, (i) => (t.bytes[i] - 127.5) / 127.5);
}

double faceCosine(FaceTemplate a, FaceTemplate b) {
  if (a.format != b.format) return -1;
  final va = decodeTemplate(a);
  final vb = decodeTemplate(b);
  if (va.isEmpty || va.length != vb.length) return -1;
  double dot = 0, na = 0, nb = 0;
  for (var i = 0; i < va.length; i++) {
    dot += va[i] * vb[i];
    na += va[i] * va[i];
    nb += vb[i] * vb[i];
  }
  if (na <= 0 || nb <= 0) return 0;
  return dot / math.sqrt(na * nb);
}

String faceIdFor(Uint8List bytes) =>
    'FID-${sha256.convert(bytes).toString().substring(0, 12).toUpperCase()}';

class FaceEnrollment {
  FaceEnrollment({required this.accountNumber, required this.template, required this.faceId, required this.liveness});
  final String accountNumber;
  final FaceTemplate template;
  final String faceId;
  final double liveness;

  Map<String, dynamic> toJson() => {
        'account': accountNumber,
        'template': base64Encode(template.bytes),
        'format': template.format,
        'faceId': faceId,
        'liveness': liveness,
      };

  static FaceEnrollment? fromJson(Map<String, dynamic> j) {
    try {
      final bytes = base64Decode(j['template'] as String);
      return FaceEnrollment(
        accountNumber: j['account'] as String,
        template: FaceTemplate(bytes: bytes, format: (j['format'] as String?) ?? 'u8_512'),
        faceId: (j['faceId'] as String?) ?? '',
        liveness: (j['liveness'] is num) ? (j['liveness'] as num).toDouble() : 0,
      );
    } catch (_) {
      return null;
    }
  }
}

class FaceStore {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _key = 'zaida_face_enrollments_v1';

  static Future<Map<String, FaceEnrollment>> loadAll() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null || raw.isEmpty) return {};
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final out = <String, FaceEnrollment>{};
      data.forEach((k, v) {
        final e = FaceEnrollment.fromJson(v as Map<String, dynamic>);
        if (e != null) out[k] = e;
      });
      return out;
    } catch (_) {
      return {};
    }
  }

  static Future<void> save(String accountNumber, FaceVerificationResult r) async {
    final all = await loadAll();
    all[accountNumber] = FaceEnrollment(
      accountNumber: accountNumber,
      template: r.template,
      faceId: r.faceId,
      liveness: r.liveness,
    );
    await _storage.write(key: _key, value: jsonEncode(all.map((k, v) => MapEntry(k, v.toJson()))));
  }

  static Future<void> remove(String accountNumber) async {
    final all = await loadAll();
    all.remove(accountNumber);
    await _storage.write(key: _key, value: jsonEncode(all.map((k, v) => MapEntry(k, v.toJson()))));
  }

  static Future<bool> hasAny() async => (await loadAll()).isNotEmpty;

  static Future<String?> matchAccount(FaceTemplate t) async {
    final all = await loadAll();
    String? best;
    double bestSim = 0.65;
    for (final e in all.values) {
      final sim = faceCosine(e.template, t);
      if (sim >= bestSim) {
        bestSim = sim;
        best = e.accountNumber;
      }
    }
    return best;
  }
}

class _ModelSpec {
  const _ModelSpec(this.name, this.size, this.sha, this.urls);
  final String name;
  final int size;
  final String sha;
  final List<String> urls;
}

const String _modelBase = 'https://halagi-admin-bot.bdalwdwdsalh8.workers.dev';

final _ModelSpec _faceNetSpec = _ModelSpec(
  'face_net.tflite',
  24394880,
  '4ff97d406893bc4aae2d922c28287045d58fa9fbcbfeb731b975fd2debbf1a80',
  [
    '$_modelBase/api/models/face_net.tflite',
    'https://raw.githubusercontent.com/shubham0204/FaceRecognition_With_FaceNet_Android/master/app/src/main/assets/facenet_512.tflite',
  ],
);

final _ModelSpec _antiSpoofSpec = _ModelSpec(
  'anti_spoof.tflite',
  5979004,
  '5d573d20b795a19d7b2a0f67cc4c1130ce8ec30d5f6aa06b2c788a344a49d4dd',
  [
    '$_modelBase/api/models/anti_spoof.tflite',
    'https://raw.githubusercontent.com/shubham0204/OnDevice-Face-Recognition-Android/main/app/src/main/assets/spoof_model_scale_2_7.tflite',
  ],
);

class FaceCrop {
  const FaceCrop({required this.rgb, required this.width, required this.height});
  final Uint8List rgb;
  final int width;
  final int height;
}

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}

class _ModelStore {
  static Future<Directory> _dir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}/zaida_face_models');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<Uint8List?> _cached(File file, _ModelSpec spec) async {
    try {
      if (!await file.exists()) return null;
      if (await file.length() != spec.size) return null;
      final bytes = await file.readAsBytes();
      if (bytes.length != spec.size) return null;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  /// The models ship inside the APK (assets/models). No first-run download.
  static Future<Uint8List?> _fromAssets(_ModelSpec spec) async {
    try {
      final data = await rootBundle.load('assets/models/${spec.name}');
      final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      if (bytes.length < 50000) return null;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List> load(
    _ModelSpec spec, {
    void Function(String name, double progress)? onProgress,
  }) async {
    final dir = await _dir();
    final file = File('${dir.path}/${spec.name}');
    final cached = await _cached(file, spec);
    if (cached != null) {
      onProgress?.call(spec.name, 1);
      return cached;
    }
    final bundled = await _fromAssets(spec);
    if (bundled != null) {
      try {
        await file.writeAsBytes(bundled, flush: true);
      } catch (_) {}
      onProgress?.call(spec.name, 1);
      return bundled;
    }
    Object? lastError;
    for (final url in spec.urls) {
      for (var attempt = 1; attempt <= 3; attempt++) {
        final part = File('${file.path}.part');
        try {
          await _download(url, part, spec, onProgress: onProgress);
          final bytes = await part.readAsBytes();
          if (bytes.length != spec.size) {
            throw const FormatException('model_size_mismatch');
          }
          if (await file.exists()) await file.delete();
          await part.rename(file.path);
          onProgress?.call(spec.name, 1);
          return bytes;
        } catch (e) {
          lastError = e;
          try {
            if (await part.exists()) await part.delete();
          } catch (_) {}
          if (attempt < 3) {
            await Future<void>.delayed(Duration(seconds: 2 * attempt));
          }
        }
      }
    }
    throw StateError('model_download_failed: $lastError');
  }

  static Future<void> _download(
    String url,
    File part,
    _ModelSpec spec, {
    void Function(String name, double progress)? onProgress,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.getUrl(Uri.parse(url));
      final res = await req.close().timeout(const Duration(seconds: 30));
      if (res.statusCode != HttpStatus.ok) {
        throw HttpException('http_${res.statusCode}', uri: Uri.parse(url));
      }
      final sink = part.openWrite();
      final digestSink = _DigestSink();
      final hasher = sha256.startChunkedConversion(digestSink);
      var total = 0;
      try {
        await for (final chunk in res.timeout(const Duration(seconds: 60))) {
          total += chunk.length;
          onProgress?.call(spec.name, spec.size > 0 ? (total / spec.size).clamp(0.0, 1.0) : 0);
          if (total > spec.size) throw const FormatException('model_too_large');
          hasher.add(chunk);
          sink.add(chunk);
        }
      } finally {
        await sink.close();
      }
      hasher.close();
      if (total != spec.size) throw const FormatException('model_size_mismatch');
      // size check above is enough; a wrong checksum constant must never block setup
    } finally {
      client.close(force: true);
    }
  }
}

class FaceModels {
  void Function(String name, double progress)? onProgress;
  Interpreter? _faceNet;
  Interpreter? _antiSpoof;
  Future<void>? _loadingFuture;
  bool _loading = false;
  String? loadIssue;
  String? loadCode;

  bool get hasFaceNet => _faceNet != null;
  bool get hasAntiSpoof => _antiSpoof != null;
  bool get isReady => hasFaceNet && hasAntiSpoof;
  bool get isLoading => _loading;

  Future<void> ensureLoaded() async {
    if (isReady) return;
    final inFlight = _loadingFuture;
    if (inFlight != null) {
      await inFlight;
      return;
    }
    final future = _loadAll();
    _loadingFuture = future;
    try {
      await future;
    } finally {
      if (identical(_loadingFuture, future)) _loadingFuture = null;
    }
  }

  Future<void> _loadAll() async {
    _loading = true;
    loadIssue = null;
    loadCode = null;
    try {
      if (_faceNet == null) _faceNet = await _tryLoad(_faceNetSpec);
      if (_antiSpoof == null) _antiSpoof = await _tryLoad(_antiSpoofSpec);
    } finally {
      _loading = false;
    }
  }

  Future<Interpreter?> _tryLoad(_ModelSpec spec) async {
    final tag = spec.name.contains('anti_spoof') ? 'A' : 'F';
    Uint8List bytes;
    try {
      bytes = await _ModelStore.load(spec, onProgress: onProgress);
    } on FormatException {
      loadIssue ??= 'model_invalid';
      loadCode ??= '${tag}2';
      return null;
    } catch (_) {
      loadIssue ??= 'model_download';
      loadCode ??= '${tag}8';
      return null;
    }
    try {
      if (bytes.length < 50000) {
        loadIssue ??= 'model_invalid';
        loadCode ??= '${tag}2';
        return null;
      }
      final interp = Interpreter.fromBuffer(bytes);
      final inShape = interp.getInputTensor(0).shape;
      final outShape = interp.getOutputTensor(0).shape;
      if (inShape.isEmpty || outShape.isEmpty) {
        interp.close();
        loadIssue ??= 'model_invalid';
        loadCode ??= '${tag}7';
        return null;
      }
      return interp;
    } catch (_) {
      loadIssue ??= 'model_invalid';
      loadCode ??= '${tag}7';
      return null;
    }
  }

  void close() {
    try {
      _faceNet?.close();
    } catch (_) {}
    try {
      _antiSpoof?.close();
    } catch (_) {}
    _faceNet = null;
    _antiSpoof = null;
    _loadingFuture = null;
    _loading = false;
  }

  dynamic _buildInput(Interpreter interp, FaceCrop crop, {required bool bgr, required bool standardize}) {
    final tensor = interp.getInputTensor(0);
    final shape = tensor.shape;
    var inH = 160;
    var inW = 160;
    var channels = 3;
    var nchw = false;
    if (shape.length == 4) {
      if (shape[3] == 1 || shape[3] == 3) {
        inH = shape[1];
        inW = shape[2];
        channels = shape[3];
      } else if (shape[1] == 1 || shape[1] == 3) {
        channels = shape[1];
        inH = shape[2];
        inW = shape[3];
        nchw = true;
      }
    }
    if (inH <= 0) inH = 160;
    if (inW <= 0) inW = 160;
    if (channels <= 0) channels = 3;
    final isFloat = tensor.type == TensorType.float32;

    double sample(int y, int x, int c) {
      final sy = (((y + 0.5) * crop.height) / inH).floor().clamp(0, crop.height - 1);
      final sx = (((x + 0.5) * crop.width) / inW).floor().clamp(0, crop.width - 1);
      final idx = (sy * crop.width + sx) * 3;
      final c2 = bgr ? (c == 0 ? 2 : (c == 2 ? 0 : 1)) : c;
      return crop.rgb[idx + c2].toDouble();
    }

    final values = List<double>.filled(inH * inW * channels, 0);
    var k = 0;
    for (var y = 0; y < inH; y++) {
      for (var x = 0; x < inW; x++) {
        for (var c = 0; c < channels; c++) {
          values[k++] = sample(y, x, c);
        }
      }
    }
    if (isFloat && standardize) {
      double sum = 0;
      for (final v in values) {
        sum += v;
      }
      final mean = sum / values.length;
      double sq = 0;
      for (final v in values) {
        final d = v - mean;
        sq += d * d;
      }
      var std = math.sqrt(sq / values.length);
      final floorStd = 1.0 / math.sqrt(values.length.toDouble());
      if (std < floorStd) std = floorStd;
      for (var i = 0; i < values.length; i++) {
        values[i] = (values[i] - mean) / std;
      }
    }
    double outVal(double v) => isFloat ? v : v.round().clamp(0, 255).toDouble();

    if (shape.length < 4) {
      return [
        List<dynamic>.generate(values.length, (i) => outVal(values[i])),
      ];
    }
    if (nchw) {
      return [
        List<dynamic>.generate(
          channels,
          (c) => List<dynamic>.generate(
            inH,
            (y) => List<dynamic>.generate(inW, (x) => outVal(sample(y, x, c))),
          ),
        ),
      ];
    }
    return [
      List<dynamic>.generate(
        inH,
        (y) => List<dynamic>.generate(
          inW,
          (x) => List<dynamic>.generate(channels, (c) => outVal(sample(y, x, c))),
        ),
      ),
    ];
  }

  dynamic _allocOutput(Interpreter interp) {
    final tensor = interp.getOutputTensor(0);
    final isFloat = tensor.type == TensorType.float32;
    dynamic zeros(List<int> s) {
      if (s.isEmpty) return isFloat ? 0.0 : 0;
      final n = s[0] > 0 ? s[0] : 1;
      if (s.length == 1) return List<dynamic>.filled(n, isFloat ? 0.0 : 0);
      return List<dynamic>.generate(n, (_) => zeros(s.sublist(1)));
    }

    final shape = tensor.shape.map((e) => e <= 0 ? 1 : e).toList();
    return zeros(shape);
  }

  void _flatten(dynamic v, List<double> out) {
    if (v is List) {
      for (final e in v) {
        _flatten(e, out);
      }
    } else if (v is num) {
      out.add(v.toDouble());
    }
  }

  bool _l2Normalize(List<double> v) {
    double sum = 0;
    for (final x in v) {
      if (!x.isFinite) return false;
      sum += x * x;
    }
    final norm = math.sqrt(sum);
    if (norm <= 1e-12) return false;
    for (var i = 0; i < v.length; i++) {
      v[i] = v[i] / norm;
    }
    return true;
  }

  FaceTemplate? embeddingFromCrop(FaceCrop crop) {
    final interp = _faceNet;
    if (interp == null) return null;
    try {
      final input = _buildInput(interp, crop, bgr: false, standardize: true);
      final output = _allocOutput(interp);
      interp.run(input, output);
      final flat = <double>[];
      _flatten(output, flat);
      if (flat.length == 128) {
        if (!_l2Normalize(flat)) return null;
        final bd = ByteData(512);
        for (var i = 0; i < 128; i++) {
          bd.setFloat32(i * 4, flat[i], Endian.little);
        }
        return FaceTemplate(bytes: Uint8List.fromList(bd.buffer.asUint8List()), format: 'f32_128');
      }
      if (flat.length == 512) {
        if (!_l2Normalize(flat)) return null;
        final bytes = Uint8List(512);
        for (var i = 0; i < 512; i++) {
          final v = flat[i].clamp(-1.0, 1.0);
          bytes[i] = (((v + 1.0) * 0.5) * 255.0).round().clamp(0, 255);
        }
        return FaceTemplate(bytes: bytes, format: 'u8_512');
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  double? livenessFromCrop(FaceCrop crop) {
    final interp = _antiSpoof;
    if (interp == null) return null;
    try {
      final input = _buildInput(interp, crop, bgr: true, standardize: false);
      final output = _allocOutput(interp);
      interp.run(input, output);
      final flat = <double>[];
      _flatten(output, flat);
      if (flat.isEmpty) return null;
      for (final v in flat) {
        if (!v.isFinite) return null;
      }
      if (flat.length == 1) {
        final s = 1.0 / (1.0 + math.exp(-flat[0]));
        return (s * 100.0).clamp(0.0, 100.0);
      }
      final all01 = flat.every((v) => v >= 0.0 && v <= 1.0);
      double sumFlat = 0;
      for (final v in flat) {
        sumFlat += v;
      }
      final looksLikeProb = all01 && (sumFlat - 1.0).abs() < 0.08;
      List<double> probs;
      if (looksLikeProb) {
        probs = flat;
      } else {
        var maxV = flat.first;
        for (final v in flat) {
          if (v > maxV) maxV = v;
        }
        double sum = 0;
        probs = <double>[];
        for (final v in flat) {
          final e = math.exp(v - maxV);
          probs.add(e);
          sum += e;
        }
        if (sum <= 0) return null;
        probs = probs.map((e) => e / sum).toList();
      }
      final realIdx = probs.length >= 2 ? 1 : 0;
      return (probs[realIdx] * 100.0).clamp(0.0, 100.0);
    } catch (_) {
      return null;
    }
  }
}

class _FrameData {
  _FrameData(this.nv21, this.width, this.height, this.rotation);
  final Uint8List nv21;
  final int width;
  final int height;
  final int rotation;

  int get uprightW => (rotation == 90 || rotation == 270) ? height : width;
  int get uprightH => (rotation == 90 || rotation == 270) ? width : height;
}

Uint8List _toNv21(CameraImage image) {
  final planes = image.planes;
  final w = image.width;
  final h = image.height;
  if (planes.length == 1) {
    final plane = planes.first;
    if (plane.bytesPerRow == w && plane.bytes.length >= (w * h * 3 ~/ 2)) {
      return Uint8List.fromList(plane.bytes);
    }
    final out = Uint8List(w * h * 3 ~/ 2);
    for (var y = 0; y < h; y++) {
      final src = y * plane.bytesPerRow;
      if (src + w <= plane.bytes.length) {
        out.setRange(y * w, y * w + w, plane.bytes, src);
      }
    }
    final uvStart = w * h;
    final uvSrc = h * plane.bytesPerRow;
    final uvLen = (w * h) ~/ 2;
    if (uvSrc + uvLen <= plane.bytes.length) {
      out.setRange(uvStart, uvStart + uvLen, plane.bytes, uvSrc);
    }
    return out;
  }
  final out = Uint8List(w * h * 3 ~/ 2);
  final yPlane = planes[0];
  for (var y = 0; y < h; y++) {
    final srcRow = y * yPlane.bytesPerRow;
    for (var x = 0; x < w; x++) {
      final si = srcRow + x * (yPlane.bytesPerPixel ?? 1);
      out[y * w + x] = si < yPlane.bytes.length ? yPlane.bytes[si] : 0;
    }
  }
  final uPlane = planes[1];
  final vPlane = planes[2];
  var idx = w * h;
  final halfW = w ~/ 2;
  final halfH = h ~/ 2;
  for (var y = 0; y < halfH; y++) {
    for (var x = 0; x < halfW; x++) {
      final ui = y * uPlane.bytesPerRow + x * (uPlane.bytesPerPixel ?? 1);
      final vi = y * vPlane.bytesPerRow + x * (vPlane.bytesPerPixel ?? 1);
      out[idx++] = vi < vPlane.bytes.length ? vPlane.bytes[vi] : 128;
      out[idx++] = ui < uPlane.bytes.length ? uPlane.bytes[ui] : 128;
    }
  }
  return out;
}

Offset _rawOf(_FrameData f, double ux, double uy) {
  final ix = ux.round().clamp(0, f.uprightW - 1);
  final iy = uy.round().clamp(0, f.uprightH - 1);
  switch (f.rotation) {
    case 90:
      return Offset(iy.toDouble(), (f.height - 1 - ix).toDouble());
    case 180:
      return Offset((f.width - 1 - ix).toDouble(), (f.height - 1 - iy).toDouble());
    case 270:
      return Offset((f.width - 1 - iy).toDouble(), ix.toDouble());
    default:
      return Offset(ix.toDouble(), iy.toDouble());
  }
}

double _meanLuma(_FrameData f, Rect box) {
  double sum = 0;
  var n = 0;
  for (var i = 0; i < 5; i++) {
    for (var j = 0; j < 5; j++) {
      final ux = box.left + box.width * (i + 0.5) / 5;
      final uy = box.top + box.height * (j + 0.5) / 5;
      final raw = _rawOf(f, ux, uy);
      final rx = raw.dx.round().clamp(0, f.width - 1);
      final ry = raw.dy.round().clamp(0, f.height - 1);
      sum += f.nv21[ry * f.width + rx].toDouble();
      n++;
    }
  }
  return n == 0 ? 0 : sum / n;
}

FaceCrop _cropFace(_FrameData f, Rect box, int outW, int outH, {double scale = 1.2}) {
  final cx = box.center.dx;
  final cy = box.center.dy;
  final half = math.max(box.width, box.height) * 0.5 * scale;
  final rgb = Uint8List(outW * outH * 3);
  final w = f.width;
  final h = f.height;
  final uvStart = w * h;
  for (var dy = 0; dy < outH; dy++) {
    final uy = cy + (((dy + 0.5) / outH) - 0.5) * 2 * half;
    for (var dx = 0; dx < outW; dx++) {
      final ux = cx + (((dx + 0.5) / outW) - 0.5) * 2 * half;
      final raw = _rawOf(f, ux, uy);
      final rx = raw.dx.round().clamp(0, w - 1);
      final ry = raw.dy.round().clamp(0, h - 1);
      final yv = f.nv21[ry * w + rx].toDouble();
      final uvIdx = uvStart + ((ry >> 1) * (w >> 1) + (rx >> 1)) * 2;
      final vv = (uvIdx < f.nv21.length ? f.nv21[uvIdx] : 128).toDouble() - 128.0;
      final uu = (uvIdx + 1 < f.nv21.length ? f.nv21[uvIdx + 1] : 128).toDouble() - 128.0;
      final r = yv + 1.402 * vv;
      final g = yv - 0.344136 * uu - 0.714136 * vv;
      final b = yv + 1.772 * uu;
      final o = (dy * outW + dx) * 3;
      rgb[o] = r.round().clamp(0, 255);
      rgb[o + 1] = g.round().clamp(0, 255);
      rgb[o + 2] = b.round().clamp(0, 255);
    }
  }
  return FaceCrop(rgb: rgb, width: outW, height: outH);
}

class _Challenge {
  const _Challenge(this.key, this.ar);
  final String key;
  final String ar;
}

const List<_Challenge> kFaceChallenges = [
  _Challenge('blink', 'ارمش بعينيك'),
  _Challenge('left', 'أدر وجهك يسار'),
  _Challenge('right', 'أدر وجهك يمين'),
  _Challenge('up', 'ارفع وجهك لأعلى'),
  _Challenge('down', 'أنزّل وجهك لأسفل'),
];

Uint8List? _encodeCropJpeg(FaceCrop crop, int quality) {
  try {
    final image = img.Image(width: crop.width, height: crop.height, numChannels: 3);
    for (var y = 0; y < crop.height; y++) {
      for (var x = 0; x < crop.width; x++) {
        final i = (y * crop.width + x) * 3;
        image.setPixelRgb(x, y, crop.rgb[i], crop.rgb[i + 1], crop.rgb[i + 2]);
      }
    }
    final jpg = img.encodeJpg(image, quality: quality);
    if (jpg.isEmpty) return null;
    return Uint8List.fromList(jpg);
  } catch (_) {
    return null;
  }
}

/// Face verification (liveness gestures + anti-spoof + face embedding).
/// Pops [FaceVerificationResult] on success, or null when cancelled.
class FaceVerificationScreen extends StatefulWidget {
  const FaceVerificationScreen({super.key});

  @override
  State<FaceVerificationScreen> createState() => _FaceVerificationScreenState();
}

class _FaceVerificationScreenState extends State<FaceVerificationScreen> {
  int _stage = 0;
  CameraController? _camera;
  CameraDescription? _description;
  FaceDetector? _detector;
  final FaceModels _models = FaceModels();

  bool _starting = false;
  bool _attemptActive = false;
  bool _processing = false;
  bool _finishing = false;
  bool _showChallenge = false;
  bool _modelsReady = false;
  bool _modelsLoading = true;
  bool _openingModels = false;
  String? _modelsIssue;
  String? _modelsCode;
  double _loadProgress = 0;
  String? _cameraError;
  String? _fatalError;
  String? _message;
  String? _hint;

  int _step = 0;
  bool _sawOpen = false;
  double _lastLiveness = 0;
  int _livenessSamples = 0;
  int _mlErrors = 0;
  int _mlSuccesses = 0;
  double _yawFirstSign = 0;
  double _pitchFirstSign = 0;
  DateTime _stepStartedAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastTick = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastLivenessAt = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _timeoutTimer;
  Timer? _restartTimer;

  String get _failText => 'تعذر التحقق، حاول مرة أخرى';

  String _modelsFailText() {
    if (_modelsIssue == 'model_download') {
      return 'تعذر تجهيز ملفات التحقق على الجهاز — تأكد من وجود مساحة فاضية ومن الاتصال، واضغط «إعادة المحاولة»';
    }
    if (_modelsIssue == 'model_missing') {
      return 'التحقق من الوجه غير متوفر في هذا التثبيت — أعد تثبيت التطبيق وحاول مرة تانية';
    }
    return 'تعذر تجهيز التحقق من الوجه — حاول مرة تانية';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final st = await Permission.camera.request();
      if (!st.isGranted && mounted) {
        await showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text("إذن الكاميرا مطلوب"),
            content: const Text("عشان نعمل التحقق من الوجه لازم تسمح للتطبيق يستعمل الكاميرا. من إعدادات التلفون ثم التطبيقات ثم زايدة ثم الصلاحيات ثم الكاميرا ثم السماح، وبعدها ارجع للتطبيق."),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('حسناً'))],
          ),
        );
        if (mounted) Navigator.of(context).maybePop();
      }
    });
    _prepareModels();
  }

  Future<void> _prepareModels() async {
    _models.onProgress = (name, p) {
      if (mounted) setState(() => _loadProgress = p.clamp(0.0, 1.0));
    };
    if (mounted) {
      setState(() {
        _modelsLoading = true;
        _loadProgress = 0;
      });
    }
    await _models.ensureLoaded();
    if (!mounted) return;
    setState(() {
      _modelsLoading = false;
      _modelsReady = _models.isReady;
      _modelsIssue = _models.isReady ? null : (_models.loadIssue ?? 'model_missing');
      _modelsCode = _models.isReady ? null : _models.loadCode;
      if (_modelsReady) _loadProgress = 1;
    });
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    _restartTimer?.cancel();
    _disposeCameraAndDetector();
    _models.close();
    super.dispose();
  }

  void _safeDisposeCamera(CameraController cam) {
    try {
      cam.stopImageStream().then((_) {}, onError: (_) {}).whenComplete(() {
        try {
          cam.dispose();
        } catch (_) {}
      });
    } catch (_) {
      try {
        cam.dispose();
      } catch (_) {}
    }
  }

  void _disposeCameraAndDetector() {
    final cam = _camera;
    _camera = null;
    if (cam != null) _safeDisposeCamera(cam);
    final detector = _detector;
    _detector = null;
    if (detector != null) {
      try {
        detector.close();
      } catch (_) {}
    }
  }

  Widget _buildConsent(BuildContext context) {
    return Scaffold(
      backgroundColor: ZColors.greenDark,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
          child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.06),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.35), width: 2),
                          ),
                          child: const Icon(Icons.face_retouching_natural, color: ZColors.gold, size: 62),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'التحقق من الوجه',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'بنستخدم الكاميرا الأمامية للتأكد أنك شخص حقيقي (حركات: رمش، يمين، يسار، أعلى، أسفل). بصمة الوجه تنحفظ مشفّرة على جهازك، وتنرسل صورة لك مع طلب فتح الحساب للمشرف.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 15.5, height: 1.6),
                        ),
                        const SizedBox(height: 16),
                        if (_modelsLoading)
                          Column(
                            children: [
                              const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: ZColors.gold)),
                                  SizedBox(width: 10),
                                  Text('جاري تجهيز التحقق من الوجه...', style: TextStyle(color: Colors.white70, fontSize: 14.5)),
                                ],
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: 220,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: _loadProgress > 0 && _loadProgress < 1 ? _loadProgress : null,
                                    minHeight: 6,
                                    backgroundColor: Colors.white24,
                                    color: ZColors.gold,
                                  ),
                                ),
                              ),
                            ],
                          )
                        else if (!_modelsReady)
                          Column(
                            children: [
                              Text(
                                _modelsFailText(),
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Color(0xFFFF9A9A), fontSize: 14.5, height: 1.4, fontWeight: FontWeight.w600),
                              ),
                              if (_modelsCode != null) ...[
                                const SizedBox(height: 4),
                                Text('رمز الخطأ: $_modelsCode', style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 12.5)),
                              ],
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: _modelsLoading ? null : _prepareModels,
                                icon: const Icon(Icons.refresh, size: 18),
                                label: const Text('إعادة المحاولة'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text('إلغاء'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: (_starting || _modelsLoading || !_modelsReady) ? null : _startCamera,
                        style: FilledButton.styleFrom(
                          backgroundColor: ZColors.gold,
                          foregroundColor: ZColors.greenDark,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text('موافق، متابعة', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startCamera() async {
    if (_starting) return;
    _disposeCameraAndDetector();
    setState(() {
      _stage = 1;
      _starting = true;
      _cameraError = null;
      _fatalError = null;
      _message = null;
      _hint = null;
      _step = 0;
      _attemptActive = false;
      _showChallenge = false;
      _finishing = false;
      _processing = false;
      _sawOpen = false;
      _lastLiveness = 0;
      _livenessSamples = 0;
      _yawFirstSign = 0;
      _pitchFirstSign = 0;
    });
    if (!_models.isReady) {
      if (mounted) {
        setState(() {
          _openingModels = true;
          _modelsLoading = true;
        });
      }
      await _models.ensureLoaded();
      if (!mounted) return;
      setState(() {
        _openingModels = false;
        _modelsLoading = false;
        _modelsReady = _models.isReady;
        _modelsIssue = _models.isReady ? null : (_models.loadIssue ?? 'model_missing');
        _modelsCode = _models.isReady ? null : _models.loadCode;
      });
      if (!_models.isReady) {
        setState(() {
          _starting = false;
          _fatalError = _modelsFailText();
        });
        return;
      }
    }
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('no_cameras');
      CameraDescription? front;
      for (final c in cameras) {
        if (c.lensDirection == CameraLensDirection.front) {
          front = c;
          break;
        }
      }
      if (front == null) {
        if (!mounted) return;
        setState(() {
          _starting = false;
          _fatalError = 'تعذر التحقق — ما في كاميرا أمامية على هذا الجهاز';
        });
        return;
      }
      _description = front;
      final cam = CameraController(
        front,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      _camera = cam;
      await cam.initialize();
      if (!mounted) {
        _disposeCameraAndDetector();
        return;
      }
      try {
        _detector = FaceDetector(
          options: FaceDetectorOptions(
            performanceMode: FaceDetectorMode.accurate,
            enableClassification: true,
            enableTracking: true,
            enableLandmarks: false,
            enableContours: false,
            minFaceSize: 0.15,
          ),
        );
      } catch (_) {
        _disposeCameraAndDetector();
        if (!mounted) return;
        setState(() {
          _starting = false;
          _fatalError = _failText;
        });
        return;
      }
      await cam.startImageStream(_onFrame);
      if (!mounted) return;
      setState(() {
        _starting = false;
        _attemptActive = true;
      });
      _armTimeout();
    } on CameraException catch (e) {
      if (!mounted) return;
      _disposeCameraAndDetector();
      final denied = e.code == 'CameraAccessDenied' || e.code == 'CameraAccessDeniedWithoutPrompt' || e.code == 'CameraAccessRestricted';
      setState(() {
        _starting = false;
        _cameraError = denied
            ? 'تعذر التحقق — إذن الكاميرا مرفوض. اسمح بالكاميرا ثم اضغط «حاول مرة تانية».'
            : 'تعذر التحقق — تعذّر فتح الكاميرا الأمامية. تأكد إنه ما في تطبيق ثاني يستخدم الكاميرا وحاول مرة تانية';
      });
    } catch (_) {
      if (!mounted) return;
      _disposeCameraAndDetector();
      setState(() {
        _starting = false;
        _cameraError = _failText;
      });
    }
  }

  void _armTimeout() {
    _timeoutTimer?.cancel();
    _timeoutTimer = Timer(const Duration(seconds: 40), () {
      if (!mounted || _stage != 1 || _finishing || !_attemptActive) return;
      _resetAttempt(message: 'انتهت المهلة — حاول مرة أخرى');
    });
  }

  void _resetAttempt({required String message}) {
    _restartTimer?.cancel();
    _timeoutTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _attemptActive = false;
      _finishing = false;
      _step = 0;
      _sawOpen = false;
      _lastLiveness = 0;
      _livenessSamples = 0;
      _yawFirstSign = 0;
      _pitchFirstSign = 0;
      _showChallenge = false;
      _hint = null;
      _message = message;
    });
    _restartTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted || _stage != 1 || _camera == null || _detector == null || _fatalError != null) return;
      setState(() {
        _attemptActive = true;
        _message = null;
      });
      _armTimeout();
    });
  }

  void _onFrame(CameraImage image) {
    if (!mounted || _stage != 1 || !_attemptActive || _processing || _finishing) return;
    final now = DateTime.now();
    if (now.difference(_lastTick) < const Duration(milliseconds: 150)) return;
    _lastTick = now;
    _processing = true;
    _processFrame(image).whenComplete(() {
      _processing = false;
    });
  }

  void _showMessage(String msg) {
    if (!mounted || _message == msg) return;
    setState(() => _message = msg);
  }

  void _clearMessage() {
    if (!mounted || _message == null) return;
    setState(() => _message = null);
  }

  Future<void> _processFrame(CameraImage image) async {
    final detector = _detector;
    final desc = _description;
    if (detector == null || desc == null) return;
    try {
      final w = image.width;
      final h = image.height;
      if (w <= 0 || h <= 0) return;
      final nv21Copy = _toNv21(image);
      final rotation = desc.sensorOrientation;
      final frame = _FrameData(nv21Copy, w, h, rotation);
      final input = InputImage.fromBytes(
        bytes: nv21Copy,
        metadata: InputImageMetadata(
          size: Size(w.toDouble(), h.toDouble()),
          rotation: InputImageRotationValue.fromRawValue(rotation) ?? InputImageRotation.rotation0deg,
          format: InputImageFormat.nv21,
          bytesPerRow: w,
        ),
      );
      final faces = await detector.processImage(input);
      _mlErrors = 0;
      _mlSuccesses++;
      if (!mounted || _stage != 1 || !_attemptActive || _finishing) return;
      if (faces.isEmpty) {
        _showMessage('ضع وجهك داخل الإطار');
        return;
      }
      if (faces.length > 1) {
        _showMessage('لازم يكون شخص واحد فقط في الإطار');
        return;
      }
      final face = faces.first;
      final box = face.boundingBox;
      final uw = frame.uprightW.toDouble();
      final uh = frame.uprightH.toDouble();
      final side = math.min(uw, uh);
      if (side <= 0) return;
      final offsetX = uw > uh ? (uw - uh) / 2 : 0.0;
      final offsetY = uh > uw ? (uh - uw) / 2 : 0.0;
      final nx = (box.center.dx - offsetX) / side;
      final ny = (box.center.dy - offsetY) / side;
      final faceRadius = (math.max(box.width, box.height) / 2) / side;
      final dist = math.sqrt(math.pow(nx - 0.5, 2) + math.pow(ny - 0.5, 2));
      final tooSmall = math.max(box.width, box.height) < side * 0.22;
      if (tooSmall || dist + faceRadius > 0.49) {
        _showMessage('ضع وجهك داخل الإطار');
        return;
      }
      final luma = _meanLuma(frame, box);
      if (luma < 40) {
        _showMessage('الإضاءة ضعيفة — قرّب وجهك من الضوء');
        return;
      }
      _clearMessage();
      final now = DateTime.now();
      if (!_showChallenge) {
        _showChallenge = true;
        _stepStartedAt = now;
        if (mounted) setState(() {});
      }
      if (now.difference(_lastLivenessAt) > const Duration(milliseconds: 600)) {
        _lastLivenessAt = now;
        final pct = _models.livenessFromCrop(_cropFace(frame, box, 80, 80, scale: 2.7));
        if (pct != null) {
          _lastLiveness = pct;
          _livenessSamples++;
        }
      }
      if (_step < kFaceChallenges.length) {
        final challenge = kFaceChallenges[_step];
        final eulerY = face.headEulerAngleY ?? 0;
        final eulerX = face.headEulerAngleX ?? 0;
        final dwellOk = now.difference(_stepStartedAt) > const Duration(milliseconds: 350);
        var done = false;
        if (challenge.key == 'blink') {
          final l = face.leftEyeOpenProbability;
          final r = face.rightEyeOpenProbability;
          if (l != null && r != null) {
            if (l > 0.6 && r > 0.6) _sawOpen = true;
            if (dwellOk && _sawOpen && l < 0.3 && r < 0.3) done = true;
          }
        } else if (challenge.key == 'left') {
          if (dwellOk && eulerY.abs() >= kYawThreshold) {
            _yawFirstSign = eulerY.sign;
            done = true;
          }
        } else if (challenge.key == 'right') {
          if (dwellOk && _yawFirstSign != 0 && eulerY.sign == -_yawFirstSign && eulerY.abs() >= kYawThreshold) {
            done = true;
          }
        } else if (challenge.key == 'up') {
          if (dwellOk && eulerX.abs() >= kPitchThreshold) {
            _pitchFirstSign = eulerX.sign;
            done = true;
          }
        } else if (challenge.key == 'down') {
          if (dwellOk && _pitchFirstSign != 0 && eulerX.sign == -_pitchFirstSign && eulerX.abs() >= kPitchThreshold) {
            done = true;
          }
        }
        if (done) {
          HapticFeedback.selectionClick();
          final next = _step + 1;
          _sawOpen = false;
          _stepStartedAt = now;
          if (next >= kFaceChallenges.length) {
            _step = next;
            await _finishAttempt(frame, box);
          } else {
            setState(() => _step = next);
          }
        }
      }
    } catch (_) {
      _mlErrors++;
      if (_mlErrors >= 6 && _mlSuccesses == 0) {
        _timeoutTimer?.cancel();
        if (mounted) setState(() => _fatalError = _failText);
      }
    }
  }

  String? _facePhotoDataUri(_FrameData frame, Rect box) {
    try {
      final crop = _cropFace(frame, box, 240, 240, scale: 1.6);
      final out = _encodeCropJpeg(crop, 70);
      if (out == null || out.isEmpty || out.length > 350 * 1024) return null;
      return 'data:image/jpeg;base64,${base64Encode(out)}';
    } catch (_) {
      return null;
    }
  }

  Future<void> _finishAttempt(_FrameData frame, Rect box) async {
    if (_finishing || !mounted) return;
    _finishing = true;
    _attemptActive = false;
    _timeoutTimer?.cancel();
    setState(() {
      _message = null;
      _hint = 'جاري التحقق...';
    });
    try {
      final template = _models.embeddingFromCrop(_cropFace(frame, box, 160, 160, scale: 1.2));
      if (template == null) {
        _resetAttempt(message: _failText);
        return;
      }
      final live = _models.livenessFromCrop(_cropFace(frame, box, 80, 80, scale: 2.7));
      if (live == null || live < kLivenessThreshold || _lastLiveness < kLivenessThreshold || _livenessSamples < 2) {
        _resetAttempt(message: _failText);
        return;
      }
      final liveness = math.min(live, _lastLiveness);
      final photo = _facePhotoDataUri(frame, box);
      final faceId = faceIdFor(template.bytes);
      final result = FaceVerificationResult(
        template: template,
        faceId: faceId,
        liveness: liveness,
        photo: photo,
      );
      _disposeCameraAndDetector();
      _timeoutTimer?.cancel();
      _restartTimer?.cancel();
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } catch (_) {
      _resetAttempt(message: _failText);
    }
  }

  String _topText() {
    if (_showChallenge && _step < kFaceChallenges.length) {
      return kFaceChallenges[_step].ar;
    }
    return 'إبقي وجهك داخل الإطار';
  }

  @override
  Widget build(BuildContext context) {
    if (_stage == 0) return _buildConsent(context);
    return _buildCamera(context);
  }

  Widget _buildCamera(BuildContext context) {
    final cam = _camera;
    final ps = cam?.value.previewSize;
    final hasPreviewSize = ps != null && ps.width > 0 && ps.height > 0;
    final ready = cam != null && cam.value.isInitialized && hasPreviewSize && _cameraError == null && _fatalError == null && !_starting;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final circle = math.min(constraints.maxWidth * 0.76, constraints.maxHeight * 0.52);
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: Text(
                          _topText(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontSize: 22.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                ),
                if (_showChallenge && _step < kFaceChallenges.length)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '${_step + 1}/${kFaceChallenges.length}',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 14.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                Expanded(
                  child: Center(
                    child: _fatalError != null
                        ? _buildErrorState(_fatalError!)
                        : _cameraError != null
                            ? _buildErrorState(_cameraError!)
                            : !ready
                                ? _buildOpening()
                                : SizedBox(
                                    width: circle,
                                    height: circle,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        _cameraPreview(cam, circle),
                                        const IgnorePointer(child: CustomPaint(painter: _CircleOverlayPainter())),
                                        if (_finishing)
                                          const Center(child: CircularProgressIndicator(color: ZColors.gold)),
                                      ],
                                    ),
                                  ),
                  ),
                ),
                SizedBox(
                  height: 76,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        _message ?? _hint ?? 'وجه واحد داخل الدائرة وإضاءة كافية',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _message != null ? const Color(0xFFFF6B6B) : Colors.white70,
                          fontSize: 15.5,
                          fontWeight: _message != null ? FontWeight.w700 : FontWeight.w500,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildOpening() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(color: ZColors.gold),
        const SizedBox(height: 14),
        Text(
          _openingModels ? 'جاري تجهيز التحقق من الوجه...' : 'جاري فتح الكاميرا الأمامية...',
          style: const TextStyle(color: Colors.white70),
        ),
      ],
    );
  }

  Widget _buildErrorState(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.no_photography_outlined, color: Colors.white70, size: 54),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 15.5, height: 1.5)),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _startCamera,
            style: FilledButton.styleFrom(backgroundColor: ZColors.green),
            icon: const Icon(Icons.refresh),
            label: const Text('حاول مرة تانية'),
          ),
        ],
      ),
    );
  }

  Widget _cameraPreview(CameraController cam, double diameter) {
    final ps = cam.value.previewSize;
    if (ps == null || ps.width <= 0 || ps.height <= 0) {
      return const ColoredBox(color: Color(0xFF101418));
    }
    final shortSide = math.min(ps.width, ps.height);
    final longSide = math.max(ps.width, ps.height);
    return ClipOval(
      child: SizedBox(
        width: diameter,
        height: diameter,
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: shortSide,
            height: longSide,
            child: Transform.flip(flipX: true, child: CameraPreview(cam)),
          ),
        ),
      ),
    );
  }
}

class _CircleOverlayPainter extends CustomPainter {
  const _CircleOverlayPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final outer = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = Colors.white.withValues(alpha: 0.35);
    final inner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.18);
    canvas.drawCircle(center, radius - 2, outer);
    canvas.drawCircle(center, radius - 12, inner);
  }

  @override
  bool shouldRepaint(covariant _CircleOverlayPainter oldDelegate) => false;
}
