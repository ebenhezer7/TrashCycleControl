<?php

namespace App\Services;

use App\Models\Device;
use App\Models\SensorLog;

class DeviceService
{
    /**
     * Mengambil daftar alat daur ulang beserta log sensor terbarunya.
     */
    public function getAllDevicesFormatted()
    {
        $devices = Device::all();

        return $devices->map(function ($device) {
            $latestLog = $this->getLatestSensorLog($device);

            return [
                'id' => (string) $device->id,
                'name' => $device->name,
                'type' => $device->type,
                'status' => $device->status,
                'current_temperature' => $latestLog ? (float) $latestLog->temperature : 0.0,
                'current_humidity' => $latestLog ? (float) $latestLog->humidity : 0.0,
                'current_pressure' => $latestLog ? (float) $latestLog->pressure : 0.0,
                'soil_moisture' => $latestLog ? (float) ($latestLog->soil_moisture ?? 0.0) : 0.0,
                'distance' => $latestLog ? (float) ($latestLog->distance ?? 0.0) : 0.0,
                'alert_status' => $latestLog ? $latestLog->alert_status : 'Normal',
                'latest_log' => $latestLog,
            ];
        });
    }

    /**
     * Menyimpan log sensor baru yang dikirim dari ESP32-S3 dan mengevaluasi status alert.
     */
    public function storeSensorData(array $data)
    {
        $deviceId = (int) $data['device_id'];
        $device = Device::findOrFail($deviceId);

        $temperature = (float) ($data['temperature'] ?? 0.0);
        $humidity = (float) ($data['humidity'] ?? 0.0);
        $soilMoisture = (float) ($data['soil_moisture'] ?? 0.0);
        $distance = (float) ($data['distance'] ?? 0.0);
        $pressure = (float) ($data['pressure'] ?? 0.0);

        // Kalkulasi Status Alert SCADA otomatis
        $alertStatus = 'Normal';
        $status = 'operational';

        if ($device->type === 'Composter' && ($soilMoisture < 35.0 || $humidity < 35.0)) {
            $alertStatus = 'Kelembapan Rendah';
            $status = 'warning';
        } elseif ($device->type === 'Pirolisis' && $pressure > 0.5) {
            $alertStatus = 'Tekanan Tinggi';
            $status = 'alert';
        } elseif ($temperature > 80.0) {
            $alertStatus = 'Suhu Tinggi';
            $status = 'alert';
        }

        $device->update(['status' => $status]);

        $log = $device->sensorLogs()->create([
            'temperature' => $temperature,
            'humidity' => $humidity,
            'soil_moisture' => $soilMoisture,
            'distance' => $distance,
            'pressure' => $pressure,
            'alert_status' => $alertStatus,
        ]);

        return [
            'log' => $log,
            'device' => $device,
        ];
    }

    /**
     * Memproses penyelesaian masalah alert dan menormalkan status sensor alat.
     */
    public function resolveDeviceAction(int $deviceId, string $actionText): bool
    {
        $device = Device::findOrFail($deviceId);
        $device->update(['status' => 'operational']);

        $latestLog = $this->getLatestSensorLog($device);
        if ($latestLog) {
            $latestLog->update([
                'alert_status' => 'Normal',
                'humidity' => $device->type === 'Composter' ? 50.0 : $latestLog->humidity,
                'pressure' => $device->type === 'Pirolisis' ? 0.3 : $latestLog->pressure,
            ]);
        }

        return true;
    }

    /**
     * Mengambil log paling baru secara deterministik, termasuk saat created_at sama.
     */
    private function getLatestSensorLog(Device $device): ?SensorLog
    {
        return SensorLog::where('device_id', $device->id)
            ->orderByDesc('created_at')
            ->orderByDesc('id')
            ->first();
    }
}
