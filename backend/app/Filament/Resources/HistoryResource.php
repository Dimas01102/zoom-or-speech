<?php

namespace App\Filament\Resources;

use App\Filament\Resources\HistoryResource\Pages;
use App\Models\History;
use Filament\Infolists\Components\ImageEntry;
use Filament\Infolists\Components\Section;
use Filament\Infolists\Components\TextEntry;
use Filament\Infolists\Infolist;
use Filament\Resources\Resource;
use Filament\Tables\Actions\ViewAction;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;

class HistoryResource extends Resource
{
    protected static ?string $model = History::class;

    protected static ?string $navigationIcon = 'heroicon-o-clock';
    protected static ?string $slug = 'riwayat';

    public static function getNavigationLabel(): string
    {
        return __('Riwayat Pemindaian');
    }

    public static function getNavigationGroup(): ?string
    {
        return __('Pemantauan');
    }

    public static function getModelLabel(): string
    {
        return __('Riwayat');
    }

    public static function getPluralModelLabel(): string
    {
        return __('Riwayat Pemindaian');
    }
    public static function infolist(Infolist $infolist): Infolist
    {
        return $infolist->schema([
            Section::make(__('Informasi Pemindaian'))
                ->columns(2)
                ->schema([
                    TextEntry::make('id_history')->label('ID'),
                    TextEntry::make('type')
                        ->label(__('Tipe'))
                        ->badge()
                        ->formatStateUsing(fn(string $state): string => $state === 'zoom' ? 'Zoom' : __('Suara'))
                        ->color(fn(string $state): string => $state === 'zoom' ? 'info' : 'success'),
                    TextEntry::make('user.username')
                        ->label(__('Pengguna'))
                        ->placeholder('-'),
                    TextEntry::make('user.email')
                        ->label('Email')
                        ->placeholder('-'),
                    TextEntry::make('waktu_scan')
                        ->label(__('Waktu Scan'))
                        ->dateTime(),
                ]),
            Section::make(__('Hasil Pemindaian'))
                ->schema([
                    TextEntry::make('teks_hasil')
                        ->label(__('Teks Hasil OCR'))
                        ->placeholder(__('Tidak ada teks terdeteksi.'))
                        ->prose(),
                    ImageEntry::make('gambar')
                        ->label(__('Gambar Hasil Scan'))
                        ->state(fn(History $record): ?string => filled($record->gambar)
                            ? 'data:image/jpeg;base64,' . $record->gambar
                            : null)
                        ->visible(fn(History $record): bool => filled($record->gambar))
                        ->height(260),
                ]),
        ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->defaultSort('waktu_scan', 'desc')
            ->columns([
                TextColumn::make('id_history')
                    ->label('ID')
                    ->sortable(),
                TextColumn::make('user.username')
                    ->label(__('Pengguna'))
                    ->searchable()
                    ->sortable(),
                TextColumn::make('type')
                    ->label(__('Tipe'))
                    ->badge()
                    ->formatStateUsing(fn(string $state): string => $state === 'zoom' ? 'Zoom' : __('Suara'))
                    ->color(fn(string $state): string => $state === 'zoom' ? 'info' : 'success'),
                TextColumn::make('teks_hasil')
                    ->label(__('Teks Hasil'))
                    ->limit(50)
                    ->wrap()
                    ->searchable(),
                TextColumn::make('waktu_scan')
                    ->label(__('Waktu Scan'))
                    ->dateTime()
                    ->sortable(),
            ])
            ->filters([
                SelectFilter::make('type')
                    ->label(__('Tipe'))
                    ->options(['zoom' => 'Zoom', 'tts' => __('Suara')]),
                SelectFilter::make('id_user')
                    ->label(__('Pengguna'))
                    ->relationship('user', 'username')
                    ->searchable()
                    ->preload(),
            ])
            ->actions([
                ViewAction::make()->label(__('Lihat')),
            ])
            ->emptyStateIcon('heroicon-o-document-magnifying-glass')
            ->emptyStateHeading(__('Belum ada riwayat pemindaian'))
            ->emptyStateDescription(__('Riwayat akan muncul setelah pengguna melakukan pemindaian.'));
    }

    // Riwayat hanya untuk dipantau: Admin tidak boleh tambah/ubah/hapus.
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
            'index' => Pages\ListHistories::route('/'),
        ];
    }
}
