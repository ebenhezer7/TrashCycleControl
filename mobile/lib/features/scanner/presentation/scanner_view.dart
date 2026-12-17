import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/constants/scada_colors.dart';
import '../../../core/network/api_service.dart';
import '../../dashboard/presentation/device_detail_view.dart';

/// Halaman Pemindai Kamera QR Code Alat Daur Ulang.
class ScannerView extends StatefulWidget {
  const ScannerView({super.key});

  @override
  State<ScannerView> createState() => _ScannerViewState();
}

class _ScannerViewState extends State<ScannerView> with WidgetsBindingObserver {
  final MobileScannerController _controller = MobileScannerController(
    autoStart: false,
  );
  final ApiService _apiService = ApiService();
  PermissionStatus _cameraPermissionStatus = PermissionStatus.denied;
  bool _isCheckingPermission = true;
  bool _isScanned = false;
  bool _isControllerRunning = false;
  String? _scannerError;

  static const Color scadaBg = ScadaColors.scadaBg;
  static const Color scadaAppBarBg = ScadaColors.scadaAppBarBg;
  static const Color scadaNormal = ScadaColors.scadaNormal;
  static const Color scadaAlert = ScadaColors.scadaAlert;
  static const Color scadaTextPrimary = ScadaColors.scadaTextPrimary;
  static const Color scadaTextSecondary = ScadaColors.scadaTextSecondary;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermission();
  }

  /// Memeriksa dan meminta izin akses kamera (Permission.camera.request())
  Future<void> _checkPermission() async {
    setState(() => _isCheckingPermission = true);
    final status = await Permission.camera.request();
    if (!mounted) return;
    setState(() {
      _cameraPermissionStatus = status;
      _isCheckingPermission = false;
    });
    if (status.isGranted) await _startScanner();
  }

  Future<void> _startScanner() async {
    if (_isControllerRunning || !mounted || !_cameraPermissionStatus.isGranted)
      return;
    try {
      await _controller.start();
      if (mounted)
        setState(() {
          _isControllerRunning = true;
          _scannerError = null;
        });
    } on MobileScannerException catch (error) {
      if (mounted)
        setState(
          () => _scannerError =
              '${error.errorCode}: ${error.errorDetails ?? 'Detail tidak tersedia'}',
        );
    } catch (error) {
      if (mounted) setState(() => _scannerError = error.toString());
    }
  }

  Future<void> _stopScanner() async {
    if (!_isControllerRunning) return;
    await _controller.stop();
    _isControllerRunning = false;
  }

  Future<void> _handleScan(String code) async {
    await _stopScanner();
    try {
      final devices = await _apiService.fetchDevices();
      final match = RegExp(
        r'TRASHCYCLE-DEVICE-(\d+)',
        caseSensitive: false,
      ).firstMatch(code);
      final id =
          match?.group(1) ?? RegExp(r'\b(\d+)\b').firstMatch(code)?.group(1);
      final device = id == null
          ? null
          : devices.where((item) => item.id == id).firstOrNull;

      if (!mounted) return;
      if (device == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'QR tidak dikenali sebagai device TrashCycleControl.',
            ),
            backgroundColor: scadaAlert,
          ),
        );
        setState(() => _isScanned = false);
        await _startScanner();
        return;
      }

      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => DeviceDetailView(device: device)),
      );
      if (!mounted) return;
      setState(() => _isScanned = false);
      await _startScanner();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuka device: $error'),
          backgroundColor: scadaAlert,
        ),
      );
      setState(() => _isScanned = false);
      await _startScanner();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startScanner();
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _stopScanner();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopScanner();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: scadaBg,
      appBar: AppBar(
        title: const Text(
          'SCANNER QR ALAT',
          style: TextStyle(
            color: scadaTextPrimary,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
        backgroundColor: scadaAppBarBg,
        elevation: 4,
        actions: [
          IconButton(
            icon: ValueListenableBuilder(
              valueListenable: _controller,
              builder: (context, state, child) {
                return Icon(
                  state.torchState == TorchState.on
                      ? Icons.flash_on
                      : Icons.flash_off,
                  color: scadaNormal,
                );
              },
            ),
            onPressed: () => _controller.toggleTorch(),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    // 1. Loading State
    if (_isCheckingPermission) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: scadaNormal),
            SizedBox(height: 16),
            Text(
              'Memeriksa izin kamera...',
              style: TextStyle(color: scadaTextPrimary),
            ),
          ],
        ),
      );
    }

    // 2. Permanently Denied State
    if (_cameraPermissionStatus.isPermanentlyDenied) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                size: 64,
                color: scadaAlert,
              ),
              const SizedBox(height: 16),
              const Text(
                'IZIN KAMERA DIBLOKIR',
                style: TextStyle(
                  color: scadaTextPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Izin kamera telah ditolak secara permanen. Buka pengaturan aplikasi untuk memberikan izin secara manual.',
                textAlign: TextAlign.center,
                style: TextStyle(color: scadaTextSecondary),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () => openAppSettings(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: scadaNormal,
                  foregroundColor: Colors.black,
                ),
                icon: const Icon(Icons.settings),
                label: const Text('BUKA PENGATURAN APLIKASI'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(context, null),
                child: const Text(
                  'BATALKAN',
                  style: TextStyle(color: scadaTextSecondary),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 3. Denied State
    if (!_cameraPermissionStatus.isGranted) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.camera_alt_outlined,
                size: 64,
                color: scadaAlert,
              ),
              const SizedBox(height: 16),
              const Text(
                'IZIN KAMERA DITOLAK',
                style: TextStyle(
                  color: scadaTextPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Aplikasi membutuhkan akses kamera untuk memindai QR Code pada alat daur ulang.',
                textAlign: TextAlign.center,
                style: TextStyle(color: scadaTextSecondary),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _checkPermission,
                style: ElevatedButton.styleFrom(
                  backgroundColor: scadaNormal,
                  foregroundColor: Colors.black,
                ),
                icon: const Icon(Icons.security),
                label: const Text('MINTA IZIN KAMERA'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(context, null),
                child: const Text(
                  'BATALKAN',
                  style: TextStyle(color: scadaTextSecondary),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 4. Granted State (Render Live Camera Scanner)
    if (_scannerError != null) {
      return _scannerErrorView();
    }

    return Stack(
      children: [
        MobileScanner(
          controller: _controller,
          errorBuilder: (context, error, child) => _scannerErrorView(
            '${error.errorCode}: ${error.errorDetails ?? 'Detail tidak tersedia'}',
          ),
          onDetect: (capture) {
            if (_isScanned) return;
            final List<Barcode> barcodes = capture.barcodes;
            for (final barcode in barcodes) {
              if (barcode.rawValue != null && barcode.rawValue!.isNotEmpty) {
                setState(() => _isScanned = true);
                _handleScan(barcode.rawValue!);
                break;
              }
            }
          },
        ),
        Center(
          child: Container(
            width: 260,
            height: 260,
            decoration: BoxDecoration(
              border: Border.all(color: scadaNormal, width: 3),
              borderRadius: BorderRadius.circular(16),
              color: Colors.transparent,
            ),
          ),
        ),
        Positioned(
          bottom: 40,
          left: 20,
          right: 20,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: scadaAppBarBg.withAlpha(220),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scadaNormal.withAlpha(100)),
            ),
            child: const Text(
              'Arahkan kamera ke QR Code yang tertera pada alat daur ulang',
              textAlign: TextAlign.center,
              style: TextStyle(color: scadaTextPrimary, fontSize: 13),
            ),
          ),
        ),
      ],
    );
  }

  Widget _scannerErrorView([String? details]) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.no_photography_outlined,
              size: 64,
              color: scadaAlert,
            ),
            const SizedBox(height: 16),
            const Text(
              'KAMERA TIDAK DAPAT DIBUKA',
              style: TextStyle(
                color: scadaTextPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              details ?? _scannerError ?? 'Terjadi kesalahan pada kamera.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: scadaTextSecondary),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () async {
                setState(() => _scannerError = null);
                await _stopScanner();
                await _startScanner();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('COBA LAGI'),
            ),
          ],
        ),
      ),
    );
  }
}
