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
  String whenSemantics(String day, String from, String to) {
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
  String get snackLater => 'This screen is not built yet.';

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
  String get emptyAlertsBody => 'We will tell you when something changes.';

  @override
  String get emptyEmployerAlertsBody => 'You will see replies to your posts here.';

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
  String postsConfirmedOf(int done, int total) {
    return 'Confirmed $done of $total';
  }

  @override
  String get applicantAccept => 'Accept';

  @override
  String get applicantReject => 'Reject';

  @override
  String get postTitle => 'Post a job';

  @override
  String get postWhatWork => 'What work?';

  @override
  String get postJobTitle => 'Title';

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
    return 'You have reached the limit of $total people for new employers.';
  }

  @override
  String postBackupsAutoNote(int n, int total) {
    return 'Backups set to $n: new employers can book $total people in total.';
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

  @override
  String get postCategoryHelper => 'Pick the closest kind of work. We fill in the rest.';

  @override
  String postFilledFrom(String category) {
    return 'Filled in from $category. Change anything.';
  }

  @override
  String get postCategoryErr => 'Pick a kind of work.';

  @override
  String get postTitleHintCateringWaiter => 'Waiter / server';

  @override
  String get postTitleHintKitchenHelper => 'Kitchen helper';

  @override
  String get postTitleHintWorkshopAssistant => 'Workshop assistant';

  @override
  String get postTitleHintAutomotiveHelper => 'Vehicle workshop helper';

  @override
  String get postTitleHintShopAssistant => 'Shop assistant';

  @override
  String get postTitleHintDelivery => 'Delivery helper';

  @override
  String get postTitleHintEventStaff => 'Event helper';

  @override
  String get postTitleHintLoadingUnloading => 'Loading and unloading';

  @override
  String get postTitleHintFarmField => 'Farm worker';

  @override
  String get postTitleHintCleaning => 'Cleaning helper';

  @override
  String get postTitleHintOther => 'Say the job in a few words';

  @override
  String postTitleUseHint(String title) {
    return 'Use \"$title\"';
  }

  @override
  String get postDescDefaultCateringWaiter => 'Help serve guests at an event.';

  @override
  String get postDescDefaultKitchenHelper => 'Help in the kitchen with cutting and cleaning.';

  @override
  String get postDescDefaultWorkshopAssistant => 'Help in the workshop.';

  @override
  String get postDescDefaultAutomotiveHelper => 'Help with vehicle repair work.';

  @override
  String get postDescDefaultShopAssistant => 'Help customers and keep the shop tidy.';

  @override
  String get postDescDefaultDelivery => 'Deliver items in and near Kottayam.';

  @override
  String get postDescDefaultEventStaff => 'Help set up and run an event.';

  @override
  String get postDescDefaultLoadingUnloading => 'Load and unload goods.';

  @override
  String get postDescDefaultFarmField => 'Help with work in the field.';

  @override
  String get postDescDefaultCleaning => 'Clean the place and keep it tidy.';

  @override
  String get postTitleErrShort => 'Enter a title with at least 3 letters.';

  @override
  String get postTitleErrLong => 'That title is too long. Use up to 80 letters.';

  @override
  String get postDatePick => 'Pick a date';

  @override
  String get postDateHelper => 'You can post up to 60 days ahead.';

  @override
  String get postTodayLate => 'Too late to post for today.';

  @override
  String get postStarts => 'Starts';

  @override
  String get postEnds => 'Ends';

  @override
  String get postStartSheet => 'Start time';

  @override
  String get postEndSheet => 'End time';

  @override
  String get postSlotSelected => 'Selected';

  @override
  String get postSlotTooSoon => 'Too soon';

  @override
  String postSlotTomorrow(String time) {
    return '$time tomorrow';
  }

  @override
  String postSlotSemantics(String time) {
    return '$time';
  }

  @override
  String postSlotSemanticsSelected(String time) {
    return '$time, selected';
  }

  @override
  String postSlotSemanticsTooSoon(String time) {
    return '$time, too soon, not available';
  }

  @override
  String postLeadHelper(String lead) {
    return 'New employers can post at least $lead ahead.';
  }

  @override
  String postLeadHelperTrusted(String lead) {
    return 'You can post at least $lead ahead.';
  }

  @override
  String postEndsNextDay(String time) {
    return 'Ends tomorrow at $time';
  }

  @override
  String get postEndErr => 'Pick an end time after the start time.';

  @override
  String postStartErrSoon(String time) {
    return 'Start time is too soon. The earliest is $time.';
  }

  @override
  String postUseEarliest(String time) {
    return 'Use $time';
  }

  @override
  String get postStartErrFar => 'That is too far ahead. Pick a date within 60 days.';

  @override
  String get postPayHelper => 'One fixed amount. No ranges.';

  @override
  String get postPayTypeLabel => 'Pay is';

  @override
  String get postPayDay => 'per day';

  @override
  String get postPayHour => 'per hour';

  @override
  String get postPayFixed => 'for the whole job';

  @override
  String get postPayErrEmpty => 'Enter the pay.';

  @override
  String postPayErrMax(int max) {
    return 'That is too high. Enter up to Rs $max.';
  }

  @override
  String postPayWarnDay(int floor) {
    return 'This is less than Rs $floor a day. Workers may skip it. You can still post.';
  }

  @override
  String postPayWarnHour(int floor) {
    return 'This is less than Rs $floor an hour. Workers may skip it. You can still post.';
  }

  @override
  String postPayWarnFixed(int floor) {
    return 'This is less than Rs $floor for each hour of the job. Workers may skip it. You can still post.';
  }

  @override
  String get postPayWarnHigh => 'Check the amount. It is higher than usual pay near Kottayam. You can still post.';

  @override
  String get postBackupsLowerFirst => 'Lower backups first to add more workers.';

  @override
  String postCountsAnnounce(int needed, int backups) {
    String _temp0 = intl.Intl.pluralLogic(
      needed,
      locale: localeName,
      other: '$needed workers needed',
      one: '1 worker needed',
    );
    String _temp1 = intl.Intl.pluralLogic(
      backups,
      locale: localeName,
      other: '$backups backups',
      one: '1 backup',
      zero: 'No backups',
    );
    return '$_temp0. $_temp1.';
  }

  @override
  String get postWhere => 'Where';

  @override
  String get postWhereSaved => 'My saved place';

  @override
  String get postWhereOther => 'Another place';

  @override
  String postWhereNear(String area) {
    return 'Near $area';
  }

  @override
  String get postWhereChange => 'Change place';

  @override
  String get postWherePick => 'Choose the place on the map';

  @override
  String get postKindLabel => 'What kind of place is it?';

  @override
  String get postKindBusiness => 'A business or shop';

  @override
  String get postKindHome => 'A home or private place';

  @override
  String get postKindErr => 'Pick one.';

  @override
  String get postPlaceErr => 'Choose the place on the map.';

  @override
  String get postExpoExact => 'Workers see this place on the map before they apply.';

  @override
  String get postExpoFirst => 'Your first job shows an area. After we check it, a business can show its exact place.';

  @override
  String get postExpoApprox => 'Workers see only an area until you confirm them. Your exact address stays private.';

  @override
  String get postHintLabel => 'Landmark or directions (optional)';

  @override
  String get postHintLabelRequired => 'Landmark or directions';

  @override
  String get postHintHelper => 'Only workers you confirm see this. We delete the exact place 7 days after the job.';

  @override
  String get postHintErrLong => 'Use up to 200 letters.';

  @override
  String get postHintErrRequired => 'Add a landmark or directions for a home or private place.';

  @override
  String get postSavedAddressNote => 'We use the address saved in your hiring details.';

  @override
  String get postDetails => 'Details and requirements';

  @override
  String postDetailsSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count requirements',
      one: '1 requirement',
      zero: 'No requirements',
    );
    return '$_temp0';
  }

  @override
  String get postDescLabel => 'Details';

  @override
  String get postDescHelper => 'Do not add phone numbers or links. Workers get your contact after you confirm them.';

  @override
  String get postDescErrLong => 'That is too long. Use up to 2000 letters.';

  @override
  String get postReqLabel => 'Good to know';

  @override
  String get postReqExperience => 'Experience needed';

  @override
  String get postReqTransport => 'Own transport';

  @override
  String get postReqNeat => 'Neat clothes';

  @override
  String get postReqLift => 'Can lift heavy things';

  @override
  String get postReqTools => 'Own tools';

  @override
  String get postReqFood => 'Food provided';

  @override
  String get postReqLate => 'Can work late';

  @override
  String postFixCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Fix $count things to continue',
      one: 'Fix 1 thing to continue',
    );
    return '$_temp0';
  }

  @override
  String get postDraftBack => 'Your draft is back.';

  @override
  String get postDraftStartOver => 'Start over';

  @override
  String get postErrMarked => 'Check this text.';

  @override
  String get previewTitle => 'Check your job';

  @override
  String get previewIntro => 'This is how workers see it.';

  @override
  String previewAreaLine(String area) {
    return 'Area near $area';
  }

  @override
  String previewNearLine(String area) {
    return 'Near $area';
  }

  @override
  String previewNeeded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count workers needed',
      one: '1 worker needed',
    );
    return '$_temp0';
  }

  @override
  String previewBackups(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count backups',
      one: '1 backup',
      zero: 'No backups',
    );
    return '$_temp0';
  }

  @override
  String get previewLandmarkNote => 'Only confirmed workers see this.';

  @override
  String get previewNoteFirst => 'Your first job is checked before workers see it. This usually takes less than a day.';

  @override
  String get previewNoteStillChecked => 'Jobs from new employers are checked until your first job is cleared.';

  @override
  String get previewNoteComp =>
      'Pay is settled directly with workers. If you cancel late, you may owe them compensation.';

  @override
  String get previewNoteNumberNew => 'You see a worker\'s number after they tap \"Yes, I\'m coming\".';

  @override
  String get previewNoteNumberTrusted => 'You see a worker\'s number as soon as you confirm them.';

  @override
  String get previewStale => 'The start time is now too soon.';

  @override
  String get previewChangeTime => 'Change time';

  @override
  String get previewPost => 'Post job';

  @override
  String get previewPosting => 'Posting';

  @override
  String get previewEdit => 'Edit';

  @override
  String get postedTitle => 'Posted.';

  @override
  String get postedBody => 'We will tell you when people apply.';

  @override
  String get postedSeePosts => 'See my posts';

  @override
  String get postedAnother => 'Post another job';

  @override
  String get postedSpoken => 'Job posted.';

  @override
  String get heldTitle => 'We are checking your job';

  @override
  String get heldBody => 'We are checking this job before workers see it. Your job is saved.';

  @override
  String get heldUsually => 'This usually takes less than a day. We will tell you when it is done.';

  @override
  String get heldNoRepost => 'You do not need to post it again.';

  @override
  String get heldStartPasses => 'If your start time passes first, you will need to post again.';

  @override
  String get heldSeePosts => 'See my posts';

  @override
  String get heldBanner => 'Under review. Workers cannot see this job yet.';

  @override
  String postErrLead(String lead, String time) {
    return 'Start time is too soon. You can post at least $lead ahead. The earliest is $time.';
  }

  @override
  String get postErrHorizon => 'That is too far ahead. Pick a date within 60 days.';

  @override
  String get postErrRate => 'You have reached today\'s limit for new jobs. Try again tomorrow. Your job is saved here.';

  @override
  String postErrActive(int count) {
    return 'You have $count open jobs. Cancel one to post another.';
  }

  @override
  String get postErrPolicy => 'We cannot post this job as written. Change the title or details and try again.';

  @override
  String postErrNewSlots(int total) {
    return 'New employers can book $total people in total. Lower the numbers.';
  }

  @override
  String postErrNewHours(int hours) {
    return 'New employers can post jobs up to $hours hours long. Shorten the time.';
  }

  @override
  String get postErrCounts => 'Check the number of workers and backups.';

  @override
  String get postErrArea =>
      'This place is outside Kottayam. Find My Work works in Kottayam for now. Choose another place.';

  @override
  String get postErrProfile => 'Finish your hiring details first.';

  @override
  String get postErrProfileCta => 'Set up hiring';

  @override
  String get postErrSlow => 'We are not sure the job was sent. Tap Post job again. It will not post twice.';

  @override
  String get postErrField => 'Check this and try again.';

  @override
  String get postErrSeeMyPosts => 'See my posts';

  @override
  String get owedTitle => 'You cannot post right now';

  @override
  String owedBody(int count, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'You owe Rs $total in total to $count workers for jobs you cancelled late. You can post again when each one says they received it.',
      one:
          'You owe Rs $total to 1 worker for a job you cancelled late. You can post again when they say they received it.',
    );
    return '$_temp0';
  }

  @override
  String get owedCta => 'See who is owed';

  @override
  String get myPostsSegActive => 'Active';

  @override
  String get myPostsSegFilled => 'Filled';

  @override
  String get myPostsSegPast => 'Past';

  @override
  String get myPostsSegSemantics => 'Show posts';

  @override
  String get myPostsEmptyTitle => 'Post your first job';

  @override
  String get myPostsEmptyBody => 'It is free. It takes about a minute.';

  @override
  String get myPostsEmptyCta => 'Post a job';

  @override
  String get myPostsEmptySeg => 'Nothing here yet.';

  @override
  String get myPostsLoadError => 'We could not load your posts. Retry.';

  @override
  String myPostsUpdated(String time) {
    return 'Updated $time ago';
  }

  @override
  String get myPostsJustNow => 'Updated just now';

  @override
  String get postStatusLive => 'Live';

  @override
  String get postStatusHeld => 'Under review';

  @override
  String get postStatusRemoved => 'Not published';

  @override
  String get postStatusCancelled => 'Cancelled';

  @override
  String get postStatusExpired => 'Expired';

  @override
  String get postStatusFilled => 'Filled';

  @override
  String get postStatusEnded => 'Ended';

  @override
  String postCardSemantics(String title, String status, String when, String counts) {
    return '$title, $status, $when, $counts';
  }

  @override
  String get jobDetailTitle => 'Your post';

  @override
  String get jobDetailNoEdit => 'Need to change something? Cancel this job and post it again.';

  @override
  String jobDetailPosted(String date) {
    return 'Posted $date';
  }

  @override
  String jobDetailBackupsOf(int done, int total) {
    return 'Backups $done of $total';
  }

  @override
  String get jobDetailAddressSaved => 'Address saved. Workers see it only after you accept them.';

  @override
  String get jobDetailRemoved => 'Not published. This post did not meet our posting rules.';

  @override
  String get jobDetailExpired => 'This job has ended. Post it again if you still need workers.';

  @override
  String get jobDetailExpiredReview => 'Expired before review. Post again.';

  @override
  String get jobDetailNotFound => 'We could not find this job.';

  @override
  String get cancelButton => 'Cancel job';

  @override
  String get cancelBody => 'Workers will not see it any more. It costs you nothing because no one is confirmed.';

  @override
  String get cancelReasonLabel => 'Why are you cancelling?';

  @override
  String get cancelReasonNone => 'I do not need workers now';

  @override
  String get cancelReasonWeather => 'Bad weather';

  @override
  String get cancelReasonVenue => 'The place is not available';

  @override
  String get cancelReasonElsewhere => 'I found someone else';

  @override
  String get cancelReasonEmergency => 'Medical or family emergency';

  @override
  String get cancelReasonOther => 'Another reason';

  @override
  String get cancelNeedReason => 'Choose a reason to continue.';

  @override
  String get cancelKeep => 'Keep the job';

  @override
  String get cancelDone => 'Job cancelled.';

  @override
  String get cancelErrState => 'This job cannot be cancelled now.';

  @override
  String get cancelErrNotFound => 'We could not find this job.';

  @override
  String feedAreaNear(String area) {
    return 'Near $area';
  }

  @override
  String get feedAreaChange => 'Change area';

  @override
  String feedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count jobs', one: '1 job');
    return '$_temp0';
  }

  @override
  String get filterTomorrow => 'Tomorrow';

  @override
  String get filterNext7 => 'Next 7 days';

  @override
  String get feedChipWorkType => 'Work type';

  @override
  String feedChipWorkTypeMany(String name, int count) {
    return '$name +$count';
  }

  @override
  String feedChipDistance(int km) {
    return 'Within $km km';
  }

  @override
  String get feedChipDistanceAny => 'Anywhere in Kottayam';

  @override
  String feedChipFilters(int count) {
    return 'Filters $count';
  }

  @override
  String get feedChipFiltersNone => 'Filters';

  @override
  String get feedChipOpensHint => 'Opens filters';

  @override
  String feedChipNoneChosen(String label) {
    return '$label, none chosen';
  }

  @override
  String get feedRescueHeader => 'Same-day work for you';

  @override
  String jobDistanceBandUnder(int high) {
    return 'under $high km';
  }

  @override
  String jobDistanceBandUnderSpoken(int high) {
    return 'under $high kilometres';
  }

  @override
  String jobDistanceBandOver(int low) {
    return 'over $low km';
  }

  @override
  String jobDistanceBandOverSpoken(int low) {
    return 'over $low kilometres';
  }

  @override
  String feedPlaceLine(String distance, String area) {
    return '$distance, $area';
  }

  @override
  String jobBackupSpotsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count backup spots left',
      one: '1 backup spot left',
    );
    return '$_temp0';
  }

  @override
  String get jobBackupPill => 'Backup spots';

  @override
  String get feedNewSpoken => 'New, no ratings yet';

  @override
  String get feedEmployerFallback => 'Employer';

  @override
  String get feedCardHint => 'Opens job details';

  @override
  String get feedLoading => 'Loading jobs';

  @override
  String get feedLoadingMore => 'Loading more jobs';

  @override
  String get feedMoreError => 'Could not load more jobs.';

  @override
  String get feedLoadMoreButton => 'Load more jobs';

  @override
  String get feedEnd => 'You have seen all jobs.';

  @override
  String feedOfflineCached(String time) {
    return 'Saved list from $time. You are offline.';
  }

  @override
  String get feedRefreshFailed => 'We could not refresh. Your list is still here.';

  @override
  String get feedOfflineTitle => 'No internet';

  @override
  String get feedOfflineBody => 'Connect to see jobs near you.';

  @override
  String get feedErrorTitle => 'We could not load jobs';

  @override
  String get feedErrorBody => 'Your area and filters are saved. Try again.';

  @override
  String get commonBackOnline => 'Back online';

  @override
  String get feedResultsNone => 'No jobs found.';

  @override
  String feedResultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count jobs found.', one: '1 job found.');
    return '$_temp0';
  }

  @override
  String feedResultsMore(int count) {
    return '$count jobs found. More load as you scroll.';
  }

  @override
  String get feedRefreshAction => 'Refresh jobs';

  @override
  String get feedNoAreaTitle => 'Choose your area';

  @override
  String get feedNoAreaBody => 'Pick the town nearest you to see jobs.';

  @override
  String get feedNoAreaCta => 'Choose area';

  @override
  String get timeAgoJustNow => 'just now';

  @override
  String timeAgoMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count minutes ago', one: '1 minute ago');
    return '$_temp0';
  }

  @override
  String timeAgoHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count hours ago', one: '1 hour ago');
    return '$_temp0';
  }

  @override
  String get thinNoneTitle => 'No jobs open right now';

  @override
  String get thinNoneBody => 'Employers add jobs through the week.';

  @override
  String get thinNoneRefresh => 'Refresh';

  @override
  String get thinCloseTitle => 'No jobs close to you right now';

  @override
  String get feedFartherTitle => 'Farther away';

  @override
  String get feedFartherNote => 'Jobs within 50 km. Check the travel cost before you apply.';

  @override
  String thinRangeTitle(int km) {
    return 'No jobs within $km km';
  }

  @override
  String get thinRangeBody => 'Jobs may be open farther away.';

  @override
  String get thinRangeCta => 'Show farther';

  @override
  String get thinFilteredTitle => 'No jobs match';

  @override
  String get thinFilteredBody => 'Try fewer filters.';

  @override
  String get thinFilteredClear => 'Clear all';

  @override
  String get thinFilteredWeek => 'See the next 7 days';

  @override
  String get filterTitle => 'Filter jobs';

  @override
  String get filterClose => 'Close filters';

  @override
  String get filterDayTitle => 'Day';

  @override
  String get filterDayGroup => 'Day, single choice';

  @override
  String get filterDayAny => 'Any day';

  @override
  String get filterDayPick => 'Pick a date';

  @override
  String get filterDayNext7Helper => 'Next 7 days means today and the next 6 days.';

  @override
  String get filterWorkTitle => 'Type of work';

  @override
  String get filterWorkGroup => 'Type of work, choose any';

  @override
  String get filterWorkHelper => 'Pick as many as you like.';

  @override
  String get filterPayTitle => 'Pay';

  @override
  String get filterPayAny => 'Any pay';

  @override
  String get filterPayDay => 'Per day';

  @override
  String get filterPayHour => 'Per hour';

  @override
  String get filterPayJob => 'Whole job';

  @override
  String get filterPayMinTitle => 'At least';

  @override
  String get filterPayMinAny => 'Any amount';

  @override
  String filterPayMinChip(String amount) {
    return 'Rs $amount';
  }

  @override
  String get filterPayHelper => 'Pick how the job pays first. The amount compares only with that kind of pay.';

  @override
  String get filterDistTitle => 'Distance';

  @override
  String filterDistChip(int km) {
    return '$km km';
  }

  @override
  String filterDistHelper(String area) {
    return 'Measured from the middle of $area.';
  }

  @override
  String get filterApply => 'Show jobs';

  @override
  String get filterClear => 'Clear all';

  @override
  String get filterCategoriesLoading => 'Loading types of work';

  @override
  String get areaChangeTitle => 'Change your area';

  @override
  String get areaChangeBody => 'Jobs are measured from the middle of your area. We never use your exact location.';

  @override
  String get areaChangeNeed => 'Choose a different area to save.';

  @override
  String areaChangeDone(String area) {
    return 'Area changed to $area.';
  }

  @override
  String workerJobDuration(int hours) {
    String _temp0 = intl.Intl.pluralLogic(hours, locale: localeName, other: '$hours hours', one: '1 hour');
    return '$_temp0';
  }

  @override
  String workerJobEndsNext(String time) {
    return 'Ends tomorrow at $time';
  }

  @override
  String get workerJobPlaceTitle => 'Place';

  @override
  String workerJobPlaceExact(String area) {
    return 'Near $area';
  }

  @override
  String workerJobPlaceExactDistance(String distance) {
    return '$distance from your area';
  }

  @override
  String workerJobPlaceApprox(String area) {
    return 'Area near $area';
  }

  @override
  String get workerJobPlaceApproxBody => 'The place is somewhere in this area.';

  @override
  String workerJobPlaceApproxSpoken(String area) {
    return 'Map. Area near $area. The place is somewhere in this area.';
  }

  @override
  String workerJobPlaceExactSpoken(String area) {
    return 'Map. Near $area.';
  }

  @override
  String workerJobDistanceFrom(String area) {
    return 'Distance is from the middle of $area.';
  }

  @override
  String get workerJobLockApprox => 'Exact address after you are confirmed';

  @override
  String get workerJobLockApproxWhy => 'This keeps the employer\'s home private.';

  @override
  String get workerJobLockExact => 'Landmark and directions after you are confirmed';

  @override
  String workerJobLockedSpoken(String text) {
    return 'Locked. $text';
  }

  @override
  String get workerJobMapUnavailable => 'Map not available.';

  @override
  String get workerJobWalk => 'Under 1 km. You can walk it.';

  @override
  String get workerJobPlacesTitle => 'Places';

  @override
  String workerJobPlaces(int needed, int left) {
    String _temp0 = intl.Intl.pluralLogic(
      needed,
      locale: localeName,
      other: '$needed workers needed.',
      one: '1 worker needed.',
    );
    String _temp1 = intl.Intl.pluralLogic(left, locale: localeName, other: '$left spots left.', one: '1 spot left.');
    return '$_temp0 $_temp1';
  }

  @override
  String workerJobBackups(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count backup spots left.',
      one: '1 backup spot left.',
    );
    return '$_temp0';
  }

  @override
  String get workerJobStandby => 'All places are taken. Backup spots are open. Backups are called if a place opens.';

  @override
  String get workerJobGoodToKnow => 'Good to know';

  @override
  String workerJobGoodToKnowSpoken(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count items', one: '1 item');
    return 'Good to know, $_temp0';
  }

  @override
  String get workerJobAbout => 'About the job';

  @override
  String get workerJobEmployer => 'Employer';

  @override
  String get workerJobNoRatings => 'No ratings yet';

  @override
  String get workerJobPhoneLocked => 'Phone numbers are shared after you are confirmed.';

  @override
  String get workerJobPayNote => 'Pay is settled directly with the employer, outside the app.';

  @override
  String get workerJobApply => 'Apply';

  @override
  String get workerJobUnavailableTitle => 'This job is no longer available';

  @override
  String get workerJobUnavailableBody => 'It may be filled, cancelled or already started.';

  @override
  String get workerJobBack => 'Back to jobs';

  @override
  String get workerJobOffline => 'Connect to see the full details.';

  @override
  String get workerJobLoadError => 'We could not load this job. Try again.';

  @override
  String get jobDistanceVeryNear => 'under 0.1 km';

  @override
  String get jobDistanceVeryNearSpoken => 'under 0.1 kilometres';

  @override
  String get workerJobApplyBackup => 'Apply as backup';

  @override
  String get workerJobBackupLine => 'All places are taken. If a place opens, backups are called in order.';

  @override
  String get workerJobAppliedLine => 'You applied. Waiting for the employer.';

  @override
  String get workerJobWithdraw => 'Withdraw application';

  @override
  String get workerJobConfirmedLine => 'You are confirmed for this job.';

  @override
  String workerJobStandbyLine(int n) {
    return 'You are on standby, number $n.';
  }

  @override
  String get workerJobOpenBooking => 'Open my booking';

  @override
  String get workerJobNotSelected => 'Not selected for this job.';

  @override
  String get workerJobClosedLine => 'Applications for this job are closed.';

  @override
  String get workerJobStartedLine => 'This job has started.';

  @override
  String get workerJobEndedLine => 'This job has ended.';

  @override
  String get workerJobCancelledLine => 'This job was cancelled.';

  @override
  String applyTitle(String title) {
    return 'Apply for $title';
  }

  @override
  String get applyBackupNote => 'All places are taken now. You apply as a backup.';

  @override
  String get applyNoteTitle => 'Tell the employer (optional)';

  @override
  String get applyNoteReach => 'I can reach on time';

  @override
  String get applyNoteExperience => 'I have experience';

  @override
  String get applyNoteBike => 'I have a bike';

  @override
  String get applyNumberNote => 'Your phone number is shared only if the employer confirms you.';

  @override
  String get applyPayNote => 'Pay is settled directly with the employer, outside the app.';

  @override
  String get applyClash => 'You already have a job at this time. If both employers confirm you, only one can stay.';

  @override
  String get applySend => 'Send application';

  @override
  String get applyNotNow => 'Not now';

  @override
  String get applySentTitle => 'Application sent';

  @override
  String get applySentBody => 'We will show the answer in My Jobs. Pull down there to check.';

  @override
  String get applySeeJobs => 'See my jobs';

  @override
  String get applyBackToJobs => 'Back to jobs';

  @override
  String get applyAlready => 'You already applied to this job.';

  @override
  String get applyErrOffline => 'No internet. Your application was not sent. Connect and try again.';

  @override
  String get applyErrFull => 'This job just filled up.';

  @override
  String get applyErrClosed => 'Applications for this job are closed.';

  @override
  String get applyErrServer => 'Something went wrong on our side. Your application was not sent. Try again.';

  @override
  String get applyErrAgain => 'You cannot apply to this job again.';

  @override
  String get applyErrTooMany => 'You have too many open applications. Withdraw one, then try again.';

  @override
  String get withdrawTitle => 'Withdraw your application?';

  @override
  String get withdrawBody => 'You can apply again if there is still room.';

  @override
  String get withdrawConfirm => 'Withdraw';

  @override
  String get withdrawKeep => 'Keep application';

  @override
  String get withdrawDone => 'Application withdrawn.';

  @override
  String get applicationChanged => 'This application has already changed.';

  @override
  String myJobsChipConfirmed(int count) {
    return 'Confirmed $count';
  }

  @override
  String myJobsChipPending(int count) {
    return 'Pending $count';
  }

  @override
  String myJobsChipStandby(int count) {
    return 'Standby $count';
  }

  @override
  String get myJobsChipClosed => 'Closed';

  @override
  String get myJobsEmptyTitle => 'No jobs yet';

  @override
  String get myJobsEmptyBody => 'Jobs you apply for show here.';

  @override
  String get myJobsEmptyCta => 'Find jobs';

  @override
  String myJobsEmptyChip(String chip) {
    return 'Nothing in $chip right now.';
  }

  @override
  String get myJobsLoadError => 'We could not load your jobs';

  @override
  String get myJobsLoadErrorBody => 'Try again.';

  @override
  String get myJobsOfflineTitle => 'No internet';

  @override
  String get myJobsOfflineBody => 'Connect to see your jobs.';

  @override
  String myJobsSaved(String time) {
    return 'Saved list from $time. You are offline.';
  }

  @override
  String get myJobsRefreshFailed => 'We could not refresh. Your list is still here.';

  @override
  String get myJobsUpdated => 'Updated';

  @override
  String get myJobsUpdatedSpoken => 'My jobs updated.';

  @override
  String myJobsNowConfirmed(String title) {
    return '$title is now confirmed.';
  }

  @override
  String myJobsChipSpoken(String label, int count) {
    return '$label, $count';
  }

  @override
  String get myJobsMore => 'Show more';

  @override
  String stubPending(String time) {
    return 'Applied $time.';
  }

  @override
  String get stubPendingFull => 'All places are taken now. You may be added as a backup.';

  @override
  String get stubConfirmedAsk => 'Tap to tell the employer you are coming.';

  @override
  String get stubConfirmedDone => 'You told the employer you are coming.';

  @override
  String get stubPromoted => 'A place opened and you moved up.';

  @override
  String get stubStandbyFirst => 'You are first in line.';

  @override
  String stubStandbyN(int n) {
    return 'You are number $n in line. If a place opens, you move up.';
  }

  @override
  String get stubNotSelected => 'Not selected.';

  @override
  String get stubWithdrew => 'You withdrew.';

  @override
  String get stubLeftStandby => 'You left standby.';

  @override
  String get stubICancelled => 'You cancelled this booking.';

  @override
  String get stubRemoved => 'The employer removed you from this job. This does not affect your reliability.';

  @override
  String get stubJobCancelled => 'This job was cancelled.';

  @override
  String get stubJobEnded => 'Job ended.';

  @override
  String get leaveStandby => 'Leave standby';

  @override
  String get bookingTitle => 'My booking';

  @override
  String get bookingConfirmedTitle => 'You are confirmed!';

  @override
  String bookingPendingLine(String time) {
    return 'Applied $time. Waiting for the employer.';
  }

  @override
  String get bookingStandbyContact => 'Contact opens if a place opens for you.';

  @override
  String get bookingComingButton => 'Yes, I\'m coming';

  @override
  String get bookingComingHelp =>
      'Tap to tell the employer you are coming. Some employers see your number only after you tap.';

  @override
  String get bookingComingHint => 'Tells the employer you will be there.';

  @override
  String bookingComingDoneAt(String when) {
    return 'You told the employer you are coming. $when';
  }

  @override
  String get bookingComingOffline => 'No internet. Not sent. Connect and try again.';

  @override
  String get bookingEmployer => 'Employer';

  @override
  String get bookingAddress => 'Address';

  @override
  String get bookingDirections => 'Directions';

  @override
  String get bookingAddressHidden => 'Address hidden.';

  @override
  String get bookingAddressLocked => 'Locked. Address after you are confirmed.';

  @override
  String get bookingContact => 'Contact';

  @override
  String contactCall(String first) {
    return 'Call $first';
  }

  @override
  String contactWhatsApp(String first) {
    return 'WhatsApp $first';
  }

  @override
  String contactUntil(String when) {
    return 'You can call until $when.';
  }

  @override
  String get contactUseNote => 'Use this number only for this job.';

  @override
  String get contactClosed => 'Contact closed. Phone numbers are shared only until 48 hours after the job.';

  @override
  String get contactDenied => 'Contact is not available now.';

  @override
  String get contactHeld => 'Contact is not available right now.';

  @override
  String get contactOffline => 'No internet. Connect and try again.';

  @override
  String get contactLoadError => 'We could not load the contact details. Try again.';

  @override
  String get contactFallbackTitle => 'Number';

  @override
  String contactFallbackBody(String number) {
    return 'We could not open the phone app. The number is $number.';
  }

  @override
  String get contactFallbackSpoken => 'We could not open the phone app. Copy the number to use it.';

  @override
  String get contactFallbackCopy => 'Copy number';

  @override
  String get contactFallbackCopied => 'Number copied.';

  @override
  String get contactFallbackClose => 'Close';

  @override
  String get bookingOffline => 'Connect to see the address and contact details.';

  @override
  String get bookingLoadError => 'We could not load this booking. Try again.';

  @override
  String get bookingPayNote => 'Pay is settled directly with the employer, outside the app.';

  @override
  String get cancelBookingButton => 'Cancel my booking';

  @override
  String get cancelBkTitle => 'Cancel your booking?';

  @override
  String get cancelBkEarly => 'More than 24 hours away. This is an early cancel. Your reliability drops a little.';

  @override
  String get cancelBkLate =>
      'Less than 24 hours away. This is a late cancel. Your reliability drops more. The employer may not find someone in time.';

  @override
  String get cancelBkFree =>
      'You were confirmed a short while ago. You can cancel now without affecting your reliability.';

  @override
  String get cancelBkPlain => 'If you cancel less than 24 hours before the start, it counts as a late cancel.';

  @override
  String cancelBkDeadline(String when) {
    return 'Cancel before $when to count as early.';
  }

  @override
  String get cancelBkExcusedGeneral => 'Your first cancel in any 30 days does not count against you.';

  @override
  String get cancelBkExcusedThis => 'This is your first cancel in 30 days. It will not count against you.';

  @override
  String get cancelBkReason => 'Why are you cancelling?';

  @override
  String get cancelBkReasonEmergency => 'Medical or family emergency';

  @override
  String get cancelBkReasonUnsafe => 'I feel unsafe';

  @override
  String get cancelBkReasonTransport => 'Transport problem';

  @override
  String get cancelBkReasonJob => 'Got another job';

  @override
  String get cancelBkReasonOther => 'Other';

  @override
  String get cancelBkReview => 'We will review this.';

  @override
  String get cancelBkNeedReason => 'Choose a reason to continue.';

  @override
  String get cancelBkKeep => 'Keep my booking';

  @override
  String get cancelBkConfirm => 'Cancel booking';

  @override
  String get cancelBkDoneExcused =>
      'Booking cancelled. The employer has been told. This cancel did not affect your reliability.';

  @override
  String get cancelBkDoneEarly => 'Booking cancelled. The employer has been told. Your reliability drops a little.';

  @override
  String get cancelBkDoneLate =>
      'Booking cancelled. The employer has been told. Your reliability will drop. Attend jobs to build it back.';

  @override
  String get cancelBkDoneReview => 'Booking cancelled. The employer has been told. We will review this.';

  @override
  String get cancelBkOffline => 'No internet. Your booking is not cancelled. Connect and try again.';

  @override
  String get cancelBkClosed => 'This booking is already closed.';

  @override
  String get leaveStandbyTitle => 'Leave standby?';

  @override
  String get leaveStandbyBody => 'You will leave the waiting list. This does not affect your reliability.';

  @override
  String get leaveStandbyConfirm => 'Leave standby';

  @override
  String get leaveStandbyStay => 'Stay on standby';

  @override
  String postsWaiting(int count) {
    return '$count waiting';
  }

  @override
  String get postsSeeApplicants => 'See applicants';

  @override
  String postsSeeApplicantsWaiting(int count) {
    return 'See applicants, $count waiting';
  }

  @override
  String postsCancelApplied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people have applied. They will see that the job was cancelled.',
      one: '1 person has applied. They will see that the job was cancelled.',
    );
    return '$_temp0';
  }

  @override
  String applicantsCounts(int confirmed, int needed, int backups, int limit) {
    return 'Confirmed $confirmed of $needed. Backups $backups of $limit.';
  }

  @override
  String get applicantsFullBackupsOpen => 'All places are taken. Backups are open.';

  @override
  String applicantsChipPending(int count) {
    return 'Pending $count';
  }

  @override
  String applicantsChipConfirmed(int count) {
    return 'Confirmed $count';
  }

  @override
  String applicantsChipBackups(int count) {
    return 'Backups $count';
  }

  @override
  String get applicantsChipClosed => 'Closed';

  @override
  String get applicantsEmptyTitle => 'No applicants yet';

  @override
  String get applicantsEmptyBody => 'Workers who apply show here.';

  @override
  String applicantsEmptyChip(String chip) {
    return 'Nothing in $chip right now.';
  }

  @override
  String get applicantsLoadError => 'We could not load your applicants';

  @override
  String get applicantsOffline => 'No internet. Connect to see your applicants.';

  @override
  String get applicantsUpdatedSpoken => 'Applicants updated.';

  @override
  String get applicantsTitle => 'Applicants';

  @override
  String applicantJobsDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count jobs done', one: '1 job done');
    return '$_temp0';
  }

  @override
  String applicantApplied(String time) {
    return 'Applied $time.';
  }

  @override
  String get applicantLockNew => 'Number opens after you accept and they say they are coming.';

  @override
  String get applicantLockTrusted => 'Number opens when you accept.';

  @override
  String get applicantAcceptBackup => 'Accept as backup';

  @override
  String get applicantAcceptBackupNote => 'All places are taken. This worker becomes a backup.';

  @override
  String get applicantFull => 'Spots and backups are full.';

  @override
  String applicantAccepting(String name) {
    return 'Accepting $name';
  }

  @override
  String applicantRejecting(String name) {
    return 'Rejecting $name';
  }

  @override
  String get applicantSending => 'Sending in 5 seconds.';

  @override
  String get applicantUndo => 'Undo';

  @override
  String applicantAcceptedNew(String name) {
    return '$name is confirmed. You see their number after they say they are coming.';
  }

  @override
  String applicantAcceptedTrusted(String name) {
    return '$name is confirmed. You can call them now.';
  }

  @override
  String applicantAcceptedBackup(String name) {
    return '$name is a backup. If a confirmed worker cancels, they take the place.';
  }

  @override
  String applicantRejected(String name) {
    return '$name was not selected.';
  }

  @override
  String get applicantErrFull => 'Places changed while you were deciding. We updated the list.';

  @override
  String applicantErrUnavailable(String name) {
    return '$name cannot take this job right now. Choose someone else.';
  }

  @override
  String get applicantErrJob => 'You cannot accept for this job now.';

  @override
  String get applicantErrGone => 'This application is no longer there.';

  @override
  String get applicantErrOffline => 'No internet. Your choice was not sent. Connect and try again.';

  @override
  String applicantWaiting(String first) {
    return 'Waiting for $first to confirm.';
  }

  @override
  String get applicantWaitingHelp => 'You see their number after they say they are coming.';

  @override
  String get applicantSaidYes => 'Said yes';

  @override
  String applicantBackupNumber(int n) {
    return 'Backup #$n';
  }

  @override
  String get applicantBackupContact => 'Contact opens if a place opens.';

  @override
  String get backupsHeader =>
      'Backups wait in order. If a confirmed worker cancels, the first backup takes the place. Backups cannot see your phone number.';

  @override
  String get backupsOn => 'Backups are on for this job.';

  @override
  String get backupsHow => 'How backups work';

  @override
  String get backupsGotIt => 'Got it';

  @override
  String closedNotSelected(String name) {
    return '$name, not selected';
  }

  @override
  String closedCancelled(String name) {
    return '$name, cancelled';
  }

  @override
  String closedRemoved(String name) {
    return '$name, you removed them';
  }

  @override
  String workerCancelledNote(String name) {
    return '$name cancelled.';
  }

  @override
  String backupMovedUp(String backup) {
    return '$backup moved up.';
  }

  @override
  String swapButton(String backup) {
    return 'Swap in $backup';
  }

  @override
  String swapTitle(String backup) {
    return 'Swap in $backup?';
  }

  @override
  String swapBody(String name, String backup) {
    return '$name moves to standby. No cost to you and no effect on their reliability. $backup takes the place.';
  }

  @override
  String get swapConfirm => 'Swap';

  @override
  String swapKeep(String name) {
    return 'Keep $name';
  }

  @override
  String get underReviewShort => 'Under review';

  @override
  String get removeButton => 'Remove from job';

  @override
  String removeTitle(String name) {
    return 'Remove $name from this job?';
  }

  @override
  String removeTier0(String name) {
    return 'Free to remove. $name will be told. No cost to you.';
  }

  @override
  String removeTier1(String name) {
    return 'This is under 24 hours before the start. It is recorded on your profile. You do not pay $name.';
  }

  @override
  String removeTier2(String name, int amount, int cap) {
    return 'This is under 8 hours before the start. It is recorded on your profile. You may owe $name Rs $amount, a quarter of the pay, up to Rs $cap. You pay them directly. You cannot post new jobs until they say they received it.';
  }

  @override
  String removeTier3(String name, int amount, int cap) {
    return 'This is under 2 hours before the start. It is recorded on your profile. You may owe $name Rs $amount, half of the pay, up to Rs $cap. You pay them directly. You cannot post new jobs until they say they received it.';
  }

  @override
  String removeTierOff(String name) {
    return 'It is too close to the start to remove $name here. Contact support.';
  }

  @override
  String get removeTierChanged => 'This changed because time passed.';

  @override
  String get removeWhy => 'Why?';

  @override
  String get removeWhySpoken => 'Why are you removing';

  @override
  String get removeReasonNotResponding => 'Not responding';

  @override
  String get removeReasonElsewhere => 'Found someone else';

  @override
  String get removeReasonAsked => 'Worker asked to cancel';

  @override
  String get removeReasonChanged => 'Job details changed';

  @override
  String get removeReasonEmergency => 'Emergency';

  @override
  String get removeReasonOther => 'Other';

  @override
  String get removeEmergencyNote => 'We will review this. You may not have to pay.';

  @override
  String removeToldNote(String first) {
    return '$first will be told. They are not blamed and their reliability is not affected.';
  }

  @override
  String removeBackupNote(String backup) {
    return '$backup moves up to take the place.';
  }

  @override
  String get removeNoBackup => 'Nobody is on standby. The place opens again for new workers.';

  @override
  String removeConfirm(String name) {
    return 'Remove $name';
  }

  @override
  String removeConfirmOwe(int amount) {
    return 'Remove and owe Rs $amount';
  }

  @override
  String removeDoneBackup(String name, String backup) {
    return '$name removed. $backup moved up.';
  }

  @override
  String removeDoneOpen(String name) {
    return '$name removed. The place is open again.';
  }

  @override
  String removeErrCancelled(String name) {
    return '$name already cancelled.';
  }

  @override
  String get removeErrStarted => 'This job has started. You cannot remove workers now.';

  @override
  String get alertsEmptyTitle => 'No alerts yet';

  @override
  String get commonClose => 'Close';

  @override
  String get myJobsChipStandbyPlain => 'Standby';

  @override
  String get applicantsChipBackupsPlain => 'Backups';

  @override
  String attnOwe(int total) {
    return 'You owe Rs $total. Posting is paused.';
  }

  @override
  String attnMark(String title) {
    return '$title needs attendance.';
  }

  @override
  String attnMore(int count) {
    return '$count more';
  }

  @override
  String get pillNeedsAttendance => 'Needs attendance';

  @override
  String get pillAutoClosed => 'Closed automatically.';

  @override
  String cardOwe(int amount) {
    return 'You owe Rs $amount';
  }

  @override
  String get cardCancelledReview => 'Cancelled, under review';

  @override
  String get e07SeeAttendance => 'See attendance';

  @override
  String get e07MarkAttendance => 'Mark who came';

  @override
  String get e07Started => 'This job has started.';

  @override
  String get e07NeedsAttendanceTitle => 'Needs attendance.';

  @override
  String e07NeedsAttendanceBody(String when) {
    return 'The job has ended. Mark who came by $when. After that it closes by itself and nobody is marked.';
  }

  @override
  String e07Completed(String when) {
    return 'Job completed. You can change attendance until $when.';
  }

  @override
  String get e07AutoClosed => 'Closed automatically. Attendance was not marked.';

  @override
  String e07CancelledOwe(int total) {
    return 'You cancelled this job. You owe Rs $total in total.';
  }

  @override
  String get e07CancelledFree => 'You cancelled this job.';

  @override
  String get e07CancelledReview => 'You cancelled this job. We are checking it.';

  @override
  String get e07SeeOwed => 'See who is owed';

  @override
  String get cancelJobSpoken => 'Cancel job, opens the cost';

  @override
  String cancelJobTitle(String title) {
    return 'Cancel $title?';
  }

  @override
  String cancelJobStarts(String when) {
    return 'Starts $when';
  }

  @override
  String cancelJobTold(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count confirmed workers will be told.',
      one: '1 confirmed worker will be told.',
    );
    return '$_temp0';
  }

  @override
  String cancelJobBackups(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count backups are told. It does not affect them.',
      one: '1 backup is told. It does not affect them.',
    );
    return '$_temp0';
  }

  @override
  String get cancelTier0 => 'Free to cancel. Workers will be told. No cost to you.';

  @override
  String get cancelTier1 =>
      'This is under 24 hours before the start. It is logged on your profile. You do not pay the workers.';

  @override
  String cancelTier2(int amount, int cap) {
    return 'This is under 8 hours before the start. You will owe each confirmed worker Rs $amount, a quarter of the pay, up to Rs $cap. You pay them directly. You cannot post new jobs until each worker says they received it.';
  }

  @override
  String cancelTier3(int amount, int cap) {
    return 'This is under 2 hours before the start. You will owe each confirmed worker Rs $amount, half of the pay, up to Rs $cap. You pay them directly. You cannot post new jobs until each worker says they received it.';
  }

  @override
  String get cancelRecord => 'Repeated late cancels show as \"Cancels late\" on your profile.';

  @override
  String get cancelBaseHourly => 'For hourly jobs the pay counts up to 8 hours.';

  @override
  String cancelPerWorker(String name, int amount) {
    return '$name Rs $amount';
  }

  @override
  String cancelShowAll(int count) {
    return 'Show all $count workers';
  }

  @override
  String cancelTotal(int count, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Total Rs $total for $count workers',
      one: 'Total Rs $total for 1 worker',
    );
    return '$_temp0';
  }

  @override
  String get cancelEmergencyNote =>
      'We will review this. You may not have to pay. Until we decide, you can still post jobs.';

  @override
  String cancelEmergencyIf(int amount, int total) {
    return 'If we decide you owe it: Rs $amount each, Rs $total in total.';
  }

  @override
  String get cancelEmergencyUsed => 'Emergency reviews are used up for now. The normal amount applies.';

  @override
  String cancelConfirmOwe(int total) {
    return 'Cancel job and owe Rs $total';
  }

  @override
  String get cancelChanged => 'This changed because time passed.';

  @override
  String get cancelDoneLate => 'Job cancelled. It is logged on your profile.';

  @override
  String cancelDoneOwe(int total) {
    return 'Job cancelled. You owe Rs $total.';
  }

  @override
  String get cancelDoneReview => 'Job cancelled. We will review this.';

  @override
  String get cancelErrStarted => 'This job has started. You cannot cancel it now.';

  @override
  String get cancelErrOffline => 'No internet. Your job is not cancelled. Connect and try again.';

  @override
  String get cancelErrLoad => 'We could not load the cost of cancelling. Try again.';

  @override
  String removeDoneOwe(String name, int amount) {
    return '$name removed. You owe Rs $amount.';
  }

  @override
  String get removeSeeOwed => 'See who is owed';

  @override
  String removeDoneReview(String name) {
    return '$name removed. We will review this.';
  }

  @override
  String get compEmployerTitle => 'Pay your workers';

  @override
  String compEmployerTotal(int total) {
    return 'You owe Rs $total in total.';
  }

  @override
  String get compEmployerNote => 'You pay each worker directly. They tell us when they receive it.';

  @override
  String get compPostingPaused => 'Posting is paused until every worker shows Received.';

  @override
  String get compRecordLine => 'Workers see \"Cancels late\" on your jobs.';

  @override
  String get pillCancelsLate => 'Cancels late';

  @override
  String compRowJob(String title, String when) {
    return '$title, $when';
  }

  @override
  String get compIPaid => 'I paid';

  @override
  String compIPaidTitle(String name, int amount) {
    return 'Did you pay $name Rs $amount?';
  }

  @override
  String compIPaidBody(String first) {
    return 'We will ask $first to confirm. We do not check payments.';
  }

  @override
  String get compIPaidYes => 'Yes, I paid';

  @override
  String get compIPaidNo => 'Not yet';

  @override
  String compWaitingWorker(String first) {
    return 'Waiting for $first to confirm.';
  }

  @override
  String compAutoNote(String first, String when) {
    return 'If $first does not answer by $when, this closes by itself.';
  }

  @override
  String compAutoClosed(String when) {
    return 'Closed automatically on $when.';
  }

  @override
  String get compReview => 'We are checking this cancel. It does not stop you posting.';

  @override
  String get compStatusReview => 'Under review';

  @override
  String compNumberLocked(String first) {
    return '$first has not shared their number. They can call you.';
  }

  @override
  String get compContactClosed => 'Contact closed.';

  @override
  String get compEmptyTitle => 'You owe nothing right now.';

  @override
  String get compEmptyBody => 'Amounts you owe after a late cancel show here.';

  @override
  String get compLoadError => 'We could not load what you owe.';

  @override
  String get compOffline => 'No internet. Connect to see what you owe.';

  @override
  String get compErrState => 'This amount has already changed.';

  @override
  String get compErrOffline => 'No internet. Not sent. Connect and try again.';

  @override
  String get compMeTitle => 'Owed';

  @override
  String owedMore(int count) {
    return '$count more';
  }

  @override
  String get owedExisting => 'Your existing posts stay as they are. Your draft is saved.';

  @override
  String get compWorkerHeader => 'Owed to you';

  @override
  String compWorkerCancelled(String employer, String title, String when) {
    return '$employer cancelled $title, $when.';
  }

  @override
  String compWorkerRemoved(String employer, String title, String when) {
    return '$employer removed you from $title, $when.';
  }

  @override
  String get compOwedLine => 'Owed, to be paid directly by employer';

  @override
  String compEmployerSaysPaid(String employer) {
    return '$employer says they paid you.';
  }

  @override
  String get compReceivedButton => 'I received it';

  @override
  String compReceivedTitle(int amount) {
    return 'Did you get Rs $amount?';
  }

  @override
  String get compReceivedBody => 'Say yes only if you have the money. We do not check payments.';

  @override
  String get compReceivedYes => 'Yes, I received it';

  @override
  String get compReceivedNo => 'Not yet';

  @override
  String compReceivedDone(int amount) {
    return 'Settled. You told us you received Rs $amount.';
  }

  @override
  String compWorkerAuto(String when) {
    return 'If you do not answer by $when, this closes by itself.';
  }

  @override
  String compWorkerAutoClosed(String when) {
    return 'This was closed automatically on $when.';
  }

  @override
  String get compWorkerReview => 'We are checking this cancel. If something is owed to you, it shows here.';

  @override
  String get compWorkerOffline => 'Connect to see what is owed to you.';

  @override
  String get myJobsOwedSpoken => 'Money is owed to you';

  @override
  String get bookingCancelledTitle => 'Job cancelled';

  @override
  String get bookingRemovedTitle => 'Removed from this job';

  @override
  String get bookingDoneTitle => 'Job finished';

  @override
  String get stubCancelledBooked => 'The employer cancelled this job. This does not affect your reliability.';

  @override
  String get stubCancelledOwed => 'The employer cancelled this job. Owed, to be paid directly by employer.';

  @override
  String get stubRemovedOwed => 'The employer removed you from this job. Owed, to be paid directly by employer.';

  @override
  String get stubCancelledReview => 'The employer cancelled this job. We are checking it.';

  @override
  String rescueLine(String day) {
    return 'If jobs are open $day, they show first in your Jobs tab.';
  }

  @override
  String get rescueDayToday => 'today';

  @override
  String get rescueDayTomorrow => 'tomorrow';

  @override
  String myJobsChipDone(int count) {
    return 'Done $count';
  }

  @override
  String get stubDonePresent => 'The employer marked you as present.';

  @override
  String get stubDoneNoShow => 'The employer marked you as not there.';

  @override
  String get stubDoneAuto => 'This job was closed automatically.';

  @override
  String get stubBackupReleased => 'You were not needed for this job. This does not affect your reliability.';

  @override
  String get stubAwaitingMark => 'The job has ended. The employer has not marked attendance yet.';

  @override
  String get attTitle => 'Who came?';

  @override
  String attJob(String title, String when) {
    return '$title, $when';
  }

  @override
  String get attAllCame => 'All came';

  @override
  String get attCame => 'Came';

  @override
  String get attNoShow => 'No-show';

  @override
  String get attNote => 'A no-show is recorded for the worker. You can change your answer for 48 hours.';

  @override
  String attSummary(int came, int noshow) {
    return '$came came, $noshow no-show.';
  }

  @override
  String get attNeedAll => 'Choose for every worker to finish.';

  @override
  String get attComplete => 'Mark job completed';

  @override
  String attNoShowTitle(String name) {
    return 'Mark $name as no-show?';
  }

  @override
  String attNoShowTitleMany(int count) {
    return 'Mark $count workers as no-show?';
  }

  @override
  String attNoShowBody(String first, String when) {
    return 'This is recorded for $first. You can change it until $when.';
  }

  @override
  String attNoShowBodyMany(String when) {
    return 'This is recorded for each of them. You can change it until $when.';
  }

  @override
  String get attNoShowConfirm => 'Mark no-show';

  @override
  String get attNoShowKeep => 'Go back';

  @override
  String attDone(String when) {
    return 'Job completed. You can change attendance until $when.';
  }

  @override
  String attCorrectUntil(String when) {
    return 'You can change this until $when.';
  }

  @override
  String get attClosed => 'Attendance is closed.';

  @override
  String get attChange => 'Change';

  @override
  String attChangeTitle(String name, String mark) {
    return 'Change $name to $mark?';
  }

  @override
  String attChangeConfirm(String mark) {
    return 'Change to $mark';
  }

  @override
  String attErrNotEnded(String when) {
    return 'This job has not ended yet. You can mark who came after $when.';
  }

  @override
  String get attErrIncomplete => 'Choose for every confirmed worker.';

  @override
  String get attErrClosed => 'The time to change attendance has passed.';

  @override
  String get attErrDone => 'This job is already completed.';

  @override
  String get attErrOffline => 'No internet. Not saved. Connect and try again.';

  @override
  String get attOffline => 'No internet. Connect to mark who came.';

  @override
  String get attLoadError => 'We could not load the workers. Try again.';

  @override
  String get attNoWorkers => 'Nobody was confirmed for this job.';

  @override
  String get attNoShowWindow => '48 hours from now';

  @override
  String attChoiceSpoken(String name, String mark) {
    return '$name, $mark';
  }

  @override
  String attChoiceSelected(String name, String mark) {
    return '$name, $mark, selected';
  }

  @override
  String get approvalSend => 'Send for checking';

  @override
  String get approvalSendAgain => 'Send again';

  @override
  String get approvalStatusWaiting => 'Waiting';

  @override
  String get approvalStatusRejected => 'Not approved';

  @override
  String get approvalStatusRecheck => 'Checking';

  @override
  String get approvalStatusRecheckRejected => 'Change not approved';

  @override
  String get approvalStatusPaused => 'Paused';

  @override
  String get approvalWaitingTitle => 'Waiting for verification by our team';

  @override
  String approvalWaitingBody(String phone) {
    return 'We will call $phone within one working day.';
  }

  @override
  String get approvalWaitingBodyNoPhone => 'We will call you within one working day.';

  @override
  String approvalHours(String hours) {
    return 'Our hours: $hours.';
  }

  @override
  String approvalHoursValue(String days, String open, String close) {
    return '$days, $open to $close';
  }

  @override
  String approvalDaysRange(String first, String last) {
    return '$first to $last';
  }

  @override
  String approvalListJoin(String first, String next) {
    return '$first, $next';
  }

  @override
  String get approvalAsk => 'On the call we ask what work you hire for and where your place is.';

  @override
  String get approvalAskHome => 'On the call we ask what help you need and where your home is.';

  @override
  String get approvalNoId => 'We never ask for ID or Aadhaar.';

  @override
  String get approvalWriteNow => 'Write a job now';

  @override
  String get approvalGoPosts => 'Go to my posts';

  @override
  String get approvalWriteJob => 'Write a job';

  @override
  String get approvalCardWaiting => 'You can post after our team approves you.';

  @override
  String get approvalMissed => 'We called but could not reach you. We will try again.';

  @override
  String get approvalMissedCall => 'Or call us.';

  @override
  String get approvalLate => 'This is taking longer than we said.';

  @override
  String get approvalCallUs => 'Call us';

  @override
  String get approvalCallFailed => 'This phone could not open the dialler.';

  @override
  String get approvalApprovedTitle => 'You are approved';

  @override
  String get approvalApprovedBody => 'You can post jobs now.';

  @override
  String get approvalOpenDraft => 'Open my draft';

  @override
  String get approvalDraftBanner => 'You can write your job now. You can post it after approval.';

  @override
  String get approvalPreview => 'Preview';

  @override
  String get approvalPostReason => 'You can post after our team approves you.';

  @override
  String get approvalDraftDone => 'Done';

  @override
  String get approvalDraftSaved => 'Draft saved on this phone.';

  @override
  String get approvalRejectedTitle => 'We could not approve you yet';

  @override
  String get approvalRejectedFinalTitle => 'We could not approve this account';

  @override
  String get approvalReasonDetails => 'Some of your details did not match what we heard.';

  @override
  String get approvalReasonPlace => 'We could not find your place at the pin. Check the pin and address.';

  @override
  String get approvalReasonConfirm => 'We could not confirm your business. Check your details.';

  @override
  String get approvalReasonConfirmHome => 'We could not confirm your home. Check your details.';

  @override
  String get approvalReasonWork => 'We cannot list this kind of work.';

  @override
  String get approvalReasonDuplicate => 'You already have another account.';

  @override
  String get approvalReasonOtherCall => 'Call us to find out what to fix.';

  @override
  String get approvalReasonOther => 'Check your details and send them again.';

  @override
  String get approvalFix => 'Fix details';

  @override
  String get approvalEditNote => 'Changing your name, kind or place pauses posting until we check it.';

  @override
  String get approvalNoteReview => 'Our team calls you before you can post.';

  @override
  String get approvalWarnTitle => 'Posting will pause';

  @override
  String approvalWarnChanged(String fields) {
    return 'You changed: $fields.';
  }

  @override
  String get approvalFieldName => 'name';

  @override
  String get approvalFieldKind => 'kind';

  @override
  String get approvalFieldPlace => 'place';

  @override
  String get approvalWarnBody => 'We will call you to check. Until then you cannot post new jobs.';

  @override
  String get approvalWarnJobs => 'Your jobs and booked workers stay as they are.';

  @override
  String get approvalWarnKeep => 'Keep editing';

  @override
  String get approvalWarnSave => 'Save and pause posting';

  @override
  String get approvalRecheckTitle => 'Checking your new details';

  @override
  String approvalRecheckBody(String phone) {
    return 'We will call $phone within one working day. Your jobs stay as they are.';
  }

  @override
  String get approvalRecheckBodyNoPhone => 'We will call you within one working day. Your jobs stay as they are.';

  @override
  String get approvalOldShown => 'Workers still see your old details.';

  @override
  String get approvalRecheckRejectedTitle => 'We could not approve your change';

  @override
  String get approvalUseOld => 'Use my old details';

  @override
  String get approvalUsedOld => 'Your old details are back. You can post now.';

  @override
  String get approvalUsedOldPlain => 'Your old details are back.';

  @override
  String get hiringPausedTitle => 'Hiring is paused';

  @override
  String get hiringPausedBody => 'You cannot post jobs or accept workers right now.';

  @override
  String get hiringPausedKept => 'Your booked workers, attendance and payments work as before.';

  @override
  String get hiringPostReasonPaused => 'Hiring is paused. You cannot post right now.';

  @override
  String get hiringAcceptPaused => 'Hiring is paused. You cannot accept workers right now.';

  @override
  String get hiringDetailsTitle => 'Hiring details';

  @override
  String get hiringDetailsSave => 'Save';

  @override
  String get hiringDetailsSaved => 'Details saved.';

  @override
  String get hiringDetailsLoadError => 'We could not load your details.';

  @override
  String get approvalExpoFirst => 'Workers see an area until your first job is done.';

  @override
  String get notifOpenBody => 'Tap to see the details.';

  @override
  String get notifUpdateTitle => 'You have an update';

  @override
  String get notifConfirmedTitle => 'You are confirmed';

  @override
  String notifConfirmedBody(String job, String when) {
    return '$job, $when. Tap to see the details.';
  }

  @override
  String notifConfirmedNewBody(String job, String when) {
    return '$job, $when. Tap to say you are coming.';
  }

  @override
  String get notifStandbyTitle => 'You are on standby';

  @override
  String notifStandbyBody(String job, String when) {
    return '$job, $when. We will tell you if a spot opens.';
  }

  @override
  String notifSwappedBody(String job, String when) {
    return 'The employer is covering $job, $when. We will tell you if a spot opens.';
  }

  @override
  String get notifRejectedTitle => 'Not selected';

  @override
  String notifRejectedBody(String job, String when) {
    return '$job, $when.';
  }

  @override
  String get notifPromotedTitle => 'A spot opened';

  @override
  String notifPromotedBody(String job, String when) {
    return 'You are confirmed for $job, $when. Tap to answer.';
  }

  @override
  String notifPromotedNewBody(String job, String when) {
    return 'You are confirmed for $job, $when. Tap to say you can come.';
  }

  @override
  String get notifStillComingTitle => 'Still coming?';

  @override
  String notifStillComingBody(String job, String when) {
    return '$job, $when. Tap to answer.';
  }

  @override
  String get notifStillComingNudgeTitle => 'Please answer: still coming?';

  @override
  String notifReminderTitle(String time) {
    return 'Job starts at $time';
  }

  @override
  String notifReminderBody(String job, String place) {
    return '$job at $place. Tap for details.';
  }

  @override
  String notifReminderAnswerBody(String job, String place) {
    return '$job at $place. Tap to say you are coming.';
  }

  @override
  String get notifReminderSoonTitle => 'Starting soon';

  @override
  String notifReminderSoonBody(String job, String time) {
    return '$job starts at $time. Tap to say you are coming.';
  }

  @override
  String get notifCancelledTitle => 'Job cancelled';

  @override
  String get notifRemovedTitle => 'Removed from a job';

  @override
  String notifCancelledHead(String place, String job) {
    return '$place cancelled $job.';
  }

  @override
  String notifRemovedHead(String place, String job) {
    return '$place removed you from $job.';
  }

  @override
  String get notifTailReliability => 'This does not affect your reliability.';

  @override
  String notifTailOwed(int amount) {
    return 'Owed Rs $amount, paid directly by the employer.';
  }

  @override
  String get notifTailReview => 'We are checking this.';

  @override
  String get notifRescueTitle => 'Same-day work';

  @override
  String notifRescueBody(int n, String day) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n jobs are', one: '1 job is');
    return '$_temp0 open $day near you.';
  }

  @override
  String notifCompOwedTitle(int amount) {
    return 'Rs $amount is owed to you';
  }

  @override
  String notifCompOwedBody(String place, String job) {
    return '$place owes you for $job.';
  }

  @override
  String get notifCompPaidTitle => 'Payment marked as paid';

  @override
  String notifCompPaidBody(String job, int amount) {
    return '$job: Rs $amount. Tap to say you received it.';
  }

  @override
  String get notifCompSettledTitle => 'Marked as settled';

  @override
  String notifCompSettledBody(int amount, String job) {
    return 'Rs $amount for $job is marked settled.';
  }

  @override
  String get notifBackupReleasedTitle => 'Standby ended';

  @override
  String notifBackupReleasedBody(String job, String when) {
    return '$job, $when. Your standby has ended.';
  }

  @override
  String get notifApplicantTitle => 'New applicant';

  @override
  String notifApplicantsTitle(int n) {
    return '$n new applicants';
  }

  @override
  String notifApplicantBody(String job, String when) {
    return '$job, $when. Tap to review.';
  }

  @override
  String get notifWorkerCancelledTitle => 'A worker cancelled';

  @override
  String notifWorkerCancelledBody(String job, String when) {
    return '$job, $when.';
  }

  @override
  String get notifNoReplyTitle => 'A worker has not answered';

  @override
  String notifNoReplyBody(String job, String when) {
    return '$job, $when. You can use a backup.';
  }

  @override
  String notifNoReplyNoBackupBody(String job, String when) {
    return '$job, $when. You can call or remove them.';
  }

  @override
  String get notifAttendance24Title => 'Did everyone come?';

  @override
  String notifAttendance24Body(String job) {
    return 'Mark attendance for $job. It closes by itself in 2 days.';
  }

  @override
  String get notifAttendance48Title => 'Mark attendance';

  @override
  String notifAttendance48Body(String job) {
    return '$job closes by itself tomorrow, with no ratings.';
  }

  @override
  String get notifAutoClosedTitle => 'Job closed';

  @override
  String notifAutoClosedBody(String job) {
    return '$job was closed automatically. Attendance was not marked.';
  }

  @override
  String get notifCompReceivedTitle => 'Payment marked received';

  @override
  String get notifCompReceivedBody => 'A worker marked your payment as received.';

  @override
  String get notifCompReminderTitle => 'A payment is still owed';

  @override
  String get notifCompReminderBody => 'You cannot post until this is settled. Tap to see who.';

  @override
  String get notifJobHeldTitle => 'Your job is being checked';

  @override
  String notifJobHeldBody(String job) {
    return '$job. We will review it soon.';
  }

  @override
  String get notifJobUpTitle => 'Your job is up';

  @override
  String notifJobUpBody(String job) {
    return 'Workers near you can see $job now.';
  }

  @override
  String get notifJobRemovedTitle => 'Your job was removed';

  @override
  String notifJobRemovedBody(String job) {
    return '$job did not meet our rules. Tap for details.';
  }

  @override
  String get notifApprovedTitle => 'You are approved';

  @override
  String get notifApprovedBody => 'You can post jobs now.';

  @override
  String get notifRecheckApprovedTitle => 'Your changes are approved';

  @override
  String get notifRecheckApprovedBody => 'You can post jobs again.';

  @override
  String get notifRefusedTitle => 'We could not approve you';

  @override
  String get notifRefusedBody => 'Open the app to see what to fix.';

  @override
  String get notifRecheckRefusedTitle => 'We could not approve your change';

  @override
  String get notifRecheckRefusedBody => 'Open the app to see your options. Your jobs stay as they are.';

  @override
  String get notifCallMissedTitle => 'We could not reach you';

  @override
  String get notifCallMissedBody => 'We will try again. Open the app for details.';

  @override
  String get notifPausedTitle => 'Hiring is paused';

  @override
  String get notifPausedBody => 'Your booked workers keep their contact. Open the app.';

  @override
  String get notifResumedTitle => 'Hiring is open again';

  @override
  String get notifResumedBody => 'You can accept workers again.';

  @override
  String get notifHiddenTitle => 'Find My Work';

  @override
  String get notifHiddenBody => 'You have a new alert.';

  @override
  String get notifHiddenAction => 'Please answer a question about a job.';

  @override
  String get notifHiddenAccount => 'You have an update about your account.';

  @override
  String alertWhenToday(String time) {
    return 'today $time';
  }

  @override
  String get alertPlaceFallback => 'The employer';

  @override
  String get alertsMarkAllRead => 'Mark all read';

  @override
  String get alertsMarkedAllRead => 'All alerts marked read';

  @override
  String get alertsNewWord => 'New';

  @override
  String get alertsUnreadSpoken => 'Unread';

  @override
  String get alertsMarkReadAction => 'Mark as read';

  @override
  String get alertsDeleteAction => 'Delete alert';

  @override
  String get alertsDayToday => 'Today';

  @override
  String get alertsDayYesterday => 'Yesterday';

  @override
  String get alertsFooter => 'Alerts older than 90 days are removed.';

  @override
  String get alertsRefreshFailed => 'Could not refresh. Pull down to try again.';

  @override
  String get alertsErrorTitle => 'Could not load your alerts';

  @override
  String get alertsErrorBody => 'Check your internet and try again.';

  @override
  String get alertsLoadMoreFailed => 'Could not load more alerts.';

  @override
  String get alertsDeleteTitle => 'Delete this alert?';

  @override
  String get alertsDeleteBody => 'It will be removed from your list.';

  @override
  String get alertsDeleteConfirm => 'Delete';

  @override
  String get alertsDeleteKeep => 'Keep';

  @override
  String get alertsDeleted => 'Alert deleted';

  @override
  String get alertsDeleteFailed => 'Could not delete. Try again.';

  @override
  String alertsOtherHiring(int n) {
    return '$n new in Hiring';
  }

  @override
  String alertsOtherFinding(int n) {
    return '$n new in Finding work';
  }

  @override
  String alertsNewAnnounce(String title) {
    return 'New alert: $title';
  }

  @override
  String get alertTargetGone => 'That job is no longer available.';

  @override
  String get alertsOffBannerTitle => 'Alerts are off on this phone.';

  @override
  String get alertsOffBannerBody => 'You can still see everything here. Open the app before your jobs to check.';

  @override
  String get alertsOffBannerCta => 'Turn on alerts';

  @override
  String get alertsOffBannerClose => 'Hide for now';

  @override
  String get switchSpaceTitleHiring => 'This is for your Hiring space';

  @override
  String get switchSpaceTitleWork => 'This is for your Finding work space';

  @override
  String get switchSpaceBody => 'Switch to see it.';

  @override
  String get switchSpaceSwitch => 'Switch';

  @override
  String get switchSpaceNotNow => 'Not now';

  @override
  String get permAskTitle => 'Get alerts about your jobs';

  @override
  String get permAskBodyWorker => 'We will tell you when an employer replies, and before a job starts.';

  @override
  String get permAskBodyEmployer => 'We will tell you when our team has checked your details, and when workers reply.';

  @override
  String get permAskAllow => 'Allow alerts';

  @override
  String get permAskLater => 'Not now';

  @override
  String get permDeniedSnack => 'Alerts are off. You can still see everything in the Alerts tab.';

  @override
  String get settingsAlertsRow => 'Alerts on this phone';

  @override
  String get settingsAlertsOn => 'On';

  @override
  String get settingsAlertsOff => 'Off';

  @override
  String get settingsAlertDetails => 'Show job details in alerts';

  @override
  String get settingsAlertDetailsHelp => 'Turn off to show only \'You have a new alert\' on the lock screen.';

  @override
  String get settingsBatteryRow => 'Make sure alerts arrive';

  @override
  String get settingsAlertsSaveFailed => 'Could not save. Try again.';

  @override
  String get batteryTitle => 'Make sure alerts arrive';

  @override
  String get batteryBody =>
      'Some phones stop apps to save battery. Then alerts come late. You can stop that for Find My Work.';

  @override
  String get batteryStep1 => '1. Open Settings, then Apps, then Find My Work.';

  @override
  String get batteryStep2 => '2. Tap Battery.';

  @override
  String get batteryStep3 => '3. Choose Unrestricted, or Don\'t optimise.';

  @override
  String get batteryOpen => 'Open settings';

  @override
  String get batteryLater => 'Not now';

  @override
  String get batteryNote => 'Menus look different on each phone.';

  @override
  String get stillComingTitle => 'Still coming?';

  @override
  String stillComingJobLine(String job, String when) {
    return '$job, $when';
  }

  @override
  String get stillComingYes => 'Yes, I\'m coming';

  @override
  String get stillComingNo => 'I cannot come';

  @override
  String stillComingEarly(String by) {
    return 'Cancel before $by to count as early.';
  }

  @override
  String stillComingAnswerBy(String by) {
    return 'Please answer by $by. If we do not hear, the employer may use a backup.';
  }

  @override
  String stillComingAlertsOff(String time) {
    return 'Alerts are off, so open the app before $time.';
  }

  @override
  String get stillComingThanks => 'Thanks. Your answer is saved.';

  @override
  String get stillComingError => 'Could not save your answer. Try again.';

  @override
  String rescueNone(String day) {
    return 'No jobs are open $day yet. Check Jobs later.';
  }

  @override
  String rescueLineOpen(int n, String day) {
    String _temp0 = intl.Intl.pluralLogic(n, locale: localeName, other: '$n jobs are', one: '1 job is');
    return '$_temp0 open $day. They show first in your Jobs tab.';
  }

  @override
  String get rescueStripHide => 'Hide';

  @override
  String get rescueStripHidden => 'Hidden.';

  @override
  String get rescueStripUndo => 'Undo';

  @override
  String get approvalWaitingAlertsLine => 'We will also post the result in Alerts.';

  @override
  String get chBookings => 'Job updates';

  @override
  String get chReminders => 'Reminders';

  @override
  String get chHiring => 'Hiring updates';

  @override
  String get chAccount => 'Account and approval';

  @override
  String settingsAlertDetailsOff(String title, String body) {
    return 'Alerts now say: $title. $body';
  }

  @override
  String get notifWaitingTitle => 'We got your details';

  @override
  String get notifWaitingBody => 'We will call within one working day.';

  @override
  String get notifRecheckWaitingTitle => 'Checking your new details';

  @override
  String get notifRecheckWaitingBody => 'We will call within one working day. Your jobs stay as they are.';

  @override
  String get remindButton => 'Remind';

  @override
  String remindedAgo(String ago) {
    return 'Reminded $ago';
  }

  @override
  String get remindSent => 'Reminder sent.';

  @override
  String get remindTooSoon => 'You reminded this worker a moment ago. Try again later.';

  @override
  String get remindInvalid => 'This worker cannot be reminded now.';

  @override
  String get remindGone => 'This worker is no longer on this job.';

  @override
  String get remindRateLimited => 'Too many reminders today. Try again tomorrow.';

  @override
  String get remindFailed => 'Could not send the reminder. Try again.';

  @override
  String stillComingCardBody(String job, String when, String by) {
    return '$job, $when. Please answer by $by.';
  }

  @override
  String get stillComingCardCta => 'Answer now';

  @override
  String notifRemindTitle(String place) {
    return '$place is waiting';
  }

  @override
  String notifRemindBody(String job) {
    return 'Tap to say you are coming to $job.';
  }

  @override
  String paidTitle(String place) {
    return 'Did $place pay you?';
  }

  @override
  String paidJobLine(String job, String when) {
    return '$job, $when.';
  }

  @override
  String get paidNote => 'We keep a note of your answer. We do not check payments.';

  @override
  String get paidYes => 'Yes, I was paid';

  @override
  String get paidNotYet => 'Not yet';

  @override
  String get paidAnsweredYes => 'You said you were paid. Thank you.';

  @override
  String get paidAnsweredNotYet => 'You said not yet.';

  @override
  String get paidYesNow => 'I was paid now';

  @override
  String get paidNotYetTitle => 'Not paid yet?';

  @override
  String paidNotYetOpen(String place, String when) {
    return 'Ask $place for your pay. You can call them until $when.';
  }

  @override
  String get paidNotYetClosedSoon => 'The call window has closed. A way to report this is coming.';

  @override
  String get paidNotYetClose => 'Close';

  @override
  String get paidError => 'We could not send your answer. Try again.';

  @override
  String get paidSaved => 'Answer saved.';

  @override
  String get noInternetSend => 'No internet. Connect to send.';

  @override
  String get doneAskPaid => 'Answer: were you paid?';

  @override
  String get doneSaidPaid => 'You said you were paid.';

  @override
  String get doneSaidNotYet => 'You said not yet.';

  @override
  String get doneNotRated => 'Not rated yet.';

  @override
  String get doneRated => 'You rated this job.';

  @override
  String rateCardTitle(String place) {
    return 'Rate $place';
  }

  @override
  String rateCardCloses(String when) {
    return 'Rating closes $when.';
  }

  @override
  String get rateOpen => 'Rate';

  @override
  String rateCardDone(String place, String when) {
    return 'You rated $place. It stays private until they rate you, or $when.';
  }

  @override
  String get rateCardClosed => 'Rating closed.';

  @override
  String rateTitle(String name) {
    return 'Rate $name';
  }

  @override
  String get rateWord1 => 'Poor';

  @override
  String get rateWord2 => 'Fair';

  @override
  String get rateWord3 => 'Okay';

  @override
  String get rateWord4 => 'Good';

  @override
  String get rateWord5 => 'Great';

  @override
  String rateValue(int n, String word) {
    return '$n of 5, $word';
  }

  @override
  String get rateStarsLabel => 'Rating';

  @override
  String get rateTagsTitle => 'Tag (optional, pick one)';

  @override
  String get tagPay => 'On-time pay';

  @override
  String get tagRespect => 'Respectful';

  @override
  String get tagClear => 'Clear instructions';

  @override
  String get tagSafe => 'Safe place';

  @override
  String get tagOnTime => 'On time';

  @override
  String get tagHardWorking => 'Hard-working';

  @override
  String get tagPolite => 'Polite';

  @override
  String get tagSkilled => 'Skilled';

  @override
  String ratePrivate(String name, String when) {
    return 'Your rating is private until $name has rated you, or until $when.';
  }

  @override
  String get rateFinal => 'You cannot change it after you send it.';

  @override
  String get rateSend => 'Send rating';

  @override
  String get rateNotNow => 'Not now';

  @override
  String get rateChoose => 'Choose a rating first';

  @override
  String rateSent(String when) {
    return 'Rating sent. It stays private until $when or until they rate you.';
  }

  @override
  String get rateClosed => 'The time to rate has passed.';

  @override
  String get rateAlready => 'You already rated this job.';

  @override
  String get rateNotAvailable => 'This job cannot be rated.';

  @override
  String get rateError => 'We could not send your rating. Try again.';

  @override
  String rateProgress(int n, int total) {
    return '$n of $total';
  }

  @override
  String get rateWorkersTitle => 'Rate your workers';

  @override
  String get rateRowRate => 'Rate';

  @override
  String get rateRowDone => 'You rated this worker.';

  @override
  String get rateRowClosed => 'Rating closed.';

  @override
  String paidConfirmedLine(int n, int total) {
    return 'Paid confirmed $n of $total';
  }

  @override
  String get paidConfirmedInfoTitle => 'What is this?';

  @override
  String get paidConfirmedInfo =>
      'Workers tell us when you paid them. We keep a note of their answers. We do not check payments. Workers who have not answered are not counted.';

  @override
  String get paidEmployerHint => 'Have you paid everyone? Pay directly, as agreed.';

  @override
  String get paidConfirmedInfoOpen => 'What does Paid confirmed mean?';

  @override
  String get disputeOpen => 'I was there. Dispute this.';

  @override
  String get disputeTitle => 'Dispute this mark';

  @override
  String get disputeBody =>
      'If the employer marked you as not there by mistake, tell us. We will look at it. Until then it does not affect your reliability.';

  @override
  String get disputeReasonThere => 'I was there on time';

  @override
  String get disputeReasonSent => 'The employer sent me away';

  @override
  String get disputeReasonWrong => 'Wrong person marked';

  @override
  String get disputeReasonOther => 'Something else';

  @override
  String get disputeSend => 'Send dispute';

  @override
  String get disputeCancel => 'Go back';

  @override
  String get disputeOnce => 'You can only dispute once.';

  @override
  String get disputeSent => 'We are looking at this. This mark does not affect your reliability while we look.';

  @override
  String get disputeRejected => 'We reviewed this. The mark stands.';

  @override
  String get disputeError => 'We could not send this. Try again.';

  @override
  String get disputeClosed => 'The time to dispute has passed.';

  @override
  String get disputeTooMany => 'You already have 2 disputes waiting for a decision.';

  @override
  String disputeEmployerNote(String when) {
    return 'A worker has asked us to look at an attendance mark. You can still change it until $when.';
  }

  @override
  String get meRatings => 'Your ratings';

  @override
  String get ratingsTitle => 'Your ratings';

  @override
  String ratingsSummary(String avg, int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count ratings', one: '1 rating');
    return '$avg from $_temp0';
  }

  @override
  String get ratingsNone => 'No ratings yet.';

  @override
  String get ratingsPrivacy => 'You see only the stars, the tag and the month. Never who rated or which job.';

  @override
  String ratingsStars(int n) {
    return '$n of 5';
  }

  @override
  String get ratingsError => 'We could not load your ratings. Try again.';

  @override
  String notifPaidAskTitle(String place) {
    return 'Did $place pay you?';
  }

  @override
  String get notifPaidAskTitleNoPlace => 'Did they pay you?';

  @override
  String notifPaidAskBody(String job) {
    return '$job. Tap to answer.';
  }

  @override
  String get notifPaidReminderTitle => 'Were you paid?';

  @override
  String get notifPaidRepeatTitle => 'Have you been paid yet?';

  @override
  String notifPaidRepeatBody(String job) {
    return '$job. Tap to update your answer.';
  }

  @override
  String notifRateAskTitle(String place) {
    return 'Rate $place';
  }

  @override
  String get notifRateAskTitleNoPlace => 'Rate the job';

  @override
  String get notifRateAskTitleEmployer => 'Rate your workers';

  @override
  String notifRateAskBody(String job, String date) {
    return '$job. Rating closes $date.';
  }

  @override
  String get notifRatingInTitle => 'You have a new rating';

  @override
  String get notifRatingInBody => 'Tap to see your rating.';

  @override
  String get notifDisputeOpenedTitle => 'A mark was questioned';

  @override
  String notifDisputeOpenedBody(String job) {
    return '$job. You can change attendance for now. Tap to open.';
  }

  @override
  String get notifDisputeUpheldTitle => 'Your dispute was accepted';

  @override
  String notifDisputeUpheldBody(String job) {
    return '$job. You are marked as present.';
  }

  @override
  String get notifDisputeRejectedTitle => 'We reviewed your dispute';

  @override
  String notifDisputeRejectedBody(String job) {
    return '$job. The mark stands. Tap for details.';
  }

  @override
  String ratingSummarySpoken(String avg, int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count ratings', one: '1 rating');
    return 'Rating $avg from $_temp0';
  }

  @override
  String rateCardDoneNoDate(String place) {
    return 'You rated $place.';
  }

  @override
  String get reliabLowBanner =>
      'Your reliability is low. Employers can see a Low reliability tag. Go to jobs you accept to improve it.';

  @override
  String get reliabLimitedBanner =>
      'Limited for now. You can have 1 active booking, and cannot take jobs starting within 24 hours.';

  @override
  String reliabPausedBanner(String date) {
    return 'Applications are paused until $date. You can still look at jobs and go to jobs you have already booked.';
  }

  @override
  String get reliabBannerDetails => 'See details';

  @override
  String get reliabBannerClose => 'Hide for now';

  @override
  String get reliabTitle => 'My reliability';

  @override
  String get reliabStepNew => 'New';

  @override
  String get reliabStepGood => 'Good';

  @override
  String get reliabStepLow => 'Low';

  @override
  String get reliabStepLimited => 'Limited';

  @override
  String get reliabStepPaused => 'Paused';

  @override
  String reliabMeterHere(String step) {
    return '$step, you are here';
  }

  @override
  String get reliabMeterLabel => 'Steps';

  @override
  String reliabWhere(String step) {
    return 'Where you stand: $step';
  }

  @override
  String get reliabNameNew => 'New';

  @override
  String get reliabNameGood => 'Good standing';

  @override
  String get reliabNameLow => 'Low';

  @override
  String get reliabNameLimited => 'Limited';

  @override
  String get reliabNamePaused => 'Paused';

  @override
  String get reliabNewBody => 'Complete a few jobs to build your reliability.';

  @override
  String get reliabGoodBody => 'You are in good standing. Keep going to jobs you accept.';

  @override
  String get reliabLowBody => 'Employers can see a Low reliability tag. Going to jobs you accept raises it over time.';

  @override
  String get reliabLimitedBody => 'For now you can have 1 active booking, and not jobs starting within 24 hours.';

  @override
  String reliabPausedBody(String date) {
    return 'You cannot apply until $date. Your booked jobs stay.';
  }

  @override
  String get reliabRecover => 'Each job you attend helps. Older events count less after 90 days.';

  @override
  String reliabRatingLine(String avg, int count) {
    return 'Your rating: $avg ($count)';
  }

  @override
  String get reliabNoRating => 'Your rating: none yet';

  @override
  String get reliabHelpsTitle => 'What helps';

  @override
  String get reliabHurtsTitle => 'What hurts';

  @override
  String get reliabNoEffectTitle => 'No effect';

  @override
  String get reliabHelpAttend => 'Go to jobs you accept';

  @override
  String get reliabHelpCancelEarly => 'Cancel early (24 hours or more before)';

  @override
  String get reliabHelpStillComing => 'Answer \"Still coming?\" and \"Yes, I am coming\"';

  @override
  String get reliabHurtNoShow => 'Not turning up';

  @override
  String get reliabHurtCancelLate => 'Cancelling under 24 hours before';

  @override
  String get reliabHurtCancelEarly => 'Cancelling early (a little)';

  @override
  String get reliabNoEffFirstCancel => 'Your first cancel in 30 days';

  @override
  String get reliabNoEffEmployerCancel => 'The employer cancelling or removing you';

  @override
  String get reliabNoEffStandby => 'Being moved to standby';

  @override
  String get reliabNoEffUnusedStandby => 'Standby you did not use';

  @override
  String get reliabNoEffDeclined => 'Declining a changed job';

  @override
  String get reliabNoEffDisputed => 'A no-show you are disputing';

  @override
  String get reliabDisputeTitle => 'I was marked no-show by mistake';

  @override
  String get reliabError => 'We could not load this. Try again.';

  @override
  String get reliabCardLimit1 => 'You have 1 booking already. Limited for now.';

  @override
  String get reliabCardLimit24 => 'Starts within 24 hours. Not open to you right now.';

  @override
  String get reliabCardPaused => 'Applications are paused for now.';

  @override
  String get reliabApplySheetTitle => 'Not open to you right now';

  @override
  String get reliabApplyPausedTitle => 'Applications are paused';

  @override
  String reliabPausedButton(String date) {
    return 'Applications paused until $date';
  }

  @override
  String get reliabPausedButtonNoDate => 'Applications are paused';

  @override
  String reliabPausedSheetBody(String date) {
    return 'You cannot apply until $date. You can still look at jobs and go to jobs you have already booked.';
  }

  @override
  String get reliabPausedSheetBodyNoDate =>
      'You cannot apply for now. You can still look at jobs and go to jobs you have already booked.';

  @override
  String get reliabSeeMine => 'See my reliability';

  @override
  String get cancelsLateTitle => 'Cancels late';

  @override
  String get cancelsLateBody =>
      'This employer has cancelled jobs close to the start time recently. If that happens to you, you may be owed money. See the job rules.';

  @override
  String get cancelsLateBodyPay =>
      'This employer has not yet paid money owed to workers after a cancelled job. See the job rules.';

  @override
  String get cancelsLateBodyBoth =>
      'This employer has cancelled jobs close to the start time recently and has not yet paid money owed to workers. If that happens to you, you may be owed money. See the job rules.';

  @override
  String get cancelsLateOpen => 'What does Cancels late mean?';

  @override
  String get notifReliabLowTitle => 'Your reliability is low';

  @override
  String get notifReliabLowBody => 'Employers can see a Low reliability tag. Tap to see how to improve.';

  @override
  String get notifReliabLimitedTitle => 'Your bookings are limited';

  @override
  String get notifReliabLimitedBody => 'You can have 1 active booking for now. Tap to see why.';

  @override
  String get notifReliabGoodTitle => 'Your reliability is back to normal';

  @override
  String get notifReliabGoodBody => 'Tap to see where you stand.';

  @override
  String get notifReliabBackTitle => 'You can apply again';

  @override
  String get notifReliabBackBody => 'Your pause has ended. Tap to see where you stand.';

  @override
  String get notifAppsPausedTitle => 'Applications are paused';

  @override
  String notifAppsPausedBody(String date) {
    return 'You can apply again on $date.';
  }

  @override
  String get reliabPausedBodyNoDateBanner =>
      'Applications are paused for now. You can still look at jobs and go to jobs you have already booked.';

  @override
  String get reliabOlder => 'Older events count less after 90 days.';

  @override
  String get reportMenuJob => 'Report this job';

  @override
  String get reportMenuEmployer => 'Report this employer';

  @override
  String get reportMenuPerson => 'Report this person';

  @override
  String reportMoreOptions(String title) {
    return 'More options for $title';
  }

  @override
  String get reportTitleJob => 'Report this job';

  @override
  String get reportTitlePerson => 'Report this person';

  @override
  String get reportHelp => 'Pick the closest reason.';

  @override
  String get reportReasonScam => 'Looks like a scam';

  @override
  String get reportReasonFee => 'Asked for money';

  @override
  String get reportReasonInappropriate => 'Not appropriate';

  @override
  String get reportReasonUnderagePerson => 'Someone looks under 18';

  @override
  String get reportReasonUnderageJob => 'Asks for someone under 18';

  @override
  String get reportReasonUnpaid => 'Did not pay';

  @override
  String get reportReasonOther => 'Something else';

  @override
  String get reportNoteLabel => 'Anything to add? (optional)';

  @override
  String get reportNoteHint => 'Please leave out phone numbers. We remove them.';

  @override
  String reportNoteCount(int count) {
    return '$count of 300';
  }

  @override
  String get reportNoteLooksPhone => 'That looks like a phone number. We will remove it.';

  @override
  String get reportSend => 'Send report';

  @override
  String get reportCancel => 'Cancel';

  @override
  String get reportDoneTitle => 'Thank you. We have your report.';

  @override
  String get reportDoneBody => 'We look at every report. We may not be able to tell you what we decide.';

  @override
  String get reportBlockOfferPerson => 'Block this person too?';

  @override
  String get reportBlockOfferEmployer => 'Block this employer too?';

  @override
  String get reportBlockOfferYes => 'Block';

  @override
  String get reportBlockOfferNo => 'Not now';

  @override
  String get reportDone => 'Done';

  @override
  String get reportErrLimit => 'You have sent many reports today. Try again tomorrow.';

  @override
  String get reportContactLink => 'Report a problem';

  @override
  String get paidReport => 'Report this';

  @override
  String get paidNotYetClosedReport => 'The call window has closed. If you are still not paid, you can report it.';

  @override
  String get rateProblem => 'Something went wrong? You can report a problem.';

  @override
  String get rateProblemButton => 'Report';

  @override
  String get blockMenuPerson => 'Block this person';

  @override
  String get blockMenuEmployer => 'Block this employer';

  @override
  String blockTitle(String name) {
    return 'Block $name?';
  }

  @override
  String get blockBody => 'You will not see each other\'s jobs, applications or profile.';

  @override
  String get blockBody2 =>
      'Any application between you is cancelled. Phone numbers stop working between you, once any money owed is settled.';

  @override
  String get blockBodySilent => 'They will not be told that you blocked them.';

  @override
  String get blockWorkerCancels => 'This also cancels your booking. It counts the same as cancelling it yourself.';

  @override
  String get blockWorkerNoRecord => 'Nothing is recorded against you for this booking.';

  @override
  String get blockBookingStarted => 'This job has already started. The booking stays as it is.';

  @override
  String get blockWorkerEffectLoading => 'Checking your booking';

  @override
  String get blockWorkerEffectFailed => 'We could not check what this does to your booking. Try again.';

  @override
  String get blockOwesLine =>
      'You have booked this worker. Blocking works like removing them, so the same cost applies.';

  @override
  String get blockConfirm => 'Block';

  @override
  String get blockCancel => 'Cancel';

  @override
  String blockDone(String name) {
    return '$name is blocked. You can undo this in Settings.';
  }

  @override
  String get blockErrLimit => 'You have blocked as many people as we allow. Unblock someone first.';

  @override
  String get blockErr => 'We could not block right now. Try again.';

  @override
  String get blockCostLoading => 'Checking the cost';

  @override
  String get blockCostFailed => 'We could not check the cost. Try again.';

  @override
  String get blockListTitle => 'Blocked people';

  @override
  String get blockListEmployers => 'Employers';

  @override
  String get blockListWorkers => 'Workers';

  @override
  String get blockListRoleEmployer => 'Employer';

  @override
  String get blockListRoleWorker => 'Worker';

  @override
  String blockListOn(String date) {
    return 'Blocked $date';
  }

  @override
  String get blockListUnblock => 'Unblock';

  @override
  String blockListUnblockTitle(String name) {
    return 'Unblock $name?';
  }

  @override
  String get blockListUnblockBody => 'You will see each other\'s jobs again. Applications we cancelled stay cancelled.';

  @override
  String get blockListEmptyTitle => 'You have not blocked anyone.';

  @override
  String get blockListEmptyBody => 'If someone bothers you, open their job or profile and tap the three dots.';

  @override
  String get blockListLoadFailed => 'Could not load this list. Try again.';

  @override
  String blockListSpoken(String name, String role, String when) {
    return '$name, $role, $when. Unblock button.';
  }

  @override
  String get meBlocked => 'Blocked people';

  @override
  String get legalDraftStrip => 'Draft text. Not final.';

  @override
  String get legalTextStatus => 'draft';

  @override
  String get safetyHelpTitle => 'If you are in danger';

  @override
  String safetyHelpEmergency(String number) {
    return 'Call $number now. It is free and works on every phone.';
  }

  @override
  String safetyHelpWomen(String number) {
    return 'Women\'s helpline $number.';
  }

  @override
  String safetyHelpChild(String number) {
    return 'Child helpline $number.';
  }

  @override
  String safetyHelpCyber(String number) {
    return 'Cyber fraud, money lost online: $number.';
  }

  @override
  String safetyHelpCall(String number) {
    return 'Call $number';
  }

  @override
  String safetyHelpCallSpoken(String number) {
    return 'Call $number, button, opens the phone app';
  }

  @override
  String get safetyHelpNote => 'We are not an emergency service. We cannot send help to you.';

  @override
  String get safetyHelpUnchecked => 'Test build only. These numbers have not been checked yet.';

  @override
  String safetyHelpNoDial(String number) {
    return 'Could not open the phone app. The number is $number.';
  }

  @override
  String get safetyTipsTitle => 'Stay safe';

  @override
  String get safetyTipPublic => 'Meet in a public place the first time.';

  @override
  String get safetyTipFee => 'Never pay money to get a job.';

  @override
  String get safetyTipOtp => 'Do not share your OTP code with anyone.';

  @override
  String get safetyTipTell => 'Tell someone where you are going.';

  @override
  String get reportNeedHelp => 'Need help right now?';

  @override
  String get delRow => 'Delete account';

  @override
  String get delTitle => 'Delete your account';

  @override
  String get delIntro =>
      'Your account will close right away. Your details are deleted after 7 days. You can change your mind during those 7 days.';

  @override
  String get delGoneHeading => 'What is deleted';

  @override
  String get delGoneBody =>
      'Your name, area, skills, business details and phone number. Your applications and jobs that are not finished.';

  @override
  String get delStaysHeading => 'What stays';

  @override
  String get delStaysRatings => 'Ratings you gave and got stay, with your name removed.';

  @override
  String get delStaysHash =>
      'A short record that your number was used, so the number cannot start again with a clean history.';

  @override
  String get delStaysOwed => 'Money owed for a late cancel stays on record until it is settled.';

  @override
  String get delPrivacyLink => 'Read the Privacy notice';

  @override
  String get delContinue => 'Continue';

  @override
  String get delKeep => 'Keep my account';

  @override
  String delActiveTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You have $count active jobs.',
      one: 'You have 1 active job.',
    );
    return '$_temp0';
  }

  @override
  String get delActiveWorkerEarly => 'Cancelled. Counts as an early cancel.';

  @override
  String get delActiveWorkerLate => 'Cancelled. Counts as a late cancel.';

  @override
  String get delActiveWorkerWithdrawn => 'Withdrawn.';

  @override
  String get delActiveEmployerFree => 'No cost.';

  @override
  String get delActiveEmployerLogged => 'Logged on your record.';

  @override
  String delActiveEmployerOwes25(int cap) {
    return 'You owe each worker 25 percent of the day\'s pay, up to Rs $cap.';
  }

  @override
  String delActiveEmployerOwes50(int cap) {
    return 'You owe each worker 50 percent of the day\'s pay, up to Rs $cap.';
  }

  @override
  String delActiveEmployerTotal(int amount) {
    return 'You would owe about Rs $amount.';
  }

  @override
  String get delActiveLateNote => 'The employer may not find someone in time.';

  @override
  String get delFinishFirst => 'Finish or cancel my jobs first';

  @override
  String get delOwedBlock => 'You owe money to workers. Settle it first, then you can delete your account.';

  @override
  String get delOwedSee => 'See what I owe';

  @override
  String get delOtpTitle => 'Confirm it is you';

  @override
  String delOtpBody(String last) {
    return 'We sent a code to the number ending $last. Enter it to continue.';
  }

  @override
  String get delOtpResend => 'Send a new code';

  @override
  String delOtpResendIn(int seconds) {
    return 'Send a new code in $seconds s';
  }

  @override
  String delStep(int n) {
    return 'Step $n of 3';
  }

  @override
  String delStepSpoken(int n, String name) {
    return 'Step $n of 3, $name';
  }

  @override
  String get delErrCode => 'That code is not right. Try again.';

  @override
  String get delErrExpired => 'That code has expired. Send a new one.';

  @override
  String get delErrLocked => 'Too many tries. Wait 10 minutes and try again.';

  @override
  String get delErrChanged => 'Your jobs changed. Check them and try again.';

  @override
  String get delConfirmTitle => 'Delete my account?';

  @override
  String delConfirmBody(String date) {
    return 'This closes your account now and deletes your details on $date.';
  }

  @override
  String get delConfirmButton => 'Delete my account';

  @override
  String get delClosedTitle => 'Your account is closed.';

  @override
  String delClosedBody(String date) {
    return 'Your details will be deleted on $date. To change your mind, log in with your number before then.';
  }

  @override
  String get delGraceTitle => 'Your account is closing.';

  @override
  String delGraceBody(String date) {
    return 'It will be deleted on $date.';
  }

  @override
  String get delGraceKeep => 'Keep my account';

  @override
  String get delGraceLogout => 'Log out';

  @override
  String get delGraceNote => 'Jobs and applications we cancelled stay cancelled.';

  @override
  String get delGraceKept => 'Welcome back. Your account is open again.';

  @override
  String contactPartyUnavailable(String name) {
    return '$name cannot be reached right now. Try again later.';
  }

  @override
  String get notifPartyOffTitle => 'Employer cannot be reached';

  @override
  String notifPartyOffBody(String job) {
    return 'You cannot call or message about $job for now. We will tell you when that changes.';
  }

  @override
  String get notifPartyOnTitle => 'Employer can be reached again';

  @override
  String notifPartyOnBody(String job) {
    return 'You can call or message about $job again.';
  }
}
