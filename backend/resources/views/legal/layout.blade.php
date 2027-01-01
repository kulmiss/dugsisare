<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>{{ $title }} · Dugsi Sare</title>
    <link rel="stylesheet" href="{{ \App\Support\PublicFile::url('css/admin-font.css') }}">
    <style>
        :root { --accent:#0B5F59; --text:#121514; --muted:#6B716F; --line:#E4E5E1; --bg:#F7F7F4; }
        @media (prefers-color-scheme: dark) { :root:not([data-theme=light]) { --accent:#63B9AE; --text:#EDEFEE; --muted:#9BA19F; --line:#262A28; --bg:#0C0E0D; } }
        /* The app sets data-theme when the student picked a theme there. */
        :root[data-theme=dark] { --accent:#63B9AE; --text:#EDEFEE; --muted:#9BA19F; --line:#262A28; --bg:#0C0E0D; }
        body { margin:0; background:var(--bg); color:var(--text); font:16px/1.6 "Plus Jakarta Sans", system-ui, sans-serif; }
        main { max-width:680px; margin:0 auto; padding:40px 20px 80px; }
        .brand { display:flex; align-items:center; gap:10px; font-weight:600; margin-bottom:32px; }
        .brand img { width:28px; height:28px; }
        h1 { font-size:32px; line-height:1.15; letter-spacing:-.02em; margin:0 0 8px; }
        h2 { font-size:18px; margin:32px 0 8px; }
        p, li { color:var(--text); }
        .muted { color:var(--muted); }
        .draft { border:1px solid var(--line); border-radius:12px; padding:12px 16px; margin-bottom:24px; color:var(--muted); }
        a { color:var(--accent); }
        footer { margin-top:48px; padding-top:16px; border-top:1px solid var(--line); font-size:14px; }
        footer a { margin-right:16px; }
    </style>
</head>
<body>
<main>
    <div class="brand"><img src="{{ \App\Support\PublicFile::url('images/app-icon.svg') }}" alt=""> Dugsi Sare</div>
    @if (config('dugsi.legal_draft'))
        <div class="draft">Draft. The owner has not approved this text yet.</div>
    @endif
    @yield('content')
    <footer class="muted">
        <a href="{{ url('/privacy') }}">Privacy</a>
        <a href="{{ url('/terms') }}">Terms</a>
        <a href="{{ url('/delete-account') }}">Delete account</a>
    </footer>
</main>
</body>
</html>
