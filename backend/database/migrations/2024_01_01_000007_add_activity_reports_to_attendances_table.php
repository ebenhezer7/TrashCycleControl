<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::table('attendances', function (Blueprint $table) {
            $table->text('clock_in_activity')->nullable()->after('date');
            $table->text('clock_out_activity')->nullable()->after('clock_in_activity');
            $table->boolean('has_issue')->default(false)->after('clock_out_activity');
            $table->text('issue_solution')->nullable()->after('has_issue');
            $table->text('tomorrow_plan')->nullable()->after('issue_solution');
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('attendances', function (Blueprint $table) {
            $table->dropColumn([
                'clock_in_activity',
                'clock_out_activity',
                'has_issue',
                'issue_solution',
                'tomorrow_plan',
            ]);
        });
    }
};
