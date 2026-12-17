<?php

namespace App\Services;

use App\Models\User;
use Illuminate\Support\Facades\Hash;

class UserService
{
    /**
     * Mengambil daftar seluruh pengguna terdaftar.
     */
    public function getAllUsers()
    {
        return User::orderBy('id', 'desc')->get()->map(function ($u) {
            return [
                'id' => (string) $u->id,
                'name' => $u->name,
                'email' => $u->email,
                'role' => $u->role ?? 'teknisi',
                'created_at' => $u->created_at ? $u->created_at->format('Y-m-d H:i:s') : '',
            ];
        });
    }

    /**
     * Membuat pengguna baru.
     */
    public function createUser(array $data): User
    {
        return User::create([
            'name' => trim($data['name']),
            'email' => trim($data['email']),
            'role' => strtolower(trim($data['role'])),
            'password' => Hash::make($data['password']),
        ]);
    }
}
