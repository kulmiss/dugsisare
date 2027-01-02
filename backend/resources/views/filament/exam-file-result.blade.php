<ul class="dugsi-results">
    @foreach ($rows as $row)
        <li>
            <strong>{{ $row['name'] }}</strong>
            <span @class(['bad' => ! $row['ok']])>{{ ucfirst($row['text']) }}</span>
            @foreach (array_slice($row['problems'], 0, 8) as $problem)
                <span class="bad">{{ $problem }}</span>
            @endforeach
            @if (count($row['problems']) > 8)
                <span class="bad">and {{ count($row['problems']) - 8 }} more.</span>
            @endif
        </li>
    @endforeach
</ul>
