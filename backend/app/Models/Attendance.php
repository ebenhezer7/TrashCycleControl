<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Attendance extends Model
{
    use HasFactory;

    protected $fillable = [
        'user_id',
        'date',
        'clock_in_activity',
        'clock_out_activity',
        'has_issue',
        'issue_solution',
        'tomorrow_plan',
        'clock_in_at',
        'clock_out_at',
    ];

    protected $casts = [
        'date' => 'date:Y-m-d',
        'has_issue' => 'boolean',
        'clock_in_at' => 'datetime',
        'clock_out_at' => 'datetime',
    ];

    /**
     * Relasi Inverse ke User.
     */
    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
