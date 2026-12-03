import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../data/dummy_jadwal.dart';
import '../data/jeda_settings.dart';
import 'alarm_list_screen.dart';
import 'jadwal_list_screen.dart';
import 'media_kustom_screen.dart';
import 'statistik_penuh_screen.dart';
import 'jeda_popup_screen.dart';
import 'pengaturan_jeda_screen.dart';
import 'profile_menu_screen.dart';
import 'package:project_pemmob/services/notification_service.dart';
import '../services/app_limit_service.dart';
import '../services/ai_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _activeMotivation = "Membaca statistikmu...";
  int _screenTimeSeconds = 0;
  int _jedaHariIni = 0;
  String _jedaBerikutnya = '-';
  final int _targetDailyMinutes = 180;
  Timer? _statsTimer;
  Timer? _autoJedaTimer;
  Timer? _jadwalCheckTimer;
  final Set<String> _triggeredJadwalHariIni = {};

  DateTime? _lastAiFetch;
  bool _aiLoading = false;
  static const Duration _aiRefreshInterval = Duration(minutes: 5);

  @override
  void initState() {
    super.initState();
    _startAutoJeda();
    _loadStats();
    _statsTimer =
        Timer.periodic(const Duration(seconds: 10), (_) => _loadStats());
    _startJadwalChecker();
    AppLimitService.instance.syncJedaSettings();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationService.instance.requestPermissions();
    });
  }

  @override
  void dispose() {
    _autoJedaTimer?.cancel();
    _jadwalCheckTimer?.cancel();
    _statsTimer?.cancel();
    super.dispose();
  }

  void _startAutoJeda() {
    _autoJedaTimer?.cancel();
    if (!JedaSettings.otomatisAktif) return;

    _autoJedaTimer = Timer.periodic(JedaSettings.interval, (_) async {
      if (!mounted || !JedaSettings.otomatisAktif) return;
      if (await AppLimitService.instance.isMonitorOn()) return;
      if (!mounted) return;
      _showPopupJeda();
    });
  }

  void _startJadwalChecker() {
    _jadwalCheckTimer?.cancel();
    _jadwalCheckTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      final now = TimeOfDay.now();
      for (final jadwal in dummyJadwal) {
        if (!jadwal.isActive) continue;
        if (_triggeredJadwalHariIni.contains(jadwal.id)) continue;

        final sameHour = jadwal.time.hour == now.hour;
        final sameMinute = jadwal.time.minute == now.minute;

        if (sameHour && sameMinute) {
          _triggeredJadwalHariIni.add(jadwal.id);
          _triggerJedaDariJadwal(jadwal.label);
        }
      }
    });
  }

  Future<void> _triggerJedaDariJadwal(String labelJadwal) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Waktunya: $labelJadwal')),
    );
    await _showPopupJeda();
  }

  Future<void> _showPopupJeda({Duration? durasi}) async {
    if (!mounted) return;
    await Navigator.of(context).push<bool>(
      PageRouteBuilder(
        opaque: false,
        barrierDismissible: false,
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, _, _) =>
            JedaPopupScreen(durasi: durasi ?? JedaSettings.durasi),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  Future<void> _loadStats() async {
    final svc = AppLimitService.instance;
    if (!await svc.hasUsagePermission()) {
      if (mounted) setState(() => _jedaBerikutnya = 'Izin belum aktif');
      return;
    }

    final summary = await svc.usageSummary(1);
    final log = await svc.jedaLog();
    final auto = await svc.autoProgress();
    if (!mounted) return;

    final now = DateTime.now();

    setState(() {
      _screenTimeSeconds = summary.todaySeconds;
      _jedaHariIni = log
          .where((e) =>
              e.time.year == now.year &&
              e.time.month == now.month &&
              e.time.day == now.day)
          .length;
      _jedaBerikutnya = auto.on
          ? JedaSettings.formatDuration(Duration(seconds: auto.remainingSeconds))
          : 'Nonaktif';
    });

    _refreshMotivation();
  }

  Future<void> _refreshMotivation({bool force = false}) async {
    if (_aiLoading) return;
    final now = DateTime.now();
    if (!force &&
        _lastAiFetch != null &&
        now.difference(_lastAiFetch!) < _aiRefreshInterval) {
      return;
    }

    _aiLoading = true;
    _lastAiFetch = now;
    try {
      final msg = await AIService.generatePesan(
        screenTimeSeconds: _screenTimeSeconds,
        jedaHariIni: _jedaHariIni,
        targetDailyMinutes: _targetDailyMinutes,
      );
      if (mounted) setState(() => _activeMotivation = msg);
    } catch (_) {
    } finally {
      _aiLoading = false;
    }
  }

  Future<void> _bukaPengaturanJeda() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const PengaturanJedaScreen()),
    );
    if (saved == true) {
      AppLimitService.instance.syncJedaSettings();
      _startAutoJeda();
      if (mounted) setState(() {});
    }
  }

  void _onMenuSelected(int index) {
    final Widget? tujuan = switch (index) {
      1 => const MediaKustomScreen(),
      2 => const AlarmListScreen(),
      3 => const JadwalListScreen(),
      4 => const StatistikPenuhScreen(),
      _ => null,
    };
    if (tujuan == null) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => tujuan));
  }

  Widget _buildBottomMenu() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryBlue.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: NavigationBar(
          selectedIndex: 0,
          onDestinationSelected: _onMenuSelected,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          height: 68,
          indicatorColor: AppColors.tealMint.withValues(alpha: 0.18),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded, color: AppColors.tealMint),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(Icons.photo_library_outlined),
              label: 'Media',
            ),
            NavigationDestination(
              icon: Icon(Icons.alarm),
              label: 'Alarm',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_today_outlined),
              label: 'Jadwal',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_rounded),
              label: 'Statistik',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPesanJedaCard() {
    final earBorder = AppColors.skyBlue.withValues(alpha: 0.3);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: 0,
          left: 20,
          child: _CatEar(borderColor: earBorder, isLeft: true),
        ),
        Positioned(
          top: 0,
          right: 20,
          child: _CatEar(borderColor: earBorder, isLeft: false),
        ),
        Container(
          margin: const EdgeInsets.only(top: 22),
          padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: earBorder, width: 2),
            boxShadow: [
              BoxShadow(
                color: AppColors.skyBlue.withValues(alpha: 0.10),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.skyBlue.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.auto_awesome,
                    color: AppColors.skyBlue, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pesan Jeda Hari Ini',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.skyBlue,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _activeMotivation,
                      style: TextStyle(
                        fontSize: 14,
                        color: AppColors.primaryBlue.withValues(alpha: 0.9),
                        height: 1.45,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh_rounded, size: 20),
                color: AppColors.skyBlue,
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  setState(() {
                    _activeMotivation = "Mengganti pesan...";
                  });
                  _refreshMotivation(force: true);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenTimeHours = (_screenTimeSeconds / 3600).toStringAsFixed(1);
    final progress =
        (_screenTimeSeconds / (_targetDailyMinutes * 60)).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: AppColors.bgColor,
      bottomNavigationBar: _buildBottomMenu(),
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/logofinish.png',
              height: 38,
              width: 38,
            ),
            const SizedBox(width: 10),
            const Text(
              'MengJeda',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 22,
                letterSpacing: 1.2,
                color: AppColors.primaryBlue,
              ),
            ),
          ],
        ),
        elevation: 0,
        backgroundColor: AppColors.bgColor,
        actions: [
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfileMenuScreen()),
              );
            },
            icon: const Icon(
              Icons.person_rounded,
              color: AppColors.primaryBlue,
              size: 32,
            ),
            padding: const EdgeInsets.only(right: 16),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPesanJedaCard(),
            const SizedBox(height: 24),
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Text(
                'Statistik Penggunaan Hari Ini',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$screenTimeHours Jam',
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Dari batas harian ${_targetDailyMinutes / 60} Jam',
                            style: TextStyle(
                                fontSize: 13, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                      SizedBox(
                        width: 72,
                        height: 72,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 72,
                              height: 72,
                              child: CircularProgressIndicator(
                                value: progress,
                                strokeWidth: 9,
                                backgroundColor: Colors.grey.shade100,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                    AppColors.tealMint),
                                strokeCap: StrokeCap.round,
                              ),
                            ),
                            Text(
                              '${(progress * 100).round()}%',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 32),
                  Row(
                    children: [
                      _buildMetricItem(Icons.timer_outlined, 'Sesi Jeda',
                          '$_jedaHariIni Kali'),
                      const SizedBox(width: 8),
                      _buildMetricItem(Icons.hourglass_top, 'Jeda Berikutnya',
                          _jedaBerikutnya),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            GestureDetector(
              onTap: _bukaPengaturanJeda,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: JedaSettings.otomatisAktif
                        ? [AppColors.tealMint, AppColors.deepCyan]
                        : [Colors.grey.shade300, Colors.grey.shade400],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: (JedaSettings.otomatisAktif
                              ? AppColors.tealMint
                              : Colors.grey)
                          .withValues(alpha: 0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        JedaSettings.otomatisAktif
                            ? Icons.timer
                            : Icons.timer_off,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Pemantauan Jeda Otomatis',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  JedaSettings.otomatisAktif
                                      ? 'AKTIF'
                                      : 'NONAKTIF',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  JedaSettings.otomatisAktif
                                      ? 'tiap ${JedaSettings.formatDuration(JedaSettings.interval)}, pop-up ${JedaSettings.formatDuration(JedaSettings.durasi)}'
                                      : 'tap untuk atur',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 11,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios,
                        color: Colors.white, size: 18),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _showPopupJeda(),
                icon: const Icon(Icons.play_circle_fill_rounded, size: 20),
                label: const Text(
                  'Coba Pop-up Sekarang',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  elevation: 0,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricItem(IconData icon, String title, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.bgColor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.tealMint),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 10.5, color: Colors.grey.shade500)),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: AppColors.primaryBlue),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CatEar extends StatelessWidget {
  final Color borderColor;
  final bool isLeft;
  const _CatEar({required this.borderColor, required this.isLeft});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(34, 26),
      painter: _CatEarPainter(
        borderColor: borderColor,
        fillColor: Colors.white,
        isLeft: isLeft,
      ),
    );
  }
}

class _CatEarPainter extends CustomPainter {
  final Color borderColor;
  final Color fillColor;
  final bool isLeft;

  _CatEarPainter({
    required this.borderColor,
    required this.fillColor,
    required this.isLeft,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final path = Path();
    if (isLeft) {
      path.moveTo(0, h);
      path.lineTo(2, h * 0.45);
      path.quadraticBezierTo(w * 0.10, h * 0.05, w * 0.35, 0);
      path.lineTo(w * 0.65, h * 0.18);
      path.quadraticBezierTo(w * 0.85, h * 0.30, w, h);
      path.close();
    } else {
      path.moveTo(w, h);
      path.lineTo(w - 2, h * 0.45);
      path.quadraticBezierTo(w * 0.90, h * 0.05, w * 0.65, 0);
      path.lineTo(w * 0.35, h * 0.18);
      path.quadraticBezierTo(w * 0.15, h * 0.30, 0, h);
      path.close();
    }

    canvas.drawPath(path, Paint()..color = fillColor);

    canvas.drawPath(
      path,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _CatEarPainter old) =>
      old.borderColor != borderColor || old.isLeft != isLeft;
}