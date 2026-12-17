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
            ->postJson('/api/attendances/clock-in', ['clock_in_activity' => 'Memeriksa dashboard sensor.']);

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
        $this->actingAs($this->teknisi, 'sanctum')->postJson('/api/attendances/clock-in', ['clock_in_activity' => 'Memeriksa perangkat.']);

        $response = $this->actingAs($this->teknisi, 'sanctum')->postJson('/api/attendances/clock-in', ['clock_in_activity' => 'Memeriksa perangkat lagi.']);

        $response->assertStatus(422)
            ->assertJsonValidationErrors(['attendance']);
    }

    /** @test */
    public function clock_out_without_clock_in_fails_with_422()
    {
        $response = $this->actingAs($this->teknisi, 'sanctum')
            ->postJson('/api/attendances/clock-out', ['clock_out_activity' => 'Menyelesaikan pekerjaan.', 'has_issue' => false, 'tomorrow_plan' => 'Melanjutkan monitoring.']);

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
            ->postJson('/api/attendances/clock-out', ['clock_out_activity' => 'Menyelesaikan pekerjaan.', 'has_issue' => false, 'tomorrow_plan' => 'Melanjutkan monitoring.']);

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
            ->postJson('/api/attendances/clock-out', ['clock_out_activity' => 'Menyelesaikan pekerjaan.', 'has_issue' => false, 'tomorrow_plan' => 'Melanjutkan monitoring.']);

        $response->assertStatus(200)
            ->assertJson(['status' => 'success']);
    }

    /** @test */
    public function attendance_reports_require_all_fields_and_conditional_solution()
    {
        $response = $this->actingAs($this->teknisi, 'sanctum')->postJson('/api/attendances/clock-in', []);
        $response->assertStatus(422)->assertJsonValidationErrors(['clock_in_activity']);

        Attendance::create(['user_id' => $this->teknisi->id, 'date' => Carbon::today(), 'clock_in_at' => Carbon::now()->subHours(9)]);
        $response = $this->actingAs($this->teknisi, 'sanctum')->postJson('/api/attendances/clock-out', [
            'clock_out_activity' => 'Selesai inspeksi.', 'has_issue' => true, 'tomorrow_plan' => 'Lanjut inspeksi.',
        ]);
        $response->assertStatus(422)->assertJsonValidationErrors(['issue_solution']);
    }

    /** @test */
    public function bearer_token_can_access_attendance_endpoint()
    {
        $token = $this->teknisi->createToken('test')->plainTextToken;
        $this->withHeader('Authorization', "Bearer {$token}")
            ->getJson('/api/attendances')->assertOk();
    }

    /** @test */
    public function only_admin_and_superadmin_can_manage_users()
    {
        foreach ([$this->teknisi, $this->supervisor] as $user) {
            $this->actingAs($user, 'sanctum')->postJson('/api/users', [
                'name' => 'Ditolak', 'email' => uniqid().'@example.com', 'password' => 'password123', 'role' => 'teknisi',
            ])->assertForbidden();
        }

        $this->actingAs($this->admin, 'sanctum')->postJson('/api/users', [
            'name' => 'User Baru', 'email' => 'baru@example.com', 'password' => 'password123', 'role' => 'teknisi',
        ])->assertCreated();
        $this->assertDatabaseHas('users', ['email' => 'baru@example.com', 'role' => 'teknisi']);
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
