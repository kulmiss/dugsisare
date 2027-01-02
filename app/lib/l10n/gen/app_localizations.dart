import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Dugsi Sare'**
  String get appName;

  /// No description provided for @splashTagline.
  ///
  /// In en, this message translates to:
  /// **'GRADES 8 TO 12 · EXAM PREPARATION'**
  String get splashTagline;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @getStarted.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get getStarted;

  /// No description provided for @welcome1Title.
  ///
  /// In en, this message translates to:
  /// **'Past exam papers'**
  String get welcome1Title;

  /// No description provided for @welcome1Body.
  ///
  /// In en, this message translates to:
  /// **'Exam papers for every subject in your grade, newest year first.'**
  String get welcome1Body;

  /// No description provided for @welcome2Title.
  ///
  /// In en, this message translates to:
  /// **'Solutions, offline'**
  String get welcome2Title;

  /// No description provided for @welcome2Body.
  ///
  /// In en, this message translates to:
  /// **'Download once. Read anywhere, even without internet.'**
  String get welcome2Body;

  /// No description provided for @welcome3Title.
  ///
  /// In en, this message translates to:
  /// **'Real exam questions'**
  String get welcome3Title;

  /// No description provided for @welcome3Body.
  ///
  /// In en, this message translates to:
  /// **'Practise with the questions of past exams. See your score and what to practise next.'**
  String get welcome3Body;

  /// No description provided for @signInHeadline.
  ///
  /// In en, this message translates to:
  /// **'Prepare for\nexams, calmly.'**
  String get signInHeadline;

  /// No description provided for @signInBody.
  ///
  /// In en, this message translates to:
  /// **'Everything for your exams in one quiet place. No ads.'**
  String get signInBody;

  /// No description provided for @signInPoint1.
  ///
  /// In en, this message translates to:
  /// **'Past exam papers'**
  String get signInPoint1;

  /// No description provided for @signInPoint1Sub.
  ///
  /// In en, this message translates to:
  /// **'Every subject in your grade'**
  String get signInPoint1Sub;

  /// No description provided for @signInPoint2.
  ///
  /// In en, this message translates to:
  /// **'Solutions'**
  String get signInPoint2;

  /// No description provided for @signInPoint2Sub.
  ///
  /// In en, this message translates to:
  /// **'Every question solved'**
  String get signInPoint2Sub;

  /// No description provided for @signInPoint3.
  ///
  /// In en, this message translates to:
  /// **'Exam questions'**
  String get signInPoint3;

  /// No description provided for @signInPoint3Sub.
  ///
  /// In en, this message translates to:
  /// **'Practice or exam mode'**
  String get signInPoint3Sub;

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// No description provided for @signInLegal.
  ///
  /// In en, this message translates to:
  /// **'By continuing you agree to the Terms and Privacy Policy.'**
  String get signInLegal;

  /// No description provided for @signInFailed.
  ///
  /// In en, this message translates to:
  /// **'Sign-in did not work. Please try again.'**
  String get signInFailed;

  /// No description provided for @signInRequired.
  ///
  /// In en, this message translates to:
  /// **'Sign in to open files'**
  String get signInRequired;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get navDownloads;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @downloadsTitle.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get downloadsTitle;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @goodMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get goodMorning;

  /// No description provided for @goodAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get goodAfternoon;

  /// No description provided for @goodEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get goodEvening;

  /// No description provided for @greetingName.
  ///
  /// In en, this message translates to:
  /// **'{greeting}, {name}'**
  String greetingName(String greeting, String name);

  /// No description provided for @subjects.
  ///
  /// In en, this message translates to:
  /// **'SUBJECTS'**
  String get subjects;

  /// No description provided for @gradeLabel.
  ///
  /// In en, this message translates to:
  /// **'Grade'**
  String get gradeLabel;

  /// No description provided for @gradePick.
  ///
  /// In en, this message translates to:
  /// **'Pick your grade'**
  String get gradePick;

  /// No description provided for @gradeChange.
  ///
  /// In en, this message translates to:
  /// **'Change grade'**
  String get gradeChange;

  /// No description provided for @gradeQuestion.
  ///
  /// In en, this message translates to:
  /// **'Which grade are you in?'**
  String get gradeQuestion;

  /// No description provided for @gradeQuestionBody.
  ///
  /// In en, this message translates to:
  /// **'You see the subjects of your grade. You can change it later in Profile.'**
  String get gradeQuestionBody;

  /// No description provided for @welcomeGradesOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet right now. Tap Next, and pick your grade on Home later.'**
  String get welcomeGradesOffline;

  /// No description provided for @welcomeGradesSoon.
  ///
  /// In en, this message translates to:
  /// **'Exams are coming soon. Tap Next, and pick your grade on Home later.'**
  String get welcomeGradesSoon;

  /// No description provided for @welcomeGradeMissing.
  ///
  /// In en, this message translates to:
  /// **'Your grade is not in the list? It will be here when it has exams.'**
  String get welcomeGradeMissing;

  /// No description provided for @regionLabel.
  ///
  /// In en, this message translates to:
  /// **'Region'**
  String get regionLabel;

  /// No description provided for @regionPick.
  ///
  /// In en, this message translates to:
  /// **'Pick your region'**
  String get regionPick;

  /// No description provided for @regionQuestion.
  ///
  /// In en, this message translates to:
  /// **'Which region are you from?'**
  String get regionQuestion;

  /// No description provided for @regionQuestionBody.
  ///
  /// In en, this message translates to:
  /// **'You can change it later in Profile.'**
  String get regionQuestionBody;

  /// No description provided for @nothingYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get nothingYet;

  /// No description provided for @nothingYetBody.
  ///
  /// In en, this message translates to:
  /// **'New exams will appear here soon.'**
  String get nothingYetBody;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @themeLabel.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get themeLabel;

  /// No description provided for @helpTitle.
  ///
  /// In en, this message translates to:
  /// **'Help and about'**
  String get helpTitle;

  /// No description provided for @accountTitle.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountTitle;

  /// No description provided for @settingOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get settingOn;

  /// No description provided for @settingOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingOff;

  /// No description provided for @notificationsSomeOn.
  ///
  /// In en, this message translates to:
  /// **'{on} of {total} on'**
  String notificationsSomeOn(int on, int total);

  /// No description provided for @freePlan.
  ///
  /// In en, this message translates to:
  /// **'Free plan'**
  String get freePlan;

  /// No description provided for @notSignedIn.
  ///
  /// In en, this message translates to:
  /// **'You are not signed in'**
  String get notSignedIn;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @appVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String appVersion(String version);

  /// No description provided for @subjectMeta.
  ///
  /// In en, this message translates to:
  /// **'{exams, plural, =1{1 exam} other{{exams} exams}} · {books, plural, =1{1 book} other{{books} books}} · {quizzes, plural, =1{1 quiz} other{{quizzes} quizzes}}'**
  String subjectMeta(int exams, int books, int quizzes);

  /// No description provided for @subjectCardMeta.
  ///
  /// In en, this message translates to:
  /// **'{exams, plural, =1{1 paper} other{{exams} papers}} · {books, plural, =1{1 book} other{{books} books}}'**
  String subjectCardMeta(int exams, int books);

  /// No description provided for @tabExams.
  ///
  /// In en, this message translates to:
  /// **'Exams'**
  String get tabExams;

  /// No description provided for @tabTextbooks.
  ///
  /// In en, this message translates to:
  /// **'Textbooks'**
  String get tabTextbooks;

  /// No description provided for @tabQuizzes.
  ///
  /// In en, this message translates to:
  /// **'Quizzes'**
  String get tabQuizzes;

  /// No description provided for @tabAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get tabAll;

  /// No description provided for @free.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get free;

  /// No description provided for @premium.
  ///
  /// In en, this message translates to:
  /// **'Premium'**
  String get premium;

  /// No description provided for @newTag.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newTag;

  /// No description provided for @downloadAll.
  ///
  /// In en, this message translates to:
  /// **'Download all · {size}'**
  String downloadAll(String size);

  /// No description provided for @allDownloaded.
  ///
  /// In en, this message translates to:
  /// **'All downloaded'**
  String get allDownloaded;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// No description provided for @downloadingPercent.
  ///
  /// In en, this message translates to:
  /// **'Downloading {percent}%'**
  String downloadingPercent(int percent);

  /// No description provided for @downloadingOf.
  ///
  /// In en, this message translates to:
  /// **'Downloading · {done} of {total}'**
  String downloadingOf(String done, String total);

  /// No description provided for @waiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting…'**
  String get waiting;

  /// No description provided for @downloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download stopped. Tap to try again.'**
  String get downloadFailed;

  /// No description provided for @downloadNoSpace.
  ///
  /// In en, this message translates to:
  /// **'Your phone is full. Free some space, then tap to try again.'**
  String get downloadNoSpace;

  /// No description provided for @premiumRequired.
  ///
  /// In en, this message translates to:
  /// **'This is a Premium file.'**
  String get premiumRequired;

  /// No description provided for @quizPremiumRequired.
  ///
  /// In en, this message translates to:
  /// **'This quiz is for Premium members.'**
  String get quizPremiumRequired;

  /// No description provided for @signInToQuiz.
  ///
  /// In en, this message translates to:
  /// **'Sign in to take quizzes'**
  String get signInToQuiz;

  /// No description provided for @examYearLabel.
  ///
  /// In en, this message translates to:
  /// **'EXAM'**
  String get examYearLabel;

  /// No description provided for @solvedYearLabel.
  ///
  /// In en, this message translates to:
  /// **'SOLVED'**
  String get solvedYearLabel;

  /// No description provided for @solutions.
  ///
  /// In en, this message translates to:
  /// **'Solutions'**
  String get solutions;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'CONTINUE'**
  String get continueLabel;

  /// No description provided for @pageOf.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {total}'**
  String pageOf(int page, int total);

  /// No description provided for @page.
  ///
  /// In en, this message translates to:
  /// **'Page {page}'**
  String page(int page);

  /// No description provided for @ofPages.
  ///
  /// In en, this message translates to:
  /// **'of {total}'**
  String ofPages(int total);

  /// No description provided for @fileDamaged.
  ///
  /// In en, this message translates to:
  /// **'This file could not be opened. Delete it and download it again.'**
  String get fileDamaged;

  /// No description provided for @signInToOpen.
  ///
  /// In en, this message translates to:
  /// **'Sign in to open files'**
  String get signInToOpen;

  /// No description provided for @signInToOpenBody.
  ///
  /// In en, this message translates to:
  /// **'Your downloads stay on this phone. Sign in again to open them.'**
  String get signInToOpenBody;

  /// No description provided for @downloadsSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}} · {size}'**
  String downloadsSummary(int count, String size);

  /// No description provided for @downloadsOtherGrades.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file from another grade is hidden. Change your grade to see it.} other{{count} files from other grades are hidden. Change your grade to see them.}}'**
  String downloadsOtherGrades(int count);

  /// No description provided for @downloadsNote.
  ///
  /// In en, this message translates to:
  /// **'Encrypted. They open only in this app, with or without internet.'**
  String get downloadsNote;

  /// No description provided for @nothingSaved.
  ///
  /// In en, this message translates to:
  /// **'Nothing saved yet'**
  String get nothingSaved;

  /// No description provided for @nothingSavedBody.
  ///
  /// In en, this message translates to:
  /// **'Download an exam to read it later without internet.'**
  String get nothingSavedBody;

  /// No description provided for @browseSubjects.
  ///
  /// In en, this message translates to:
  /// **'Browse subjects'**
  String get browseSubjects;

  /// No description provided for @deleteFileTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this file?'**
  String get deleteFileTitle;

  /// No description provided for @deleteFileBody.
  ///
  /// In en, this message translates to:
  /// **'You can download it again later.'**
  String get deleteFileBody;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @couldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Could not load. Check your internet and try again.'**
  String get couldNotLoad;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @quizLabel.
  ///
  /// In en, this message translates to:
  /// **'{subject} · QUIZ'**
  String quizLabel(String subject);

  /// No description provided for @questionsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question} other{{count} questions}}'**
  String questionsCount(int count);

  /// No description provided for @minutesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String minutesCount(int count);

  /// No description provided for @bestScore.
  ///
  /// In en, this message translates to:
  /// **'Best {score}'**
  String bestScore(String score);

  /// No description provided for @mode.
  ///
  /// In en, this message translates to:
  /// **'MODE'**
  String get mode;

  /// No description provided for @modePractice.
  ///
  /// In en, this message translates to:
  /// **'Practice'**
  String get modePractice;

  /// No description provided for @modePracticeBody.
  ///
  /// In en, this message translates to:
  /// **'See the answer and a short explanation after each question.'**
  String get modePracticeBody;

  /// No description provided for @modeExam.
  ///
  /// In en, this message translates to:
  /// **'Exam'**
  String get modeExam;

  /// No description provided for @modeExamBody.
  ///
  /// In en, this message translates to:
  /// **'Answer all questions first. Your score and review come at the end.'**
  String get modeExamBody;

  /// No description provided for @timer.
  ///
  /// In en, this message translates to:
  /// **'Timer'**
  String get timer;

  /// No description provided for @startQuiz.
  ///
  /// In en, this message translates to:
  /// **'Start quiz'**
  String get startQuiz;

  /// No description provided for @nextQuestion.
  ///
  /// In en, this message translates to:
  /// **'Next question'**
  String get nextQuestion;

  /// No description provided for @finish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get finish;

  /// No description provided for @practiceLabel.
  ///
  /// In en, this message translates to:
  /// **'PRACTICE'**
  String get practiceLabel;

  /// No description provided for @examLabel.
  ///
  /// In en, this message translates to:
  /// **'EXAM MODE'**
  String get examLabel;

  /// No description provided for @correct.
  ///
  /// In en, this message translates to:
  /// **'Correct'**
  String get correct;

  /// No description provided for @notQuite.
  ///
  /// In en, this message translates to:
  /// **'Not quite'**
  String get notQuite;

  /// No description provided for @wellDoneBest.
  ///
  /// In en, this message translates to:
  /// **'Well done. A new best score.'**
  String get wellDoneBest;

  /// No description provided for @wellDone.
  ///
  /// In en, this message translates to:
  /// **'Well done.'**
  String get wellDone;

  /// No description provided for @keepGoing.
  ///
  /// In en, this message translates to:
  /// **'Keep practising. You are getting there.'**
  String get keepGoing;

  /// No description provided for @accuracy.
  ///
  /// In en, this message translates to:
  /// **'Accuracy'**
  String get accuracy;

  /// No description provided for @time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get time;

  /// No description provided for @sinceLastTry.
  ///
  /// In en, this message translates to:
  /// **'Since last try'**
  String get sinceLastTry;

  /// No description provided for @answers.
  ///
  /// In en, this message translates to:
  /// **'ANSWERS'**
  String get answers;

  /// No description provided for @youChose.
  ///
  /// In en, this message translates to:
  /// **'You chose {chosen}. Answer: {answer}'**
  String youChose(String chosen, String answer);

  /// No description provided for @notAnswered.
  ///
  /// In en, this message translates to:
  /// **'Not answered. Answer: {answer}'**
  String notAnswered(String answer);

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @timeUp.
  ///
  /// In en, this message translates to:
  /// **'Time is up'**
  String get timeUp;

  /// No description provided for @quitQuizTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave this quiz?'**
  String get quitQuizTitle;

  /// No description provided for @quitQuizBody.
  ///
  /// In en, this message translates to:
  /// **'Your answers will not be saved.'**
  String get quitQuizBody;

  /// No description provided for @leave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leave;

  /// No description provided for @stay.
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get stay;

  /// No description provided for @premiumTitle.
  ///
  /// In en, this message translates to:
  /// **'Premium'**
  String get premiumTitle;

  /// No description provided for @maintenanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Back soon'**
  String get maintenanceTitle;

  /// No description provided for @maintenanceBody.
  ///
  /// In en, this message translates to:
  /// **'Dugsi Sare is being updated. Your downloads still open.'**
  String get maintenanceBody;

  /// No description provided for @subjectsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No subjects yet'**
  String get subjectsEmpty;

  /// No description provided for @itemsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get itemsEmpty;

  /// No description provided for @quizLabelPlain.
  ///
  /// In en, this message translates to:
  /// **'QUIZ'**
  String get quizLabelPlain;

  /// No description provided for @premiumKicker.
  ///
  /// In en, this message translates to:
  /// **'DUGSI SARE PREMIUM'**
  String get premiumKicker;

  /// No description provided for @premiumHeadline.
  ///
  /// In en, this message translates to:
  /// **'Every exam, every year.'**
  String get premiumHeadline;

  /// No description provided for @premiumBenefit1.
  ///
  /// In en, this message translates to:
  /// **'Every question, in Practice and Exam mode'**
  String get premiumBenefit1;

  /// No description provided for @premiumBenefit2.
  ///
  /// In en, this message translates to:
  /// **'Solutions, Topics and My mistakes'**
  String get premiumBenefit2;

  /// No description provided for @premiumBenefit3.
  ///
  /// In en, this message translates to:
  /// **'Quizzes without internet'**
  String get premiumBenefit3;

  /// No description provided for @planYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly'**
  String get planYearly;

  /// No description provided for @planMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get planMonthly;

  /// No description provided for @planGift.
  ///
  /// In en, this message translates to:
  /// **'Gift'**
  String get planGift;

  /// No description provided for @planSave.
  ///
  /// In en, this message translates to:
  /// **'Save {percent}%'**
  String planSave(int percent);

  /// No description provided for @planMonthlySub.
  ///
  /// In en, this message translates to:
  /// **'1 month, paid once'**
  String get planMonthlySub;

  /// No description provided for @walletDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Your phone number'**
  String get walletDialogTitle;

  /// No description provided for @walletDialogBody.
  ///
  /// In en, this message translates to:
  /// **'WaafiPay sends a payment request to this number. Approve it with your PIN.'**
  String get walletDialogBody;

  /// No description provided for @payNow.
  ///
  /// In en, this message translates to:
  /// **'Pay {price}'**
  String payNow(String price);

  /// No description provided for @walletNumberHint.
  ///
  /// In en, this message translates to:
  /// **'61 234 5678'**
  String get walletNumberHint;

  /// No description provided for @walletNumberInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter your 9-digit wallet number, like 61 234 5678.'**
  String get walletNumberInvalid;

  /// No description provided for @payWith.
  ///
  /// In en, this message translates to:
  /// **'Pay {price} with WaafiPay'**
  String payWith(String price);

  /// No description provided for @payFooter.
  ///
  /// In en, this message translates to:
  /// **'Approve the prompt on your phone. Premium does not renew by itself.'**
  String get payFooter;

  /// No description provided for @payWaiting.
  ///
  /// In en, this message translates to:
  /// **'Approve the payment on your phone…'**
  String get payWaiting;

  /// No description provided for @payFailedGeneric.
  ///
  /// In en, this message translates to:
  /// **'The payment did not go through. Please try again.'**
  String get payFailedGeneric;

  /// No description provided for @paySuccessTitle.
  ///
  /// In en, this message translates to:
  /// **'You have Premium'**
  String get paySuccessTitle;

  /// No description provided for @payNotCompleted.
  ///
  /// In en, this message translates to:
  /// **'The payment was not completed.'**
  String get payNotCompleted;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @restoreNone.
  ///
  /// In en, this message translates to:
  /// **'No active Premium found for this account.'**
  String get restoreNone;

  /// No description provided for @signInToPay.
  ///
  /// In en, this message translates to:
  /// **'Sign in to pay'**
  String get signInToPay;

  /// No description provided for @premiumActive.
  ///
  /// In en, this message translates to:
  /// **'Premium'**
  String get premiumActive;

  /// No description provided for @premiumEnds.
  ///
  /// In en, this message translates to:
  /// **'Ends {date}'**
  String premiumEnds(String date);

  /// No description provided for @premiumAddTime.
  ///
  /// In en, this message translates to:
  /// **'Pay again to add more time.'**
  String get premiumAddTime;

  /// No description provided for @getPremium.
  ///
  /// In en, this message translates to:
  /// **'Get Premium'**
  String get getPremium;

  /// No description provided for @premiumEndsInDays.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{Your Premium ends tomorrow} other{Your Premium ends in {days} days}}'**
  String premiumEndsInDays(int days);

  /// No description provided for @premiumEndsToday.
  ///
  /// In en, this message translates to:
  /// **'Your Premium ends today'**
  String get premiumEndsToday;

  /// No description provided for @renew.
  ///
  /// In en, this message translates to:
  /// **'Renew'**
  String get renew;

  /// No description provided for @paymentHistory.
  ///
  /// In en, this message translates to:
  /// **'Payment history'**
  String get paymentHistory;

  /// No description provided for @noPayments.
  ///
  /// In en, this message translates to:
  /// **'No payments yet'**
  String get noPayments;

  /// No description provided for @receiptTitle.
  ///
  /// In en, this message translates to:
  /// **'Receipt'**
  String get receiptTitle;

  /// No description provided for @statusPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get statusPaid;

  /// No description provided for @statusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get statusFailed;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get statusPending;

  /// No description provided for @statusExpired.
  ///
  /// In en, this message translates to:
  /// **'Not completed'**
  String get statusExpired;

  /// No description provided for @receiptPlan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get receiptPlan;

  /// No description provided for @receiptAmount.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get receiptAmount;

  /// No description provided for @receiptStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get receiptStatus;

  /// No description provided for @receiptWallet.
  ///
  /// In en, this message translates to:
  /// **'Wallet'**
  String get receiptWallet;

  /// No description provided for @receiptReference.
  ///
  /// In en, this message translates to:
  /// **'Reference'**
  String get receiptReference;

  /// No description provided for @receiptTransaction.
  ///
  /// In en, this message translates to:
  /// **'WaafiPay transaction'**
  String get receiptTransaction;

  /// No description provided for @receiptDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get receiptDate;

  /// No description provided for @receiptPeriod.
  ///
  /// In en, this message translates to:
  /// **'Premium period'**
  String get receiptPeriod;

  /// No description provided for @receiptPeriodValue.
  ///
  /// In en, this message translates to:
  /// **'{start} to {end}'**
  String receiptPeriodValue(String start, String end);

  /// No description provided for @noPaymentsBody.
  ///
  /// In en, this message translates to:
  /// **'Your WaafiPay receipts will show here.'**
  String get noPaymentsBody;

  /// No description provided for @updateTitle.
  ///
  /// In en, this message translates to:
  /// **'Please update Dugsi Sare'**
  String get updateTitle;

  /// No description provided for @updateBody.
  ///
  /// In en, this message translates to:
  /// **'This version is too old. Update from the Play Store to keep using the app. Your downloads are safe.'**
  String get updateBody;

  /// No description provided for @updateButton.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get updateButton;

  /// No description provided for @updateReady.
  ///
  /// In en, this message translates to:
  /// **'A new version is ready'**
  String get updateReady;

  /// No description provided for @updateRestart.
  ///
  /// In en, this message translates to:
  /// **'Restart'**
  String get updateRestart;

  /// No description provided for @supportWhatsapp.
  ///
  /// In en, this message translates to:
  /// **'Chat on WhatsApp'**
  String get supportWhatsapp;

  /// No description provided for @supportEmail.
  ///
  /// In en, this message translates to:
  /// **'Email support'**
  String get supportEmail;

  /// No description provided for @shareApp.
  ///
  /// In en, this message translates to:
  /// **'Share Dugsi Sare'**
  String get shareApp;

  /// No description provided for @shareText.
  ///
  /// In en, this message translates to:
  /// **'Past exams, quizzes and solutions for Grades 8 to 12. Get Dugsi Sare: {link}'**
  String shareText(String link);

  /// No description provided for @rateApp.
  ///
  /// In en, this message translates to:
  /// **'Rate the app'**
  String get rateApp;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicy;

  /// No description provided for @termsOfUse.
  ///
  /// In en, this message translates to:
  /// **'Terms of use'**
  String get termsOfUse;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountBody.
  ///
  /// In en, this message translates to:
  /// **'Your account, Premium time and downloads on this phone will be deleted. This cannot be undone.'**
  String get deleteAccountBody;

  /// No description provided for @deleteAccountConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteAccountConfirm;

  /// No description provided for @deleteAccountFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the account. Check your connection and try again.'**
  String get deleteAccountFailed;

  /// No description provided for @navProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get navProgress;

  /// No description provided for @progressTitle.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get progressTitle;

  /// No description provided for @progressSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in to keep your quiz scores, weak topics and weekly streak.'**
  String get progressSignIn;

  /// No description provided for @progressEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No scores yet'**
  String get progressEmptyTitle;

  /// No description provided for @progressEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Finish an exam quiz to see your scores and weak topics here.'**
  String get progressEmptyBody;

  /// No description provided for @streakWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 week streak} other{{count} week streak}}'**
  String streakWeeks(int count);

  /// No description provided for @streakShort.
  ///
  /// In en, this message translates to:
  /// **'{count} wk'**
  String streakShort(int count);

  /// No description provided for @streakDoneThisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week is done. See you next week.'**
  String get streakDoneThisWeek;

  /// No description provided for @streakKeepGoing.
  ///
  /// In en, this message translates to:
  /// **'Finish 1 quiz this week to keep your streak.'**
  String get streakKeepGoing;

  /// No description provided for @streakStart.
  ///
  /// In en, this message translates to:
  /// **'Finish 1 quiz this week to start a streak.'**
  String get streakStart;

  /// No description provided for @streakBest.
  ///
  /// In en, this message translates to:
  /// **'Best: {count, plural, =1{1 week} other{{count} weeks}}'**
  String streakBest(int count);

  /// No description provided for @streakSemantics.
  ///
  /// In en, this message translates to:
  /// **'{count} week streak'**
  String streakSemantics(int count);

  /// No description provided for @badgeName.
  ///
  /// In en, this message translates to:
  /// **'{badge, select, streak_2{First Flame} streak_4{Steady Month} streak_8{Strong Habit} streak_12{Full Term} streak_16{On Fire} streak_20{No Breaks} streak_26{Half Year} streak_39{School Year} streak_52{Whole Year} days_3{Good Start} days_7{One Week In} days_14{Two Weeks In} days_30{Thirty Days} days_50{Fifty Days} days_75{Serious Student} days_100{Hundred Days} days_150{Never Tired} days_200{Study Legend} questions_50{First Fifty} questions_100{First Hundred} questions_250{Curious} questions_500{Busy Mind} questions_1000{Thousand Club} questions_2000{Hard Worker} questions_3000{Question Hunter} questions_5000{Unstoppable} questions_10000{Ten Thousand} correct_25{Getting It} correct_100{Right Track} correct_250{Sharp} correct_500{Bright Mind} correct_1000{Know It} correct_2500{Expert} correct_4000{Scholar} correct_6000{Master Mind} correct_8000{Genius} exams_1{First Exam} exams_3{Three Done} exams_5{High Five} exams_10{Top Ten} exams_20{Twenty Strong} exams_30{Exam Runner} exams_40{Exam Pro} exams_50{Fifty Exams} exams_75{Exam Champion} score_50{Halfway There} score_60{Moving Up} score_70{Good Work} score_80{Great Score} score_85{Excellent} score_90{Ninety Club} score_95{Almost Perfect} score_100{Perfect} perfect_3{Perfect Three} timed_1{Real Test} timed_5{Exam Ready} timed_10{Tested} timed_20{Nothing to Fear} pass_1{First Pass} pass_5{Five Passes} pass_10{Ten Passes} top_3{Top Marks} top_10{Top of the Class} subjects_2{Two Subjects} subjects_4{Four Subjects} subjects_8{All-Rounder} good_subjects_2{Good at Two} good_subjects_4{Good at Four} good_subjects_6{Good at Six} one_subject_100{Favourite Subject} one_subject_500{Subject Expert} one_subject_1000{Subject Master} topics_1{Topic Starter} topics_10{Topic Explorer} topics_50{Topic Hero} strong_topics_1{Strong Topic} strong_topics_5{Five Strong Topics} mistakes_1{Try Again} mistakes_10{Mistake Fixer} mistakes_25{Learning Fast} mistakes_50{No Fear of Mistakes} early{Early Bird} evening{Evening Study} friday{Friday Study} day_50{Big Day} day_100{Huge Day} full_week{Seven for Seven} better_10{Better Than Before} better_25{Big Jump} welcome_back{Welcome Back} premium_start{Premium Student} premium_3{Premium Season} premium_6{Premium Half Year} premium_12{Premium Year} premium_again{Still Here} premium_quizzes_10{Premium Start} premium_quizzes_50{Premium Power} premium_days_20{Premium Habit} premium_questions_500{Premium Brain} premium_exams_5{Premium Star} other{}}'**
  String badgeName(String badge);

  /// No description provided for @badgeHow.
  ///
  /// In en, this message translates to:
  /// **'{what, select, streak_weeks{Finish a quiz {n} weeks in a row.} study_days{Finish a quiz on {n} different days.} questions{Answer {n} questions.} correct{Get {n} answers right.} exams{{count, plural, =1{Finish 1 exam.} other{Finish {n} exams. The same exam counts once a day.}}} best_score{Get {n}% or more in an exam with at least 20 questions.} perfect_exams{Get 100% in {n} different exams with at least 20 questions.} exam_mode{{count, plural, =1{Finish 1 exam in Exam mode.} other{Finish {n} exams in Exam mode. The same exam counts once a day.}}} exam_mode_50{{count, plural, =1{Get 50% or more in an exam in Exam mode.} other{Get 50% or more in {n} exams in Exam mode. The same exam counts once a day.}}} exam_mode_80{Get 80% or more in {n} exams in Exam mode. The same exam counts once a day.} subjects{Practise {n} different subjects.} subjects_70{Get 70% or more in an exam of {n} different subjects.} one_subject{Answer {n} questions in one subject.} topic_sets{{count, plural, =1{Finish 1 topic practice.} other{Finish {n} topic practices.}}} strong_topics{{count, plural, =1{Get 80% or more in 1 topic, after 20 questions of it in topic practice.} other{Get 80% or more in {n} topics, after 20 questions of each in topic practice.}}} mistake_sets{{count, plural, =1{Finish 1 My mistakes practice.} other{Finish {n} My mistakes practices.}}} early{Finish a quiz between 4 and 7 in the morning.} evening{Finish a quiz between 7 and 10 in the evening.} friday{Finish a quiz on a Friday.} day_questions{Answer {n} questions in one day.} week_days{Finish a quiz on all 7 days of one week, Saturday to Friday.} better_by{Beat your first score in an exam by {n} points.} came_back{Finish a quiz after 14 days or more away.} premium{Become a Premium student.} premium_months{Have Premium for {n} months in total.} premium_payments{Pay for Premium a second time.} premium_quizzes{Finish {n} quizzes while you have Premium.} premium_days{Study on {n} days while you have Premium.} premium_questions{Answer {n} questions while you have Premium.} premium_exams_80{Get 80% or more in {n} different exams while you have Premium.} other{}}'**
  String badgeHow(String what, int count, String n);

  /// No description provided for @badgeGroup.
  ///
  /// In en, this message translates to:
  /// **'{group, select, streak{WEEKLY STREAK} days{STUDY DAYS} questions{QUESTIONS ANSWERED} correct{CORRECT ANSWERS} exams{EXAMS FINISHED} score{BEST SCORE} exam_mode{EXAM MODE} subjects{SUBJECTS} practice{TOPICS AND MISTAKES} special{SPECIAL} premium{PREMIUM} other{}}'**
  String badgeGroup(String group);

  /// No description provided for @badgesTitle.
  ///
  /// In en, this message translates to:
  /// **'Badges'**
  String get badgesTitle;

  /// No description provided for @badgesCount.
  ///
  /// In en, this message translates to:
  /// **'{earned} of {total} badges'**
  String badgesCount(int earned, int total);

  /// No description provided for @badgeProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {target}'**
  String badgeProgress(String done, String target);

  /// No description provided for @badgeEarnedOn.
  ///
  /// In en, this message translates to:
  /// **'Earned on {date}'**
  String badgeEarnedOn(String date);

  /// No description provided for @badgeIsEarned.
  ///
  /// In en, this message translates to:
  /// **'earned'**
  String get badgeIsEarned;

  /// No description provided for @badgeIsNotEarned.
  ///
  /// In en, this message translates to:
  /// **'not earned yet'**
  String get badgeIsNotEarned;

  /// No description provided for @badgeNeedsPremium.
  ///
  /// In en, this message translates to:
  /// **'needs Premium'**
  String get badgeNeedsPremium;

  /// No description provided for @badgeNeedsPremiumBody.
  ///
  /// In en, this message translates to:
  /// **'This badge is for Premium students.'**
  String get badgeNeedsPremiumBody;

  /// No description provided for @newBadges.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You earned a new badge} other{You earned {count} new badges}}'**
  String newBadges(int count);

  /// No description provided for @newBadgeNamed.
  ///
  /// In en, this message translates to:
  /// **'New badge: {name}'**
  String newBadgeNamed(String name);

  /// No description provided for @examCountdownDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{The national exam starts today} =1{1 day to the national exam} other{{count} days to the national exam}}'**
  String examCountdownDays(int count);

  /// No description provided for @examCountdownDate.
  ///
  /// In en, this message translates to:
  /// **'Starts {date}'**
  String examCountdownDate(String date);

  /// No description provided for @scoresLabel.
  ///
  /// In en, this message translates to:
  /// **'SCORES'**
  String get scoresLabel;

  /// No description provided for @averageScore.
  ///
  /// In en, this message translates to:
  /// **'Average'**
  String get averageScore;

  /// No description provided for @quizzesDone.
  ///
  /// In en, this message translates to:
  /// **'Exams done'**
  String get quizzesDone;

  /// No description provided for @lastScores.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Last exam} other{Last {count} exams}}'**
  String lastScores(int count);

  /// No description provided for @subjectsProgressLabel.
  ///
  /// In en, this message translates to:
  /// **'BY SUBJECT'**
  String get subjectsProgressLabel;

  /// No description provided for @weakTopics.
  ///
  /// In en, this message translates to:
  /// **'Weak: {topics}'**
  String weakTopics(String topics);

  /// No description provided for @noWeakTopics.
  ///
  /// In en, this message translates to:
  /// **'No weak topics'**
  String get noWeakTopics;

  /// No description provided for @percentValue.
  ///
  /// In en, this message translates to:
  /// **'{value}%'**
  String percentValue(int value);

  /// No description provided for @studyPlanTitle.
  ///
  /// In en, this message translates to:
  /// **'Study plan'**
  String get studyPlanTitle;

  /// No description provided for @studyPlanPremiumBody.
  ///
  /// In en, this message translates to:
  /// **'A daily goal based on the days left, and the topics to practise first.'**
  String get studyPlanPremiumBody;

  /// No description provided for @studyPlanToday.
  ///
  /// In en, this message translates to:
  /// **'Today: {done} of {goal} questions'**
  String studyPlanToday(int done, int goal);

  /// No description provided for @studyPlanOpen.
  ///
  /// In en, this message translates to:
  /// **'Open plan'**
  String get studyPlanOpen;

  /// No description provided for @dailyGoalLabel.
  ///
  /// In en, this message translates to:
  /// **'DAILY GOAL'**
  String get dailyGoalLabel;

  /// No description provided for @dailyGoalHelp.
  ///
  /// In en, this message translates to:
  /// **'Questions to answer each day.'**
  String get dailyGoalHelp;

  /// No description provided for @suggestedTag.
  ///
  /// In en, this message translates to:
  /// **'SUGGESTED'**
  String get suggestedTag;

  /// No description provided for @goalSuggestedBody.
  ///
  /// In en, this message translates to:
  /// **'Suggested for the days left: {count} a day.'**
  String goalSuggestedBody(int count);

  /// No description provided for @thisWeekLabel.
  ///
  /// In en, this message translates to:
  /// **'THIS WEEK'**
  String get thisWeekLabel;

  /// No description provided for @focusLabel.
  ///
  /// In en, this message translates to:
  /// **'PRACTISE FIRST'**
  String get focusLabel;

  /// No description provided for @focusEmpty.
  ///
  /// In en, this message translates to:
  /// **'No weak topics yet. Keep practising and we will show what to work on.'**
  String get focusEmpty;

  /// No description provided for @nextQuizLabel.
  ///
  /// In en, this message translates to:
  /// **'NEXT EXAM'**
  String get nextQuizLabel;

  /// No description provided for @goalSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Check your internet and try again.'**
  String get goalSaveFailed;

  /// No description provided for @notifyNewContent.
  ///
  /// In en, this message translates to:
  /// **'New exams and solutions'**
  String get notifyNewContent;

  /// No description provided for @notifyNewQuizzes.
  ///
  /// In en, this message translates to:
  /// **'New exam quizzes'**
  String get notifyNewQuizzes;

  /// No description provided for @notifyDailyReminder.
  ///
  /// In en, this message translates to:
  /// **'Daily study reminder'**
  String get notifyDailyReminder;

  /// No description provided for @notifyStreak.
  ///
  /// In en, this message translates to:
  /// **'Streak warning'**
  String get notifyStreak;

  /// No description provided for @notifyStreakSub.
  ///
  /// In en, this message translates to:
  /// **'Friday evening, if no quiz yet this week'**
  String get notifyStreakSub;

  /// No description provided for @reminderTime.
  ///
  /// In en, this message translates to:
  /// **'Reminder time'**
  String get reminderTime;

  /// No description provided for @weekdaySat.
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get weekdaySat;

  /// No description provided for @weekdaySun.
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get weekdaySun;

  /// No description provided for @weekdayMon.
  ///
  /// In en, this message translates to:
  /// **'M'**
  String get weekdayMon;

  /// No description provided for @weekdayTue.
  ///
  /// In en, this message translates to:
  /// **'T'**
  String get weekdayTue;

  /// No description provided for @weekdayWed.
  ///
  /// In en, this message translates to:
  /// **'W'**
  String get weekdayWed;

  /// No description provided for @weekdayThu.
  ///
  /// In en, this message translates to:
  /// **'T'**
  String get weekdayThu;

  /// No description provided for @weekdayFri.
  ///
  /// In en, this message translates to:
  /// **'F'**
  String get weekdayFri;

  /// No description provided for @openNotification.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get openNotification;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @notificationsNew.
  ///
  /// In en, this message translates to:
  /// **'Notifications, new'**
  String get notificationsNew;

  /// No description provided for @noNotifications.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet'**
  String get noNotifications;

  /// No description provided for @noNotificationsBody.
  ///
  /// In en, this message translates to:
  /// **'News about exams, new papers and your reminders will show here.'**
  String get noNotificationsBody;

  /// No description provided for @countExams.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 exam} other{{count} exams}}'**
  String countExams(int count);

  /// No description provided for @countPapers.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 paper} other{{count} papers}}'**
  String countPapers(int count);

  /// No description provided for @countBooks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book} other{{count} books}}'**
  String countBooks(int count);

  /// No description provided for @countQuizzes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 quiz} other{{count} quizzes}}'**
  String countQuizzes(int count);

  /// No description provided for @featureOffTitle.
  ///
  /// In en, this message translates to:
  /// **'Turned off for now'**
  String get featureOffTitle;

  /// No description provided for @featureOffBody.
  ///
  /// In en, this message translates to:
  /// **'This part of the app is paused. Please check again later.'**
  String get featureOffBody;

  /// No description provided for @purchasesPausedTitle.
  ///
  /// In en, this message translates to:
  /// **'Buying Premium is paused'**
  String get purchasesPausedTitle;

  /// No description provided for @purchasesPausedBody.
  ///
  /// In en, this message translates to:
  /// **'You cannot buy Premium in the app right now. Premium you already have keeps working.'**
  String get purchasesPausedBody;

  /// No description provided for @downloadsPaused.
  ///
  /// In en, this message translates to:
  /// **'New downloads are paused for now. Files already on your phone still open.'**
  String get downloadsPaused;

  /// No description provided for @signInBlocked.
  ///
  /// In en, this message translates to:
  /// **'This account is blocked. Contact support if you think this is a mistake.'**
  String get signInBlocked;

  /// No description provided for @signInConflict.
  ///
  /// In en, this message translates to:
  /// **'This email is linked to a different Google account. Contact support.'**
  String get signInConflict;

  /// No description provided for @paymentInProgress.
  ///
  /// In en, this message translates to:
  /// **'Please wait a few minutes before you pay again.'**
  String get paymentInProgress;

  /// No description provided for @tooManyPayments.
  ///
  /// In en, this message translates to:
  /// **'Too many payment attempts. Please try again in 30 minutes.'**
  String get tooManyPayments;

  /// No description provided for @priceChanged.
  ///
  /// In en, this message translates to:
  /// **'The price has changed. Nothing was paid. Check the new price, then pay again.'**
  String get priceChanged;

  /// No description provided for @premiumFull.
  ///
  /// In en, this message translates to:
  /// **'You already have Premium for many years. You do not need to pay again.'**
  String get premiumFull;

  /// No description provided for @planYearlySub.
  ///
  /// In en, this message translates to:
  /// **'12 months, paid once'**
  String get planYearlySub;

  /// No description provided for @planSeason.
  ///
  /// In en, this message translates to:
  /// **'Exam season'**
  String get planSeason;

  /// No description provided for @planSeasonSub.
  ///
  /// In en, this message translates to:
  /// **'3 months, paid once'**
  String get planSeasonSub;

  /// No description provided for @tabTopics.
  ///
  /// In en, this message translates to:
  /// **'Topics'**
  String get tabTopics;

  /// No description provided for @tabMistakes.
  ///
  /// In en, this message translates to:
  /// **'My mistakes'**
  String get tabMistakes;

  /// No description provided for @tabSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get tabSaved;

  /// No description provided for @saveQuestion.
  ///
  /// In en, this message translates to:
  /// **'Save question'**
  String get saveQuestion;

  /// No description provided for @unsaveQuestion.
  ///
  /// In en, this message translates to:
  /// **'Remove from Saved'**
  String get unsaveQuestion;

  /// No description provided for @savedFirst.
  ///
  /// In en, this message translates to:
  /// **'Saved. Find it in the Saved tab of this subject.'**
  String get savedFirst;

  /// No description provided for @savedRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed from Saved'**
  String get savedRemoved;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @savedHelp.
  ///
  /// In en, this message translates to:
  /// **'Questions stay here until you take them out.'**
  String get savedHelp;

  /// No description provided for @savedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No saved questions'**
  String get savedEmpty;

  /// No description provided for @savedEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Tap the bookmark on a question to study it again later.'**
  String get savedEmptyBody;

  /// No description provided for @signInToSaved.
  ///
  /// In en, this message translates to:
  /// **'Sign in to save questions and study them again later.'**
  String get signInToSaved;

  /// No description provided for @savedGateTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep questions for later'**
  String get savedGateTitle;

  /// No description provided for @savedGateBody.
  ///
  /// In en, this message translates to:
  /// **'Save any question with the bookmark, and practise your saved questions before the exam.'**
  String get savedGateBody;

  /// No description provided for @savedLocked.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 saved question is in a Premium exam} other{{count} saved questions are in Premium exams}}'**
  String savedLocked(int count);

  /// No description provided for @savedOffline.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more needs internet the first time} other{{count} more need internet the first time}}'**
  String savedOffline(int count);

  /// No description provided for @countQuestions.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question} other{{count} questions}}'**
  String countQuestions(int count);

  /// No description provided for @tryFree.
  ///
  /// In en, this message translates to:
  /// **'Try {count} free'**
  String tryFree(int count);

  /// No description provided for @bestPercent.
  ///
  /// In en, this message translates to:
  /// **'Best {percent}%'**
  String bestPercent(int percent);

  /// No description provided for @practiseEveryYear.
  ///
  /// In en, this message translates to:
  /// **'Practise every year'**
  String get practiseEveryYear;

  /// No description provided for @practiseEveryYearBody.
  ///
  /// In en, this message translates to:
  /// **'Premium opens all exams, topics and My mistakes.'**
  String get practiseEveryYearBody;

  /// No description provided for @downloadAllPdfs.
  ///
  /// In en, this message translates to:
  /// **'Download all PDFs · {size}'**
  String downloadAllPdfs(String size);

  /// No description provided for @seePremium.
  ///
  /// In en, this message translates to:
  /// **'See Premium'**
  String get seePremium;

  /// No description provided for @fromPrice.
  ///
  /// In en, this message translates to:
  /// **'From {price} a month'**
  String fromPrice(String price);

  /// No description provided for @topicsGateTitle.
  ///
  /// In en, this message translates to:
  /// **'Practise one topic at a time'**
  String get topicsGateTitle;

  /// No description provided for @topicsGateBody.
  ///
  /// In en, this message translates to:
  /// **'Real exam questions from every year, grouped by topic, so you can work on your weak ones first.'**
  String get topicsGateBody;

  /// No description provided for @mistakesGateTitle.
  ///
  /// In en, this message translates to:
  /// **'Fix your mistakes'**
  String get mistakesGateTitle;

  /// No description provided for @mistakesGateBody.
  ///
  /// In en, this message translates to:
  /// **'Every question you get wrong is saved here, so you can try it again until you get it right.'**
  String get mistakesGateBody;

  /// No description provided for @progressGateTitle.
  ///
  /// In en, this message translates to:
  /// **'See your progress'**
  String get progressGateTitle;

  /// No description provided for @progressGateBody.
  ///
  /// In en, this message translates to:
  /// **'Your scores over time and your weak topics.'**
  String get progressGateBody;

  /// No description provided for @practiseFirst.
  ///
  /// In en, this message translates to:
  /// **'PRACTISE FIRST'**
  String get practiseFirst;

  /// No description provided for @otherTopics.
  ///
  /// In en, this message translates to:
  /// **'OTHER TOPICS'**
  String get otherTopics;

  /// No description provided for @topicsLabel.
  ///
  /// In en, this message translates to:
  /// **'TOPICS'**
  String get topicsLabel;

  /// No description provided for @mistakesHelp.
  ///
  /// In en, this message translates to:
  /// **'Answer a question right and it leaves this list.'**
  String get mistakesHelp;

  /// No description provided for @mistakesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No mistakes to fix'**
  String get mistakesEmpty;

  /// No description provided for @mistakesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Questions you get wrong in an exam quiz are saved here.'**
  String get mistakesEmptyBody;

  /// No description provided for @signInToMistakes.
  ///
  /// In en, this message translates to:
  /// **'Sign in to save your mistakes and try them again.'**
  String get signInToMistakes;

  /// No description provided for @practiseCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Practise 1 question} other{Practise {count} questions}}'**
  String practiseCount(int count);

  /// No description provided for @andMore.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{And 1 more} other{And {count} more}}'**
  String andMore(int count);

  /// No description provided for @questionSource.
  ///
  /// In en, this message translates to:
  /// **'{year}, question {number}'**
  String questionSource(String year, int number);

  /// No description provided for @questionNumber.
  ///
  /// In en, this message translates to:
  /// **'question {number}'**
  String questionNumber(int number);

  /// No description provided for @offlineDownload.
  ///
  /// In en, this message translates to:
  /// **'Download for offline'**
  String get offlineDownload;

  /// No description provided for @offlineAll.
  ///
  /// In en, this message translates to:
  /// **'All quizzes in {subject}, {size}'**
  String offlineAll(String subject, String size);

  /// No description provided for @offlineDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading {subject}'**
  String offlineDownloading(String subject);

  /// No description provided for @offlineSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone'**
  String get offlineSaved;

  /// No description provided for @offlineSavedBody.
  ///
  /// In en, this message translates to:
  /// **'Your quizzes work without internet'**
  String get offlineSavedBody;

  /// No description provided for @offlineFailed.
  ///
  /// In en, this message translates to:
  /// **'Download stopped. Tap to try again.'**
  String get offlineFailed;

  /// No description provided for @offlineSubjects.
  ///
  /// In en, this message translates to:
  /// **'SUBJECTS'**
  String get offlineSubjects;

  /// No description provided for @offlineFiles.
  ///
  /// In en, this message translates to:
  /// **'PDF FILES'**
  String get offlineFiles;

  /// No description provided for @offlineNone.
  ///
  /// In en, this message translates to:
  /// **'No subject saved yet. Open a subject and tap Download for offline.'**
  String get offlineNone;

  /// No description provided for @offlineDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {subject}?'**
  String offlineDeleteTitle(String subject);

  /// No description provided for @offlineDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Its quizzes will need internet again. Your scores stay.'**
  String get offlineDeleteBody;

  /// No description provided for @deleteNamed.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}'**
  String deleteNamed(String name);

  /// No description provided for @noInternetTitle.
  ///
  /// In en, this message translates to:
  /// **'You have no internet.'**
  String get noInternetTitle;

  /// No description provided for @noInternetBody.
  ///
  /// In en, this message translates to:
  /// **'Subjects you saved still work. To save one, open it with internet and tap Download for offline.'**
  String get noInternetBody;

  /// No description provided for @goToDownloads.
  ///
  /// In en, this message translates to:
  /// **'Go to Downloads'**
  String get goToDownloads;

  /// No description provided for @nationalExam.
  ///
  /// In en, this message translates to:
  /// **'National exam {year}'**
  String nationalExam(String year);

  /// No description provided for @hoursCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String hoursCount(int count);

  /// No description provided for @hoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String hoursMinutes(int hours, int minutes);

  /// No description provided for @sectionQuiz.
  ///
  /// In en, this message translates to:
  /// **'QUIZ'**
  String get sectionQuiz;

  /// No description provided for @sectionQuizPremium.
  ///
  /// In en, this message translates to:
  /// **'QUIZ · PREMIUM'**
  String get sectionQuizPremium;

  /// No description provided for @sectionPapers.
  ///
  /// In en, this message translates to:
  /// **'PAPERS'**
  String get sectionPapers;

  /// No description provided for @practiceCardBody.
  ///
  /// In en, this message translates to:
  /// **'See the answer and the steps after each question.'**
  String get practiceCardBody;

  /// No description provided for @examCard.
  ///
  /// In en, this message translates to:
  /// **'Exam mode'**
  String get examCard;

  /// No description provided for @examCardBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question} other{All {count} questions}} in {time}, like the real exam. Your score comes at the end.'**
  String examCardBody(int count, String time);

  /// No description provided for @examCardBodyNoTime.
  ///
  /// In en, this message translates to:
  /// **'All the questions, like the real exam. Your score comes at the end.'**
  String get examCardBodyNoTime;

  /// No description provided for @continueFrom.
  ///
  /// In en, this message translates to:
  /// **'Continue from question {number}'**
  String continueFrom(int number);

  /// No description provided for @tryFreeQuestions.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Try 1 question free} other{Try {count} questions free}}'**
  String tryFreeQuestions(int count);

  /// No description provided for @usedFree.
  ///
  /// In en, this message translates to:
  /// **'You used your free questions'**
  String get usedFree;

  /// No description provided for @bestScoreLong.
  ///
  /// In en, this message translates to:
  /// **'Best score {correct} / {total}'**
  String bestScoreLong(int correct, int total);

  /// No description provided for @readExam.
  ///
  /// In en, this message translates to:
  /// **'Read exam'**
  String get readExam;

  /// No description provided for @readExamBody.
  ///
  /// In en, this message translates to:
  /// **'The original paper, PDF'**
  String get readExamBody;

  /// No description provided for @solutionsBody.
  ///
  /// In en, this message translates to:
  /// **'Every question solved, PDF'**
  String get solutionsBody;

  /// No description provided for @examGone.
  ///
  /// In en, this message translates to:
  /// **'This exam is not in the app any more.'**
  String get examGone;

  /// No description provided for @practiceAt.
  ///
  /// In en, this message translates to:
  /// **'Practice, question {number} of {total}'**
  String practiceAt(int number, int total);

  /// No description provided for @freeQuestionOf.
  ///
  /// In en, this message translates to:
  /// **'Free question {number} of {total}'**
  String freeQuestionOf(int number, int total);

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @answersButton.
  ///
  /// In en, this message translates to:
  /// **'Answers'**
  String get answersButton;

  /// No description provided for @yourAnswers.
  ///
  /// In en, this message translates to:
  /// **'Your answers'**
  String get yourAnswers;

  /// No description provided for @rightWrongLeft.
  ///
  /// In en, this message translates to:
  /// **'{right} right · {wrong} wrong · {left} left'**
  String rightWrongLeft(int right, int wrong, int left);

  /// No description provided for @answeredLeft.
  ///
  /// In en, this message translates to:
  /// **'{answered} answered · {left} left'**
  String answeredLeft(int answered, int left);

  /// No description provided for @yourAnswersHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a question to see it again.'**
  String get yourAnswersHint;

  /// No description provided for @yourAnswersExamHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a question to see or change your answer. Right and wrong show at the end.'**
  String get yourAnswersExamHint;

  /// No description provided for @goToQuestion.
  ///
  /// In en, this message translates to:
  /// **'Go to question {number}'**
  String goToQuestion(int number);

  /// No description provided for @cellChose.
  ///
  /// In en, this message translates to:
  /// **'Question {number}. You chose {letter}.'**
  String cellChose(int number, String letter);

  /// No description provided for @cellRight.
  ///
  /// In en, this message translates to:
  /// **'Right.'**
  String get cellRight;

  /// No description provided for @cellWrong.
  ///
  /// In en, this message translates to:
  /// **'Wrong.'**
  String get cellWrong;

  /// No description provided for @cellOpen.
  ///
  /// In en, this message translates to:
  /// **'Question {number}. Not answered.'**
  String cellOpen(int number);

  /// No description provided for @correctDot.
  ///
  /// In en, this message translates to:
  /// **'Correct.'**
  String get correctDot;

  /// No description provided for @notQuiteAnswer.
  ///
  /// In en, this message translates to:
  /// **'Not quite. The answer is {letter}.'**
  String notQuiteAnswer(String letter);

  /// No description provided for @stepLabel.
  ///
  /// In en, this message translates to:
  /// **'Step {number}'**
  String stepLabel(int number);

  /// No description provided for @pictureOf.
  ///
  /// In en, this message translates to:
  /// **'Picture for the question'**
  String get pictureOf;

  /// No description provided for @pictureFailed.
  ///
  /// In en, this message translates to:
  /// **'The picture did not load. Tap to try again.'**
  String get pictureFailed;

  /// No description provided for @savedAnswers.
  ///
  /// In en, this message translates to:
  /// **'Your answers are saved on this phone.'**
  String get savedAnswers;

  /// No description provided for @reportTitle.
  ///
  /// In en, this message translates to:
  /// **'Report a mistake'**
  String get reportTitle;

  /// No description provided for @reportBody.
  ///
  /// In en, this message translates to:
  /// **'What is wrong with this question?'**
  String get reportBody;

  /// No description provided for @reportAnswer.
  ///
  /// In en, this message translates to:
  /// **'The answer is wrong'**
  String get reportAnswer;

  /// No description provided for @reportUnclear.
  ///
  /// In en, this message translates to:
  /// **'The question is not clear'**
  String get reportUnclear;

  /// No description provided for @reportPicture.
  ///
  /// In en, this message translates to:
  /// **'The picture or formula is wrong'**
  String get reportPicture;

  /// No description provided for @reportOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get reportOther;

  /// No description provided for @reportThanks.
  ///
  /// In en, this message translates to:
  /// **'Thank you. We will check this question.'**
  String get reportThanks;

  /// No description provided for @reportLater.
  ///
  /// In en, this message translates to:
  /// **'Saved. We send it when you have internet.'**
  String get reportLater;

  /// No description provided for @score.
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get score;

  /// No description provided for @resultGood.
  ///
  /// In en, this message translates to:
  /// **'Good work.'**
  String get resultGood;

  /// No description provided for @resultTopic.
  ///
  /// In en, this message translates to:
  /// **'{topic} needs the most practice.'**
  String resultTopic(String topic);

  /// No description provided for @byTopic.
  ///
  /// In en, this message translates to:
  /// **'BY TOPIC'**
  String get byTopic;

  /// No description provided for @toFix.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question to fix} other{{count} questions to fix}}'**
  String toFix(int count);

  /// No description provided for @toFixBody.
  ///
  /// In en, this message translates to:
  /// **'Saved in My mistakes'**
  String get toFixBody;

  /// No description provided for @seeAnswers.
  ///
  /// In en, this message translates to:
  /// **'See answers'**
  String get seeAnswers;

  /// No description provided for @allAnswers.
  ///
  /// In en, this message translates to:
  /// **'All answers'**
  String get allAnswers;

  /// No description provided for @rightWrong.
  ///
  /// In en, this message translates to:
  /// **'{right} right · {wrong} wrong'**
  String rightWrong(int right, int wrong);

  /// No description provided for @answerIs.
  ///
  /// In en, this message translates to:
  /// **'Answer: {answer}'**
  String answerIs(String answer);

  /// No description provided for @sentLater.
  ///
  /// In en, this message translates to:
  /// **'Saved. Your score is sent when you have internet.'**
  String get sentLater;

  /// No description provided for @offerTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You finished your free question.} other{You finished your {count} free questions.}}'**
  String offerTitle(int count);

  /// No description provided for @offerScore.
  ///
  /// In en, this message translates to:
  /// **'You got {right} of {total} right.'**
  String offerScore(int right, int total);

  /// No description provided for @offerBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Premium opens every exam of every year.} =1{This exam has 1 more question. Premium opens it, and every other year.} other{This exam has {count} more questions. Premium opens all of them, and every other year.}}'**
  String offerBody(int count);

  /// No description provided for @offerSeason.
  ///
  /// In en, this message translates to:
  /// **'Exam season plan'**
  String get offerSeason;

  /// No description provided for @offerYearly.
  ///
  /// In en, this message translates to:
  /// **'Yearly plan'**
  String get offerYearly;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @mixedExam.
  ///
  /// In en, this message translates to:
  /// **'Mixed exam'**
  String get mixedExam;

  /// No description provided for @mixedExamCard.
  ///
  /// In en, this message translates to:
  /// **'A new exam with questions from every year'**
  String get mixedExamCard;

  /// No description provided for @mixedExamFrom.
  ///
  /// In en, this message translates to:
  /// **'Questions from {count} exams, {from} to {to}'**
  String mixedExamFrom(int count, String from, String to);

  /// No description provided for @mixedLength.
  ///
  /// In en, this message translates to:
  /// **'CHOOSE THE LENGTH'**
  String get mixedLength;

  /// No description provided for @mixedFull.
  ///
  /// In en, this message translates to:
  /// **'Full exam'**
  String get mixedFull;

  /// No description provided for @mixedShort.
  ///
  /// In en, this message translates to:
  /// **'Short exam'**
  String get mixedShort;

  /// No description provided for @mixedBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 question} other{{count} questions}} in {time}'**
  String mixedBody(int count, String time);

  /// No description provided for @mixedHelp.
  ///
  /// In en, this message translates to:
  /// **'Each try has other questions, until you have had them all. Your score comes at the end.'**
  String get mixedHelp;

  /// No description provided for @mixedMissing.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 exam is not on this phone, so its questions are left out.} other{{count} exams are not on this phone, so their questions are left out.}} Connect to the internet to add them.'**
  String mixedMissing(int count);

  /// No description provided for @mixedGateTitle.
  ///
  /// In en, this message translates to:
  /// **'A new exam every time'**
  String get mixedGateTitle;

  /// No description provided for @mixedGateBody.
  ///
  /// In en, this message translates to:
  /// **'Questions from the exams of every year, mixed into one timed exam like the real one.'**
  String get mixedGateBody;

  /// No description provided for @mixedLabel.
  ///
  /// In en, this message translates to:
  /// **'MIXED EXAM'**
  String get mixedLabel;

  /// No description provided for @inviteTitle.
  ///
  /// In en, this message translates to:
  /// **'Invite friends'**
  String get inviteTitle;

  /// No description provided for @inviteRowValue.
  ///
  /// In en, this message translates to:
  /// **'Get free days'**
  String get inviteRowValue;

  /// No description provided for @inviteHeroSame.
  ///
  /// In en, this message translates to:
  /// **'You both get {days, plural, =1{1 free Premium day} other{{days} free Premium days}}'**
  String inviteHeroSame(int days);

  /// No description provided for @inviteHeroDiffer.
  ///
  /// In en, this message translates to:
  /// **'You get {days, plural, =1{1 day} other{{days} days}}, your friend gets {friendDays, plural, =1{1 day} other{{friendDays} days}}'**
  String inviteHeroDiffer(int days, int friendDays);

  /// No description provided for @inviteBody.
  ///
  /// In en, this message translates to:
  /// **'Your friend opens your link and signs in.'**
  String get inviteBody;

  /// No description provided for @inviteBodyQuestions.
  ///
  /// In en, this message translates to:
  /// **'Your friend opens your link, signs in and answers {questions, plural, =1{1 question} other{{questions} questions}}.'**
  String inviteBodyQuestions(int questions);

  /// No description provided for @inviteAllEarned.
  ///
  /// In en, this message translates to:
  /// **'You earned all {days, plural, =1{1 day} other{{days} days}}'**
  String inviteAllEarned(int days);

  /// No description provided for @inviteAllEarnedBody.
  ///
  /// In en, this message translates to:
  /// **'You can still share your link. Each new friend gets {days, plural, =1{1 day} other{{days} days}} of Premium free.'**
  String inviteAllEarnedBody(int days);

  /// No description provided for @inviteShare.
  ///
  /// In en, this message translates to:
  /// **'Share my link'**
  String get inviteShare;

  /// No description provided for @inviteCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get inviteCopy;

  /// No description provided for @inviteCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get inviteCopied;

  /// No description provided for @invitePictures.
  ///
  /// In en, this message translates to:
  /// **'Pictures'**
  String get invitePictures;

  /// No description provided for @inviteDaysEarned.
  ///
  /// In en, this message translates to:
  /// **'DAYS EARNED'**
  String get inviteDaysEarned;

  /// No description provided for @inviteEarnedOf.
  ///
  /// In en, this message translates to:
  /// **'{earned} of {max}'**
  String inviteEarnedOf(int earned, int max);

  /// No description provided for @inviteJoined.
  ///
  /// In en, this message translates to:
  /// **'Friends joined'**
  String get inviteJoined;

  /// No description provided for @inviteFinished.
  ///
  /// In en, this message translates to:
  /// **'Answered {questions, plural, =1{1 question} other{{questions} questions}}'**
  String inviteFinished(int questions);

  /// No description provided for @inviteSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in first, so the free days go to your account.'**
  String get inviteSignIn;

  /// No description provided for @inviteHow.
  ///
  /// In en, this message translates to:
  /// **'How it works'**
  String get inviteHow;

  /// No description provided for @inviteHow1.
  ///
  /// In en, this message translates to:
  /// **'Share your link'**
  String get inviteHow1;

  /// No description provided for @inviteHow1Body.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp, Facebook, SMS or any other app.'**
  String get inviteHow1Body;

  /// No description provided for @inviteHow2.
  ///
  /// In en, this message translates to:
  /// **'Your friend joins'**
  String get inviteHow2;

  /// No description provided for @inviteHow2Body.
  ///
  /// In en, this message translates to:
  /// **'They open your link, get the app and sign in with Google.'**
  String get inviteHow2Body;

  /// No description provided for @inviteHow2BodyQuestions.
  ///
  /// In en, this message translates to:
  /// **'They open your link, get the app, sign in with Google and answer {questions, plural, =1{1 question} other{{questions} questions}}.'**
  String inviteHow2BodyQuestions(int questions);

  /// No description provided for @inviteHow3.
  ///
  /// In en, this message translates to:
  /// **'Premium turns on'**
  String get inviteHow3;

  /// No description provided for @inviteHow3Body.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day} other{{days} days}} for you, {friendDays, plural, =1{1 day} other{{friendDays} days}} for your friend.'**
  String inviteHow3Body(int days, int friendDays);

  /// No description provided for @inviteRules.
  ///
  /// In en, this message translates to:
  /// **'For students who are new to Dugsi Sare.'**
  String get inviteRules;

  /// No description provided for @inviteRulesMax.
  ///
  /// In en, this message translates to:
  /// **'For students who are new to Dugsi Sare. You can earn up to {days, plural, =1{1 day} other{{days} days}}.'**
  String inviteRulesMax(int days);

  /// No description provided for @inviteCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Invite a friend'**
  String get inviteCardTitle;

  /// No description provided for @inviteCardSame.
  ///
  /// In en, this message translates to:
  /// **'You both get {days, plural, =1{1 day} other{{days} days}} of Premium free'**
  String inviteCardSame(int days);

  /// No description provided for @inviteCardDiffer.
  ///
  /// In en, this message translates to:
  /// **'You get {days, plural, =1{1 day} other{{days} days}} of Premium free'**
  String inviteCardDiffer(int days);

  /// No description provided for @inviteWaitingTitle.
  ///
  /// In en, this message translates to:
  /// **'Answer {questions, plural, =1{1 question} other{{questions} questions}} to get {days, plural, =1{1 day} other{{days} days}} of Premium'**
  String inviteWaitingTitle(int questions, int days);

  /// No description provided for @inviteWaitingCount.
  ///
  /// In en, this message translates to:
  /// **'{done} of {questions} answered'**
  String inviteWaitingCount(int done, int questions);

  /// No description provided for @inviteStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Share a picture'**
  String get inviteStatusTitle;

  /// No description provided for @inviteStatusBody.
  ///
  /// In en, this message translates to:
  /// **'For your Status or Story. Your link is added for you.'**
  String get inviteStatusBody;

  /// No description provided for @inviteNoPictures.
  ///
  /// In en, this message translates to:
  /// **'Could not load the pictures.'**
  String get inviteNoPictures;

  /// No description provided for @inviteSharePicture.
  ///
  /// In en, this message translates to:
  /// **'Share this picture'**
  String get inviteSharePicture;

  /// No description provided for @invitedTitle.
  ///
  /// In en, this message translates to:
  /// **'A friend invited you'**
  String get invitedTitle;

  /// No description provided for @invitedBodySame.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google. You both get {days, plural, =1{1 day} other{{days} days}} of Premium free.'**
  String invitedBodySame(int days);

  /// No description provided for @invitedBodyDiffer.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google. You get {days, plural, =1{1 day} other{{days} days}} of Premium free.'**
  String invitedBodyDiffer(int days);

  /// No description provided for @invitedBodyQuestions.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google and answer {questions, plural, =1{1 question} other{{questions} questions}}. Then you get {days, plural, =1{1 day} other{{days} days}} of Premium free.'**
  String invitedBodyQuestions(int questions, int days);

  /// No description provided for @inviteRewardTitle.
  ///
  /// In en, this message translates to:
  /// **'You have {days, plural, =1{1 day} other{{days} days}} of Premium'**
  String inviteRewardTitle(int days);

  /// No description provided for @inviteRewardUntil.
  ///
  /// In en, this message translates to:
  /// **'It is on now, until {date}.'**
  String inviteRewardUntil(String date);

  /// No description provided for @inviteRewardNow.
  ///
  /// In en, this message translates to:
  /// **'It is on now.'**
  String get inviteRewardNow;

  /// No description provided for @inviteRewardFriend.
  ///
  /// In en, this message translates to:
  /// **'Your friend got {days, plural, =1{1 day} other{{days} days}} too.'**
  String inviteRewardFriend(int days);

  /// No description provided for @inviteStart.
  ///
  /// In en, this message translates to:
  /// **'Start using Premium'**
  String get inviteStart;

  /// No description provided for @inviteMyFriends.
  ///
  /// In en, this message translates to:
  /// **'Invite my friends'**
  String get inviteMyFriends;

  /// No description provided for @inviteOldTitle.
  ///
  /// In en, this message translates to:
  /// **'This invite is for new students'**
  String get inviteOldTitle;

  /// No description provided for @inviteOldBody.
  ///
  /// In en, this message translates to:
  /// **'You already have Dugsi Sare. You can invite your own friends and get free Premium days.'**
  String get inviteOldBody;

  /// No description provided for @inviteSamePhoneBody.
  ///
  /// In en, this message translates to:
  /// **'Dugsi Sare was used on this phone before. You can invite your own friends and get free Premium days.'**
  String get inviteSamePhoneBody;

  /// No description provided for @inviteOwnTitle.
  ///
  /// In en, this message translates to:
  /// **'This is your own link'**
  String get inviteOwnTitle;

  /// No description provided for @inviteOwnBody.
  ///
  /// In en, this message translates to:
  /// **'Send it to a friend. You both get free Premium days when they join.'**
  String get inviteOwnBody;

  /// No description provided for @inviteWhoTitle.
  ///
  /// In en, this message translates to:
  /// **'Did a friend invite you?'**
  String get inviteWhoTitle;

  /// No description provided for @inviteWhoBody.
  ///
  /// In en, this message translates to:
  /// **'Open their link again and tap \"Open the app\". Then you get {days, plural, =1{1 day} other{{days} days}} of Premium free.'**
  String inviteWhoBody(int days);

  /// No description provided for @inviteWhoNo.
  ///
  /// In en, this message translates to:
  /// **'No, go on'**
  String get inviteWhoNo;

  /// No description provided for @challengeTitle.
  ///
  /// In en, this message translates to:
  /// **'Share my result'**
  String get challengeTitle;

  /// No description provided for @challengeBody.
  ///
  /// In en, this message translates to:
  /// **'Ask your friends to beat it'**
  String get challengeBody;

  /// No description provided for @challengeScore.
  ///
  /// In en, this message translates to:
  /// **'{correct} of {total}'**
  String challengeScore(int correct, int total);

  /// No description provided for @challengeIn.
  ///
  /// In en, this message translates to:
  /// **'in {exam}'**
  String challengeIn(String exam);

  /// No description provided for @challengeAsk.
  ///
  /// In en, this message translates to:
  /// **'Can you beat me?'**
  String get challengeAsk;

  /// No description provided for @shareExamText.
  ///
  /// In en, this message translates to:
  /// **'{exam} on Dugsi Sare: all the questions, with the steps to every answer. {link}'**
  String shareExamText(String exam, String link);

  /// No description provided for @shareExam.
  ///
  /// In en, this message translates to:
  /// **'Share this exam'**
  String get shareExam;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
