<?php

namespace Tests\Feature;

use App\Models\Device;
use App\Models\SensorLog;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class ApiAuthAndEndpointsTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        // Seed test user
        User::create([
            'name' => 'Rudi Hermawan',
            'email' => 'rudi.hermawan@trashcycle.com',
            'password' => Hash::make('password123'),
        ]);

        // Seed test device
        $device = Device::create([
            'name' => 'Low-Smoke Incinerator',
            'type' => 'Incinerator',
            'status' => 'operational',
        ]);

        SensorLog::create([
            'device_id' => $device->id,
            'temperature' => 450.0,
            'humidity' => 15.0,
            'pressure' => 0.1,
            'alert_status' => 'Normal',
        ]);
    }

    /** @test */
    public function login_success_without_v1_prefix()
    {
        $response = $this->postJson('/api/auth/login', [
            'email' => 'rudi.hermawan@trashcycle.com',
            'password' => 'password123',
        ]);

        $response->assertStatus(200)
            ->assertJsonStructure(['status', 'message', 'token', 'user']);
    }

    /** @test */
    public function login_success_with_v1_prefix()
    {
        $response = $this->postJson('/api/v1/auth/login', [
            'email' => 'rudi.hermawan@trashcycle.com',
            'password' => 'password123',
        ]);

        $response->assertStatus(200)
            ->assertJsonStructure(['status', 'message', 'token', 'user']);
    }

    /** @test */
    public function login_fails_with_invalid_credentials()
    {
        $response = $this->postJson('/api/auth/login', [
            'email' => 'rudi.hermawan@trashcycle.com',
            'password' => 'wrong_password',
        ]);

        $response->assertStatus(401)
            ->assertJson(['status' => 'error']);
    }

    /** @test */
    public function login_validation_fails_when_fields_missing()
    {
        $response = $this->postJson('/api/auth/login', []);

        $response->assertStatus(422)
            ->assertJsonValidationErrors(['email', 'password']);
    }

    /** @test */
    public function fetch_devices_without_v1_prefix()
    {
        $response = $this->getJson('/api/devices');

        $response->assertStatus(200)
            ->assertJsonStructure(['status', 'message', 'data']);
    }

    /** @test */
    public function fetch_devices_with_v1_prefix()
    {
        $response = $this->getJson('/api/v1/devices');

        $response->assertStatus(200)
            ->assertJsonStructure(['status', 'message', 'data']);
    }

    /** @test */
    public function fetch_devices_returns_empty_array_when_no_devices_exist()
    {
        SensorLog::query()->delete();
        Device::query()->delete();

        $response = $this->getJson('/api/devices');

        $response->assertStatus(200)
            ->assertJson([
                'status' => 'success',
                'data' => [],
            ]);
    }

    /** @test */
    public function devices_endpoint_uses_latest_sensor_log_by_created_at_then_id()
    {
        $device = Device::create([
            'name' => 'Smart Composter',
            'type' => 'Composter',
            'status' => 'operational',
        ]);

        $latestTimestamp = Carbon::parse('2026-12-17 12:00:00');

        SensorLog::create([
            'device_id' => $device->id,
            'temperature' => 30.1,
            'humidity' => 61.1,
            'soil_moisture' => 41.1,
            'distance' => 21.1,
            'pressure' => 0.11,
            'alert_status' => 'Normal',
            'created_at' => $latestTimestamp,
            'updated_at' => $latestTimestamp,
        ]);

        SensorLog::create([
            'device_id' => $device->id,
            'temperature' => 20.2,
            'humidity' => 52.2,
            'soil_moisture' => 32.2,
            'distance' => 22.2,
            'pressure' => 0.22,
            'alert_status' => 'Kelembapan Rendah',
            'created_at' => Carbon::parse('2026-12-17 11:00:00'),
            'updated_at' => Carbon::parse('2026-12-17 11:00:00'),
        ]);

        $latest = SensorLog::create([
            'device_id' => $device->id,
            'temperature' => 40.3,
            'humidity' => 63.3,
            'soil_moisture' => 43.3,
            'distance' => 23.3,
            'pressure' => 0.33,
            'alert_status' => 'Normal',
            'created_at' => $latestTimestamp,
            'updated_at' => $latestTimestamp,
        ]);

        foreach (['/api/devices', '/api/v1/devices'] as $path) {
            $response = $this->getJson($path)->assertOk();
            $deviceData = collect($response->json('data'))->firstWhere('id', (string) $device->id);

            $this->assertSame($latest->id, $deviceData['latest_log']['id']);
            $this->assertSame(40.3, $deviceData['current_temperature']);
            $this->assertSame(63.3, $deviceData['current_humidity']);
            $this->assertSame(0.33, $deviceData['current_pressure']);
            $this->assertSame(43.3, $deviceData['soil_moisture']);
            $this->assertSame(23.3, $deviceData['distance']);
            $this->assertSame('Normal', $deviceData['alert_status']);
        }
    }

    /** @test */
    public function post_esp32_sensor_data_success_without_v1_prefix()
    {
        $device = Device::first();

        $response = $this->postJson('/api/sensor-data', [
            'device_id' => $device->id,
            'temperature' => 45.2,
            'humidity' => 65.0,
            'soil_moisture' => 42.0,
            'distance' => 18.5,
            'pressure' => 0.12,
        ]);

        $response->assertStatus(201)
            ->assertJson(['status' => 'success']);

        $this->assertDatabaseHas('sensor_logs', [
            'device_id' => $device->id,
            'temperature' => 45.2,
            'soil_moisture' => 42.0,
        ]);
    }

    /** @test */
    public function post_esp32_sensor_data_success_with_v1_prefix()
    {
        $device = Device::first();

        $response = $this->postJson('/api/v1/sensor-data', [
            'device_id' => $device->id,
            'temperature' => 45.2,
            'humidity' => 65.0,
            'soil_moisture' => 42.0,
            'distance' => 18.5,
            'pressure' => 0.12,
        ]);

        $response->assertStatus(201)
            ->assertJson(['status' => 'success']);
    }

    /** @test */
    public function resolve_action_without_v1_prefix()
    {
        $device = Device::first();

        $response = $this->postJson('/api/actions', [
            'device_id' => $device->id,
            'action_text' => 'Perbaikan suhu incinerator',
        ]);

        $response->assertStatus(200)
            ->assertJson(['status' => 'success']);
    }

    /** @test */
    public function resolve_action_with_v1_prefix()
    {
        $device = Device::first();

        $response = $this->postJson('/api/v1/actions', [
            'device_id' => $device->id,
            'action_text' => 'Perbaikan suhu incinerator',
        ]);

        $response->assertStatus(200)
            ->assertJson(['status' => 'success']);
    }

    /** @test */
    public function update_profile_without_v1_prefix()
    {
        $user = User::first();

        $response = $this->actingAs($user, 'sanctum')->postJson('/api/user/profile', [
            'name' => 'Rudi Hermawan Updated',
            'email' => 'rudi.updated@trashcycle.com',
            'phone' => '081234567890',
        ]);

        $response->assertStatus(200)
            ->assertJson(['status' => 'success']);
    }

    /** @test */
    public function update_profile_with_v1_prefix()
    {
        $user = User::first();

        $response = $this->actingAs($user, 'sanctum')->postJson('/api/v1/user/profile', [
            'name' => 'Rudi Hermawan Updated',
            'email' => 'rudi.updated@trashcycle.com',
            'phone' => '081234567890',
        ]);

        $response->assertStatus(200)
            ->assertJson(['status' => 'success']);
    }
}
