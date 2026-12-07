import 'package:flutter/material.dart';
import '../services/app_limit_service.dart';
import '../theme/app_colors.dart';

class PengaturanPerizinanScreen extends StatefulWidget {
  const PengaturanPerizinanScreen({super.key});

  @override
  State<PengaturanPerizinanScreen> createState() =>
      _PengaturanPerizinanScreenState();
}

class _PengaturanPerizinanScreenState extends State<PengaturanPerizinanScreen>
    with WidgetsBindingObserver {
  final _svc = AppLimitService.instance;
  bool _usageOk = false, _overlayOk = false, _monitorOn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _refresh(); // kembali dari pengaturan HP
  }

  Future<void> _refresh() async {
    final usage = await _svc.hasUsagePermission();
    final overlay = await _svc.hasOverlayPermission();
    final monitor = await _svc.isMonitorOn();
    if (!mounted) return;
    setState(() {
      _usageOk = usage;
      _overlayOk = overlay;
      _monitorOn = monitor;
    });
  }

  Future<void> _toggleMonitor(bool on) async {
    if (on && !_usageOk) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Aktifkan akses data penggunaan dulu.')),
        );
      await _svc.openUsageSettings();
      return;
    }
    if (on) {
      await _svc.startMonitor();
    } else {
      await _svc.stopMonitor();
    }
    _refresh();
  }

  Widget _row({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final warna = value ? AppColors.tealMint : Colors.orange;
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      secondary: CircleAvatar(
        backgroundColor: warna.withValues(alpha: 0.15),
        child: Icon(icon, color: warna, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(
            fontWeight: FontWeight.w700, color: AppColors.primaryBlue),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: value ? Colors.grey.shade600 : Colors.orange.shade800,
        ),
      ),
      value: value,
      activeThumbColor: AppColors.tealMint,
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgColor,
      appBar: AppBar(
        title: const Text(
          'Pengaturan Perizinan',
          style: TextStyle(
              fontWeight: FontWeight.w800, color: AppColors.primaryBlue),
        ),
        centerTitle: true,
        backgroundColor: AppColors.bgColor,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primaryBlue),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(
              'Tiga pengaturan ini dibutuhkan agar jeda otomatis bisa muncul di atas aplikasi lain.',
              style: TextStyle(
                  fontSize: 12.5, color: Colors.grey.shade600, height: 1.4),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Material(
                color: Colors.transparent,
                child: Column(
                  children: [
                    _row(
                      icon: Icons.query_stats_rounded,
                      title: 'Akses data penggunaan',
                      subtitle: _usageOk
                          ? 'Aktif'
                          : 'Belum aktif. Ketuk untuk membuka pengaturan',
                      value: _usageOk,
                      onChanged: (_) => _svc.openUsageSettings(),
                    ),
                    Divider(height: 1, color: Colors.grey.shade200, indent: 72),
                    _row(
                      icon: Icons.layers_rounded,
                      title: 'Tampil di atas aplikasi lain',
                      subtitle: _overlayOk
                          ? 'Aktif'
                          : 'Belum aktif. Ketuk untuk membuka pengaturan',
                      value: _overlayOk,
                      onChanged: (_) => _svc.openOverlaySettings(),
                    ),
                    Divider(height: 1, color: Colors.grey.shade200, indent: 72),
                    _row(
                      icon: Icons.monitor_heart_rounded,
                      title: 'Aktifkan pemantauan',
                      subtitle: _monitorOn
                          ? 'Aktif, berjalan di latar belakang'
                          : 'Nonaktif',
                      value: _monitorOn,
                      onChanged: _toggleMonitor,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
            child: Text(
              'Izin sistem tidak bisa diubah langsung dari aplikasi, jadi saklarnya membuka halaman pengaturan HP. Kembali ke sini setelahnya, statusnya diperbarui otomatis.',
              style: TextStyle(
                  fontSize: 11.5, color: Colors.grey.shade500, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}