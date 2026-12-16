{{-- One-click light/dark switch next to the user menu. Uses Filament's own theme store, so the choice is remembered. --}}
<button
    type="button"
    x-data
    x-on:click="$dispatch('theme-changed', $store.theme === 'dark' ? 'light' : 'dark')"
    x-bind:title="$store.theme === 'dark' ? 'Light theme' : 'Dark theme'"
    x-bind:aria-label="$store.theme === 'dark' ? 'Switch to light theme' : 'Switch to dark theme'"
    class="dugsi-theme-toggle"
>
    <span x-show="$store.theme === 'dark'" x-cloak>
        {{ \Filament\Support\generate_icon_html(\Filament\Support\Icons\Heroicon::OutlinedSun) }}
    </span>
    <span x-show="$store.theme !== 'dark'">
        {{ \Filament\Support\generate_icon_html(\Filament\Support\Icons\Heroicon::OutlinedMoon) }}
    </span>
</button>
