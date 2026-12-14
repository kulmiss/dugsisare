// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Dugsi Sare';

  @override
  String get splashTagline => 'FORM 4 · EXAM PREPARATION';

  @override
  String get next => 'Next';

  @override
  String get skip => 'Skip';

  @override
  String get getStarted => 'Get started';

  @override
  String get welcome1Title => 'Past exam papers';

  @override
  String get welcome1Body =>
      'National exam papers for every Form 4 subject, newest year first.';

  @override
  String get welcome2Title => 'Textbooks, offline';

  @override
  String get welcome2Body =>
      'Download once. Read anywhere, even without internet.';

  @override
  String get welcome3Title => 'Quick quizzes';

  @override
  String get welcome3Body =>
      'Practise with short quizzes. See your score and try again.';

  @override
  String get signInHeadline => 'Prepare for\nForm 4, calmly.';

  @override
  String get signInBody =>
      'Everything for the national exam in one quiet place. No ads.';

  @override
  String get signInPoint1 => 'Past exam papers';

  @override
  String get signInPoint1Sub => 'All national exam subjects';

  @override
  String get signInPoint2 => 'Textbooks';

  @override
  String get signInPoint2Sub => 'Form 4 student books and guides';

  @override
  String get signInPoint3 => 'Quizzes';

  @override
  String get signInPoint3Sub => 'Practice or exam mode';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get signInLegal =>
      'By continuing you agree to the Terms and Privacy Policy.';

  @override
  String get signInFailed => 'Sign-in did not work. Please try again.';

  @override
  String get signInRequired => 'Sign in to open files';

  @override
  String get navHome => 'Home';

  @override
  String get navLibrary => 'Library';

  @override
  String get navDownloads => 'Downloads';

  @override
  String get navProfile => 'Profile';

  @override
  String get libraryTitle => 'Library';

  @override
  String get downloadsTitle => 'Downloads';

  @override
  String get profileTitle => 'Profile';

  @override
  String get goodMorning => 'Good morning';

  @override
  String get goodAfternoon => 'Good afternoon';

  @override
  String get goodEvening => 'Good evening';

  @override
  String greetingName(String greeting, String name) {
    return '$greeting, $name';
  }

  @override
  String get subjects => 'SUBJECTS';

  @override
  String get nothingYet => 'Nothing here yet';

  @override
  String get nothingYetBody => 'New papers and books will appear here soon.';

  @override
  String get signOut => 'Sign out';

  @override
  String get appearance => 'APPEARANCE';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String appVersion(String version) {
    return 'Version $version';
  }

  @override
  String subjectMeta(int exams, int books, int quizzes) {
    String _temp0 = intl.Intl.pluralLogic(
      exams,
      locale: localeName,
      other: '$exams exams',
      one: '1 exam',
    );
    String _temp1 = intl.Intl.pluralLogic(
      books,
      locale: localeName,
      other: '$books books',
      one: '1 book',
    );
    String _temp2 = intl.Intl.pluralLogic(
      quizzes,
      locale: localeName,
      other: '$quizzes quizzes',
      one: '1 quiz',
    );
    return '$_temp0 · $_temp1 · $_temp2';
  }

  @override
  String subjectCardMeta(int exams, int books) {
    String _temp0 = intl.Intl.pluralLogic(
      exams,
      locale: localeName,
      other: '$exams papers',
      one: '1 paper',
    );
    String _temp1 = intl.Intl.pluralLogic(
      books,
      locale: localeName,
      other: '$books books',
      one: '1 book',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get tabExams => 'Exams';

  @override
  String get tabTextbooks => 'Textbooks';

  @override
  String get tabQuizzes => 'Quizzes';

  @override
  String get tabAll => 'All';

  @override
  String get free => 'Free';

  @override
  String get premium => 'Premium';

  @override
  String get newTag => 'New';

  @override
  String downloadAll(String size) {
    return 'Download all · $size';
  }

  @override
  String get allDownloaded => 'All downloaded';

  @override
  String downloadingPercent(int percent) {
    return 'Downloading $percent%';
  }

  @override
  String downloadingOf(String done, String total) {
    return 'Downloading · $done of $total';
  }

  @override
  String get waiting => 'Waiting…';

  @override
  String get downloadFailed => 'Download stopped. Tap to try again.';

  @override
  String get premiumRequired => 'This is a Premium file.';

  @override
  String get examYearLabel => 'EXAM';

  @override
  String get continueLabel => 'CONTINUE';

  @override
  String pageOf(int page, int total) {
    return 'Page $page of $total';
  }

  @override
  String page(int page) {
    return 'Page $page';
  }

  @override
  String ofPages(int total) {
    return 'of $total';
  }

  @override
  String get offline => 'Offline';

  @override
  String get encrypted => 'Encrypted';

  @override
  String get fileDamaged =>
      'This file could not be opened. Delete it and download it again.';

  @override
  String get signInToOpen => 'Sign in to open files';

  @override
  String get signInToOpenBody =>
      'Your downloads stay on this phone. Sign in again to open them.';

  @override
  String downloadsSummary(int count, String size) {
    return '$count files · $size';
  }

  @override
  String get downloadsNote =>
      'Encrypted. They open only in this app, with or without internet.';

  @override
  String get nothingSaved => 'Nothing saved yet';

  @override
  String get nothingSavedBody =>
      'Download an exam or textbook to read it later without internet.';

  @override
  String get browseSubjects => 'Browse subjects';

  @override
  String get deleteFileTitle => 'Delete this file?';

  @override
  String get deleteFileBody => 'You can download it again later.';

  @override
  String get delete => 'Delete';

  @override
  String get cancel => 'Cancel';

  @override
  String get couldNotLoad =>
      'Could not load. Check your internet and try again.';

  @override
  String get tryAgain => 'Try again';

  @override
  String quizLabel(String subject) {
    return '$subject · QUIZ';
  }

  @override
  String questionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions',
      one: '1 question',
    );
    return '$_temp0';
  }

  @override
  String minutesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String bestScore(String score) {
    return 'Best $score';
  }

  @override
  String get mode => 'MODE';

  @override
  String get modePractice => 'Practice';

  @override
  String get modePracticeBody =>
      'See the answer and a short explanation after each question.';

  @override
  String get modeExam => 'Exam';

  @override
  String get modeExamBody =>
      'Answer all questions first. Your score and review come at the end.';

  @override
  String get timer => 'Timer';

  @override
  String get startQuiz => 'Start quiz';

  @override
  String get nextQuestion => 'Next question';

  @override
  String get finish => 'Finish';

  @override
  String get practiceLabel => 'PRACTICE';

  @override
  String get examLabel => 'EXAM MODE';

  @override
  String get correct => 'Correct';

  @override
  String get notQuite => 'Not quite';

  @override
  String get wellDoneBest => 'Well done. A new best score.';

  @override
  String get wellDone => 'Well done.';

  @override
  String get keepGoing => 'Keep practising. You are getting there.';

  @override
  String get accuracy => 'Accuracy';

  @override
  String get time => 'Time';

  @override
  String get sinceLastTry => 'Since last try';

  @override
  String get answers => 'ANSWERS';

  @override
  String youChose(String chosen, String answer) {
    return 'You chose $chosen. Answer: $answer';
  }

  @override
  String notAnswered(String answer) {
    return 'Not answered. Answer: $answer';
  }

  @override
  String get done => 'Done';

  @override
  String get timeUp => 'Time is up';

  @override
  String get quitQuizTitle => 'Leave this quiz?';

  @override
  String get quitQuizBody => 'Your answers will not be saved.';

  @override
  String get leave => 'Leave';

  @override
  String get stay => 'Stay';

  @override
  String get premiumTitle => 'Premium';

  @override
  String get maintenanceTitle => 'Back soon';

  @override
  String get maintenanceBody =>
      'Dugsi Sare is being updated. Your downloads still open.';

  @override
  String get subjectsEmpty => 'No subjects yet';

  @override
  String get itemsEmpty => 'Nothing here yet';

  @override
  String get quizLabelPlain => 'QUIZ';
}
