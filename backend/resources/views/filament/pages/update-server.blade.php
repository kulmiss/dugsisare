@php
    [$color, $label] = match ($s['state']) {
        'queued' => ['warning', 'Waiting to start'],
        'running' => ['warning', 'Updating'],
        'ok' => ['success', 'Done'],
        'failed' => ['danger', 'Failed'],
        default => ['gray', 'Not used yet'],
    };
    // The step that is running, or the one that failed (going back to the old version is the step after it).
    $openStep = $s['state'] === 'ok' ? -1 : count($s['steps']) - 1;
    if ($s['state'] === 'failed' && end($s['steps']) === 'Putting the old version back') {
        $openStep--;
    }
@endphp
<x-filament-panels::page>
    {{-- Inline styles: this custom view is not part of Filament's compiled CSS. --}}
    <x-filament::section heading="This server">
        <p style="font-size: .875rem;">
            Version <strong>{{ $version ?? 'unknown' }}</strong>
        </p>
    </x-filament::section>

    {{-- While updating, the page asks for itself every few seconds. The site is paused for a moment on the way,
         so an error here is normal and must not show Livewire's error window. When finished it reloads,
         because the admin's own files may be new. --}}
    <div
        wire:key="update-{{ $busy ? 'busy' : 'idle' }}"
        @if ($busy)
            x-data="{
                paused: false,
                timer: null,
                init() { this.timer = setTimeout(() => this.check(), 3000) },
                destroy() { clearTimeout(this.timer) },
                async check() {
                    try {
                        const res = await fetch(window.location.href, { cache: 'no-store' })
                        if (! res.ok) throw new Error()
                        const next = new DOMParser().parseFromString(await res.text(), 'text/html').getElementById('update-status')
                        if (! next || next.dataset.busy !== '1') return window.location.reload()
                        this.$refs.status.innerHTML = next.innerHTML
                        this.paused = false
                    } catch (e) {
                        this.paused = true
                    }
                    this.timer = setTimeout(() => this.check(), 3000)
                },
            }"
        @endif
    >
        <x-filament::section heading="Last update">
            <div id="update-status" x-ref="status" data-busy="{{ $busy ? 1 : 0 }}" style="font-size: .875rem; display: grid; gap: .75rem;">
                <div style="display: flex; flex-wrap: wrap; align-items: center; gap: .75rem;">
                    <x-filament::badge :color="$color">{{ $label }}</x-filament::badge>
                    @if ($s['at'])
                        <span style="opacity: .6;">{{ $s['at']->timezone(config('dugsi.timezone'))->format('j M Y, H:i') }}</span>
                    @endif
                    @if ($s['from'] && $s['to'] && $s['from'] !== $s['to'])
                        <span style="opacity: .6;">{{ $s['from'] }} → {{ $s['to'] }}</span>
                    @endif
                </div>

                <p>{{ $s['message'] ?: 'Press "Update now" to get the newest version.' }}</p>

                @if ($cronLate)
                    <p style="color: var(--danger-600);">
                        The server has not started it yet. Check that the cron job in cPanel runs every minute.
                    </p>
                @endif

                @if ($s['steps'])
                    <ul style="display: grid; gap: .25rem;">
                        @foreach ($s['steps'] as $step)
                            <li>{{ $loop->index === $openStep ? ($s['state'] === 'failed' ? '✕' : '…') : '✓' }} {{ $step }}</li>
                        @endforeach
                    </ul>
                @endif

                @if ($s['changes'])
                    <div>
                        <p style="font-weight: 600; margin-bottom: .25rem;">{{ $s['state'] === 'failed' ? 'Not installed yet' : "What's new" }}</p>
                        <ul style="list-style: disc; padding-inline-start: 1.25rem; display: grid; gap: .25rem;">
                            @foreach ($s['changes'] as $change)
                                <li>{{ $change }}</li>
                            @endforeach
                        </ul>
                    </div>
                @endif

                @if ($s['output'])
                    <details>
                        <summary style="cursor: pointer;">Details</summary>
                        <pre style="margin-top: .5rem; white-space: pre-wrap; overflow-wrap: anywhere; font-size: .75rem; opacity: .8;">{{ $s['output'] }}</pre>
                    </details>
                @endif
            </div>
            @if ($busy)
                <p x-show="paused" x-cloak style="margin-top: .75rem; font-size: .875rem; opacity: .6;">
                    The site is paused while the new version goes live. This page comes back by itself.
                </p>
            @endif
        </x-filament::section>
    </div>
</x-filament-panels::page>
