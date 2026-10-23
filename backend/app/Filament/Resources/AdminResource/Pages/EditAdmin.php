<?php

namespace App\Filament\Resources\AdminResource\Pages;

use App\Filament\Resources\AdminResource;
use Filament\Actions\DeleteAction;
use Filament\Resources\Pages\EditRecord;

class EditAdmin extends EditRecord
{
    protected static string $resource = AdminResource::class;

    public function getTitle(): string
    {
        return __('Ubah Admin');
    }

    protected function getHeaderActions(): array
    {
        return [
            DeleteAction::make()
                ->after(function ($record) {
                    if ((string) auth('admin')->id() === (string) $record->getKey()) {
                        /** @var \Illuminate\Contracts\Auth\StatefulGuard $guard */
                        $guard = auth('admin');
                        $guard->logout();
                    }
                }),
        ];
    }

    protected function getRedirectUrl(): string
    {
        return $this->getResource()::getUrl('index');
    }

    /**
     * Mengubah label tombol aksi di bawah form edit (Simpan & Batal)
     */
    protected function getFormActions(): array
    {
        return [
            $this->getSaveFormAction()->label(__('Simpan Perubahan')),
            $this->getCancelFormAction()->label(__('Batal')),
        ];
    }
}