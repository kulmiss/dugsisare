@extends('legal.layout', ['title' => 'Delete your account'])
@section('content')
<h1>Delete your Dugsi Sare account</h1>

<h2>In the app (fastest)</h2>
<ol>
    <li>Open Dugsi Sare and sign in.</li>
    <li>Go to <strong>Profile</strong>, then <strong>Account</strong>. In older versions of the app, Delete account is at the bottom of Profile.</li>
    <li>Tap <strong>Delete account</strong>, then confirm.</li>
</ol>

<h2>Without the app</h2>
<p>Send us the email address of your Google account and ask us to delete it.
@if ($email) Email <a href="mailto:{{ $email }}?subject=Delete%20my%20Dugsi%20Sare%20account">{{ $email }}</a>. @endif
@if ($whatsapp) WhatsApp {{ $whatsapp }}. @endif
We delete it within 7 days.</p>

<h2>What is deleted</h2>
<ul>
    <li>Your name, email, profile picture, phones and sign-ins: deleted.</li>
    <li>Any Premium time left: lost, and not refunded.</li>
    <li>Payment records: kept for our accounts, without your name and with most of the wallet number hidden.</li>
    <li>Server backups that still hold your data are deleted after 7 days.</li>
</ul>
<p>Files you downloaded stay locked on your phone. Uninstall the app to remove them.</p>
@endsection
