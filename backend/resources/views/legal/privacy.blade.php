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
    <li><strong>Your quizzes:</strong> when you are signed in, the quizzes you finish, your answers, your score, the time you took and the questions you save. This is how we show your progress, streak, study plan and saved questions, also on a new phone.</li>
    <li><strong>Invites:</strong> if you open a friend's invite link, which student invited you, and a code made from your phone's Android ID. We cannot find your phone from the code. It only shows that a phone was counted before, so nobody can invite themselves. We never show your friend your name.</li>
    <li><strong>How the app is used:</strong> Google Analytics for Firebase counts which pages are opened, which papers and quizzes are used, which Premium plan is picked, and whether a payment worked. It also gets the phone model, Android version, language, and the country or city guessed from the internet address. It uses a random number for the app on your phone. We do not send it your name, email, phone number, grade, region or quiz scores, and we do not use it for ads. The advertising ID is turned off.</li>
    <li><strong>Downloads:</strong> how many times each file is downloaded (not who downloaded it in the stats).</li>
    <li><strong>Crash reports:</strong> if the app crashes, Firebase Crashlytics sends technical details about the crash and your phone. It does not include your files.</li>
</ul>
<p>Your reading place and downloaded files stay on your phone.</p>

<h2>Why we use it</h2>
<ul>
    <li>To sign you in and keep your account safe.</li>
    <li>To give you Premium after you pay, and to show your receipts.</li>
    <li>To give you and your friend free Premium days for an invite, once.</li>
    <li>To show you the subjects of your grade, and to know which regions our students are from.</li>
    <li>To fix crashes, to see which papers and quizzes are most useful, and to find where the app is hard to use.</li>
</ul>

<h2>Who we share it with</h2>
<ul>
    <li><strong>Google</strong>, for sign-in, crash reports and counting how the app is used.</li>
    <li><strong>WaafiPay</strong>, to take your payment. WaafiPay has its own privacy rules.</li>
    <li>Our hosting company, which stores the server.</li>
</ul>
<p>We share data with others only if the law requires it.</p>

<h2>How long we keep it</h2>
<p>We keep your account until you delete it. Payment records are kept for our accounts, but when you delete your account we remove your name and most of your wallet number from them. If you used an invite, we keep two codes, without your name or email, that show this phone and this Google account were counted before. The notifications we sent you are deleted after 90 days. Server backups are deleted after 7 days.</p>

<h2>Your choices</h2>
<ul>
    <li>Delete your account in the app: <strong>Profile → Account → Delete account</strong>, or see <a href="{{ url('/delete-account') }}">this page</a>.</li>
    <li>Uninstall the app, or clear its data in your phone's settings, to stop the counting and drop the random number.</li>
    <li>Ask us for a copy of your data, or to correct it, using the contact below.</li>
</ul>

<h2>Children</h2>
<p>Dugsi Sare is for secondary school students. If you are under 13, please use the app with a parent's permission.</p>

<h2>Contact</h2>
<p>@if ($email) Email <a href="mailto:{{ $email }}">{{ $email }}</a>. @endif @if ($whatsapp) WhatsApp {{ $whatsapp }}. @endif @if (! $email && ! $whatsapp) Contact details are in the app under Profile. @endif</p>
@endsection
