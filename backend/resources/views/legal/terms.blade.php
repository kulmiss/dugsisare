@extends('legal.layout', ['title' => 'Terms of use'])
@section('content')
<h1>Terms of use</h1>
<p class="muted">Last updated: {{ $updated }}</p>

<p>By using Dugsi Sare you agree to these terms. They are short on purpose.</p>

<h2>Your account</h2>
<ul>
    <li>You sign in with your own Google account. Keep it safe.</li>
    <li>Do not share, sell or copy the files from the app. Files open only inside the app.</li>
    <li>We may block an account that breaks these terms.</li>
</ul>

<h2>Premium</h2>
<ul>
    <li>Premium costs the price shown in the app, in US dollars, paid through WaafiPay.</li>
    <li>Premium lasts one month or one year from the day you pay. If you pay again before it ends, the new time is added to the end.</li>
    <li>Premium does not renew by itself. We remind you before it ends.</li>
    <li>Payments are not refunded. If you were charged but did not get Premium, contact us with your receipt and we will fix it.</li>
</ul>

<h2>Content</h2>
<p>We try to make the past papers, textbooks and quizzes correct and complete, but we cannot promise there are no mistakes. If you find a mistake in a question, report it in the app. Textbooks and papers belong to their owners.</p>

<h2>Changes</h2>
<p>We may update the app, prices or these terms. If a change is important, we will tell you in the app.</p>

<h2>Contact</h2>
<p>@if ($email) Email <a href="mailto:{{ $email }}">{{ $email }}</a>. @endif @if ($whatsapp) WhatsApp {{ $whatsapp }}. @endif @if (! $email && ! $whatsapp) Contact details are in the app under Profile. @endif</p>
@endsection
