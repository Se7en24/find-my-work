// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String appTitle(String appName) {
    return '$appName';
  }

  @override
  String get navJobs => 'Jobs';

  @override
  String get navMyJobs => 'My Jobs';

  @override
  String get navAlerts => 'Alerts';

  @override
  String get navMe => 'Me';

  @override
  String get navMyPosts => 'My Posts';

  @override
  String get navPost => 'Post';

  @override
  String alertsBadgeSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new alerts',
      one: '1 new alert',
      zero: 'No new alerts',
    );
    return '$_temp0';
  }

  @override
  String get topBarBack => 'Back';

  @override
  String get modeSeeker => 'Finding work';

  @override
  String get modeEmployer => 'Hiring';

  @override
  String modePillSemantics(String mode) {
    return '$mode. Tap to switch.';
  }

  @override
  String modeSheetTitle(String appName) {
    return 'How do you want to use $appName?';
  }

  @override
  String get modeSeekerTitle => 'I want work';

  @override
  String get modeSeekerBody => 'Find jobs near me';

  @override
  String get modeEmployerTitle => 'I\'m hiring';

  @override
  String get modeEmployerBody => 'Post a job, free';

  @override
  String get modeSwitchNote => 'You can switch any time.';

  @override
  String get commonLoading => 'Loading';

  @override
  String get sheetClose => 'Close';

  @override
  String get snackUndo => 'Undo';

  @override
  String get noteWord => 'Note';

  @override
  String get markSemantics => 'Find My Work mark: a work slip with a location dot';

  @override
  String get moneyRs => 'Rs';

  @override
  String moneySemantics(String amount) {
    return '$amount rupees';
  }

  @override
  String get payPerDay => '/ day';

  @override
  String get payPerHour => '/ hour';

  @override
  String get payFixed => 'fixed';

  @override
  String get payPerDaySpoken => 'per day';

  @override
  String get payPerHourSpoken => 'per hour';

  @override
  String get payFixedSpoken => 'fixed pay';

  @override
  String get timeToday => 'Today';

  @override
  String get timeTomorrow => 'Tomorrow';

  @override
  String whenSemantics(String day, String to, String from) {
    return '$day, $from to $to';
  }

  @override
  String ratingSemantics(String rating, int count) {
    return 'rating $rating, $count ratings';
  }

  @override
  String get jobsHeader => 'Work near you. Today.';

  @override
  String get filterToday => 'Today';

  @override
  String get filterThisWeek => 'This week';

  @override
  String get jobStartingSoon => 'Starting soon';

  @override
  String jobDistanceKm(String km) {
    return '$km km';
  }

  @override
  String jobDistanceKmSpoken(String km) {
    return '$km kilometres';
  }

  @override
  String jobDistanceBand(int low, int high) {
    return 'about $low to $high km';
  }

  @override
  String jobDistanceBandSpoken(int low, int high) {
    return 'about $low to $high kilometres';
  }

  @override
  String jobSpotsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count spots left', one: '1 spot left');
    return '$_temp0';
  }

  @override
  String get snackDetailLater => 'Job details come in a later slice.';

  @override
  String get snackLater => 'This screen is not built yet.';

  @override
  String get snackShellOnly => 'This is the app shell. Nothing was posted.';

  @override
  String snackAccepted(String name) {
    return '$name accepted (shell only).';
  }

  @override
  String snackRejected(String name) {
    return '$name rejected (shell only).';
  }

  @override
  String get emptyFeedTitle => 'No jobs match';

  @override
  String get emptyFeedBody => 'Try removing a filter.';

  @override
  String get categoryCatering => 'Catering';

  @override
  String get categoryKitchen => 'Kitchen helper';

  @override
  String get categoryWorkshop => 'Workshop';

  @override
  String get categoryAutomotive => 'Automotive helper';

  @override
  String get categoryShop => 'Shop assistant';

  @override
  String get categoryDelivery => 'Delivery';

  @override
  String get categoryEvent => 'Event staff';

  @override
  String get categoryLoading => 'Loading';

  @override
  String get categoryFarm => 'Farm';

  @override
  String get categoryCleaning => 'Cleaning';

  @override
  String get categoryOther => 'Other';

  @override
  String get statusPending => 'Pending';

  @override
  String get statusConfirmed => 'Confirmed';

  @override
  String statusStandby(int n) {
    return 'Standby #$n';
  }

  @override
  String get statusWaiting => 'Waiting';

  @override
  String get statusDone => 'Done';

  @override
  String get statusClosed => 'Closed';

  @override
  String get statusNew => 'New';

  @override
  String get statusLowReliability => 'Low reliability';

  @override
  String statusOwed(int amount) {
    return 'Owed Rs $amount';
  }

  @override
  String get statusReceived => 'Received';

  @override
  String get emptyMyJobsTitle => 'No jobs yet';

  @override
  String get emptyMyJobsBody => 'Jobs you apply for will show up here.';

  @override
  String get emptyMyJobsAction => 'Find jobs';

  @override
  String get emptyAlertsTitle => 'Nothing new';

  @override
  String get emptyAlertsBody => 'We will tell you when something changes.';

  @override
  String get emptyEmployerAlertsTitle => 'No alerts yet';

  @override
  String get emptyEmployerAlertsBody => 'You will see replies to your posts here.';

  @override
  String get alertNew => 'New';

  @override
  String get meYouAreFinding => 'You are finding work';

  @override
  String get meYouAreHiring => 'You are hiring';

  @override
  String get meSwitchToHiring => 'Switch to hiring';

  @override
  String get meSwitchToFinding => 'Switch to finding work';

  @override
  String get meProfile => 'Profile';

  @override
  String get meSafety => 'Safety';

  @override
  String get meHelp => 'Help';

  @override
  String get meSettings => 'Settings';

  @override
  String get meLogout => 'Log out';

  @override
  String get meGallery => 'Component gallery (debug)';

  @override
  String postsWaitingHeader(String title) {
    return 'Waiting for your reply: $title';
  }

  @override
  String postsConfirmedOf(int done, int total) {
    return 'Confirmed $done of $total';
  }

  @override
  String postsPendingCount(int count) {
    return '$count waiting';
  }

  @override
  String get applicantAccept => 'Accept';

  @override
  String get applicantReject => 'Reject';

  @override
  String get applicantLocked => 'Number opens when they say yes';

  @override
  String get postTitle => 'Post a job';

  @override
  String get postWhatWork => 'What work?';

  @override
  String get postJobTitle => 'Title';

  @override
  String get postJobTitleHint => 'Waiter / server';

  @override
  String get postWhen => 'When';

  @override
  String get postPay => 'Pay';

  @override
  String postPayHintChip(int amount) {
    return 'Rs $amount';
  }

  @override
  String get postWorkersNeeded => 'Workers needed';

  @override
  String get postBackups => 'Backup workers';

  @override
  String get postBackupsNote => 'Backups cover no-shows. They are told only if needed.';

  @override
  String postCapLine(int total, int booked) {
    return 'You can book $total people in total. $booked booked.';
  }

  @override
  String postCapReached(int total) {
    return 'You have reached the limit of $total people for new employers';
  }

  @override
  String postBackupsAutoNote(int total) {
    return 'Backups set to 0: new employers can book $total people in total';
  }

  @override
  String get postPreview => 'Preview and post';

  @override
  String stepperIncrease(String label) {
    return 'More $label';
  }

  @override
  String stepperDecrease(String label) {
    return 'Fewer $label';
  }

  @override
  String otpSemantics(int length, int count) {
    return '$length digit code, $count entered';
  }

  @override
  String get otpError => 'That code is not right. Try again.';

  @override
  String get galleryTitle => 'Component gallery';

  @override
  String get galleryIntro => 'Debug only. Every component and state, in both modes where the accent matters.';

  @override
  String get galleryButtons => 'Buttons';

  @override
  String get galleryPrimary => 'Primary button';

  @override
  String get gallerySecondary => 'Secondary button';

  @override
  String get galleryText => 'Text button';

  @override
  String get gallerySerious => 'Serious: cancel job';

  @override
  String get galleryDisabled => 'Disabled';

  @override
  String get galleryDisabledReason => 'Spots full';

  @override
  String get galleryLoading => 'Loading';

  @override
  String get galleryDefault => 'Default';

  @override
  String get gallerySelected => 'Selected';

  @override
  String get galleryError => 'Error';

  @override
  String get galleryChips => 'Filter chips';

  @override
  String get galleryStatusPills => 'Status pills';

  @override
  String get galleryJobCards => 'Job cards';

  @override
  String get galleryGreyedReason => 'Starts within 24 hours. Not open to you right now';

  @override
  String get galleryApplicantCard => 'Applicant card';

  @override
  String get galleryAcceptDisabled => 'Spots and backups are full';

  @override
  String get galleryTextFields => 'Text fields';

  @override
  String get galleryHint => 'Placeholder hint';

  @override
  String get galleryHelper => 'Helper text';

  @override
  String get galleryErrorMessage => 'Enter an amount of at least Rs 400';

  @override
  String get galleryOtp => 'OTP input';

  @override
  String get galleryStepper => 'Stepper';

  @override
  String get galleryStepperAtCap => 'At the limit';

  @override
  String get galleryMoneyTime => 'Rupees, time, rating';

  @override
  String get galleryNav => 'Bottom navigation';

  @override
  String get galleryTopBars => 'Top bars';

  @override
  String get galleryArea => 'Kottayam';

  @override
  String get gallerySheetsSnacks => 'Sheet and snackbar';

  @override
  String get galleryOpenSheet => 'Open bottom sheet';

  @override
  String get gallerySheetTitle => 'Cancel this job?';

  @override
  String get gallerySheetBody => 'If you cancel within 24 hours, your reliability goes down. Nothing is owed.';

  @override
  String get gallerySheetAction => 'Yes, cancel job';

  @override
  String get galleryShowSnack => 'Show snackbar';

  @override
  String get gallerySnackMessage => 'Arun K. accepted';

  @override
  String get galleryAlertRows => 'Alert rows';

  @override
  String get galleryEmptyState => 'Empty state';

  @override
  String get gallerySkeleton => 'Skeleton loader';

  @override
  String get galleryMark => 'Mark';

  @override
  String get galleryType => 'Type scale';

  @override
  String get galleryTypeSample => 'Work near you';

  @override
  String get galleryTypeDigits => 'Rs 1,250  4:30 PM  0123456789';
}
