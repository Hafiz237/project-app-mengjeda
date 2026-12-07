import 'dart:async';
import 'package:flutter/material.dart';
import '../services/notification_service.dart';
import '../theme/app_colors.dart';
import '../widgets/app_bottom_nav.dart';

class JedaNotifikasiScreen extends StatefulWidget {
  const JedaNotifikasiScreen({super.key});

  @override
  State<JedaNotifikasiScreen> createState() => _JedaNotifikasiScreenState();
}

class _JedaNotifikasiScreenState extends State<JedaNotifikasiScreen> {
  static const int _navIndex = 3;

  static const List<({String label, Duration? lama})> _pilihan = [
    (label: '30 menit', lama: Duration(minutes: 30)),
    (label: '1 jam', lama: Duration(hours: 1)),
    (label: '2 jam', lama: Duration(hours: 2)),
    (label: '4 jam', lama: Duration(hours: 4)),
    (label: '8 jam', lama: Duration(hours: 8)),
    (label: 'Sampai kuhidupkan lagi', lama: null),
  ];

  DateTime? _until;
  bool _loading = true;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _muat();
    _ticker = Timer.periodic(const Duration(seconds: 20), (_) => _muat());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _muat() async {
    final u = await NotificationService.instance.pausedUntil();
    if (mounted) {
      setState(() {
        _until = u;
        _loading = false;
      });
    }
  }

  bool get _dijeda => _until != null;
  bool get _selamanya =>
      _until != null && NotificationService.instance.isForever(_until!);

  String _jam(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')}';

  String _sisa() {
    final d = _until!.difference(DateTime.now());
    if (d.inMinutes < 1) return 'kurang dari 1 menit lagi';
    if (d.inHours < 1) return '${d.inMinutes} menit lagi';
    final m = d.inMinutes % 60;
    return m == 0 ? '${d.inHours} jam lagi' : '${d.inHours} jam $m menit lagi';
  }

  Future<void> _jedakan(Duration? lama) async {
    await NotificationService.instance.jedakan(lama: lama);
    await _muat();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(lama == null
            ? 'Notifikasi dijeda sampai kamu hidupkan lagi.'
            : 'Notifikasi dijeda sampai ${_jam(_until!)}.'),
      ),
    );
  }

  Future<void> _lanjutkan() async {
    await NotificationService.instance.lanjutkan();
    await _muat();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Notifikasi dihidupkan lagi.')),
    );
  }

  Widget _statusCard() {
    final dijeda = _dijeda;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: dijeda
              ? [Colors.grey.shade500, Colors.grey.shade600]
              : [AppColors.primaryBlue, AppColors.skyBlue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryBlue.withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              shape: BoxShape.circle,
            ),
            child: Icon(
              dijeda
                  ? Icons.notifications_paused_rounded
                  : Icons.notifications_active_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dijeda ? 'Notifikasi dijeda' : 'Notifikasi aktif',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  !dijeda
                      ? 'Alarm jeda akan berbunyi sesuai waktunya.'
                      : _selamanya
                          ? 'Sampai kamu hidupkan lagi.'
                          : 'Sampai ${_jam(_until!)} (${_sisa()}).',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pilihanChip(({String label, Duration? lama}) p) {
    return ActionChip(
      avatar: Icon(
        p.lama == null ? Icons.all_inclusive : Icons.timer_outlined,
        size: 18,
        color: AppColors.tealMint,
      ),
      label: Text(p.label),
      labelStyle: const TextStyle(
        fontWeight: FontWeight.w700,
        color: AppColors.primaryBlue,
      ),
      backgroundColor: Colors.white,
      side: BorderSide(color: AppColors.tealMint.withValues(alpha: 0.35)),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      onPressed: () => _jedakan(p.lama),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgColor,
      appBar: AppBar(
        title: const Text(
          'Jeda Notifikasi',
          style: TextStyle(
              fontWeight: FontWeight.w800, color: AppColors.primaryBlue),
        ),
        centerTitle: true,
        backgroundColor: AppColors.bgColor,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primaryBlue),
      ),
      bottomNavigationBar: const AppBottomNav(currentIndex: _navIndex),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _statusCard(),
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 4),
                    child: Text(
                      _dijeda ? 'Ubah lama jeda' : 'Jeda notifikasi selama',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 12),
                    child: Text(
                      'Selama dijeda, alarm tidak akan memunculkan notifikasi. Setelah waktunya habis, alarm aktif lagi otomatis.',
                      style:
                          TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _pilihan.map(_pilihanChip).toList(),
                  ),
                  if (_dijeda) ...[
                    const SizedBox(height: 28),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _lanjutkan,
                        icon: const Icon(Icons.notifications_active_rounded),
                        label: const Text('Hidupkan Notifikasi Sekarang'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.tealMint,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                          textStyle: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
