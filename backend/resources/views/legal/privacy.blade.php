@extends('legal.layout', ['title' => 'Privacy policy'])
@section('content')
<h1>Privacy policy</h1>
<p class="muted">Last updated: {{ $updated }}</p>

<p>Dugsi Sare is a study app for students in grades 8 to 12 in Somalia. This page says what we collect, why, and what you can do about it. We show no ads and we do not sell your data.</p>

<h2>What we collect</h2>
<ul>
    <li><strong>Your Google account:</strong> name, email address and profile picture, when you sign in with Google.</li>
    <li><strong>Your grade and region:</strong> the ones you pick in the app. They stay on your phone until you sign in, then they are saved in your account.</li>
    <li><strong>Your phones:</strong> the phone model and when it was last used, so you can see your signed-in phones and we can stop misuse.</li>
    <li><strong>Payments:</strong> the wallet number you pay with, the plan, the amount, the date and the WaafiPay reference.</li>
    <li><strong>Use:</strong> how many times each file is downloaded (not who downloaded it in the stats).</li>
    <li><strong>Crash reports:</strong> if the app crashes, Firebase Crashlytics sends technical details about the crash and your phone. It does not include your files.</li>
</ul>
<p>Your quiz answers, scores, reading place and downloaded files stay on your phone.</p>

<h2>Why we use it</h2>
<ul>
    <li>To sign you in and keep your account safe.</li>
    <li>To give you Premium after you pay, and to show your receipts.</li>
    <li>To show you the subjects of your grade, and to know which regions our students are from.</li>
    <li>To fix crashes and see which papers are most useful.</li>
</ul>

<h2>Who we share it with</h2>
<ul>
    <li><strong>Google</strong>, for sign-in and crash reports.</li>
    <li><strong>WaafiPay</strong>, to take your payment. WaafiPay has its own privacy rules.</li>
    <li>Our hosting company, which stores the server.</li>
</ul>
<p>We share data with others only if the law requires it.</p>

<h2>How long we keep it</h2>
<p>We keep your account until you delete it. Payment records are kept for our accounts, but when you delete your account we remove your name and most of your wallet number from them. The notifications we sent you are deleted after 90 days. Server backups are deleted after 7 days.</p>

<h2>Your choices</h2>
<ul>
    <li>Delete your account in the app: <strong>Profile → Delete account</strong>, or see <a href="{{ url('/delete-account') }}">this page</a>.</li>
    <li>Ask us for a copy of your data, or to correct it, using the contact below.</li>
</ul>

<h2>Children</h2>
<p>Dugsi Sare is for secondary school students. If you are under 13, please use the app with a parent's permission.</p>

<h2>Contact</h2>
<p>@if ($email) Email <a href="mailto:{{ $email }}">{{ $email }}</a>. @endif @if ($whatsapp) WhatsApp {{ $whatsapp }}. @endif @if (! $email && ! $whatsapp) Contact details are in the app under Profile. @endif</p>
@endsection
