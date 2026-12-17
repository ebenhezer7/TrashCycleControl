<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\AttendanceService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AttendanceController extends Controller
{
    protected AttendanceService $attendanceService;

    public function __construct(AttendanceService $attendanceService)
    {
        $this->attendanceService = $attendanceService;
    }

    /**
     * Menerima request Absen Masuk (Clock-In) dengan deskripsi kegiatan.
     */
    public function clockIn(Request $request): JsonResponse
    {
        $user = $request->user();

        if (!$user) {
            return response()->json([
                'status' => 'error',
                'message' => 'Unauthenticated',
            ], 401);
        }

        $validated = $request->validate([
            'clock_in_activity' => 'required|string',
        ], [
            'clock_in_activity.required' => 'Deskripsi kegiatan hari ini wajib diisi.',
        ]);

        $attendance = $this->attendanceService->clockIn($user, $validated['clock_in_activity']);

        return response()->json([
            'status' => 'success',
            'message' => 'Absen masuk berhasil dicatat.',
            'data' => $attendance,
        ], 200);
    }

    /**
     * Menerima request Absen Pulang (Clock-Out) dengan laporan kegiatan.
     */
    public function clockOut(Request $request): JsonResponse
    {
        $user = $request->user();

        if (!$user) {
            return response()->json([
                'status' => 'error',
                'message' => 'Unauthenticated',
            ], 401);
        }

        $validated = $request->validate([
            'clock_out_activity' => 'required|string',
            'has_issue' => 'required|boolean',
            'issue_solution' => 'nullable|string',
            'tomorrow_plan' => 'required|string',
        ], [
            'clock_out_activity.required' => 'Laporan kegiatan hari ini wajib diisi.',
            'has_issue.required' => 'Status kendala wajib dipilih.',
            'tomorrow_plan.required' => 'Rencana kegiatan esok hari wajib diisi.',
        ]);

        $attendance = $this->attendanceService->clockOut($user, $validated);

        return response()->json([
            'status' => 'success',
            'message' => 'Absen pulang berhasil dicatat. Selamat beristirahat!',
            'data' => $attendance,
        ], 200);
    }

    /**
     * Mengambil daftar/riwayat absensi sesuai role RBAC.
     */
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();

        if (!$user) {
            return response()->json([
                'status' => 'error',
                'message' => 'Unauthenticated',
            ], 401);
        }

        $attendances = $this->attendanceService->getAttendances($user);

        return response()->json([
            'status' => 'success',
            'message' => 'Daftar absensi berhasil diambil.',
            'data' => $attendances,
        ], 200);
    }
}
