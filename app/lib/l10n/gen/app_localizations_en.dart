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
}
