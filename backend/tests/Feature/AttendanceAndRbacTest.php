<?php

namespace Tests\Feature;

use App\Models\Attendance;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class AttendanceAndRbacTest extends TestCase
{
    use RefreshDatabase;

    protected User $admin;
    protected User $supervisor;
    protected User $teknisi;

    protected function setUp(): void
    {
        parent::setUp();

        $this->admin = User::create([
            'name' => 'Rudi Hermawan',
            'email' => 'admin@trashcycle.com',
            'role' => 'admin',
            'password' => Hash::make('password123'),
        ]);

        $this->supervisor = User::create([
            'name' => 'Siti Aminah',
            'email' => 'supervisor@trashcycle.com',
            'role' => 'supervisor',
            'password' => Hash::make('password123'),
        ]);

        $this->teknisi = User::create([
            'name' => 'Budi Santoso',
            'email' => 'teknisi@trashcycle.com',
            'role' => 'teknisi',
            'password' => Hash::make('password123'),
        ]);
    }

    /** @test */
    public function clock_in_success_1x_per_day()
    {
        $response = $this->actingAs($this->teknisi, 'sanctum')
            ->postJson('/api/attendances/clock-in');

        $response->assertStatus(200)
            ->assertJson(['status' => 'success']);

        $this->assertDatabaseHas('attendances', [
            'user_id' => $this->teknisi->id,
            'date' => Carbon::today()->format('Y-m-d'),
        ]);
    }

    /** @test */
    public function duplicate_clock_in_fails_with_422()
    {
        $this->actingAs($this->teknisi, 'sanctum')->postJson('/api/attendances/clock-in');

        $response = $this->actingAs($this->teknisi, 'sanctum')->postJson('/api/attendances/clock-in');

        $response->assertStatus(422)
            ->assertJsonValidationErrors(['attendance']);
    }

    /** @test */
    public function clock_out_without_clock_in_fails_with_422()
    {
        $response = $this->actingAs($this->teknisi, 'sanctum')
            ->postJson('/api/attendances/clock-out');

        $response->assertStatus(422)
            ->assertJsonValidationErrors(['attendance']);
    }

    /** @test */
    public function clock_out_under_8_hours_fails_with_422()
    {
        Attendance::create([
            'user_id' => $this->teknisi->id,
            'date' => Carbon::today()->format('Y-m-d'),
            'clock_in_at' => Carbon::now()->subHours(2),
        ]);

        $response = $this->actingAs($this->teknisi, 'sanctum')
            ->postJson('/api/attendances/clock-out');

        $response->assertStatus(422)
            ->assertJsonValidationErrors(['attendance']);
    }

    /** @test */
    public function clock_out_after_8_hours_success()
    {
        Attendance::create([
            'user_id' => $this->teknisi->id,
            'date' => Carbon::today()->format('Y-m-d'),
            'clock_in_at' => Carbon::now()->subHours(8)->subMinutes(30),
        ]);

        $response = $this->actingAs($this->teknisi, 'sanctum')
            ->postJson('/api/attendances/clock-out');

        $response->assertStatus(200)
            ->assertJson(['status' => 'success']);
    }

    /** @test */
    public function rbac_attendance_filtering_for_teknisi_and_supervisor_and_admin()
    {
        $today = Carbon::today()->format('Y-m-d');

        Attendance::create([
            'user_id' => $this->teknisi->id,
            'date' => $today,
            'clock_in_at' => Carbon::now()->subHours(9),
        ]);

        Attendance::create([
            'user_id' => $this->supervisor->id,
            'date' => $today,
            'clock_in_at' => Carbon::now()->subHours(9),
        ]);

        // 1. Teknisi only sees own data (1)
        $resTeknisi = $this->actingAs($this->teknisi, 'sanctum')->getJson('/api/attendances');
        $resTeknisi->assertStatus(200);
        $this->assertCount(1, $resTeknisi->json('data'));

        // 2. Supervisor sees supervisor + teknisi data (2)
        $resSupervisor = $this->actingAs($this->supervisor, 'sanctum')->getJson('/api/attendances');
        $resSupervisor->assertStatus(200);
        $this->assertCount(2, $resSupervisor->json('data'));

        // 3. Admin sees all data (2)
        $resAdmin = $this->actingAs($this->admin, 'sanctum')->getJson('/api/attendances');
        $resAdmin->assertStatus(200);
        $this->assertCount(2, $resAdmin->json('data'));
    }
}
