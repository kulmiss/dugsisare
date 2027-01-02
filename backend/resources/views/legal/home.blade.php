@extends('legal.layout', ['title' => 'Past exams, quizzes and solutions'])
@section('content')
<h1>Prepare for exams, calmly.</h1>
<p>Dugsi Sare is an Android app with past exams, quizzes and solutions for Grades 8 to 12.</p>
@if ($email || $whatsapp)
<h2>Help</h2>
<p>@if ($email) Email <a href="mailto:{{ $email }}">{{ $email }}</a>. @endif @if ($whatsapp) WhatsApp {{ $whatsapp }}. @endif</p>
@endif
@endsection
