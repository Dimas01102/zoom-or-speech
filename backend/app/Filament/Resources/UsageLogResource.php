<?php

namespace App\Filament\Resources;

use App\Filament\Resources\UsageLogResource\Pages;
use App\Models\UsageLog;
use Filament\Resources\Resource;
use Filament\Tables\Actions\BulkActionGroup;
use Filament\Tables\Actions\DeleteAction;
use Filament\Tables\Actions\DeleteBulkAction;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;

class UsageLogResource extends Resource
{
    protected static ?string $model = UsageLog::class;

    protected static ?string $navigationIcon = 'heroicon-o-exclamation-triangle';
    protected static ?string $slug = 'log-aktivitas';

    public static function getEloquentQuery(): Builder
    {
        return UsageLog::on('pgsql_admin');
    }

    public static function getNavigationLabel(): string
    {
        return __('Log Aktivitas');
    }

    public static function getNavigationGroup(): ?string
    {
        return __('Pemantauan');
    }

    public static function getModelLabel(): string
    {
        return __('Log Aktivitas');
    }

    public static function getPluralModelLabel(): string
    {
        return __('Log Aktivitas');
    }

    /**
     * Daftar jenis aktivitas (nilai di database => label tampilan).
     * Dipakai bersama oleh kolom tabel dan filter supaya tidak ditulis dua kali.
     *
     * @return array<string, string>
     */
    protected static function jenisAktivitasOptions(): array
    {
        return [
            'login_success' => __('Login Berhasil'),
            'login_failed' => __('Login Gagal'),
            'logout' => __('Logout'),
            'error' => __('Error'),
            'access_denied' => __('Akses Ditolak'),
            'history_created' => __('Scan Baru'),
            'history_deleted' => __('Hapus Riwayat'),
            'setting_updated' => __('Ubah Setting'),
            'user_updated' => __('Ubah User'),
            'user_deleted' => __('Hapus User'),
            'konten_created' => __('Tambah Konten'),
            'konten_updated' => __('Ubah Konten'),
            'konten_deleted' => __('Hapus Konten'),
            'credential_updated' => __('Ubah API Key'),
        ];
    }

    public static function table(Table $table): Table
    {
        return $table
            ->defaultSort('waktu', 'desc')
            ->columns([
                TextColumn::make('id_user')
                    ->label(__('ID User')),
                TextColumn::make('jenis_aktivitas')
                    ->label(__('Jenis Aktivitas'))
                    ->badge()
                    ->formatStateUsing(fn (string $state): string => static::jenisAktivitasOptions()[$state] ?? $state)
                    ->color(fn (string $state): string => $state === 'error' ? 'danger' : 'gray'),
                TextColumn::make('waktu')
                    ->label(__('Waktu'))
                    ->dateTime()
                    ->sortable(),
            ])
            ->filters([
                SelectFilter::make('jenis_aktivitas')
                    ->label(__('Jenis Aktivitas'))
                    ->options(static::jenisAktivitasOptions()),
            ])
            ->actions([
                DeleteAction::make(),
            ])
            ->bulkActions([
                BulkActionGroup::make([
                    DeleteBulkAction::make(),
                ]),
            ]);
    }

    // Tidak ada create/edit, hanya SELECT + DELETE sesuai matrix.
    public static function canCreate(): bool
    {
        return false;
    }

    public static function canEdit($record): bool
    {
        return false;
    }

    public static function getPages(): array
    {
        return [
            'index' => Pages\ListUsageLogs::route('/'),
        ];
    }
}