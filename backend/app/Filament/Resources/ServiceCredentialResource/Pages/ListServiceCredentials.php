<?php

namespace App\Filament\Resources\ServiceCredentialResource\Pages;

use App\Filament\Resources\ServiceCredentialResource;
use App\Support\ServiceCredentialChecker;
use Filament\Resources\Pages\ListRecords;
use Throwable;

class ListServiceCredentials extends ListRecords
{
    protected static string $resource = ServiceCredentialResource::class;

    /**
     * Supaya pengecekan hanya jalan sekali per kunjungan halaman,
     * bukan tiap kali tabel di-refresh (sort/pagination/cari).
     */
    public bool $sudahDicek = false;

    public function mount(): void
    {
        parent::mount();

        if ($this->sudahDicek) {
            return;
        }

        try {
            ServiceCredentialChecker::checkAll();
        } catch (Throwable $e) {
            // Jangan sampai halaman admin gagal render gara-gara cek status.
            report($e);
        }

        $this->sudahDicek = true;
    }

    protected function getHeaderActions(): array
    {
        return [];
    }
}
