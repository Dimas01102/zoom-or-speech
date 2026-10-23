<?php

namespace App\Filament\Resources;

use App\Filament\Resources\ServiceCredentialResource\Pages;
use App\Models\ServiceCredential;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Form;
use Filament\Resources\Resource;
use Filament\Tables\Actions\EditAction;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Table;

class ServiceCredentialResource extends Resource
{
    protected static ?string $model = ServiceCredential::class;

    protected static ?string $navigationIcon = 'heroicon-o-key';
    protected static ?string $slug = 'api-key';

    public static function getNavigationLabel(): string
    {
        return __('Kredensial Layanan');
    }

    public static function getNavigationGroup(): ?string
    {
        return __('Sistem');
    }

    public static function getModelLabel(): string
    {
        return __('Kredensial Layanan');
    }

    public static function getPluralModelLabel(): string
    {
        return __('Kredensial Layanan');
    }

    public static function form(Form $form): Form
    {
        return $form->schema([
            TextInput::make('nama_layanan')
                ->label(__('Nama Layanan'))
                ->required()
                ->maxLength(255),
            Select::make('status')
                ->label(__('Status'))
                ->options([
                    'aktif' => __('Aktif'),
                    'nonaktif' => __('Nonaktif'),
                ])
                // Status diisi otomatis oleh ServiceCredentialChecker setiap kali
                // halaman API Key dibuka, jadi tidak bisa diedit manual.
                ->disabled()
                ->helperText(__('Diisi otomatis oleh sistem.')),
        ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('nama_layanan')
                    ->label(__('Nama Layanan'))
                    ->searchable(),
                TextColumn::make('status')
                    ->label(__('Status'))
                    ->badge()
                    ->formatStateUsing(fn (string $state): string => $state === 'aktif' ? __('Aktif') : __('Nonaktif'))
                    ->color(fn (string $state): string => $state === 'aktif' ? 'success' : 'danger'),
                TextColumn::make('tanggal_diperbarui')
                    ->label(__('Terakhir dicek'))
                    ->dateTime()
                    ->sortable(),
            ])
            ->actions([
                EditAction::make(),
            ]);
    }

    public static function getPages(): array
    {
        return [
            'index' => Pages\ListServiceCredentials::route('/'),
            'edit' => Pages\EditServiceCredential::route('/{record}/edit'),
        ];
    }

    // cuma metadata (nama_layanan, status).
    public static function canCreate(): bool
    {
        return false;
    }
}