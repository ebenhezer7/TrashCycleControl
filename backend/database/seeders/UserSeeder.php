<?php

namespace Database\Seeders;

use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class UserSeeder extends Seeder
{
    /**
     * Run the database seeds.
     */
    public function run(): void
    {
        // 1. Admin / Superadmin
        User::updateOrCreate(
            ['email' => 'rudi.hermawan@trashcycle.com'],
            [
                'name' => 'Rudi Hermawan',
                'role' => 'admin',
                'password' => Hash::make('password123'),
            ]
        );

        // 2. Supervisor SCADA
        User::updateOrCreate(
            ['email' => 'siti.aminah@trashcycle.com'],
            [
                'name' => 'Siti Aminah',
                'role' => 'supervisor',
                'password' => Hash::make('password123'),
            ]
        );

        // 3. Teknisi Lapangan
        User::updateOrCreate(
            ['email' => 'budi.santoso@trashcycle.com'],
            [
                'name' => 'Budi Santoso',
                'role' => 'teknisi',
                'password' => Hash::make('password123'),
            ]
        );
    }
}
