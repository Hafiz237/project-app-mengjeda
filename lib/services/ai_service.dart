import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class AIService {
  static const List<String> _models = [
    'gemini-3.5-flash-lite',
    'gemini-3.5-flash',
  ];

  static const Duration _minInterval = Duration(seconds: 15);
  static const int _maxAttemptsPerCall = 3;
  static const Duration _timeout = Duration(seconds: 10);

  static final Map<String, DateTime> _cooldown = {};
  static DateTime? _lastApiCall;
  static String? _lastMessage;
  static Future<String>? _inFlight;
  static final Random _rand = Random();

  static const String teksOffline =
      'Internetmu belum nyala nih, jadi pesan dari AI belum bisa muncul. Nyalain dulu yaa, sambil itu istirahatin matamu sebentar.';
  static const String teksIzinBelumAktif =
      'Izin akses penggunaan belum aktif, jadi MengJeda belum bisa baca statistikmu. Aktifkan dulu di pengaturan ya, biar pesannya bisa menyesuaikan.';

  static Future<bool> hasInternet() async {
    try {
      final r = await InternetAddress.lookup('generativelanguage.googleapis.com')
          .timeout(const Duration(seconds: 3));
      return r.isNotEmpty && r.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<String> generatePesan({
    required int screenTimeSeconds,
    required int jedaHariIni,
    required int targetDailyMinutes,
  }) {
    if (_inFlight != null) return _inFlight!;
    final now = DateTime.now();
    if (_lastApiCall != null && now.difference(_lastApiCall!) < _minInterval) {
      return Future.value(
        _localMessage(screenTimeSeconds, jedaHariIni, targetDailyMinutes),
      );
    }

    _inFlight = _fetch(screenTimeSeconds, jedaHariIni, targetDailyMinutes)
        .whenComplete(() => _inFlight = null);
    return _inFlight!;
  }

  static Future<String> _fetch(int sec, int jeda, int targetMin) async {
    final apiKeys = [
      dotenv.env['GEMINI_API_KEY_1'] ?? '',
      dotenv.env['GEMINI_API_KEY_2'] ?? '',
      dotenv.env['GEMINI_API_KEY_3'] ?? '',
    ].where((k) => k.isNotEmpty).toList();

    if (apiKeys.isEmpty) {
      return _localMessage(sec, jeda, targetMin);
    }

    final prompt = _buildPrompt(sec, jeda, targetMin);
    _lastApiCall = DateTime.now();

    var attempts = 0;
    for (final model in _models) {
      if (_isCooling(model)) continue;

      for (var i = 0; i < apiKeys.length; i++) {
        if (attempts >= _maxAttemptsPerCall) break;
        if (_isCooling('$model|$i')) continue;

        attempts++;
        try {
          final res = await http
              .post(
            Uri.parse(
              'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
            ),
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKeys[i],
            },
            body: jsonEncode({
              "contents": [
                {
                  "parts": [
                    {"text": prompt}
                  ]
                }
              ],
              "generationConfig": {
                "temperature": 0.9,
                "maxOutputTokens": 120,
              },
            }),
          )
              .timeout(_timeout);

          if (res.statusCode == 200) {
            final text = _extractText(res.body);
            if (text != null && text.isNotEmpty) {
              _lastMessage = text;
              return text;
            }
            break;
          }

          debugPrint(
            "AI GAGAL model=$model key=${i + 1} status=${res.statusCode}",
          );

          if (res.statusCode == 429) {
            final m = RegExp(r'"retryDelay":\s*"(\d+)s"').firstMatch(res.body);
            final secs = m != null ? int.parse(m.group(1)!) : 60;
            _setCooldown('$model|$i', Duration(seconds: secs + 1));
            continue;
          }

          if (res.statusCode == 503) {
            _setCooldown(model, const Duration(seconds: 30));
            await Future.delayed(
              Duration(milliseconds: 500 + _rand.nextInt(500)),
            );
            break;
          }
          debugPrint(res.body);
          break;
        } on TimeoutException {
          debugPrint("AI timeout model=$model key=${i + 1}");
        } catch (e) {
          debugPrint("AI error jaringan: $e");
          break;
        }
      }
    }
    return _lastMessage ?? _localMessage(sec, jeda, targetMin);
  }

  static String? _extractText(String body) {
    try {
      final data = jsonDecode(body);
      final text = data['candidates'][0]['content']['parts'][0]['text'];
      return text?.toString().trim().replaceAll('"', '');
    } catch (_) {
      return null;
    }
  }

  static bool _isCooling(String id) {
    final until = _cooldown[id];
    return until != null && DateTime.now().isBefore(until);
  }

  static void _setCooldown(String id, Duration d) =>
      _cooldown[id] = DateTime.now().add(d);

  static String _buildPrompt(int sec, int jeda, int targetMin) {
    final now = DateTime.now();
    final jam = sec ~/ 3600;
    final menit = (sec % 3600) ~/ 60;
    final jamTarget = targetMin ~/ 60;

    final waktuHari = switch (now.hour) {
      >= 5 && < 11 => 'pagi',
      >= 11 && < 15 => 'siang',
      >= 15 && < 19 => 'sore',
      _ => 'malam/begadang',
    };

    final statusPenggunaan = sec < 900
        ? 'baru mulai pakai HP (di bawah 15 menit)'
        : sec >= targetMin * 60
        ? 'SUDAH MELEWATI batas harian $jamTarget jam'
        : sec >= 2 * 3600
        ? 'sudah lebih dari 2 jam (mendekati batas harian)'
        : jeda > 0
        ? 'masih aman dan sudah sempat jeda $jeda kali'
        : 'masih di bawah 2 jam tapi belum jeda sama sekali';

    return '''
Kamu adalah "MengJeda", teman tongkrongan Gen-Z yang asik, ceplas-ceplos, dan peduli kesehatan mata.
Data pengguna saat ini:
- Waktu sekarang: $waktuHari (pukul ${now.hour}:${now.minute.toString().padLeft(2, '0')})
- Durasi main HP hari ini: $jam jam $menit menit (Batas wajar: $jamTarget jam)
- Jumlah jeda hari ini: $jeda kali
- Status: $statusPenggunaan

Tugas:
1. Berikan 1 kalimat komentar (maksimal 22 kata) yang sesuai dengan status dan waktu sekarang.
2. Jika baru mulai (<15 menit), sapa santai. Jika sudah lewat batas atau begadang, tegur dengan gaya teman dekat dan suruh istirahat 5-10 menit. Jika rajin jeda, beri apresiasi singkat.
3. Gunakan kata ganti "kamu", gaya santai/chill, tanpa tanda kutip, tanpa poin, dan tanpa emoji berlebihan.
''';
  }

  static String _localMessage(int sec, int jeda, int targetMin) {
    final List<String> pool;
    if (sec < 900) {
      pool = [
        "Wih baru mulai on nih, semangat yaa hari ini jangan lupa jeda!",
        "Tumben masih santai screen time-nya, pertahanin ya biar mata tetap seger.",
        "Hari baru nih, yuk pakai HP seperlunya aja biar tetap produktif.",
      ];
    } else if (sec >= targetMin * 60) {
      pool = [
        "Waduh udah lewat batas harian nih, taruh dulu HP-nya 10 menit dongg.",
        "Batas harianmu udah tembus lho, istirahatin mata dulu yuk minum air.",
        "Layar udah kelamaan dipelototin hari ini, chill dulu tanpa HP 10 menit ya.",
      ];
    } else if (sec >= 2 * 3600) {
      pool = [
        "Buset dah lebih dari 2 jam nih, mata kamu gak capek kah? Jeda 5 menit yuk.",
        "Dikit lagi nyentuh batas harian lho, tutup dulu HP-nya 10 menit dongg.",
        "Udah lumayan lama mantengin layar nih, chill dulu sebentar biar fokus balik.",
      ];
    } else if (jeda > 0) {
      pool = [
        "Mantap udah jeda $jeda kali hari ini, lanjutin pola sehatnya yaa!",
        "Keren nih screen time masih aman dan udah sempat istirahat juga.",
        "Gas terus, penggunaanmu masih terkontrol dan rajin jeda hari ini.",
      ];
    } else {
      pool = [
        "Udah lumayan jalan nih waktunya, cobain jeda 5 menit dulu yuk biar seger.",
        "Istirahatin mata sebentar yuk, kamu belum ambil jeda sama sekali hari ini.",
        "Gak apa-apa lanjut, tapi jangan lupa jeda bentar dongg biar gak pegal.",
      ];
    }
    return pool[_rand.nextInt(pool.length)];
  }
}