<?php

namespace App\Filament\Resources;

use App\Filament\Resources\UserSettingResource\Pages;
use App\Models\UserSetting;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Form;
use Filament\Resources\Resource;
use Filament\Tables\Actions\BulkActionGroup;
use Filament\Tables\Actions\DeleteAction;
use Filament\Tables\Actions\DeleteBulkAction;
use Filament\Tables\Actions\EditAction;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;

class UserSettingResource extends Resource
{
    protected static ?string $model = UserSetting::class;

    protected static ?string $navigationIcon = 'heroicon-o-adjustments-horizontal';
    protected static ?string $slug = 'pengaturan-user';

    public static function getNavigationLabel(): string
    {
        return __('Pengaturan Pengguna');
    }

    public static function getNavigationGroup(): ?string
    {
        return __('Pengguna');
    }

    public static function getModelLabel(): string
    {
        return __('Pengaturan Pengguna');
    }

    public static function getPluralModelLabel(): string
    {
        return __('Pengaturan Pengguna');
    }

    /**
     * Daftar pilihan bahasa (nilai di database => label tampilan).
     *
     * @return array<string, string>
     */
    protected static function bahasaOptions(): array
    {
        return [
            'id' => __('Indonesia'),
            'en' => __('Inggris'),
        ];
    }

    public static function form(Form $form): Form
    {
        return $form->schema([
            Select::make('bahasa')
                ->label(__('Bahasa'))
                ->options(static::bahasaOptions())
                ->required(),
            TextInput::make('kecepatan_suara')
                ->label(__('Kecepatan Suara'))
                ->numeric()
                ->minValue(0.25)
                ->maxValue(1.0)
                ->step(0.05)
                ->required(),
        ]);
    }

    public static function table(Table $table): Table
    {
        return $table
            ->columns([
                TextColumn::make('user.username')
                    ->label(__('Pengguna'))
                    ->searchable(),
                TextColumn::make('bahasa')
                    ->label(__('Bahasa'))
                    ->badge()
                    ->formatStateUsing(fn (string $state): string => static::bahasaOptions()[$state] ?? $state),
                TextColumn::make('kecepatan_suara')
                    ->label(__('Kecepatan Suara')),
            ])
            ->filters([
                SelectFilter::make('bahasa')
                    ->label(__('Bahasa'))
                    ->options(static::bahasaOptions()),
            ])
            ->actions([
                EditAction::make(),
                DeleteAction::make(),
            ])
            ->bulkActions([
                BulkActionGroup::make([
                    DeleteBulkAction::make(),
                ]),
            ]);
    }

    // Tidak ada create, hanya SELECT + UPDATE + DELETE sesuai matrix.
    public static function canCreate(): bool
    {
        return false;
    }

    public static function getPages(): array
    {
        return [
            'index' => Pages\ListUserSettings::route('/'),
            'edit' => Pages\EditUserSetting::route('/{record}/edit'),
        ];
    }
}