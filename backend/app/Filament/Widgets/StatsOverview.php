<?php

namespace App\Filament\Widgets;

use App\Models\History;
use App\Models\Konten;
use App\Models\UsageLog;
use App\Models\User;
use Filament\Widgets\StatsOverviewWidget as BaseWidget;
use Filament\Widgets\StatsOverviewWidget\Stat;

class StatsOverview extends BaseWidget
{
    protected static ?int $sort = 1;

    protected function getStats(): array
    {
        return [
            Stat::make(__('Total Pengguna'), User::count())
                ->description(__('Pengguna terdaftar'))
                ->descriptionIcon('heroicon-m-users')
                ->color('primary')
                ->icon('heroicon-o-users'),
            Stat::make(__('Total Pemindaian'), History::count())
                ->description(__('Seluruh riwayat pemindaian'))
                ->descriptionIcon('heroicon-m-clipboard-document-check')
                ->color('info')
                ->icon('heroicon-o-document-magnifying-glass'),
            Stat::make(__('Pemindaian Zoom'), History::where('type', 'zoom')->count())
                ->description(__('Mode OCR (Zoom)'))
                ->color('warning')
                ->icon('heroicon-o-magnifying-glass-plus'),
            Stat::make(__('Pemindaian Suara'), History::where('type', 'tts')->count())
                ->description(__('Mode TTS (Suara)'))
                ->color('success')
                ->icon('heroicon-o-speaker-wave'),
            Stat::make(__('Total Konten'), Konten::count())
                ->description(__('Materi tutorial'))
                ->color('primary')
                ->icon('heroicon-o-book-open'),
            Stat::make(__('Log Aktivitas'), UsageLog::count())
                ->description(__('Aktivitas tercatat'))
                ->color('gray')
                ->icon('heroicon-o-clipboard-document-list'),
        ];
    }
}