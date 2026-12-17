<?php

use App\Models\Device;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| Web Routes
|--------------------------------------------------------------------------
*/

Route::get('/', function () {
    return view('welcome');
});

Route::get('/qr-codes', function () {
    $devices = Device::all();
    return view('qr_codes', compact('devices'));
});

Route::get('/devices/qr-codes', function () {
    $devices = Device::all();
    return view('qr_codes', compact('devices'));
});
