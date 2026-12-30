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
  String get splashTagline => 'GRADES 8 TO 12 · EXAM PREPARATION';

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
      'Exam papers for every subject in your grade, newest year first.';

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
  String get signInHeadline => 'Prepare for\nexams, calmly.';

  @override
  String get signInBody =>
      'Everything for your exams in one quiet place. No ads.';

  @override
  String get signInPoint1 => 'Past exam papers';

  @override
  String get signInPoint1Sub => 'Every subject in your grade';

  @override
  String get signInPoint2 => 'Textbooks';

  @override
  String get signInPoint2Sub => 'Student books and guides, Grades 8 to 12';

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
  String get navDownloads => 'Downloads';

  @override
  String get navProfile => 'Profile';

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
  String get gradeLabel => 'GRADE';

  @override
  String get gradePick => 'Pick your grade';

  @override
  String get gradeChange => 'Change grade';

  @override
  String get gradeQuestion => 'Which grade are you in?';

  @override
  String get gradeQuestionBody =>
      'You see the subjects of your grade. You can change it later in Profile.';

  @override
  String get welcomeGradesOffline =>
      'No internet right now. Tap Next, and pick your grade on Home later.';

  @override
  String get welcomeGradesSoon =>
      'Papers and books are coming soon. Tap Next, and pick your grade on Home later.';

  @override
  String get welcomeGradeMissing =>
      'Your grade is not in the list? It will be here when it has papers or books.';

  @override
  String get regionLabel => 'REGION';

  @override
  String get regionPick => 'Pick your region';

  @override
  String get regionQuestion => 'Which region are you from?';

  @override
  String get regionQuestionBody => 'You can change it later in Profile.';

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
  String get downloadNoSpace =>
      'Your phone is full. Free some space, then tap to try again.';

  @override
  String get premiumRequired => 'This is a Premium file.';

  @override
  String get quizPremiumRequired => 'This quiz is for Premium members.';

  @override
  String get signInToQuiz => 'Sign in to take quizzes';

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
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0 · $size';
  }

  @override
  String downloadsOtherGrades(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count files from other grades are hidden. Change your grade to see them.',
      one: '1 file from another grade is hidden. Change your grade to see it.',
    );
    return '$_temp0';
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

  @override
  String get premiumKicker => 'DUGSI SARE PREMIUM';

  @override
  String get premiumHeadline => 'Everything for the national exam.';

  @override
  String get premiumBenefit1 => 'Every past exam paper';

  @override
  String get premiumBenefit2 => 'All textbooks';

  @override
  String get premiumBenefit3 => 'All quizzes, with timer and score';

  @override
  String get premiumBenefit4 => 'Download anything to read offline';

  @override
  String get planYearly => 'Yearly';

  @override
  String get planMonthly => 'Monthly';

  @override
  String get planGift => 'Gift';

  @override
  String planSave(int percent) {
    return 'Save $percent%';
  }

  @override
  String planYearlySub(String perMonth) {
    return '$perMonth a month, paid once a year';
  }

  @override
  String get planMonthlySub => 'Paid once a month';

  @override
  String get walletNumber => 'Wallet number';

  @override
  String get walletNumberHint => '61 234 5678';

  @override
  String get walletNumberInvalid =>
      'Enter your 9-digit wallet number, like 61 234 5678.';

  @override
  String payWith(String price) {
    return 'Pay $price with WaafiPay';
  }

  @override
  String get payFooter =>
      'Approve the prompt on your phone. Premium does not renew by itself.';

  @override
  String get payWaiting => 'Approve the payment on your phone…';

  @override
  String get payFailedGeneric =>
      'The payment did not go through. Please try again.';

  @override
  String get paySuccessTitle => 'You have Premium';

  @override
  String get payPendingTitle => 'Waiting for WaafiPay';

  @override
  String get payPendingBody =>
      'We have not heard back yet. If you approved it, Premium turns on soon. You were not charged twice.';

  @override
  String get checkAgain => 'Check again';

  @override
  String get restore => 'Restore';

  @override
  String get restoreNone => 'No active Premium found for this account.';

  @override
  String get signInToPay => 'Sign in to pay';

  @override
  String get premiumActive => 'Premium';

  @override
  String premiumEnds(String date) {
    return 'Ends $date';
  }

  @override
  String get premiumAddTime => 'Pay again to add more time.';

  @override
  String get getPremium => 'Get Premium';

  @override
  String getPremiumSub(String monthly, String yearly) {
    return '$monthly a month or $yearly a year';
  }

  @override
  String premiumEndsInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Your Premium ends in $days days',
      one: 'Your Premium ends tomorrow',
    );
    return '$_temp0';
  }

  @override
  String get premiumEndsToday => 'Your Premium ends today';

  @override
  String get renew => 'Renew';

  @override
  String get paymentHistory => 'Payment history';

  @override
  String get noPayments => 'No payments yet';

  @override
  String get receiptTitle => 'Receipt';

  @override
  String get statusPaid => 'Paid';

  @override
  String get statusFailed => 'Failed';

  @override
  String get statusPending => 'Waiting';

  @override
  String get statusExpired => 'Not completed';

  @override
  String get receiptPlan => 'Plan';

  @override
  String get receiptAmount => 'Amount';

  @override
  String get receiptStatus => 'Status';

  @override
  String get receiptWallet => 'Wallet';

  @override
  String get receiptReference => 'Reference';

  @override
  String get receiptTransaction => 'WaafiPay transaction';

  @override
  String get receiptDate => 'Date';

  @override
  String get receiptPeriod => 'Premium period';

  @override
  String receiptPeriodValue(String start, String end) {
    return '$start to $end';
  }

  @override
  String get noPaymentsBody => 'Your WaafiPay receipts will show here.';

  @override
  String get updateTitle => 'Please update Dugsi Sare';

  @override
  String get updateBody =>
      'This version is too old. Update from the Play Store to keep using the app. Your downloads are safe.';

  @override
  String get updateButton => 'Update';

  @override
  String get updateReady => 'A new version is ready';

  @override
  String get updateRestart => 'Restart';

  @override
  String get helpSection => 'HELP';

  @override
  String get supportWhatsapp => 'Chat on WhatsApp';

  @override
  String get supportEmail => 'Email support';

  @override
  String get shareApp => 'Share Dugsi Sare';

  @override
  String shareText(String link) {
    return 'Past exams, textbooks and quizzes for Grades 8 to 12. Get Dugsi Sare: $link';
  }

  @override
  String get rateApp => 'Rate the app';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get termsOfUse => 'Terms of use';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteAccountTitle => 'Delete your account?';

  @override
  String get deleteAccountBody =>
      'Your account, Premium time and downloads on this phone will be deleted. This cannot be undone.';

  @override
  String get deleteAccountConfirm => 'Delete';

  @override
  String get deleteAccountFailed =>
      'Could not delete the account. Check your connection and try again.';

  @override
  String get navProgress => 'Progress';

  @override
  String get progressTitle => 'Progress';

  @override
  String get progressSignIn =>
      'Sign in to keep your quiz scores, weak topics and weekly streak.';

  @override
  String get progressEmptyTitle => 'No quizzes yet';

  @override
  String get progressEmptyBody =>
      'Finish a quiz to see your scores and weak topics here.';

  @override
  String streakWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count week streak',
      one: '1 week streak',
    );
    return '$_temp0';
  }

  @override
  String streakShort(int count) {
    return '$count wk';
  }

  @override
  String get streakDoneThisWeek => 'This week is done. See you next week.';

  @override
  String get streakKeepGoing => 'Finish 1 quiz this week to keep your streak.';

  @override
  String get streakStart => 'Finish 1 quiz this week to start a streak.';

  @override
  String streakBest(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks',
      one: '1 week',
    );
    return 'Best: $_temp0';
  }

  @override
  String streakSemantics(int count) {
    return '$count week streak';
  }

  @override
  String get badgesLabel => 'STREAK BADGES';

  @override
  String badgeWeeks(int count) {
    return '$count weeks';
  }

  @override
  String badgeEarned(int count) {
    return '$count-week badge earned';
  }

  @override
  String badgeLocked(int count) {
    return '$count-week badge, not earned yet';
  }

  @override
  String examCountdownDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days to the national exam',
      one: '1 day to the national exam',
      zero: 'The national exam starts today',
    );
    return '$_temp0';
  }

  @override
  String examCountdownDate(String date) {
    return 'Starts $date';
  }

  @override
  String get scoresLabel => 'SCORES';

  @override
  String get averageScore => 'Average';

  @override
  String get quizzesDone => 'Quizzes';

  @override
  String lastScores(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Last $count quizzes',
      one: 'Last quiz',
    );
    return '$_temp0';
  }

  @override
  String get subjectsProgressLabel => 'BY SUBJECT';

  @override
  String weakTopics(String topics) {
    return 'Weak: $topics';
  }

  @override
  String get noWeakTopics => 'No weak topics';

  @override
  String percentValue(int value) {
    return '$value%';
  }

  @override
  String get studyPlanTitle => 'Study plan';

  @override
  String get studyPlanPremiumBody =>
      'A daily goal based on the days left, and the topics to practise first.';

  @override
  String studyPlanToday(int done, int goal) {
    return 'Today: $done of $goal questions';
  }

  @override
  String get studyPlanOpen => 'Open plan';

  @override
  String get dailyGoalLabel => 'DAILY GOAL';

  @override
  String get dailyGoalHelp => 'Questions to answer each day.';

  @override
  String get suggestedTag => 'SUGGESTED';

  @override
  String goalSuggestedBody(int count) {
    return 'Suggested for the days left: $count a day.';
  }

  @override
  String get thisWeekLabel => 'THIS WEEK';

  @override
  String get focusLabel => 'PRACTISE FIRST';

  @override
  String get focusEmpty =>
      'No weak topics yet. Keep doing quizzes and we will show what to practise.';

  @override
  String get nextQuizLabel => 'TODAY\'S QUIZ';

  @override
  String get goalSaveFailed =>
      'Could not save. Check your internet and try again.';

  @override
  String get notificationsLabel => 'NOTIFICATIONS';

  @override
  String get notifyNewContent => 'New exams and textbooks';

  @override
  String get notifyNewQuizzes => 'New quizzes';

  @override
  String get notifyDailyReminder => 'Daily study reminder';

  @override
  String get notifyStreak => 'Streak warning';

  @override
  String get notifyStreakSub => 'Friday evening, if no quiz yet this week';

  @override
  String get reminderTime => 'Reminder time';

  @override
  String get weekdaySat => 'S';

  @override
  String get weekdaySun => 'S';

  @override
  String get weekdayMon => 'M';

  @override
  String get weekdayTue => 'T';

  @override
  String get weekdayWed => 'W';

  @override
  String get weekdayThu => 'T';

  @override
  String get weekdayFri => 'F';

  @override
  String get openNotification => 'Open';

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationsNew => 'Notifications, new';

  @override
  String get noNotifications => 'No notifications yet';

  @override
  String get noNotificationsBody =>
      'News about exams, new papers and your reminders will show here.';

  @override
  String countExams(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count exams',
      one: '1 exam',
    );
    return '$_temp0';
  }

  @override
  String countPapers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count papers',
      one: '1 paper',
    );
    return '$_temp0';
  }

  @override
  String countBooks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books',
      one: '1 book',
    );
    return '$_temp0';
  }

  @override
  String countQuizzes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count quizzes',
      one: '1 quiz',
    );
    return '$_temp0';
  }

  @override
  String get featureOffTitle => 'Turned off for now';

  @override
  String get featureOffBody =>
      'This part of the app is paused. Please check again later.';

  @override
  String get purchasesPausedTitle => 'Buying Premium is paused';

  @override
  String get purchasesPausedBody =>
      'You cannot buy Premium in the app right now. Premium you already have keeps working.';

  @override
  String get downloadsPaused =>
      'New downloads are paused for now. Files already on your phone still open.';

  @override
  String get signInBlocked =>
      'This account is blocked. Contact support if you think this is a mistake.';

  @override
  String get signInConflict =>
      'This email is linked to a different Google account. Contact support.';

  @override
  String get paymentInProgress =>
      'A payment is already waiting for approval on your phone. Wait a few minutes, then check again.';

  @override
  String get tooManyPayments =>
      'Too many payment attempts. Please try again in 30 minutes.';

  @override
  String get priceChanged =>
      'The price has changed. Nothing was paid. Check the new price, then pay again.';

  @override
  String get premiumFull =>
      'You already have Premium for many years. You do not need to pay again.';
}
