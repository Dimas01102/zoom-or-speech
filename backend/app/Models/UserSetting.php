<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class UserSetting extends Model
{
    protected $table = 'user_setting';
    protected $primaryKey = 'id_setting';
    public $incrementing = false;
    public $timestamps = false;

    protected $fillable = ['id_setting', 'kecepatan_suara', 'bahasa'];

    // PostgreSQL mengembalikan kolom float sebagai string lewat PDO.
    // Cast ini memastikan JSON API berisi angka, bukan string.
    protected $casts = [
        'kecepatan_suara' => 'float',
    ];

    protected $connection = 'pgsql_lansia';
    
    public function user()
    {
        return $this->belongsTo(User::class, 'id_setting', 'id_user');
    }
}