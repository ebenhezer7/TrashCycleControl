<?php

use App\Http\Controllers\Api\AttendanceController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\DeviceController;
use App\Http\Controllers\Api\ProfileController;
use App\Http\Controllers\Api\UserController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| API Routes (Dual-Compatibility: /api/... & /api/v1/...)
|--------------------------------------------------------------------------
*/

$registerRoutes = function () {
    // Auth Routes
    Route::post('/auth/login', [AuthController::class, 'login']);

    // Device Telemetry & Action Log Routes
    Route::get('/devices', [DeviceController::class, 'index']);
    Route::post('/actions', [DeviceController::class, 'resolveAction']);

    // ESP32-S3 IoT Sensor Data Ingestion Endpoints
    Route::post('/sensor-data', [DeviceController::class, 'storeSensorData']);
    Route::post('/devices/telemetry', [DeviceController::class, 'storeSensorData']);

    // Protected Routes (Sanctum)
    Route::middleware('auth:sanctum')->group(function () {
        Route::post('/auth/logout', [AuthController::class, 'logout']);
        Route::post('/user/profile', [ProfileController::class, 'update']);

        // Attendance System Endpoints
        Route::post('/attendances/clock-in', [AttendanceController::class, 'clockIn']);
        Route::post('/attendances/clock-out', [AttendanceController::class, 'clockOut']);
        Route::get('/attendances', [AttendanceController::class, 'index']);

        // Admin User Management Endpoints
        Route::middleware('role:admin,superadmin')->group(function () {
            Route::get('/users', [UserController::class, 'index']);
            Route::post('/users', [UserController::class, 'store']);
        });
    });
};

// Route tanpa prefix v1
$registerRoutes();

// Route dengan prefix v1
Route::prefix('v1')->group($registerRoutes);

Route::middleware('auth:sanctum')->get('/user', function (Request $request) {
    return response()->json([
        'status' => 'success',
        'data' => $request->user(),
    ]);
});
