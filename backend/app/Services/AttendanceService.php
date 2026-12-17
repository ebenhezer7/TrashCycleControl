<?php

namespace App\Services;

use App\Models\Attendance;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Validation\ValidationException;

class AttendanceService
{
    /**
     * Memproses Absen Masuk (Clock-In) 1x per hari dengan form kegiatan wajib.
     */
    public function clockIn(User $user, string $activity): Attendance
    {
        if (empty(trim($activity))) {
            throw ValidationException::withMessages([
                'clock_in_activity' => 'Deskripsi kegiatan hari ini wajib diisi.',
            ]);
        }

        $today = Carbon::today()->format('Y-m-d');

        $existing = Attendance::where('user_id', $user->id)
            ->where('date', $today)
            ->first();

        if ($existing && $existing->clock_in_at !== null) {
            throw ValidationException::withMessages([
                'attendance' => 'Absen masuk hanya bisa dilakukan 1 kali per hari.',
            ]);
        }

        if (!$existing) {
            $existing = new Attendance([
                'user_id' => $user->id,
                'date' => $today,
            ]);
        }

        $existing->clock_in_activity = trim($activity);
        $existing->clock_in_at = Carbon::now();
        $existing->save();

        return $existing;
    }

    /**
     * Memproses Absen Pulang (Clock-Out) minimal 8 jam setelah Absen Masuk dengan laporan kegiatan.
     */
    public function clockOut(User $user, array $data): Attendance
    {
        $clockOutActivity = trim($data['clock_out_activity'] ?? '');
        $hasIssue = (bool) ($data['has_issue'] ?? false);
        $issueSolution = trim($data['issue_solution'] ?? '');
        $tomorrowPlan = trim($data['tomorrow_plan'] ?? '');

        if (empty($clockOutActivity)) {
            throw ValidationException::withMessages([
                'clock_out_activity' => 'Laporan kegiatan hari ini wajib diisi.',
            ]);
        }

        if (empty($tomorrowPlan)) {
            throw ValidationException::withMessages([
                'tomorrow_plan' => 'Rencana kegiatan esok hari wajib diisi.',
            ]);
        }

        if ($hasIssue && empty($issueSolution)) {
            throw ValidationException::withMessages([
                'issue_solution' => 'Solusi penyelesaian kendala wajib diisi jika ada kendala.',
            ]);
        }

        $today = Carbon::today()->format('Y-m-d');

        $attendance = Attendance::where('user_id', $user->id)
            ->where('date', $today)
            ->first();

        if (!$attendance || $attendance->clock_in_at === null) {
            throw ValidationException::withMessages([
                'attendance' => 'Absen pulang hanya dapat dilakukan setelah Anda melakukan absen masuk.',
            ]);
        }

        if ($attendance->clock_out_at !== null) {
            throw ValidationException::withMessages([
                'attendance' => 'Anda sudah melakukan absen pulang hari ini.',
            ]);
        }

        $clockInTime = Carbon::parse($attendance->clock_in_at);
        $now = Carbon::now();
        $elapsedSeconds = $clockInTime->diffInSeconds($now, false);
        $requiredSeconds = 8 * 3600;

        if ($elapsedSeconds < $requiredSeconds) {
            $remainingSeconds = $requiredSeconds - $elapsedSeconds;
            $remainingHours = floor($remainingSeconds / 3600);
            $remainingMinutes = ceil(($remainingSeconds % 3600) / 60);

            $timeText = $remainingHours > 0
                ? "{$remainingHours} jam {$remainingMinutes} menit"
                : "{$remainingMinutes} menit";

            throw ValidationException::withMessages([
                'attendance' => "Absen pulang hanya bisa dilakukan minimal 8 jam setelah absen masuk. Sisa waktu penugasan: {$timeText} lagi.",
            ]);
        }

        $attendance->clock_out_activity = $clockOutActivity;
        $attendance->has_issue = $hasIssue;
        $attendance->issue_solution = $hasIssue ? $issueSolution : null;
        $attendance->tomorrow_plan = $tomorrowPlan;
        $attendance->clock_out_at = $now;
        $attendance->save();

        return $attendance;
    }

    /**
     * Mengambil riwayat absensi berdasarkan pembatasan role RBAC.
     */
    public function getAttendances(User $user)
    {
        $role = strtolower($user->role ?? 'teknisi');

        $query = Attendance::with('user')->orderBy('date', 'desc')->orderBy('created_at', 'desc');

        if ($role === 'teknisi') {
            $query->where('user_id', $user->id);
        } elseif ($role === 'supervisor') {
            $query->where(function ($q) use ($user) {
                $q->where('user_id', $user->id)
                  ->orWhereHas('user', function ($uq) {
                      $uq->where('role', 'teknisi');
                  });
            });
        }

        return $query->get()->map(function ($att) {
            return [
                'id' => $att->id,
                'user_id' => (string) $att->user_id,
                'user_name' => $att->user ? $att->user->name : 'Petugas SCADA',
                'user_role' => $att->user ? $att->user->role : 'teknisi',
                'date' => Carbon::parse($att->date)->format('Y-m-d'),
                'clock_in_activity' => $att->clock_in_activity ?? '',
                'clock_out_activity' => $att->clock_out_activity ?? '',
                'has_issue' => (bool) $att->has_issue,
                'issue_solution' => $att->issue_solution ?? '',
                'tomorrow_plan' => $att->tomorrow_plan ?? '',
                'clock_in_at' => $att->clock_in_at ? Carbon::parse($att->clock_in_at)->format('Y-m-d H:i:s') : null,
                'clock_out_at' => $att->clock_out_at ? Carbon::parse($att->clock_out_at)->format('Y-m-d H:i:s') : null,
            ];
        });
    }
}
