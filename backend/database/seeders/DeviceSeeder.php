<?php

namespace Database\Seeders;

use App\Models\Device;
use App\Models\SensorLog;
use Illuminate\Database\Seeder;

class DeviceSeeder extends Seeder
{
    /**
     * Run the database seeds.
     */
    public function run(): void
    {
        // 1. Low-Smoke Incinerator (Normal)
        $incinerator = Device::updateOrCreate(
            ['id' => 1],
            [
                'name' => 'Low-Smoke Incinerator',
                'type' => 'Incinerator',
                'qr_code' => 'TRASHCYCLE-DEVICE-1',
                'status' => 'operational',
            ]
        );

        SensorLog::create([
            'device_id' => $incinerator->id,
            'temperature' => 450.0,
            'humidity' => 15.0,
            'soil_moisture' => 0.0,
            'distance' => 0.0,
            'pressure' => 0.1,
            'alert_status' => 'Normal',
        ]);

        // 2. Smart Composter (Anomali Kelembapan: 30%)
        $composter = Device::updateOrCreate(
            ['id' => 2],
            [
                'name' => 'Smart Composter',
                'type' => 'Composter',
                'qr_code' => 'TRASHCYCLE-DEVICE-2',
                'status' => 'warning',
            ]
        );

        SensorLog::create([
            'device_id' => $composter->id,
            'temperature' => 55.0,
            'humidity' => 30.0,
            'soil_moisture' => 30.0,
            'distance' => 25.0,
            'pressure' => 0.05,
            'alert_status' => 'Kelembapan Rendah',
        ]);

        // 3. Sistem Pirolisis Plastik (Anomali Tekanan: 0.6 bar)
        $pirolisis = Device::updateOrCreate(
            ['id' => 3],
            [
                'name' => 'Sistem Pirolisis Plastik',
                'type' => 'Pirolisis',
                'qr_code' => 'TRASHCYCLE-DEVICE-3',
                'status' => 'alert',
            ]
        );

        SensorLog::create([
            'device_id' => $pirolisis->id,
            'temperature' => 420.0,
            'humidity' => 10.0,
            'soil_moisture' => 0.0,
            'distance' => 0.0,
            'pressure' => 0.6,
            'alert_status' => 'Tekanan Tinggi',
        ]);
    }
}
