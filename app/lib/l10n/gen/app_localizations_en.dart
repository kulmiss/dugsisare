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
  String get welcome2Title => 'Solutions, offline';

  @override
  String get welcome2Body =>
      'Download once. Read anywhere, even without internet.';

  @override
  String get welcome3Title => 'Real exam questions';

  @override
  String get welcome3Body =>
      'Practise with the questions of past exams. See your score and what to practise next.';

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
  String get signInPoint2 => 'Solutions';

  @override
  String get signInPoint2Sub => 'Every question solved';

  @override
  String get signInPoint3 => 'Exam questions';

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
  String get gradeLabel => 'Grade';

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
      'Exams are coming soon. Tap Next, and pick your grade on Home later.';

  @override
  String get welcomeGradeMissing =>
      'Your grade is not in the list? It will be here when it has exams.';

  @override
  String get regionLabel => 'Region';

  @override
  String get regionPick => 'Pick your region';

  @override
  String get regionQuestion => 'Which region are you from?';

  @override
  String get regionQuestionBody => 'You can change it later in Profile.';

  @override
  String get nothingYet => 'Nothing here yet';

  @override
  String get nothingYetBody => 'New exams will appear here soon.';

  @override
  String get signOut => 'Sign out';

  @override
  String get themeLabel => 'Theme';

  @override
  String get helpTitle => 'Help and about';

  @override
  String get accountTitle => 'Account';

  @override
  String get settingOn => 'On';

  @override
  String get settingOff => 'Off';

  @override
  String notificationsSomeOn(int on, int total) {
    return '$on of $total on';
  }

  @override
  String get freePlan => 'Free plan';

  @override
  String get notSignedIn => 'You are not signed in';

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
  String get loading => 'Loading';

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
  String get solvedYearLabel => 'SOLVED';

  @override
  String get solutions => 'Solutions';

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
      'Download an exam to read it later without internet.';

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
  String get premiumHeadline => 'Every exam, every year.';

  @override
  String get premiumBenefit1 => 'Every question, in Practice and Exam mode';

  @override
  String get premiumBenefit2 => 'Solutions, Topics and My mistakes';

  @override
  String get premiumBenefit3 => 'Quizzes without internet';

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
  String get planMonthlySub => '1 month, paid once';

  @override
  String get walletDialogTitle => 'Your phone number';

  @override
  String get walletDialogBody =>
      'WaafiPay sends a payment request to this number. Approve it with your PIN.';

  @override
  String payNow(String price) {
    return 'Pay $price';
  }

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
  String get payNotCompleted => 'The payment was not completed.';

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
  String get statusPending => 'In progress';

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
  String get supportWhatsapp => 'Chat on WhatsApp';

  @override
  String get supportEmail => 'Email support';

  @override
  String get shareApp => 'Share Dugsi Sare';

  @override
  String shareText(String link) {
    return 'Past exams, quizzes and solutions for Grades 8 to 12. Get Dugsi Sare: $link';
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
  String get progressEmptyTitle => 'No scores yet';

  @override
  String get progressEmptyBody =>
      'Finish an exam quiz to see your scores and weak topics here.';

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
  String badgeName(String badge) {
    String _temp0 = intl.Intl.selectLogic(badge, {
      'streak_2': 'First Flame',
      'streak_4': 'Steady Month',
      'streak_8': 'Strong Habit',
      'streak_12': 'Full Term',
      'streak_16': 'On Fire',
      'streak_20': 'No Breaks',
      'streak_26': 'Half Year',
      'streak_39': 'School Year',
      'streak_52': 'Whole Year',
      'days_3': 'Good Start',
      'days_7': 'One Week In',
      'days_14': 'Two Weeks In',
      'days_30': 'Thirty Days',
      'days_50': 'Fifty Days',
      'days_75': 'Serious Student',
      'days_100': 'Hundred Days',
      'days_150': 'Never Tired',
      'days_200': 'Study Legend',
      'questions_50': 'First Fifty',
      'questions_100': 'First Hundred',
      'questions_250': 'Curious',
      'questions_500': 'Busy Mind',
      'questions_1000': 'Thousand Club',
      'questions_2000': 'Hard Worker',
      'questions_3000': 'Question Hunter',
      'questions_5000': 'Unstoppable',
      'questions_10000': 'Ten Thousand',
      'correct_25': 'Getting It',
      'correct_100': 'Right Track',
      'correct_250': 'Sharp',
      'correct_500': 'Bright Mind',
      'correct_1000': 'Know It',
      'correct_2500': 'Expert',
      'correct_4000': 'Scholar',
      'correct_6000': 'Master Mind',
      'correct_8000': 'Genius',
      'exams_1': 'First Exam',
      'exams_3': 'Three Done',
      'exams_5': 'High Five',
      'exams_10': 'Top Ten',
      'exams_20': 'Twenty Strong',
      'exams_30': 'Exam Runner',
      'exams_40': 'Exam Pro',
      'exams_50': 'Fifty Exams',
      'exams_75': 'Exam Champion',
      'score_50': 'Halfway There',
      'score_60': 'Moving Up',
      'score_70': 'Good Work',
      'score_80': 'Great Score',
      'score_85': 'Excellent',
      'score_90': 'Ninety Club',
      'score_95': 'Almost Perfect',
      'score_100': 'Perfect',
      'perfect_3': 'Perfect Three',
      'timed_1': 'Real Test',
      'timed_5': 'Exam Ready',
      'timed_10': 'Tested',
      'timed_20': 'Nothing to Fear',
      'pass_1': 'First Pass',
      'pass_5': 'Five Passes',
      'pass_10': 'Ten Passes',
      'top_3': 'Top Marks',
      'top_10': 'Top of the Class',
      'subjects_2': 'Two Subjects',
      'subjects_4': 'Four Subjects',
      'subjects_8': 'All-Rounder',
      'good_subjects_2': 'Good at Two',
      'good_subjects_4': 'Good at Four',
      'good_subjects_6': 'Good at Six',
      'one_subject_100': 'Favourite Subject',
      'one_subject_500': 'Subject Expert',
      'one_subject_1000': 'Subject Master',
      'topics_1': 'Topic Starter',
      'topics_10': 'Topic Explorer',
      'topics_50': 'Topic Hero',
      'strong_topics_1': 'Strong Topic',
      'strong_topics_5': 'Five Strong Topics',
      'mistakes_1': 'Try Again',
      'mistakes_10': 'Mistake Fixer',
      'mistakes_25': 'Learning Fast',
      'mistakes_50': 'No Fear of Mistakes',
      'early': 'Early Bird',
      'evening': 'Evening Study',
      'friday': 'Friday Study',
      'day_50': 'Big Day',
      'day_100': 'Huge Day',
      'full_week': 'Seven for Seven',
      'better_10': 'Better Than Before',
      'better_25': 'Big Jump',
      'welcome_back': 'Welcome Back',
      'premium_start': 'Premium Student',
      'premium_3': 'Premium Season',
      'premium_6': 'Premium Half Year',
      'premium_12': 'Premium Year',
      'premium_again': 'Still Here',
      'premium_quizzes_10': 'Premium Start',
      'premium_quizzes_50': 'Premium Power',
      'premium_days_20': 'Premium Habit',
      'premium_questions_500': 'Premium Brain',
      'premium_exams_5': 'Premium Star',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String badgeHow(String what, int count, String n) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Finish $n exams. The same exam counts once a day.',
      one: 'Finish 1 exam.',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Finish $n exams in Exam mode. The same exam counts once a day.',
      one: 'Finish 1 exam in Exam mode.',
    );
    String _temp2 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Get 50% or more in $n exams in Exam mode. The same exam counts once a day.',
      one: 'Get 50% or more in an exam in Exam mode.',
    );
    String _temp3 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Finish $n topic practices.',
      one: 'Finish 1 topic practice.',
    );
    String _temp4 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Get 80% or more in $n topics, after 20 questions of each in topic practice.',
      one: 'Get 80% or more in 1 topic, after 20 questions of it in topic practice.',
    );
    String _temp5 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Finish $n My mistakes practices.',
      one: 'Finish 1 My mistakes practice.',
    );
    String _temp6 = intl.Intl.selectLogic(what, {
      'streak_weeks': 'Finish a quiz $n weeks in a row.',
      'study_days': 'Finish a quiz on $n different days.',
      'questions': 'Answer $n questions.',
      'correct': 'Get $n answers right.',
      'exams': '$_temp0',
      'best_score': 'Get $n% or more in an exam with at least 20 questions.',
      'perfect_exams':
          'Get 100% in $n different exams with at least 20 questions.',
      'exam_mode': '$_temp1',
      'exam_mode_50': '$_temp2',
      'exam_mode_80':
          'Get 80% or more in $n exams in Exam mode. The same exam counts once a day.',
      'subjects': 'Practise $n different subjects.',
      'subjects_70': 'Get 70% or more in an exam of $n different subjects.',
      'one_subject': 'Answer $n questions in one subject.',
      'topic_sets': '$_temp3',
      'strong_topics': '$_temp4',
      'mistake_sets': '$_temp5',
      'early': 'Finish a quiz between 4 and 7 in the morning.',
      'evening': 'Finish a quiz between 7 and 10 in the evening.',
      'friday': 'Finish a quiz on a Friday.',
      'day_questions': 'Answer $n questions in one day.',
      'week_days':
          'Finish a quiz on all 7 days of one week, Saturday to Friday.',
      'better_by': 'Beat your first score in an exam by $n points.',
      'came_back': 'Finish a quiz after 14 days or more away.',
      'premium': 'Become a Premium student.',
      'premium_months': 'Have Premium for $n months in total.',
      'premium_payments': 'Pay for Premium a second time.',
      'premium_quizzes': 'Finish $n quizzes while you have Premium.',
      'premium_days': 'Study on $n days while you have Premium.',
      'premium_questions': 'Answer $n questions while you have Premium.',
      'premium_exams_80':
          'Get 80% or more in $n different exams while you have Premium.',
      'other': '',
    });
    return '$_temp6';
  }

  @override
  String badgeGroup(String group) {
    String _temp0 = intl.Intl.selectLogic(group, {
      'streak': 'WEEKLY STREAK',
      'days': 'STUDY DAYS',
      'questions': 'QUESTIONS ANSWERED',
      'correct': 'CORRECT ANSWERS',
      'exams': 'EXAMS FINISHED',
      'score': 'BEST SCORE',
      'exam_mode': 'EXAM MODE',
      'subjects': 'SUBJECTS',
      'practice': 'TOPICS AND MISTAKES',
      'special': 'SPECIAL',
      'premium': 'PREMIUM',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get badgesTitle => 'Badges';

  @override
  String badgesCount(int earned, int total) {
    return '$earned of $total badges';
  }

  @override
  String badgeProgress(String done, String target) {
    return '$done of $target';
  }

  @override
  String badgeEarnedOn(String date) {
    return 'Earned on $date';
  }

  @override
  String get badgeIsEarned => 'earned';

  @override
  String get badgeIsNotEarned => 'not earned yet';

  @override
  String get badgeNeedsPremium => 'needs Premium';

  @override
  String get badgeNeedsPremiumBody => 'This badge is for Premium students.';

  @override
  String newBadges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You earned $count new badges',
      one: 'You earned a new badge',
    );
    return '$_temp0';
  }

  @override
  String newBadgeNamed(String name) {
    return 'New badge: $name';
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
  String get quizzesDone => 'Exams done';

  @override
  String lastScores(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Last $count exams',
      one: 'Last exam',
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
      'No weak topics yet. Keep practising and we will show what to work on.';

  @override
  String get nextQuizLabel => 'NEXT EXAM';

  @override
  String get goalSaveFailed =>
      'Could not save. Check your internet and try again.';

  @override
  String get notifyNewContent => 'New exams and solutions';

  @override
  String get notifyNewQuizzes => 'New exam quizzes';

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
      'Please wait a few minutes before you pay again.';

  @override
  String get tooManyPayments =>
      'Too many payment attempts. Please try again in 30 minutes.';

  @override
  String get priceChanged =>
      'The price has changed. Nothing was paid. Check the new price, then pay again.';

  @override
  String get premiumFull =>
      'You already have Premium for many years. You do not need to pay again.';

  @override
  String get planYearlySub => '12 months, paid once';

  @override
  String get planSeason => 'Exam season';

  @override
  String get planSeasonSub => '3 months, paid once';

  @override
  String get tabTopics => 'Topics';

  @override
  String get tabMistakes => 'My mistakes';

  @override
  String get tabSaved => 'Saved';

  @override
  String get saveQuestion => 'Save question';

  @override
  String get unsaveQuestion => 'Remove from Saved';

  @override
  String get savedFirst => 'Saved. Find it in the Saved tab of this subject.';

  @override
  String get savedRemoved => 'Removed from Saved';

  @override
  String get undo => 'Undo';

  @override
  String get savedHelp => 'Questions stay here until you take them out.';

  @override
  String get savedEmpty => 'No saved questions';

  @override
  String get savedEmptyBody =>
      'Tap the bookmark on a question to study it again later.';

  @override
  String get signInToSaved =>
      'Sign in to save questions and study them again later.';

  @override
  String get savedGateTitle => 'Keep questions for later';

  @override
  String get savedGateBody =>
      'Save any question with the bookmark, and practise your saved questions before the exam.';

  @override
  String savedLocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count saved questions are in Premium exams',
      one: '1 saved question is in a Premium exam',
    );
    return '$_temp0';
  }

  @override
  String savedOffline(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more need internet the first time',
      one: '1 more needs internet the first time',
    );
    return '$_temp0';
  }

  @override
  String countQuestions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions',
      one: '1 question',
    );
    return '$_temp0';
  }

  @override
  String tryFree(int count) {
    return 'Try $count free';
  }

  @override
  String bestPercent(int percent) {
    return 'Best $percent%';
  }

  @override
  String get practiseEveryYear => 'Practise every year';

  @override
  String get practiseEveryYearBody =>
      'Premium opens all exams, topics and My mistakes.';

  @override
  String downloadAllPdfs(String size) {
    return 'Download all PDFs · $size';
  }

  @override
  String get seePremium => 'See Premium';

  @override
  String fromPrice(String price) {
    return 'From $price a month';
  }

  @override
  String get topicsGateTitle => 'Practise one topic at a time';

  @override
  String get topicsGateBody =>
      'Real exam questions from every year, grouped by topic, so you can work on your weak ones first.';

  @override
  String get mistakesGateTitle => 'Fix your mistakes';

  @override
  String get mistakesGateBody =>
      'Every question you get wrong is saved here, so you can try it again until you get it right.';

  @override
  String get progressGateTitle => 'See your progress';

  @override
  String get progressGateBody => 'Your scores over time and your weak topics.';

  @override
  String get practiseFirst => 'PRACTISE FIRST';

  @override
  String get otherTopics => 'OTHER TOPICS';

  @override
  String get topicsLabel => 'TOPICS';

  @override
  String get mistakesHelp => 'Answer a question right and it leaves this list.';

  @override
  String get mistakesEmpty => 'No mistakes to fix';

  @override
  String get mistakesEmptyBody =>
      'Questions you get wrong in an exam quiz are saved here.';

  @override
  String get signInToMistakes =>
      'Sign in to save your mistakes and try them again.';

  @override
  String practiseCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Practise $count questions',
      one: 'Practise 1 question',
    );
    return '$_temp0';
  }

  @override
  String andMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'And $count more',
      one: 'And 1 more',
    );
    return '$_temp0';
  }

  @override
  String questionSource(String year, int number) {
    return '$year, question $number';
  }

  @override
  String questionNumber(int number) {
    return 'question $number';
  }

  @override
  String get offlineDownload => 'Download for offline';

  @override
  String offlineAll(String subject, String size) {
    return 'All quizzes in $subject, $size';
  }

  @override
  String offlineDownloading(String subject) {
    return 'Downloading $subject';
  }

  @override
  String get offlineSaved => 'Saved on this phone';

  @override
  String get offlineSavedBody => 'Your quizzes work without internet';

  @override
  String get offlineFailed => 'Download stopped. Tap to try again.';

  @override
  String get offlineSubjects => 'SUBJECTS';

  @override
  String get offlineFiles => 'PDF FILES';

  @override
  String get offlineNone =>
      'No subject saved yet. Open a subject and tap Download for offline.';

  @override
  String offlineDeleteTitle(String subject) {
    return 'Delete $subject?';
  }

  @override
  String get offlineDeleteBody =>
      'Its quizzes will need internet again. Your scores stay.';

  @override
  String deleteNamed(String name) {
    return 'Delete $name';
  }

  @override
  String get noInternetTitle => 'You have no internet.';

  @override
  String get noInternetBody =>
      'Subjects you saved still work. To save one, open it with internet and tap Download for offline.';

  @override
  String get goToDownloads => 'Go to Downloads';

  @override
  String nationalExam(String year) {
    return 'National exam $year';
  }

  @override
  String hoursCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String hoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String get sectionQuiz => 'QUIZ';

  @override
  String get sectionQuizPremium => 'QUIZ · PREMIUM';

  @override
  String get sectionPapers => 'PAPERS';

  @override
  String get practiceCardBody =>
      'See the answer and the steps after each question.';

  @override
  String get examCard => 'Exam mode';

  @override
  String examCardBody(int count, String time) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'All $count questions',
      one: '1 question',
    );
    return '$_temp0 in $time, like the real exam. Your score comes at the end.';
  }

  @override
  String get examCardBodyNoTime =>
      'All the questions, like the real exam. Your score comes at the end.';

  @override
  String continueFrom(int number) {
    return 'Continue from question $number';
  }

  @override
  String tryFreeQuestions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Try $count questions free',
      one: 'Try 1 question free',
    );
    return '$_temp0';
  }

  @override
  String get usedFree => 'You used your free questions';

  @override
  String bestScoreLong(int correct, int total) {
    return 'Best score $correct / $total';
  }

  @override
  String get readExam => 'Read exam';

  @override
  String get readExamBody => 'The original paper, PDF';

  @override
  String get solutionsBody => 'Every question solved, PDF';

  @override
  String get examGone => 'This exam is not in the app any more.';

  @override
  String practiceAt(int number, int total) {
    return 'Practice, question $number of $total';
  }

  @override
  String freeQuestionOf(int number, int total) {
    return 'Free question $number of $total';
  }

  @override
  String get back => 'Back';

  @override
  String get answersButton => 'Answers';

  @override
  String get yourAnswers => 'Your answers';

  @override
  String rightWrongLeft(int right, int wrong, int left) {
    return '$right right · $wrong wrong · $left left';
  }

  @override
  String answeredLeft(int answered, int left) {
    return '$answered answered · $left left';
  }

  @override
  String get yourAnswersHint => 'Tap a question to see it again.';

  @override
  String get yourAnswersExamHint =>
      'Tap a question to see or change your answer. Right and wrong show at the end.';

  @override
  String goToQuestion(int number) {
    return 'Go to question $number';
  }

  @override
  String cellChose(int number, String letter) {
    return 'Question $number. You chose $letter.';
  }

  @override
  String get cellRight => 'Right.';

  @override
  String get cellWrong => 'Wrong.';

  @override
  String cellOpen(int number) {
    return 'Question $number. Not answered.';
  }

  @override
  String get correctDot => 'Correct.';

  @override
  String notQuiteAnswer(String letter) {
    return 'Not quite. The answer is $letter.';
  }

  @override
  String stepLabel(int number) {
    return 'Step $number';
  }

  @override
  String get pictureOf => 'Picture for the question';

  @override
  String get pictureFailed => 'The picture did not load. Tap to try again.';

  @override
  String get savedAnswers => 'Your answers are saved on this phone.';

  @override
  String get reportTitle => 'Report a mistake';

  @override
  String get reportBody => 'What is wrong with this question?';

  @override
  String get reportAnswer => 'The answer is wrong';

  @override
  String get reportUnclear => 'The question is not clear';

  @override
  String get reportPicture => 'The picture or formula is wrong';

  @override
  String get reportOther => 'Something else';

  @override
  String get reportThanks => 'Thank you. We will check this question.';

  @override
  String get reportLater => 'Saved. We send it when you have internet.';

  @override
  String get score => 'Score';

  @override
  String get resultGood => 'Good work.';

  @override
  String resultTopic(String topic) {
    return '$topic needs the most practice.';
  }

  @override
  String get byTopic => 'BY TOPIC';

  @override
  String toFix(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions to fix',
      one: '1 question to fix',
    );
    return '$_temp0';
  }

  @override
  String get toFixBody => 'Saved in My mistakes';

  @override
  String get seeAnswers => 'See answers';

  @override
  String get allAnswers => 'All answers';

  @override
  String rightWrong(int right, int wrong) {
    return '$right right · $wrong wrong';
  }

  @override
  String answerIs(String answer) {
    return 'Answer: $answer';
  }

  @override
  String get sentLater => 'Saved. Your score is sent when you have internet.';

  @override
  String offerTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You finished your $count free questions.',
      one: 'You finished your free question.',
    );
    return '$_temp0';
  }

  @override
  String offerScore(int right, int total) {
    return 'You got $right of $total right.';
  }

  @override
  String offerBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'This exam has $count more questions. Premium opens all of them, and every other year.',
      one: 'This exam has 1 more question. Premium opens it, and every other year.',
      zero: 'Premium opens every exam of every year.',
    );
    return '$_temp0';
  }

  @override
  String get offerSeason => 'Exam season plan';

  @override
  String get offerYearly => 'Yearly plan';

  @override
  String get notNow => 'Not now';

  @override
  String get mixedExam => 'Mixed exam';

  @override
  String get mixedExamCard => 'A new exam with questions from every year';

  @override
  String mixedExamFrom(int count, String from, String to) {
    return 'Questions from $count exams, $from to $to';
  }

  @override
  String get mixedLength => 'CHOOSE THE LENGTH';

  @override
  String get mixedFull => 'Full exam';

  @override
  String get mixedShort => 'Short exam';

  @override
  String mixedBody(int count, String time) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count questions',
      one: '1 question',
    );
    return '$_temp0 in $time';
  }

  @override
  String get mixedHelp =>
      'Each try has other questions, until you have had them all. Your score comes at the end.';

  @override
  String mixedMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count exams are not on this phone, so their questions are left out.',
      one: '1 exam is not on this phone, so its questions are left out.',
    );
    return '$_temp0 Connect to the internet to add them.';
  }

  @override
  String get mixedGateTitle => 'A new exam every time';

  @override
  String get mixedGateBody =>
      'Questions from the exams of every year, mixed into one timed exam like the real one.';

  @override
  String get mixedLabel => 'MIXED EXAM';

  @override
  String get inviteTitle => 'Invite friends';

  @override
  String get inviteRowValue => 'Get free days';

  @override
  String inviteHeroSame(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days free Premium days',
      one: '1 free Premium day',
    );
    return 'You both get $_temp0';
  }

  @override
  String inviteHeroDiffer(int days, int friendDays) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    String _temp1 = intl.Intl.pluralLogic(
      friendDays,
      locale: localeName,
      other: '$friendDays days',
      one: '1 day',
    );
    return 'You get $_temp0, your friend gets $_temp1';
  }

  @override
  String get inviteBody => 'Your friend opens your link and signs in.';

  @override
  String inviteBodyQuestions(int questions) {
    String _temp0 = intl.Intl.pluralLogic(
      questions,
      locale: localeName,
      other: '$questions questions',
      one: '1 question',
    );
    return 'Your friend opens your link, signs in and answers $_temp0.';
  }

  @override
  String inviteAllEarned(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'You earned all $_temp0';
  }

  @override
  String inviteAllEarnedBody(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'You can still share your link. Each new friend gets $_temp0 of Premium free.';
  }

  @override
  String get inviteShare => 'Share my link';

  @override
  String get inviteCopy => 'Copy link';

  @override
  String get inviteCopied => 'Link copied';

  @override
  String get invitePictures => 'Pictures';

  @override
  String get inviteDaysEarned => 'DAYS EARNED';

  @override
  String inviteEarnedOf(int earned, int max) {
    return '$earned of $max';
  }

  @override
  String get inviteJoined => 'Friends joined';

  @override
  String inviteFinished(int questions) {
    String _temp0 = intl.Intl.pluralLogic(
      questions,
      locale: localeName,
      other: '$questions questions',
      one: '1 question',
    );
    return 'Answered $_temp0';
  }

  @override
  String get inviteSignIn =>
      'Sign in first, so the free days go to your account.';

  @override
  String get inviteHow => 'How it works';

  @override
  String get inviteHow1 => 'Share your link';

  @override
  String get inviteHow1Body => 'WhatsApp, Facebook, SMS or any other app.';

  @override
  String get inviteHow2 => 'Your friend joins';

  @override
  String get inviteHow2Body =>
      'They open your link, get the app and sign in with Google.';

  @override
  String inviteHow2BodyQuestions(int questions) {
    String _temp0 = intl.Intl.pluralLogic(
      questions,
      locale: localeName,
      other: '$questions questions',
      one: '1 question',
    );
    return 'They open your link, get the app, sign in with Google and answer $_temp0.';
  }

  @override
  String get inviteHow3 => 'Premium turns on';

  @override
  String inviteHow3Body(int days, int friendDays) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    String _temp1 = intl.Intl.pluralLogic(
      friendDays,
      locale: localeName,
      other: '$friendDays days',
      one: '1 day',
    );
    return '$_temp0 for you, $_temp1 for your friend.';
  }

  @override
  String get inviteRules => 'For students who are new to Dugsi Sare.';

  @override
  String inviteRulesMax(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'For students who are new to Dugsi Sare. You can earn up to $_temp0.';
  }

  @override
  String get inviteCardTitle => 'Invite a friend';

  @override
  String inviteCardSame(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'You both get $_temp0 of Premium free';
  }

  @override
  String inviteCardDiffer(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'You get $_temp0 of Premium free';
  }

  @override
  String inviteWaitingTitle(int questions, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      questions,
      locale: localeName,
      other: '$questions questions',
      one: '1 question',
    );
    String _temp1 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'Answer $_temp0 to get $_temp1 of Premium';
  }

  @override
  String inviteWaitingCount(int done, int questions) {
    return '$done of $questions answered';
  }

  @override
  String get inviteStatusTitle => 'Share a picture';

  @override
  String get inviteStatusBody =>
      'For your Status or Story. Your link is added for you.';

  @override
  String get inviteNoPictures => 'Could not load the pictures.';

  @override
  String get inviteSharePicture => 'Share this picture';

  @override
  String get invitedTitle => 'A friend invited you';

  @override
  String invitedBodySame(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'Sign in with Google. You both get $_temp0 of Premium free.';
  }

  @override
  String invitedBodyDiffer(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'Sign in with Google. You get $_temp0 of Premium free.';
  }

  @override
  String invitedBodyQuestions(int questions, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      questions,
      locale: localeName,
      other: '$questions questions',
      one: '1 question',
    );
    String _temp1 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'Sign in with Google and answer $_temp0. Then you get $_temp1 of Premium free.';
  }

  @override
  String inviteRewardTitle(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'You have $_temp0 of Premium';
  }

  @override
  String inviteRewardUntil(String date) {
    return 'It is on now, until $date.';
  }

  @override
  String get inviteRewardNow => 'It is on now.';

  @override
  String inviteRewardFriend(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'Your friend got $_temp0 too.';
  }

  @override
  String get inviteStart => 'Start using Premium';

  @override
  String get inviteMyFriends => 'Invite my friends';

  @override
  String get inviteOldTitle => 'This invite is for new students';

  @override
  String get inviteOldBody =>
      'You already have Dugsi Sare. You can invite your own friends and get free Premium days.';

  @override
  String get inviteSamePhoneBody =>
      'Dugsi Sare was used on this phone before. You can invite your own friends and get free Premium days.';

  @override
  String get inviteOwnTitle => 'This is your own link';

  @override
  String get inviteOwnBody =>
      'Send it to a friend. You both get free Premium days when they join.';

  @override
  String get inviteWhoTitle => 'Did a friend invite you?';

  @override
  String inviteWhoBody(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'Open their link again and tap \"Open the app\". Then you get $_temp0 of Premium free.';
  }

  @override
  String get inviteWhoNo => 'No, go on';

  @override
  String get challengeTitle => 'Share my result';

  @override
  String get challengeBody => 'Ask your friends to beat it';

  @override
  String challengeScore(int correct, int total) {
    return '$correct of $total';
  }

  @override
  String challengeIn(String exam) {
    return 'in $exam';
  }

  @override
  String get challengeAsk => 'Can you beat me?';

  @override
  String shareExamText(String exam, String link) {
    return '$exam on Dugsi Sare: all the questions, with the steps to every answer. $link';
  }

  @override
  String get shareExam => 'Share this exam';
}
