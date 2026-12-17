<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>TrashCycleControl - Demo QR Codes Perangkat</title>
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.0/dist/css/bootstrap.min.css" rel="stylesheet">
    <style>
        body { background-color: #0F1218; color: #F0F4F8; font-family: system-ui, -apple-system, sans-serif; }
        .card { background-color: #1A1F29; border: 1px solid #2C3444; border-radius: 12px; }
        .qr-badge { background-color: rgba(0, 229, 255, 0.15); color: #00E5FF; border: 1px solid rgba(0, 229, 255, 0.4); }
        .qr-img { border: 4px solid #00E5FF; border-radius: 12px; background: white; padding: 10px; }
    </style>
</head>
<body class="py-5">
    <div class="container">
        <div class="text-center mb-5">
            <h1 class="fw-bold text-info">♻️ TrashCycleControl</h1>
            <p class="text-secondary">Portal Demo QR Code Perangkat Daur Ulang untuk Pemindaian Kamera Mobile</p>
        </div>

        @php
            $qrFiles = [
                1 => 'device-1-incinerator.png',
                2 => 'device-2-composter.png',
                3 => 'device-3-pirolisis.png',
            ];
        @endphp
        <div class="row justify-content-center g-4">
            @foreach($devices as $device)
            @php $payload = 'TRASHCYCLE-DEVICE-' . $device->id; @endphp
            <div class="col-md-4">
                <div class="card h-100 text-center p-4">
                    <h4 class="fw-bold text-light mb-1">{{ $device->name }}</h4>
                    <span class="badge qr-badge mb-3 align-self-center px-3 py-2">Tipe: {{ $device->type }}</span>
                    <div class="my-3">
                        <img src="{{ asset('qr-codes/' . ($qrFiles[$device->id] ?? '')) }}"
                             alt="QR Code {{ $device->name }}"
                             class="qr-img img-fluid">
                    </div>
                    <p class="text-light mb-1">ID Perangkat: <strong>{{ $device->id }}</strong></p>
                    <p class="font-monospace text-info mb-0">Payload: {{ $payload }}</p>
                    <small class="text-secondary">Scan via tab "Scan QR" di aplikasi mobile</small>
                </div>
            </div>
            @endforeach
        </div>
    </div>
</body>
</html>
