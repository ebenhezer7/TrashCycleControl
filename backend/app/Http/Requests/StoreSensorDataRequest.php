<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class StoreSensorDataRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'device_id' => 'required|exists:devices,id',
            'temperature' => 'nullable|numeric',
            'humidity' => 'nullable|numeric',
            'soil_moisture' => 'nullable|numeric',
            'distance' => 'nullable|numeric',
            'pressure' => 'nullable|numeric',
        ];
    }

    public function messages(): array
    {
        return [
            'device_id.required' => 'ID Perangkat wajib diisi.',
            'device_id.exists' => 'Perangkat daur ulang tidak terdaftar.',
        ];
    }
}
