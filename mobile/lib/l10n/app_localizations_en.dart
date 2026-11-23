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
  String get modeSeekerTitle => 'I want work';

  @override
  String get modeSeekerBody => 'Find jobs near me';

  @override
  String get modeEmployerTitle => 'I\'m hiring';

  @override
  String get modeEmployerBody => 'Post a job, free';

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

  @override
  String get commonContinue => 'Continue';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonNoInternetKept => 'No internet. Your details are still here. Connect and try again.';

  @override
  String get commonServerError => 'Something went wrong on our side. Your details are still here. Try again.';

  @override
  String get commonSlow => 'Taking longer than usual.';

  @override
  String get configErrorTitle => 'This build is missing its setup';

  @override
  String get configErrorBody =>
      'The app needs the Supabase publishable key and, in a release build, a SUPABASE_URL that starts with https. Start it with --dart-define=SUPABASE_PUBLISHABLE_KEY=<key> and --dart-define=SUPABASE_URL=https://<project>.supabase.co. The key is never stored in the code.';

  @override
  String get loadErrorTitle => 'We could not open your account';

  @override
  String get loadErrorOffline => 'No internet. Connect and try again.';

  @override
  String get loadErrorServer => 'Something went wrong on our side. Try again.';

  @override
  String timeMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count minutes', one: '1 minute');
    return '$_temp0';
  }

  @override
  String timeHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count hours', one: '1 hour');
    return '$_temp0';
  }

  @override
  String get errRateLimited => 'You have tried this too many times today. Try again tomorrow.';

  @override
  String get errAccountInactive => 'This account cannot be used.';

  @override
  String get blockedTitle => 'This account cannot be used';

  @override
  String get blockedBody => 'You cannot use this account right now. Your profile and jobs are not shown.';

  @override
  String get welcomeTagline => 'Work near you. Today.';

  @override
  String get welcomeBody => 'Find day work near you. Or find workers for your shop, kitchen or farm.';

  @override
  String get welcomeAge => 'For people 18 and older.';

  @override
  String get welcomeCta => 'Continue with mobile number';

  @override
  String welcomeMade(String area) {
    return 'Made in $area';
  }

  @override
  String get welcomeSessionEnded => 'Your login ended. Enter your number to log in again.';

  @override
  String get phoneTitle => 'Your mobile number';

  @override
  String get phoneBody => 'We send one SMS with a 6-digit code. We do not send ads.';

  @override
  String get phoneLabel => 'Mobile number';

  @override
  String get phoneHelper => '10 digits';

  @override
  String get phoneSemantics => 'Mobile number, country code plus 91, 10 digits';

  @override
  String get phoneCta => 'Get code';

  @override
  String get phoneSending => 'Sending code';

  @override
  String get phoneErrStart => 'Mobile numbers start with 6, 7, 8 or 9.';

  @override
  String get phoneErrLong => 'That is more than 10 digits. Check the number.';

  @override
  String phoneErrWait(String time) {
    return 'A code was sent a moment ago. Try again in $time.';
  }

  @override
  String phoneErrLimit(String time) {
    return 'Too many codes for this number. Try again in $time.';
  }

  @override
  String get phoneErrSms => 'We could not send the code. Try again in a minute.';

  @override
  String get otpTitle => 'Enter the 6-digit code';

  @override
  String otpSentTo(String phone) {
    return 'Sent to $phone';
  }

  @override
  String get otpWrongNumber => 'Wrong number?';

  @override
  String get otpError => 'That code is not right. Try again.';

  @override
  String otpTriesLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count tries left', one: '1 try left');
    return '$_temp0';
  }

  @override
  String get otpChecking => 'Checking the code';

  @override
  String get otpVerified => 'Code verified';

  @override
  String get otpExpired => 'This code ran out. Get a new one.';

  @override
  String otpLocked(String time) {
    return 'Too many wrong codes. Try again in $time.';
  }

  @override
  String otpResendIn(String time) {
    return 'Resend code in $time';
  }

  @override
  String get otpResend => 'Get a new code';

  @override
  String get otpResendA11yStart => 'You can ask for a new code in 60 seconds.';

  @override
  String get otpResent => 'New code sent. Use the newest code.';

  @override
  String get otpNotReceived => 'Did not get the code?';

  @override
  String otpHelpCheck(String phone) {
    return 'Check that $phone is your number.';
  }

  @override
  String get otpHelpWait => 'Codes can take up to a minute. Wait, then ask for a new one.';

  @override
  String get otpHelpLater => 'Still nothing? Try again later.';

  @override
  String get otpVerify => 'Verify';

  @override
  String get otpOffline => 'No internet. Your code is still here. Connect and try again.';

  @override
  String get otpServerError => 'Something went wrong on our side. Your code is still here. Try again.';

  @override
  String get consentTitle => 'Before you start';

  @override
  String consentIntro(String appName) {
    return '$appName helps workers and employers find each other.';
  }

  @override
  String get consentPoint1 => 'We are not the employer.';

  @override
  String get consentPoint2 => 'You and the employer settle pay directly.';

  @override
  String get consentPoint3 => 'We keep your details to run the app. The Privacy notice tells you how.';

  @override
  String get consentTermsCheck => 'I accept the Terms of use.';

  @override
  String get consentPrivacyCheck => 'I agree to the Privacy notice.';

  @override
  String consentVersion(String version) {
    return 'Version $version';
  }

  @override
  String get consentReadTerms => 'Read the Terms of use';

  @override
  String get consentReadPrivacy => 'Read the Privacy notice';

  @override
  String get consentTickBoth => 'Tick both boxes to continue.';

  @override
  String get consentCta => 'Agree and continue';

  @override
  String get consentDecline => 'Not now';

  @override
  String get consentUpdatedTitle => 'We updated our terms';

  @override
  String get consentUpdatedBody => 'Read the new version, then agree to keep using the app.';

  @override
  String get consentStale => 'We updated the terms while you read. Read them again.';

  @override
  String get consentDeclinedTitle => 'You need to agree to use the app';

  @override
  String get consentDeclinedBody =>
      'We cannot make an account without your agreement. We will remove your number from our system.';

  @override
  String get consentDeclinedBack => 'Go back and read';

  @override
  String get legalTermsTitle => 'Terms of use';

  @override
  String get legalPrivacyTitle => 'Privacy notice';

  @override
  String get legalPlaceholderNote =>
      'Placeholder text for testing. The final text is written with a lawyer before real users join.';

  @override
  String legalTermsText(String appName) {
    return '$appName is a service that helps people find day work and helps employers find workers.\n\nWe are not the employer. You and the employer agree the work and settle the pay between you.\n\nYou must be 18 or older. Do not share false details. Do not ask for money to give work.\n\nWe may stop an account that breaks these rules.';
  }

  @override
  String legalPrivacyText(String appName) {
    return 'We keep your mobile number, your name, your date of birth and the details you add to your profile.\n\nWe use your date of birth only to check that you are 18 or older. Other people never see it.\n\nWe do not sell your details. We keep them to run $appName.\n\nYou can ask us to delete your account.';
  }

  @override
  String legalVersionLine(String version) {
    return 'Version $version';
  }

  @override
  String get dobTitle => 'Your date of birth';

  @override
  String get dobIntro => 'We ask once, to check that you are 18 or older.';

  @override
  String get dobDay => 'Day';

  @override
  String get dobMonth => 'Month';

  @override
  String get dobYear => 'Year';

  @override
  String get dobHintDay => 'DD';

  @override
  String get dobHintMonth => 'MM';

  @override
  String get dobHintYear => 'YYYY';

  @override
  String get dobGroupSemantics => 'Date of birth';

  @override
  String get dobWhyTitle => 'Why we ask';

  @override
  String dobWhyBody(String appName) {
    return '$appName is for people 18 and older. We use your date of birth only to check your age. Other people never see it. You cannot change it later.';
  }

  @override
  String get dobCta => 'Continue';

  @override
  String get dobErrIncomplete => 'Enter the day, month and year.';

  @override
  String get dobErrDate => 'That date does not exist. Check the day and month.';

  @override
  String get dobErrFuture => 'That date has not happened yet. Check the year.';

  @override
  String get dobErrYear => 'Check the year.';

  @override
  String get dobConfirmTitle => 'Is this right?';

  @override
  String get dobConfirmBody => 'You cannot change your date of birth after this.';

  @override
  String get dobConfirmYes => 'Yes, save it';

  @override
  String get dobConfirmNo => 'Change it';

  @override
  String get under18Title => 'You must be 18 or older';

  @override
  String under18Body(String appName) {
    return '$appName is for people 18 and older. We cannot make an account for you now. You can use the app once you turn 18. Log in again then.';
  }

  @override
  String get spaceTitle => 'What do you want to do first?';

  @override
  String get spaceNote => 'You can use the other side later. Open Me and tap the switch button.';

  @override
  String get spacePick => 'Pick one to continue.';

  @override
  String get spaceGroupSemantics => 'Choose where to start, 2 choices';

  @override
  String spaceLabelSemantics(String space) {
    return 'Current side: $space';
  }

  @override
  String get onboardingLeaveTitle => 'Leave sign up?';

  @override
  String get onboardingLeaveBody => 'You can finish later. You will need a new code to log in.';

  @override
  String get onboardingLeaveStay => 'Stay';

  @override
  String get onboardingLeaveGo => 'Leave';

  @override
  String get areaPickerTitle => 'Choose your area';

  @override
  String get areaPickerBody => 'Pick the town nearest you.';

  @override
  String get areaPickerNeed => 'Choose an area to continue.';

  @override
  String get areaSave => 'Save area';

  @override
  String get areaLoadError => 'Could not load the areas. Try again.';

  @override
  String areaGroupSemantics(int count) {
    return 'Choose your area, $count choices';
  }

  @override
  String get seekerProfileTitle => 'Your details';

  @override
  String get seekerNameLabel => 'Your name';

  @override
  String seekerNameHelper(String name) {
    return 'Employers see \"$name\" until they confirm you.';
  }

  @override
  String get seekerNameErrEmpty => 'Enter your name.';

  @override
  String get seekerNameErrChars => 'Use letters only.';

  @override
  String get seekerNameErrLong => 'That name is too long. Use up to 40 letters.';

  @override
  String get seekerNameErrReserved => 'This name cannot be used. Enter your own name.';

  @override
  String get seekerAreaLabel => 'Your area';

  @override
  String get seekerAreaNone => 'Choose your area';

  @override
  String get seekerAreaHelper => 'We save your area, not your exact spot.';

  @override
  String get seekerSkillsLabel => 'Skills';

  @override
  String get seekerSkillsHelper => 'Optional. Pick up to 5.';

  @override
  String get seekerSkillsHelperSetup => 'Pick at least 1. Pick up to 5.';

  @override
  String get seekerSkillsMax => 'You can pick up to 5.';

  @override
  String seekerSkillsSemantics(int count) {
    return 'Skills, optional, pick up to 5, $count picked';
  }

  @override
  String get skillCateringWaiter => 'Waiter or catering';

  @override
  String get skillKitchenHelper => 'Kitchen helper';

  @override
  String get skillWorkshopAssistant => 'Workshop helper';

  @override
  String get skillAutomotiveHelper => 'Vehicle helper';

  @override
  String get skillShopAssistant => 'Shop helper';

  @override
  String get skillDelivery => 'Delivery';

  @override
  String get skillEventStaff => 'Event work';

  @override
  String get skillLoadingUnloading => 'Loading';

  @override
  String get skillFarmField => 'Farm work';

  @override
  String get skillCleaning => 'Cleaning';

  @override
  String get skillOther => 'Other';

  @override
  String get seekerRadiusLabel => 'How far will you go?';

  @override
  String get seekerRadiusHelper => 'Optional. You can change this later.';

  @override
  String seekerRadiusKm(int km) {
    return '$km km';
  }

  @override
  String seekerRadiusSemantics(int km) {
    return 'How far will you go, 5 choices, $km kilometres selected';
  }

  @override
  String get seekerNeed => 'Enter your name and choose your area to continue.';

  @override
  String get seekerNeedSetup => 'Choose your area and pick a skill to continue.';

  @override
  String get employerProfileTitle => 'Your hiring details';

  @override
  String get employerNameLabel => 'Business or your name';

  @override
  String get employerNameHelper => 'Workers see this name on your jobs.';

  @override
  String get employerNameHelperHome => 'Workers see your first name and one letter of your last name.';

  @override
  String get employerNameErrEmpty => 'Enter a name.';

  @override
  String get employerNameErrLong => 'That name is too long. Use up to 60 letters.';

  @override
  String get employerTypeLabel => 'What kind of employer are you?';

  @override
  String get employerTypeSemantics => 'What kind of employer are you, 8 choices';

  @override
  String get employerTypeHotel => 'Hotel or restaurant';

  @override
  String get employerTypeCaterer => 'Caterer';

  @override
  String get employerTypeWorkshop => 'Workshop';

  @override
  String get employerTypeShop => 'Shop';

  @override
  String get employerTypeFarm => 'Farm';

  @override
  String get employerTypeEvents => 'Event organiser';

  @override
  String get employerTypeHousehold => 'Household';

  @override
  String get employerTypeOther => 'Other';

  @override
  String get employerAddressLabel => 'Address';

  @override
  String get employerAddressHelper => 'Street, building and area.';

  @override
  String get employerAddressErr => 'Enter your address.';

  @override
  String get employerAddressErrLong => 'That address is too long. Use up to 120 letters.';

  @override
  String get employerPinLabel => 'Pin on the map';

  @override
  String get employerPinNone => 'Set the pin';

  @override
  String employerPinSet(String area) {
    return 'Pin set near $area';
  }

  @override
  String get employerNotePremises => 'Workers will see this address before they apply.';

  @override
  String get employerNoteHome =>
      'Workers see only an approximate area until you confirm them. Your exact address stays private.';

  @override
  String get employerNoteEachJob => 'Each job can use its own place when you post.';

  @override
  String get employerNoteReview => 'Your first job is checked before workers see it. This usually takes a short while.';

  @override
  String get employerNeed => 'Fill in the name, kind, address and pin to continue.';

  @override
  String get pinTitle => 'Set your location';

  @override
  String get pinHelp => 'Move the map so the pin is on your door.';

  @override
  String pinNear(String area) {
    return 'Near $area';
  }

  @override
  String get pinConfirm => 'Confirm location';

  @override
  String get pinLoading => 'Map is loading';

  @override
  String get pinTilesFail => 'The map did not load. You can choose your area instead.';

  @override
  String get pinChooseArea => 'Choose my area instead';

  @override
  String pinFar(String area, String appName) {
    return 'This is outside $area. $appName works in $area for now.';
  }

  @override
  String get pinNudge => 'Move pin with buttons';

  @override
  String get pinMoveNorth => 'Move north';

  @override
  String get pinMoveSouth => 'Move south';

  @override
  String get pinMoveEast => 'Move east';

  @override
  String get pinMoveWest => 'Move west';

  @override
  String get pinZoomIn => 'Zoom in';

  @override
  String get pinZoomOut => 'Zoom out';

  @override
  String pinSemantics(String area) {
    return 'Map. The pin is near $area.';
  }

  @override
  String get mapAttribution => '© OpenStreetMap contributors';

  @override
  String get meSetupHiring => 'Set up hiring';

  @override
  String get meSetupFinding => 'Set up finding work';

  @override
  String get spaceCardHiring => 'Hiring side';

  @override
  String get spaceCardFinding => 'Finding work side';

  @override
  String get spaceCardNotSet => 'Not set up yet. Set up takes about a minute.';

  @override
  String get spaceCardReady => 'Set up and ready.';

  @override
  String get spaceKeptApart => 'The two sides are kept apart. You cannot apply to your own jobs.';

  @override
  String get spaceNowHiring => 'You are now hiring.';

  @override
  String get spaceNowFinding => 'You are now finding work.';

  @override
  String get setupTitleHiring => 'Set up hiring';

  @override
  String get setupTitleFinding => 'Set up finding work';

  @override
  String get setupIntro => 'This takes about a minute. Your number and age are already saved.';

  @override
  String get setupSavedLine => 'Your number and age are already saved.';

  @override
  String get setupStart => 'Start setup';

  @override
  String get setupLater => 'Not now';

  @override
  String get setupSave => 'Save and switch';

  @override
  String get setupSavedHiring => 'Saved. You are now hiring.';

  @override
  String get setupSavedFinding => 'Saved. You are now finding work.';

  @override
  String get setupLeaveTitle => 'Leave setup?';

  @override
  String get setupLeaveBody => 'What you typed will not be saved.';

  @override
  String get setupLeaveStay => 'Keep editing';

  @override
  String get setupLeaveGo => 'Leave';

  @override
  String get logoutTitle => 'Log out?';

  @override
  String get logoutBody => 'You will need a new code to log in again. Your profile and jobs stay saved.';

  @override
  String get logoutConfirm => 'Log out';

  @override
  String get logoutStay => 'Stay logged in';

  @override
  String meSummaryArea(String area) {
    return 'Area: $area';
  }

  @override
  String meSummarySkills(String skills) {
    return 'Skills: $skills';
  }

  @override
  String meSummaryRadius(int km) {
    return 'Up to $km km';
  }

  @override
  String meSummaryBusiness(String name, String type) {
    return '$name, $type';
  }
}
