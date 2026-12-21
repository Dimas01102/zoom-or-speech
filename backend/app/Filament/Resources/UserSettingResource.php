<?php

namespace App\Filament\Resources;

use App\Filament\Resources\UserSettingResource\Pages;
use App\Models\UserSetting;
use Filament\Forms\Components\Select;
use Filament\Forms\Form;
use Filament\Resources\Resource;
use Filament\Tables\Actions\BulkActionGroup;
use Filament\Tables\Actions\DeleteAction;
use Filament\Tables\Actions\DeleteBulkAction;
use Filament\Tables\Actions\EditAction;
use Filament\Tables\Columns\TextColumn;
use Filament\Tables\Filters\SelectFilter;
use Filament\Tables\Table;
use Illuminate\Database\Eloquent\Builder;

class UserSettingResource extends Resource
{
    protected static ?string $model = UserSetting::class;

    protected static ?string $navigationIcon = 'heroicon-o-adjustments-horizontal';
    protected static ?string $slug = 'pengaturan-user';

    public static function getEloquentQuery(): Builder
    {
        return UserSetting::on('pgsql_admin');
    }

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

    /**
     * Pilihan kecepatan suara, sama dengan di aplikasi mobile.
     * Nilai di database = kelipatan "x" / 2 (0.5 = kecepatan normal = 1x).
     *
     * @return array<string, string>
     */
    protected static function kecepatanOptions(): array
    {
        return [
            '0.125' => '0.25x',
            '0.25' => '0.5x',
            '0.5' => '1x',
            '0.625' => '1.25x',
            '0.75' => '1.5x',
            '1' => '2x',
        ];
    }

    /** Cocokkan nilai tersimpan (mis. 0.55) ke pilihan terdekat. */
    protected static function nearestKecepatanKey(mixed $value): string
    {
        $value = (float) $value;
        $best = null;
        foreach (array_keys(static::kecepatanOptions()) as $key) {
            if ($best === null || abs((float) $key - $value) < abs((float) $best - $value)) {
                $best = $key;
            }
        }

        return (string) $best;
    }

    public static function form(Form $form): Form
    {
        return $form->schema([
            Select::make('bahasa')
                ->label(__('Bahasa'))
                ->options(static::bahasaOptions())
                ->required(),
            Select::make('kecepatan_suara')
                ->label(__('Kecepatan Suara'))
                ->options(static::kecepatanOptions())
                ->afterStateHydrated(function (Select $component, $state): void {
                    if ($state !== null) {
                        $component->state(static::nearestKecepatanKey($state));
                    }
                })
                ->dehydrateStateUsing(fn ($state): float => (float) $state)
                ->native(false)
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
                    ->label(__('Kecepatan Suara'))
                    ->formatStateUsing(fn ($state): string => static::kecepatanOptions()[static::nearestKecepatanKey($state)]),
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