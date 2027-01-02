<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>{{ $share }}</title>
    <meta property="og:type" content="website">
    <meta property="og:site_name" content="Dugsi Sare">
    <meta property="og:title" content="{{ $share }}">
    <meta property="og:description" content="{{ $shareBody }}">
    <meta property="og:url" content="{{ $page }}">
    <meta property="og:image" content="{{ $picture }}">
    <meta property="og:image:width" content="1200">
    <meta property="og:image:height" content="630">
    <meta name="twitter:card" content="summary_large_image">
    <link rel="icon" href="{{ \App\Support\PublicFile::url('images/app-icon.svg') }}">
    <link rel="stylesheet" href="{{ \App\Support\PublicFile::url('css/admin-font.css') }}">
    <style>
        :root { --accent:#0B5F59; --on:#fff; --text:#121514; --muted:#6B716F; --line:#E4E5E1; --bg:#F7F7F4; --card:#fff; }
        @media (prefers-color-scheme: dark) { :root { --accent:#63B9AE; --on:#0C0E0D; --text:#EDEFEE; --muted:#9BA19F; --line:#262A28; --bg:#0C0E0D; --card:#151817; } }
        * { box-sizing:border-box; }
        body { margin:0; background:var(--bg); color:var(--text); font:16px/1.5 "Plus Jakarta Sans", system-ui, sans-serif; }
        main { max-width:440px; margin:0 auto; padding:32px 24px 64px; }
        .brand { display:flex; align-items:center; gap:10px; font-weight:600; margin-bottom:28px; }
        .brand img { width:30px; height:30px; }
        h1 { font-size:30px; line-height:1.15; letter-spacing:-.02em; margin:0 0 8px; }
        .muted { color:var(--muted); }
        .small { font-size:14px; }
        ol { list-style:none; margin:28px 0 0; padding:0; counter-reset:n; }
        li { counter-increment:n; margin-bottom:28px; }
        li > p { margin:0 0 10px; font-weight:600; display:flex; align-items:center; gap:10px; }
        li > p:first-child::before { content:counter(n); width:24px; height:24px; flex:none; border-radius:12px; background:var(--accent); color:var(--on); display:grid; place-items:center; font-size:13px; }
        .btn { display:block; text-align:center; text-decoration:none; font-weight:600; border-radius:12px; padding:14px 16px; background:var(--accent); color:var(--on); }
        .btn.line { background:var(--card); color:var(--text); border:1px solid var(--line); }
    </style>
</head>
<body>
<main>
    <div class="brand"><img src="{{ \App\Support\PublicFile::url('images/app-icon.svg') }}" alt=""> Dugsi Sare</div>
    <h1>{{ $title }}</h1>
    <p class="muted" style="margin:0">{{ $body }}</p>
    @if ($phone === 'computer')
        <p style="margin-top:28px">Open this link on your phone to get the app.</p>
        @if ($get)<a class="btn line" href="{{ $get }}">{{ $getLabel }}</a>@endif
    @else
        <ol>
            <li>
                <p>{{ $phone === 'iphone' ? 'Get the app' : 'Download and install' }}</p>
                @if ($get)
                    <a class="btn" href="{{ $get }}">{{ $getLabel }}</a>
                @else
                    <span class="muted">{{ $phone === 'iphone' ? 'Coming soon for iPhone.' : 'Coming soon.' }}</span>
                @endif
            </li>
            <li>
                <p>Come back here and tap this</p>
                <a class="btn line" href="{{ $open }}">Open the app</a>
                <p class="muted small" style="display:block;font-weight:400;margin:10px 0 0">{{ $note }}</p>
            </li>
        </ol>
    @endif
</main>
</body>
</html>
