<?php

namespace App\Filament\Resources\KontenResource\Pages;

use App\Filament\Resources\KontenResource;
use App\Support\AuditLogger;
use Filament\Resources\Pages\CreateRecord;

class CreateKonten extends CreateRecord
{
    protected static string $resource = KontenResource::class;

    public function getTitle(): string
    {
        return __('Tambah Konten');
    }

    protected function getRedirectUrl(): string
    {
        return $this->getResource()::getUrl('index');
    }

    protected function mutateFormDataBeforeCreate(array $data): array
    {
        $data['diperbarui_oleh'] = auth('admin')->user()?->username;

        return $data;
    }

    protected function afterCreate(): void
    {
        AuditLogger::log(null, 'konten_created');
    }

    /**
     * Mengubah label tombol aksi di bawah form tambah konten
     */
    protected function getFormActions(): array
    {
        return [
            $this->getCreateFormAction()->label(__('Simpan')),
            $this->getCreateAnotherFormAction()->label(__('Simpan & Buat Lagi')),
            $this->getCancelFormAction()->label(__('Batal')),
        ];
    }
}