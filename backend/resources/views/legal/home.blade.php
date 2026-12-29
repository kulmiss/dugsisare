@extends('legal.layout', ['title' => 'Past exams, textbooks and quizzes'])
@section('content')
<h1>Prepare for exams, calmly.</h1>
<p>Dugsi Sare is an Android app with past exams, textbooks and quizzes for Grades 8 to 12.</p>
@if ($email || $whatsapp)
<h2>Help</h2>
<p>@if ($email) Email <a href="mailto:{{ $email }}">{{ $email }}</a>. @endif @if ($whatsapp) WhatsApp {{ $whatsapp }}. @endif</p>
@endif
@endsection
