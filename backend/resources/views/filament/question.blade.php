{{-- An exam question as students see it. wire:ignore: the formulas are drawn in the browser. --}}
<div class="dugsi-question" dir="auto" wire:ignore wire:key="q{{ $question->id }}-{{ $question->updated_at?->timestamp }}" x-data x-init="dugsiMath($el)">
    <p>{{ $question->prompt }}</p>
    @if ($question->image_path)
        <div><img src="{{ route('filament.admin.question-image', ['question' => $question, 'v' => substr((string) $question->image_sha256, 0, 8)]) }}" alt="Picture of question {{ $question->number }}"></div>
    @endif
    <ol class="options">
        @foreach ($question->options as $i => $option)
            <li @class(['right' => $i === $question->correct_index])>{{ $option }}@if ($i === $question->correct_index) ✓ @endif</li>
        @endforeach
    </ol>
    @if ($question->steps)
        <strong>Steps</strong>
        <ol class="steps">
            @foreach ($question->steps as $step)
                <li>{{ $step }}</li>
            @endforeach
        </ol>
    @elseif (filled($question->explanation))
        <p><strong>Explanation</strong> {{ $question->explanation }}</p>
    @endif
</div>
