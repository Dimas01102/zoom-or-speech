<?php

namespace App\Filament\Resources\AdminResource\Pages;

use App\Filament\Resources\AdminResource;
use Filament\Resources\Pages\CreateRecord;

class CreateAdmin extends CreateRecord
{
    protected static string $resource = AdminResource::class;

    protected function getRedirectUrl(): string
    {
        return $this->getResource()::getUrl('index');
    }

    // Mengubah judul halaman pembuatan admin
    public function getTitle(): string
    {
        return __('Tambah Admin');
    }

    protected function getFormActions(): array
    {
        return [
            $this->getCreateFormAction()->label(__('Simpan')),
            $this->getCreateAnotherFormAction()->label(__('Simpan & Buat Lagi')),
            $this->getCancelFormAction()->label(__('Batal')),
        ];
    }
}