import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/constants/scada_colors.dart';
import '../../../core/network/api_service.dart';

class NotesView extends StatefulWidget {
  const NotesView({super.key});

  @override
  State<NotesView> createState() => _NotesViewState();
}

class _NotesViewState extends State<NotesView> {
  final ApiService _apiService = ApiService();
  List<Map<String, dynamic>> _attendances = [];
  bool _isLoading = true;
  bool _isClockingIn = false;
  bool _isClockingOut = false;

  String _userRole = 'teknisi';
  String _currentUserName = 'Petugas SCADA';
  String? _clockInTimeToday;
  String? _clockOutTimeToday;

  static const Color scadaBg = ScadaColors.scadaBg;
  static const Color scadaAppBarBg = ScadaColors.scadaAppBarBg;
  static const Color scadaCardBg = ScadaColors.scadaCardBg;
  static const Color scadaBorder = ScadaColors.scadaBorder;
  static const Color scadaNormal = ScadaColors.scadaNormal;
  static const Color scadaAlert = ScadaColors.scadaAlert;
  static const Color scadaTextPrimary = ScadaColors.scadaTextPrimary;
  static const Color scadaTextSecondary = ScadaColors.scadaTextSecondary;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final prefs = await SharedPreferences.getInstance();
    final role = (prefs.getString('user_role') ?? 'teknisi').toLowerCase();
    final userName = prefs.getString('user_name') ?? 'Rudi Hermawan';

    final attendances = await _apiService.fetchAttendances();

    final todayStr = DateTime.now().toString().substring(0, 10);
    String? todayIn;
    String? todayOut;

    for (final att in attendances) {
      if (att['date'] == todayStr && att['user_name'] == userName) {
        todayIn = att['clock_in_at'];
        todayOut = att['clock_out_at'];
        break;
      }
    }

    if (!mounted) return;
    setState(() {
      _userRole = role;
      _currentUserName = userName;
      _attendances = attendances;
      _clockInTimeToday = todayIn;
      _clockOutTimeToday = todayOut;
      _isLoading = false;
    });
  }

  Future<void> _handleClockIn() async {
    if (_isClockingIn) return;
    setState(() => _isClockingIn = true);

    final res = await _apiService.clockIn();
    if (!mounted) return;
    setState(() => _isClockingIn = false);

    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(res['message'] ?? 'Proses absen masuk selesai.'),
        backgroundColor: res['success'] == true ? scadaNormal : scadaAlert,
        behavior: SnackBarBehavior.floating,
      ),
    );
    _loadData();
  }

  Future<void> _handleClockOut() async {
    if (_isClockingOut) return;
    setState(() => _isClockingOut = true);

    final res = await _apiService.clockOut();
    if (!mounted) return;
    setState(() => _isClockingOut = false);

    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(res['message'] ?? 'Proses absen pulang selesai.'),
        backgroundColor: res['success'] == true ? scadaNormal : scadaAlert,
        behavior: SnackBarBehavior.floating,
      ),
    );
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _userRole == 'admin' || _userRole == 'superadmin';
    final isSupervisor = _userRole == 'supervisor';

    return Scaffold(
      backgroundColor: scadaBg,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: Column(
          children: [
            const Text(
              'ABSENSI PETUGAS',
              style: TextStyle(
                color: scadaTextPrimary,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
                fontSize: 16,
              ),
            ),
            Text(
              'Akses: ${isAdmin ? "ADMIN (SEMUA DATA)" : isSupervisor ? "SUPERVISOR (TEKNISI + PRIBADI)" : "TEKNISI (PRIBADI)"}',
              style: const TextStyle(
                color: scadaNormal,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        centerTitle: true,
        backgroundColor: scadaAppBarBg,
        elevation: 4,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: scadaNormal),
            tooltip: 'Refresh Data Absensi',
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: scadaNormal))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // CARD AKSI ABSEN MASUK & PULANG HARI INI
                  Card(
                    elevation: 4,
                    color: scadaCardBg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: scadaBorder),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.access_time_filled, color: scadaNormal, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                'ABSENSI HARI INI ($_currentUserName)',
                                style: const TextStyle(
                                  color: scadaTextPrimary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: scadaAppBarBg,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: scadaBorder),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Jam Masuk', style: TextStyle(fontSize: 11, color: scadaTextSecondary)),
                                      const SizedBox(height: 4),
                                      Text(
                                        _clockInTimeToday != null ? _clockInTimeToday!.substring(11, 16) : '--:--',
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: scadaNormal, fontFamily: 'monospace'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: scadaAppBarBg,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: scadaBorder),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Jam Pulang', style: TextStyle(fontSize: 11, color: scadaTextSecondary)),
                                      const SizedBox(height: 4),
                                      Text(
                                        _clockOutTimeToday != null ? _clockOutTimeToday!.substring(11, 16) : '--:--',
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: scadaNormal, fontFamily: 'monospace'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              // Tombol Absen Masuk
                              Expanded(
                                child: SizedBox(
                                  height: 44,
                                  child: FilledButton.icon(
                                    onPressed: (_isClockingIn || _clockInTimeToday != null) ? null : _handleClockIn,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: scadaNormal,
                                      foregroundColor: Colors.black,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    icon: _isClockingIn
                                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                                        : const Icon(Icons.login, size: 18),
                                    label: Text(
                                      _clockInTimeToday != null ? 'SUDAH MASUK' : 'ABSEN MASUK',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              // Tombol Absen Pulang
                              Expanded(
                                child: SizedBox(
                                  height: 44,
                                  child: OutlinedButton.icon(
                                    onPressed: (_isClockingOut || _clockInTimeToday == null || _clockOutTimeToday != null)
                                        ? null
                                        : _handleClockOut,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: scadaNormal,
                                      side: const BorderSide(color: scadaNormal, width: 1.5),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    icon: _isClockingOut
                                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: scadaNormal))
                                        : const Icon(Icons.logout, size: 18),
                                    label: Text(
                                      _clockOutTimeToday != null
                                          ? 'SUDAH PULANG'
                                          : 'ABSEN PULANG',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  // DAFTAR RIWAYAT ABSENSI
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'RIWAYAT ABSENSI',
                        style: TextStyle(
                          color: scadaTextPrimary,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          letterSpacing: 0.5,
                        ),
                      ),
                      Text(
                        '${_attendances.length} Data',
                        style: const TextStyle(color: scadaNormal, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  if (_attendances.isEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32.0),
                        child: Column(
                          children: [
                            Icon(Icons.assignment_late_outlined, size: 64, color: scadaTextSecondary),
                            SizedBox(height: 12),
                            Text(
                              'Belum ada riwayat absensi.',
                              style: TextStyle(color: scadaTextSecondary, fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _attendances.length,
                      itemBuilder: (context, index) {
                        final item = _attendances[index];
                        return Card(
                          elevation: 3,
                          color: scadaCardBg,
                          margin: const EdgeInsets.only(bottom: 10.0),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: const BorderSide(color: scadaBorder),
                          ),
                          child: ListTile(
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: scadaNormal.withAlpha(30),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.badge_outlined, color: scadaNormal, size: 20),
                            ),
                            title: Text(
                              item['user_name'] ?? 'Petugas SCADA',
                              style: const TextStyle(fontWeight: FontWeight.bold, color: scadaTextPrimary, fontSize: 14),
                            ),
                            subtitle: Text(
                              'Tanggal: ${item['date']} • Role: ${(item['user_role'] ?? 'teknisi').toUpperCase()}',
                              style: const TextStyle(color: scadaTextSecondary, fontSize: 12),
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'Masuk: ${item['clock_in_at'] != null ? item['clock_in_at'].toString().substring(11, 16) : "-"}',
                                  style: const TextStyle(color: scadaNormal, fontSize: 11, fontFamily: 'monospace', fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Pulang: ${item['clock_out_at'] != null ? item['clock_out_at'].toString().substring(11, 16) : "-"}',
                                  style: const TextStyle(color: scadaTextSecondary, fontSize: 11, fontFamily: 'monospace'),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
    );
  }
}
