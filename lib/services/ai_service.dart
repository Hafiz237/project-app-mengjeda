import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class AIService {
  static const List<String> _models = [
    'gemini-3.8-flash',
    'gemini-3.8-flash-lite',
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
                    "temperature": 1.0,
                    "maxOutputTokens": 80,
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
      return text?.toString().trim();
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
    final jam = sec ~/ 3600;
    final menit = (sec % 3600) ~/ 60;
    final jamTarget = targetMin ~/ 60;
    return '''
Kamu adalah "MengJeda", asisten tongkrongan Gen-Z yang asik, ceplas-ceplos, dan peduli kesehatan digital.
Ini statistik temen lu sekarang:
- Waktu main HP: $jam jam $menit menit (Batas wajar: $jamTarget jam)
- Udah jeda: $jeda kali.

Instruksi:
1. Kalo waktu main HP masih 0 jam 0 menit, sapa gaya gaul (misal: "Wih ada yang baru on nih", "Tumben baru on :3").
2. Kalo main udah lebih dari 2 jam, agak ngomel dikit (misal: "Buset dah lama bener", "Mata kamu gak sakit kah??").
3. Kasih rekomendasi jeda secara natural (misal: "Tutup dulu HP-nya 10 menit dongg", "Chill dulu 5 menit ajaa").
4. Bikin cuma 1 KALIMAT aja! (Maksimal 25 kata). Gak usah pake list atau poin.
5. Pake bahasa tongkrongan (kamu, chill, dll).
''';
  }

  static String _localMessage(int sec, int jeda, int targetMin) {
    final List<String> pool;
    if (sec == 0) {
      pool = [
        "Wih ada yang baru on nih, semangat yaa hari ini!",
        "Tumben baru on :3 santai aja, jangan kebablasan ya.",
        "Hari baru nih, yuk main HP-nya yang sehat-sehat aja.",
      ];
    } else if (sec > 2 * 3600) {
      pool = [
        "Buset dah lama bener, mata kamu gak sakit kah?? Tutup dulu 10 menit dongg.",
        "Udah lebih dari 2 jam nih, chill dulu sebentar yaa, minum air dulu gih.",
        "Layarnya udah kelamaan dipelototin, taruh HP-nya dulu 10 menit yuk.",
      ];
    } else {
      pool = [
        "Udah lumayan lama nih, chill dulu 5 menit ajaa.",
        "Istirahatin mata dulu bentar yuk, taruh HP-nya sebentar.",
        "Gak apa-apa main HP, tapi jeda dikit dongg biar seger lagi.",
      ];
    }
    return pool[_rand.nextInt(pool.length)];
  }
}