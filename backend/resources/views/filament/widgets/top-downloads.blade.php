<x-filament-widgets::widget>
    <x-filament::section heading="Top 10 downloads">
        @if (empty($rows))
            <p style="font-size: .875rem; opacity: .6;">No downloads yet.</p>
        @else
            {{-- Inline styles: this custom view is not part of Filament's compiled CSS. --}}
            <table style="width: 100%; font-size: .875rem; border-collapse: collapse;">
                <tbody>
                @foreach ($rows as $i => $row)
                    <tr style="border-bottom: 1px solid rgba(120, 120, 120, .15);">
                        <td style="padding: .5rem .75rem .5rem 0; width: 2rem; opacity: .5;">{{ $i + 1 }}</td>
                        <td style="padding: .5rem .75rem .5rem 0;">{{ $row['title'] }}</td>
                        <td style="padding: .5rem .75rem .5rem 0; opacity: .6;">{{ $row['type'] }}</td>
                        <td style="padding: .5rem 0; text-align: end; font-weight: 600;">{{ number_format($row['downloads']) }}</td>
                    </tr>
                @endforeach
                </tbody>
            </table>
        @endif
    </x-filament::section>
</x-filament-widgets::widget>
