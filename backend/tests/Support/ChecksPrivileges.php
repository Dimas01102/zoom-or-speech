<?php

namespace Tests\Support;

use Illuminate\Support\Facades\DB;

/** Memeriksa hak akses PostgreSQL dengan has_table_privilege() tanpa menjalankan perintah berbahaya. */
trait ChecksPrivileges
{
    protected function hasPrivilege(string $role, string $table, string $privilege): bool
    {
        $row = DB::connection('pgsql_admin')->selectOne(
            'select has_table_privilege(?, ?, ?) as ok',
            [$role, $table, strtoupper($privilege)],
        );

        return (bool) $row->ok;
    }
}
