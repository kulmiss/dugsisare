<x-filament-widgets::widget>
    <x-filament::section heading="Top 10 downloads">
        @if (empty($rows))
            <p class="text-sm text-gray-500">No downloads yet.</p>
        @else
            <table class="w-full text-sm">
                <tbody>
                @foreach ($rows as $i => $row)
                    <tr class="border-b border-gray-100 last:border-0 dark:border-white/5">
                        <td class="py-2 pe-3 text-gray-400">{{ $i + 1 }}</td>
                        <td class="py-2">{{ $row['title'] }}</td>
                        <td class="py-2 text-gray-500">{{ $row['type'] }}</td>
                        <td class="py-2 text-end font-medium">{{ number_format($row['downloads']) }}</td>
                    </tr>
                @endforeach
                </tbody>
            </table>
        @endif
    </x-filament::section>
</x-filament-widgets::widget>
