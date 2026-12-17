import 'package:flutter/material.dart';

import '../../../core/constants/scada_colors.dart';
import '../../../core/network/api_service.dart';
import '../data/models/device_model.dart';

class DeviceDetailView extends StatefulWidget {
  final DeviceModel device;

  const DeviceDetailView({super.key, required this.device});

  @override
  State<DeviceDetailView> createState() => _DeviceDetailViewState();
}

class _DeviceDetailViewState extends State<DeviceDetailView> {
  final ApiService _apiService = ApiService();
  late DeviceModel _device;
  bool _loading = false;
  bool _resolving = false;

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
    _device = widget.device;
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final devices = await _apiService.fetchDevices();
      final latest = devices.where((item) => item.id == _device.id).firstOrNull;
      if (latest != null && mounted) setState(() => _device = latest);
    } catch (error) {
      if (mounted) _showMessage('Gagal memuat data device: $error', scadaAlert);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resolve() async {
    if (_resolving) return;
    setState(() => _resolving = true);
    try {
      final success = await _apiService.resolveDeviceIssue(_device.id);
      if (!mounted) return;
      _showMessage(
        success ? 'Device berhasil ditandai selesai.' : 'Resolve gagal.',
        success ? scadaNormal : scadaAlert,
      );
      if (success) await _refresh();
    } catch (error) {
      if (mounted) _showMessage('Resolve gagal: $error', scadaAlert);
    } finally {
      if (mounted) setState(() => _resolving = false);
    }
  }

  void _showMessage(String message, Color color) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  bool _metricAlert(String metric) {
    final type = _device.type.toLowerCase();
    if (metric == 'temperature') return _device.currentTemperature > 80;
    if (type.contains('compost') &&
        (metric == 'humidity' || metric == 'soil')) {
      return metric == 'humidity'
          ? _device.currentHumidity < 35
          : _device.soilMoisture < 35;
    }
    if (type.contains('pirolisis') && metric == 'pressure')
      return _device.currentPressure > 0.5;
    return false;
  }

  Color _metricColor(String metric) =>
      _metricAlert(metric) ? scadaAlert : scadaNormal;

  String _recommendation() {
    if (!_device.hasAlert)
      return 'Semua metrik berada dalam batas normal. Tidak ada tindakan khusus.';
    if (_device.alertStatus.toLowerCase().contains('kelembapan'))
      return 'Periksa kelembapan udara/media kompos dan lakukan penambahan air bila diperlukan.';
    if (_device.alertStatus.toLowerCase().contains('tekanan'))
      return 'Periksa jalur tekanan dan kondisi sistem pirolisis sebelum melanjutkan operasi.';
    return 'Periksa suhu perangkat, pastikan ventilasi dan sistem pendingin bekerja normal.';
  }

  @override
  Widget build(BuildContext context) {
    final isAlert = _device.hasAlert;
    return Scaffold(
      backgroundColor: scadaBg,
      appBar: AppBar(
        title: const Text(
          'DETAIL DEVICE',
          style: TextStyle(
            color: scadaTextPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        backgroundColor: scadaAppBarBg,
        actions: [
          IconButton(
            onPressed: _loading ? null : _refresh,
            icon: const Icon(Icons.refresh, color: scadaNormal),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: scadaNormal,
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: scadaCardBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: isAlert ? scadaAlert : scadaBorder,
                  width: 1.5,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      _iconForType(_device.type),
                      color: isAlert ? scadaAlert : scadaNormal,
                      size: 42,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _device.name,
                            style: const TextStyle(
                              color: scadaTextPrimary,
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'ID: ${_device.id}  •  Tipe: ${_device.type}',
                            style: const TextStyle(color: scadaTextSecondary),
                          ),
                          const SizedBox(height: 10),
                          _statusBadge(isAlert),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'METRIK SENSOR',
              style: TextStyle(
                color: scadaTextPrimary,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              color: scadaCardBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: scadaBorder),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _metric(
                      'Suhu',
                      '${_device.currentTemperature.toStringAsFixed(1)} °C',
                      Icons.thermostat,
                      _metricColor('temperature'),
                    ),
                    _divider(),
                    _metric(
                      'Kelembapan udara',
                      '${_device.currentHumidity.toStringAsFixed(1)} %',
                      Icons.water_drop,
                      _metricColor('humidity'),
                    ),
                    _divider(),
                    _metric(
                      'Tekanan',
                      '${_device.currentPressure.toStringAsFixed(2)} bar',
                      Icons.speed,
                      _metricColor('pressure'),
                    ),
                    if (_device.type.toLowerCase().contains('compost')) ...[
                      _divider(),
                      _metric(
                        'Soil moisture',
                        '${_device.soilMoisture.toStringAsFixed(1)} %',
                        Icons.grass,
                        _metricColor('soil'),
                      ),
                      _divider(),
                      _metric(
                        'Jarak isi',
                        '${_device.distance.toStringAsFixed(1)} cm',
                        Icons.straighten,
                        scadaNormal,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              color: isAlert ? scadaAlert.withAlpha(28) : scadaCardBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: isAlert ? scadaAlert.withAlpha(110) : scadaBorder,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.lightbulb_outline,
                          color: isAlert ? scadaAlert : scadaNormal,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'REKOMENDASI TINDAKAN',
                          style: TextStyle(
                            color: scadaTextPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _recommendation(),
                      style: const TextStyle(
                        color: scadaTextSecondary,
                        height: 1.4,
                      ),
                    ),
                    if (isAlert) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _resolving ? null : _resolve,
                          icon: _resolving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.check),
                          label: Text(
                            _resolving
                                ? 'MEMPROSES...'
                                : 'TANDAI SELESAI (RESOLVE)',
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: scadaAlert,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(bool isAlert) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: isAlert ? scadaAlert : scadaNormal,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      isAlert ? 'PERINGATAN: ${_device.alertStatus.toUpperCase()}' : 'NORMAL',
      style: TextStyle(
        color: isAlert ? Colors.white : Colors.black,
        fontWeight: FontWeight.bold,
        fontSize: 11,
      ),
    ),
  );

  Widget _metric(String label, String value, IconData icon, Color color) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(color: scadaTextPrimary)),
        ],
      ),
      Text(
        value,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontFamily: 'monospace',
        ),
      ),
    ],
  );

  Widget _divider() => const Divider(color: scadaBorder, height: 22);

  IconData _iconForType(String type) {
    final lower = type.toLowerCase();
    if (lower.contains('incinerator')) return Icons.local_fire_department;
    if (lower.contains('compost')) return Icons.eco;
    if (lower.contains('pirolisis')) return Icons.settings_input_component;
    return Icons.sensors;
  }
}
