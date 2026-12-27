import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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
/// import 'l10n/app_localizations.dart';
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
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'{appName}'**
  String appTitle(String appName);

  /// No description provided for @navJobs.
  ///
  /// In en, this message translates to:
  /// **'Jobs'**
  String get navJobs;

  /// No description provided for @navMyJobs.
  ///
  /// In en, this message translates to:
  /// **'My Jobs'**
  String get navMyJobs;

  /// No description provided for @navAlerts.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get navAlerts;

  /// No description provided for @navMe.
  ///
  /// In en, this message translates to:
  /// **'Me'**
  String get navMe;

  /// No description provided for @navMyPosts.
  ///
  /// In en, this message translates to:
  /// **'My Posts'**
  String get navMyPosts;

  /// No description provided for @navPost.
  ///
  /// In en, this message translates to:
  /// **'Post'**
  String get navPost;

  /// No description provided for @alertsBadgeSemantics.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No new alerts} =1{1 new alert} other{{count} new alerts}}'**
  String alertsBadgeSemantics(int count);

  /// No description provided for @topBarBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get topBarBack;

  /// No description provided for @modeSeeker.
  ///
  /// In en, this message translates to:
  /// **'Finding work'**
  String get modeSeeker;

  /// No description provided for @modeEmployer.
  ///
  /// In en, this message translates to:
  /// **'Hiring'**
  String get modeEmployer;

  /// No description provided for @modePillSemantics.
  ///
  /// In en, this message translates to:
  /// **'{mode}. Tap to switch.'**
  String modePillSemantics(String mode);

  /// No description provided for @modeSeekerTitle.
  ///
  /// In en, this message translates to:
  /// **'I want work'**
  String get modeSeekerTitle;

  /// No description provided for @modeSeekerBody.
  ///
  /// In en, this message translates to:
  /// **'Find jobs near me'**
  String get modeSeekerBody;

  /// No description provided for @modeEmployerTitle.
  ///
  /// In en, this message translates to:
  /// **'I\'m hiring'**
  String get modeEmployerTitle;

  /// No description provided for @modeEmployerBody.
  ///
  /// In en, this message translates to:
  /// **'Post a job, free'**
  String get modeEmployerBody;

  /// No description provided for @commonLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get commonLoading;

  /// No description provided for @sheetClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get sheetClose;

  /// No description provided for @snackUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get snackUndo;

  /// No description provided for @noteWord.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get noteWord;

  /// No description provided for @markSemantics.
  ///
  /// In en, this message translates to:
  /// **'Find My Work mark: a work slip with a location dot'**
  String get markSemantics;

  /// No description provided for @moneyRs.
  ///
  /// In en, this message translates to:
  /// **'Rs'**
  String get moneyRs;

  /// No description provided for @moneySemantics.
  ///
  /// In en, this message translates to:
  /// **'{amount} rupees'**
  String moneySemantics(String amount);

  /// No description provided for @payPerDay.
  ///
  /// In en, this message translates to:
  /// **'/ day'**
  String get payPerDay;

  /// No description provided for @payPerHour.
  ///
  /// In en, this message translates to:
  /// **'/ hour'**
  String get payPerHour;

  /// No description provided for @payFixed.
  ///
  /// In en, this message translates to:
  /// **'fixed'**
  String get payFixed;

  /// No description provided for @payPerDaySpoken.
  ///
  /// In en, this message translates to:
  /// **'per day'**
  String get payPerDaySpoken;

  /// No description provided for @payPerHourSpoken.
  ///
  /// In en, this message translates to:
  /// **'per hour'**
  String get payPerHourSpoken;

  /// No description provided for @payFixedSpoken.
  ///
  /// In en, this message translates to:
  /// **'fixed pay'**
  String get payFixedSpoken;

  /// No description provided for @timeToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get timeToday;

  /// No description provided for @timeTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get timeTomorrow;

  /// No description provided for @whenSemantics.
  ///
  /// In en, this message translates to:
  /// **'{day}, {from} to {to}'**
  String whenSemantics(String day, String from, String to);

  /// No description provided for @ratingSemantics.
  ///
  /// In en, this message translates to:
  /// **'rating {rating}, {count} ratings'**
  String ratingSemantics(String rating, int count);

  /// No description provided for @jobsHeader.
  ///
  /// In en, this message translates to:
  /// **'Work near you. Today.'**
  String get jobsHeader;

  /// No description provided for @filterToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get filterToday;

  /// No description provided for @jobStartingSoon.
  ///
  /// In en, this message translates to:
  /// **'Starting soon'**
  String get jobStartingSoon;

  /// No description provided for @jobDistanceKm.
  ///
  /// In en, this message translates to:
  /// **'{km} km'**
  String jobDistanceKm(String km);

  /// No description provided for @jobDistanceKmSpoken.
  ///
  /// In en, this message translates to:
  /// **'{km} kilometres'**
  String jobDistanceKmSpoken(String km);

  /// No description provided for @jobDistanceBand.
  ///
  /// In en, this message translates to:
  /// **'about {low} to {high} km'**
  String jobDistanceBand(int low, int high);

  /// No description provided for @jobDistanceBandSpoken.
  ///
  /// In en, this message translates to:
  /// **'about {low} to {high} kilometres'**
  String jobDistanceBandSpoken(int low, int high);

  /// No description provided for @jobSpotsLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 spot left} other{{count} spots left}}'**
  String jobSpotsLeft(int count);

  /// No description provided for @snackLater.
  ///
  /// In en, this message translates to:
  /// **'This screen is not built yet.'**
  String get snackLater;

  /// No description provided for @categoryCatering.
  ///
  /// In en, this message translates to:
  /// **'Catering'**
  String get categoryCatering;

  /// No description provided for @categoryKitchen.
  ///
  /// In en, this message translates to:
  /// **'Kitchen helper'**
  String get categoryKitchen;

  /// No description provided for @categoryWorkshop.
  ///
  /// In en, this message translates to:
  /// **'Workshop'**
  String get categoryWorkshop;

  /// No description provided for @categoryAutomotive.
  ///
  /// In en, this message translates to:
  /// **'Automotive helper'**
  String get categoryAutomotive;

  /// No description provided for @categoryShop.
  ///
  /// In en, this message translates to:
  /// **'Shop assistant'**
  String get categoryShop;

  /// No description provided for @categoryDelivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get categoryDelivery;

  /// No description provided for @categoryEvent.
  ///
  /// In en, this message translates to:
  /// **'Event staff'**
  String get categoryEvent;

  /// No description provided for @categoryLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get categoryLoading;

  /// No description provided for @categoryFarm.
  ///
  /// In en, this message translates to:
  /// **'Farm'**
  String get categoryFarm;

  /// No description provided for @categoryCleaning.
  ///
  /// In en, this message translates to:
  /// **'Cleaning'**
  String get categoryCleaning;

  /// No description provided for @categoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get categoryOther;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get statusPending;

  /// No description provided for @statusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get statusConfirmed;

  /// No description provided for @statusStandby.
  ///
  /// In en, this message translates to:
  /// **'Standby #{n}'**
  String statusStandby(int n);

  /// No description provided for @statusWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get statusWaiting;

  /// No description provided for @statusDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get statusDone;

  /// No description provided for @statusClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get statusClosed;

  /// No description provided for @statusNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get statusNew;

  /// No description provided for @statusLowReliability.
  ///
  /// In en, this message translates to:
  /// **'Low reliability'**
  String get statusLowReliability;

  /// No description provided for @statusOwed.
  ///
  /// In en, this message translates to:
  /// **'Owed Rs {amount}'**
  String statusOwed(int amount);

  /// No description provided for @statusReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get statusReceived;

  /// No description provided for @emptyAlertsBody.
  ///
  /// In en, this message translates to:
  /// **'We will tell you when something changes.'**
  String get emptyAlertsBody;

  /// No description provided for @emptyEmployerAlertsBody.
  ///
  /// In en, this message translates to:
  /// **'You will see replies to your posts here.'**
  String get emptyEmployerAlertsBody;

  /// No description provided for @meYouAreFinding.
  ///
  /// In en, this message translates to:
  /// **'You are finding work'**
  String get meYouAreFinding;

  /// No description provided for @meYouAreHiring.
  ///
  /// In en, this message translates to:
  /// **'You are hiring'**
  String get meYouAreHiring;

  /// No description provided for @meSwitchToHiring.
  ///
  /// In en, this message translates to:
  /// **'Switch to hiring'**
  String get meSwitchToHiring;

  /// No description provided for @meSwitchToFinding.
  ///
  /// In en, this message translates to:
  /// **'Switch to finding work'**
  String get meSwitchToFinding;

  /// No description provided for @meProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get meProfile;

  /// No description provided for @meSafety.
  ///
  /// In en, this message translates to:
  /// **'Safety'**
  String get meSafety;

  /// No description provided for @meHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get meHelp;

  /// No description provided for @meSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get meSettings;

  /// No description provided for @meLogout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get meLogout;

  /// No description provided for @meGallery.
  ///
  /// In en, this message translates to:
  /// **'Component gallery (debug)'**
  String get meGallery;

  /// No description provided for @postsConfirmedOf.
  ///
  /// In en, this message translates to:
  /// **'Confirmed {done} of {total}'**
  String postsConfirmedOf(int done, int total);

  /// No description provided for @applicantAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get applicantAccept;

  /// No description provided for @applicantReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get applicantReject;

  /// No description provided for @postTitle.
  ///
  /// In en, this message translates to:
  /// **'Post a job'**
  String get postTitle;

  /// No description provided for @postWhatWork.
  ///
  /// In en, this message translates to:
  /// **'What work?'**
  String get postWhatWork;

  /// No description provided for @postJobTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get postJobTitle;

  /// No description provided for @postWhen.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get postWhen;

  /// No description provided for @postPay.
  ///
  /// In en, this message translates to:
  /// **'Pay'**
  String get postPay;

  /// No description provided for @postPayHintChip.
  ///
  /// In en, this message translates to:
  /// **'Rs {amount}'**
  String postPayHintChip(int amount);

  /// No description provided for @postWorkersNeeded.
  ///
  /// In en, this message translates to:
  /// **'Workers needed'**
  String get postWorkersNeeded;

  /// No description provided for @postBackups.
  ///
  /// In en, this message translates to:
  /// **'Backup workers'**
  String get postBackups;

  /// No description provided for @postBackupsNote.
  ///
  /// In en, this message translates to:
  /// **'Backups cover no-shows. They are told only if needed.'**
  String get postBackupsNote;

  /// No description provided for @postCapLine.
  ///
  /// In en, this message translates to:
  /// **'You can book {total} people in total. {booked} booked.'**
  String postCapLine(int total, int booked);

  /// No description provided for @postCapReached.
  ///
  /// In en, this message translates to:
  /// **'You have reached the limit of {total} people for new employers.'**
  String postCapReached(int total);

  /// No description provided for @postBackupsAutoNote.
  ///
  /// In en, this message translates to:
  /// **'Backups set to {n}: new employers can book {total} people in total.'**
  String postBackupsAutoNote(int n, int total);

  /// No description provided for @postPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview and post'**
  String get postPreview;

  /// No description provided for @stepperIncrease.
  ///
  /// In en, this message translates to:
  /// **'More {label}'**
  String stepperIncrease(String label);

  /// No description provided for @stepperDecrease.
  ///
  /// In en, this message translates to:
  /// **'Fewer {label}'**
  String stepperDecrease(String label);

  /// No description provided for @otpSemantics.
  ///
  /// In en, this message translates to:
  /// **'{length} digit code, {count} entered'**
  String otpSemantics(int length, int count);

  /// No description provided for @galleryTitle.
  ///
  /// In en, this message translates to:
  /// **'Component gallery'**
  String get galleryTitle;

  /// No description provided for @galleryIntro.
  ///
  /// In en, this message translates to:
  /// **'Debug only. Every component and state, in both modes where the accent matters.'**
  String get galleryIntro;

  /// No description provided for @galleryButtons.
  ///
  /// In en, this message translates to:
  /// **'Buttons'**
  String get galleryButtons;

  /// No description provided for @galleryPrimary.
  ///
  /// In en, this message translates to:
  /// **'Primary button'**
  String get galleryPrimary;

  /// No description provided for @gallerySecondary.
  ///
  /// In en, this message translates to:
  /// **'Secondary button'**
  String get gallerySecondary;

  /// No description provided for @galleryText.
  ///
  /// In en, this message translates to:
  /// **'Text button'**
  String get galleryText;

  /// No description provided for @gallerySerious.
  ///
  /// In en, this message translates to:
  /// **'Serious: cancel job'**
  String get gallerySerious;

  /// No description provided for @galleryDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get galleryDisabled;

  /// No description provided for @galleryDisabledReason.
  ///
  /// In en, this message translates to:
  /// **'Spots full'**
  String get galleryDisabledReason;

  /// No description provided for @galleryLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get galleryLoading;

  /// No description provided for @galleryDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get galleryDefault;

  /// No description provided for @gallerySelected.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get gallerySelected;

  /// No description provided for @galleryError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get galleryError;

  /// No description provided for @galleryChips.
  ///
  /// In en, this message translates to:
  /// **'Filter chips'**
  String get galleryChips;

  /// No description provided for @galleryStatusPills.
  ///
  /// In en, this message translates to:
  /// **'Status pills'**
  String get galleryStatusPills;

  /// No description provided for @galleryJobCards.
  ///
  /// In en, this message translates to:
  /// **'Job cards'**
  String get galleryJobCards;

  /// No description provided for @galleryTextFields.
  ///
  /// In en, this message translates to:
  /// **'Text fields'**
  String get galleryTextFields;

  /// No description provided for @galleryHint.
  ///
  /// In en, this message translates to:
  /// **'Placeholder hint'**
  String get galleryHint;

  /// No description provided for @galleryHelper.
  ///
  /// In en, this message translates to:
  /// **'Helper text'**
  String get galleryHelper;

  /// No description provided for @galleryErrorMessage.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount of at least Rs 400'**
  String get galleryErrorMessage;

  /// No description provided for @galleryOtp.
  ///
  /// In en, this message translates to:
  /// **'OTP input'**
  String get galleryOtp;

  /// No description provided for @galleryStepper.
  ///
  /// In en, this message translates to:
  /// **'Stepper'**
  String get galleryStepper;

  /// No description provided for @galleryStepperAtCap.
  ///
  /// In en, this message translates to:
  /// **'At the limit'**
  String get galleryStepperAtCap;

  /// No description provided for @galleryMoneyTime.
  ///
  /// In en, this message translates to:
  /// **'Rupees, time, rating'**
  String get galleryMoneyTime;

  /// No description provided for @galleryNav.
  ///
  /// In en, this message translates to:
  /// **'Bottom navigation'**
  String get galleryNav;

  /// No description provided for @galleryTopBars.
  ///
  /// In en, this message translates to:
  /// **'Top bars'**
  String get galleryTopBars;

  /// No description provided for @galleryArea.
  ///
  /// In en, this message translates to:
  /// **'Kottayam'**
  String get galleryArea;

  /// No description provided for @gallerySheetsSnacks.
  ///
  /// In en, this message translates to:
  /// **'Sheet and snackbar'**
  String get gallerySheetsSnacks;

  /// No description provided for @galleryOpenSheet.
  ///
  /// In en, this message translates to:
  /// **'Open bottom sheet'**
  String get galleryOpenSheet;

  /// No description provided for @gallerySheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel this job?'**
  String get gallerySheetTitle;

  /// No description provided for @gallerySheetBody.
  ///
  /// In en, this message translates to:
  /// **'If you cancel within 24 hours, your reliability goes down. Nothing is owed.'**
  String get gallerySheetBody;

  /// No description provided for @gallerySheetAction.
  ///
  /// In en, this message translates to:
  /// **'Yes, cancel job'**
  String get gallerySheetAction;

  /// No description provided for @galleryShowSnack.
  ///
  /// In en, this message translates to:
  /// **'Show snackbar'**
  String get galleryShowSnack;

  /// No description provided for @gallerySnackMessage.
  ///
  /// In en, this message translates to:
  /// **'Arun K. accepted'**
  String get gallerySnackMessage;

  /// No description provided for @galleryEmptyState.
  ///
  /// In en, this message translates to:
  /// **'Empty state'**
  String get galleryEmptyState;

  /// No description provided for @gallerySkeleton.
  ///
  /// In en, this message translates to:
  /// **'Skeleton loader'**
  String get gallerySkeleton;

  /// No description provided for @galleryMark.
  ///
  /// In en, this message translates to:
  /// **'Mark'**
  String get galleryMark;

  /// No description provided for @galleryType.
  ///
  /// In en, this message translates to:
  /// **'Type scale'**
  String get galleryType;

  /// No description provided for @galleryTypeSample.
  ///
  /// In en, this message translates to:
  /// **'Work near you'**
  String get galleryTypeSample;

  /// No description provided for @galleryTypeDigits.
  ///
  /// In en, this message translates to:
  /// **'Rs 1,250  4:30 PM  0123456789'**
  String get galleryTypeDigits;

  /// No description provided for @commonContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get commonContinue;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonNoInternetKept.
  ///
  /// In en, this message translates to:
  /// **'No internet. Your details are still here. Connect and try again.'**
  String get commonNoInternetKept;

  /// No description provided for @commonServerError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on our side. Your details are still here. Try again.'**
  String get commonServerError;

  /// No description provided for @commonSlow.
  ///
  /// In en, this message translates to:
  /// **'Taking longer than usual.'**
  String get commonSlow;

  /// No description provided for @configErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'This build is missing its setup'**
  String get configErrorTitle;

  /// No description provided for @configErrorBody.
  ///
  /// In en, this message translates to:
  /// **'The app needs the Supabase publishable key and, in a release build, a SUPABASE_URL that starts with https. Start it with --dart-define=SUPABASE_PUBLISHABLE_KEY=<key> and --dart-define=SUPABASE_URL=https://<project>.supabase.co. The key is never stored in the code.'**
  String get configErrorBody;

  /// No description provided for @loadErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'We could not open your account'**
  String get loadErrorTitle;

  /// No description provided for @loadErrorOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet. Connect and try again.'**
  String get loadErrorOffline;

  /// No description provided for @loadErrorServer.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on our side. Try again.'**
  String get loadErrorServer;

  /// No description provided for @timeMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String timeMinutes(int count);

  /// No description provided for @timeHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String timeHours(int count);

  /// No description provided for @errRateLimited.
  ///
  /// In en, this message translates to:
  /// **'You have tried this too many times today. Try again tomorrow.'**
  String get errRateLimited;

  /// No description provided for @errAccountInactive.
  ///
  /// In en, this message translates to:
  /// **'This account cannot be used.'**
  String get errAccountInactive;

  /// No description provided for @blockedTitle.
  ///
  /// In en, this message translates to:
  /// **'This account cannot be used'**
  String get blockedTitle;

  /// No description provided for @blockedBody.
  ///
  /// In en, this message translates to:
  /// **'You cannot use this account right now. Your profile and jobs are not shown.'**
  String get blockedBody;

  /// No description provided for @welcomeTagline.
  ///
  /// In en, this message translates to:
  /// **'Work near you. Today.'**
  String get welcomeTagline;

  /// No description provided for @welcomeBody.
  ///
  /// In en, this message translates to:
  /// **'Find day work near you. Or find workers for your shop, kitchen or farm.'**
  String get welcomeBody;

  /// No description provided for @welcomeAge.
  ///
  /// In en, this message translates to:
  /// **'For people 18 and older.'**
  String get welcomeAge;

  /// No description provided for @welcomeCta.
  ///
  /// In en, this message translates to:
  /// **'Continue with mobile number'**
  String get welcomeCta;

  /// No description provided for @welcomeMade.
  ///
  /// In en, this message translates to:
  /// **'Made in {area}'**
  String welcomeMade(String area);

  /// No description provided for @welcomeSessionEnded.
  ///
  /// In en, this message translates to:
  /// **'Your login ended. Enter your number to log in again.'**
  String get welcomeSessionEnded;

  /// No description provided for @phoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Your mobile number'**
  String get phoneTitle;

  /// No description provided for @phoneBody.
  ///
  /// In en, this message translates to:
  /// **'We send one SMS with a 6-digit code. We do not send ads.'**
  String get phoneBody;

  /// No description provided for @phoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get phoneLabel;

  /// No description provided for @phoneHelper.
  ///
  /// In en, this message translates to:
  /// **'10 digits'**
  String get phoneHelper;

  /// No description provided for @phoneSemantics.
  ///
  /// In en, this message translates to:
  /// **'Mobile number, country code plus 91, 10 digits'**
  String get phoneSemantics;

  /// No description provided for @phoneCta.
  ///
  /// In en, this message translates to:
  /// **'Get code'**
  String get phoneCta;

  /// No description provided for @phoneSending.
  ///
  /// In en, this message translates to:
  /// **'Sending code'**
  String get phoneSending;

  /// No description provided for @phoneErrStart.
  ///
  /// In en, this message translates to:
  /// **'Mobile numbers start with 6, 7, 8 or 9.'**
  String get phoneErrStart;

  /// No description provided for @phoneErrLong.
  ///
  /// In en, this message translates to:
  /// **'That is more than 10 digits. Check the number.'**
  String get phoneErrLong;

  /// No description provided for @phoneErrWait.
  ///
  /// In en, this message translates to:
  /// **'A code was sent a moment ago. Try again in {time}.'**
  String phoneErrWait(String time);

  /// No description provided for @phoneErrLimit.
  ///
  /// In en, this message translates to:
  /// **'Too many codes for this number. Try again in {time}.'**
  String phoneErrLimit(String time);

  /// No description provided for @phoneErrSms.
  ///
  /// In en, this message translates to:
  /// **'We could not send the code. Try again in a minute.'**
  String get phoneErrSms;

  /// No description provided for @otpTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code'**
  String get otpTitle;

  /// No description provided for @otpSentTo.
  ///
  /// In en, this message translates to:
  /// **'Sent to {phone}'**
  String otpSentTo(String phone);

  /// No description provided for @otpWrongNumber.
  ///
  /// In en, this message translates to:
  /// **'Wrong number?'**
  String get otpWrongNumber;

  /// No description provided for @otpError.
  ///
  /// In en, this message translates to:
  /// **'That code is not right. Try again.'**
  String get otpError;

  /// No description provided for @otpTriesLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 try left} other{{count} tries left}}'**
  String otpTriesLeft(int count);

  /// No description provided for @otpChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking the code'**
  String get otpChecking;

  /// No description provided for @otpVerified.
  ///
  /// In en, this message translates to:
  /// **'Code verified'**
  String get otpVerified;

  /// No description provided for @otpExpired.
  ///
  /// In en, this message translates to:
  /// **'This code ran out. Get a new one.'**
  String get otpExpired;

  /// No description provided for @otpLocked.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong codes. Try again in {time}.'**
  String otpLocked(String time);

  /// No description provided for @otpResendIn.
  ///
  /// In en, this message translates to:
  /// **'Resend code in {time}'**
  String otpResendIn(String time);

  /// No description provided for @otpResend.
  ///
  /// In en, this message translates to:
  /// **'Get a new code'**
  String get otpResend;

  /// No description provided for @otpResendA11yStart.
  ///
  /// In en, this message translates to:
  /// **'You can ask for a new code in 60 seconds.'**
  String get otpResendA11yStart;

  /// No description provided for @otpResent.
  ///
  /// In en, this message translates to:
  /// **'New code sent. Use the newest code.'**
  String get otpResent;

  /// No description provided for @otpNotReceived.
  ///
  /// In en, this message translates to:
  /// **'Did not get the code?'**
  String get otpNotReceived;

  /// No description provided for @otpHelpCheck.
  ///
  /// In en, this message translates to:
  /// **'Check that {phone} is your number.'**
  String otpHelpCheck(String phone);

  /// No description provided for @otpHelpWait.
  ///
  /// In en, this message translates to:
  /// **'Codes can take up to a minute. Wait, then ask for a new one.'**
  String get otpHelpWait;

  /// No description provided for @otpHelpLater.
  ///
  /// In en, this message translates to:
  /// **'Still nothing? Try again later.'**
  String get otpHelpLater;

  /// No description provided for @otpVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get otpVerify;

  /// No description provided for @otpOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet. Your code is still here. Connect and try again.'**
  String get otpOffline;

  /// No description provided for @otpServerError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on our side. Your code is still here. Try again.'**
  String get otpServerError;

  /// No description provided for @consentTitle.
  ///
  /// In en, this message translates to:
  /// **'Before you start'**
  String get consentTitle;

  /// No description provided for @consentIntro.
  ///
  /// In en, this message translates to:
  /// **'{appName} helps workers and employers find each other.'**
  String consentIntro(String appName);

  /// No description provided for @consentPoint1.
  ///
  /// In en, this message translates to:
  /// **'We are not the employer.'**
  String get consentPoint1;

  /// No description provided for @consentPoint2.
  ///
  /// In en, this message translates to:
  /// **'You and the employer settle pay directly.'**
  String get consentPoint2;

  /// No description provided for @consentPoint3.
  ///
  /// In en, this message translates to:
  /// **'We keep your details to run the app. The Privacy notice tells you how.'**
  String get consentPoint3;

  /// No description provided for @consentTermsCheck.
  ///
  /// In en, this message translates to:
  /// **'I accept the Terms of use.'**
  String get consentTermsCheck;

  /// No description provided for @consentPrivacyCheck.
  ///
  /// In en, this message translates to:
  /// **'I agree to the Privacy notice.'**
  String get consentPrivacyCheck;

  /// No description provided for @consentVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String consentVersion(String version);

  /// No description provided for @consentReadTerms.
  ///
  /// In en, this message translates to:
  /// **'Read the Terms of use'**
  String get consentReadTerms;

  /// No description provided for @consentReadPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Read the Privacy notice'**
  String get consentReadPrivacy;

  /// No description provided for @consentTickBoth.
  ///
  /// In en, this message translates to:
  /// **'Tick both boxes to continue.'**
  String get consentTickBoth;

  /// No description provided for @consentCta.
  ///
  /// In en, this message translates to:
  /// **'Agree and continue'**
  String get consentCta;

  /// No description provided for @consentDecline.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get consentDecline;

  /// No description provided for @consentUpdatedTitle.
  ///
  /// In en, this message translates to:
  /// **'We updated our terms'**
  String get consentUpdatedTitle;

  /// No description provided for @consentUpdatedBody.
  ///
  /// In en, this message translates to:
  /// **'Read the new version, then agree to keep using the app.'**
  String get consentUpdatedBody;

  /// No description provided for @consentStale.
  ///
  /// In en, this message translates to:
  /// **'We updated the terms while you read. Read them again.'**
  String get consentStale;

  /// No description provided for @consentDeclinedTitle.
  ///
  /// In en, this message translates to:
  /// **'You need to agree to use the app'**
  String get consentDeclinedTitle;

  /// No description provided for @consentDeclinedBody.
  ///
  /// In en, this message translates to:
  /// **'We cannot make an account without your agreement. We will remove your number from our system.'**
  String get consentDeclinedBody;

  /// No description provided for @consentDeclinedBack.
  ///
  /// In en, this message translates to:
  /// **'Go back and read'**
  String get consentDeclinedBack;

  /// No description provided for @legalTermsTitle.
  ///
  /// In en, this message translates to:
  /// **'Terms of use'**
  String get legalTermsTitle;

  /// No description provided for @legalPrivacyTitle.
  ///
  /// In en, this message translates to:
  /// **'Privacy notice'**
  String get legalPrivacyTitle;

  /// No description provided for @legalTermsText.
  ///
  /// In en, this message translates to:
  /// **'{appName} is a service that helps people find day work and helps employers find workers.\n\nWe are not the employer. You and the employer agree the work and settle the pay between you.\n\nYou must be 18 or older. Do not share false details. Do not ask for money to give work.\n\nWe may stop an account that breaks these rules.'**
  String legalTermsText(String appName);

  /// No description provided for @legalPrivacyText.
  ///
  /// In en, this message translates to:
  /// **'We keep your mobile number, your name, your date of birth and the details you add to your profile.\n\nWe use your date of birth only to check that you are 18 or older. Other people never see it.\n\nWe do not sell your details. We keep them to run {appName}.\n\nYou can ask us to delete your account.'**
  String legalPrivacyText(String appName);

  /// No description provided for @legalVersionLine.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String legalVersionLine(String version);

  /// No description provided for @dobTitle.
  ///
  /// In en, this message translates to:
  /// **'Your date of birth'**
  String get dobTitle;

  /// No description provided for @dobIntro.
  ///
  /// In en, this message translates to:
  /// **'We ask once, to check that you are 18 or older.'**
  String get dobIntro;

  /// No description provided for @dobDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get dobDay;

  /// No description provided for @dobMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get dobMonth;

  /// No description provided for @dobYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get dobYear;

  /// No description provided for @dobHintDay.
  ///
  /// In en, this message translates to:
  /// **'DD'**
  String get dobHintDay;

  /// No description provided for @dobHintMonth.
  ///
  /// In en, this message translates to:
  /// **'MM'**
  String get dobHintMonth;

  /// No description provided for @dobHintYear.
  ///
  /// In en, this message translates to:
  /// **'YYYY'**
  String get dobHintYear;

  /// No description provided for @dobGroupSemantics.
  ///
  /// In en, this message translates to:
  /// **'Date of birth'**
  String get dobGroupSemantics;

  /// No description provided for @dobWhyTitle.
  ///
  /// In en, this message translates to:
  /// **'Why we ask'**
  String get dobWhyTitle;

  /// No description provided for @dobWhyBody.
  ///
  /// In en, this message translates to:
  /// **'{appName} is for people 18 and older. We use your date of birth only to check your age. Other people never see it. You cannot change it later.'**
  String dobWhyBody(String appName);

  /// No description provided for @dobCta.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get dobCta;

  /// No description provided for @dobErrIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Enter the day, month and year.'**
  String get dobErrIncomplete;

  /// No description provided for @dobErrDate.
  ///
  /// In en, this message translates to:
  /// **'That date does not exist. Check the day and month.'**
  String get dobErrDate;

  /// No description provided for @dobErrFuture.
  ///
  /// In en, this message translates to:
  /// **'That date has not happened yet. Check the year.'**
  String get dobErrFuture;

  /// No description provided for @dobErrYear.
  ///
  /// In en, this message translates to:
  /// **'Check the year.'**
  String get dobErrYear;

  /// No description provided for @dobConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Is this right?'**
  String get dobConfirmTitle;

  /// No description provided for @dobConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'You cannot change your date of birth after this.'**
  String get dobConfirmBody;

  /// No description provided for @dobConfirmYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, save it'**
  String get dobConfirmYes;

  /// No description provided for @dobConfirmNo.
  ///
  /// In en, this message translates to:
  /// **'Change it'**
  String get dobConfirmNo;

  /// No description provided for @under18Title.
  ///
  /// In en, this message translates to:
  /// **'You must be 18 or older'**
  String get under18Title;

  /// No description provided for @under18Body.
  ///
  /// In en, this message translates to:
  /// **'{appName} is for people 18 and older. We cannot make an account for you now. You can use the app once you turn 18. Log in again then.'**
  String under18Body(String appName);

  /// No description provided for @spaceTitle.
  ///
  /// In en, this message translates to:
  /// **'What do you want to do first?'**
  String get spaceTitle;

  /// No description provided for @spaceNote.
  ///
  /// In en, this message translates to:
  /// **'You can use the other side later. Open Me and tap the switch button.'**
  String get spaceNote;

  /// No description provided for @spacePick.
  ///
  /// In en, this message translates to:
  /// **'Pick one to continue.'**
  String get spacePick;

  /// No description provided for @spaceGroupSemantics.
  ///
  /// In en, this message translates to:
  /// **'Choose where to start, 2 choices'**
  String get spaceGroupSemantics;

  /// No description provided for @spaceLabelSemantics.
  ///
  /// In en, this message translates to:
  /// **'Current side: {space}'**
  String spaceLabelSemantics(String space);

  /// No description provided for @onboardingLeaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave sign up?'**
  String get onboardingLeaveTitle;

  /// No description provided for @onboardingLeaveBody.
  ///
  /// In en, this message translates to:
  /// **'You can finish later. You will need a new code to log in.'**
  String get onboardingLeaveBody;

  /// No description provided for @onboardingLeaveStay.
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get onboardingLeaveStay;

  /// No description provided for @onboardingLeaveGo.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get onboardingLeaveGo;

  /// No description provided for @areaPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose your area'**
  String get areaPickerTitle;

  /// No description provided for @areaPickerBody.
  ///
  /// In en, this message translates to:
  /// **'Pick the town nearest you.'**
  String get areaPickerBody;

  /// No description provided for @areaPickerNeed.
  ///
  /// In en, this message translates to:
  /// **'Choose an area to continue.'**
  String get areaPickerNeed;

  /// No description provided for @areaSave.
  ///
  /// In en, this message translates to:
  /// **'Save area'**
  String get areaSave;

  /// No description provided for @areaLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load the areas. Try again.'**
  String get areaLoadError;

  /// No description provided for @areaGroupSemantics.
  ///
  /// In en, this message translates to:
  /// **'Choose your area, {count} choices'**
  String areaGroupSemantics(int count);

  /// No description provided for @seekerProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Your details'**
  String get seekerProfileTitle;

  /// No description provided for @seekerNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get seekerNameLabel;

  /// No description provided for @seekerNameHelper.
  ///
  /// In en, this message translates to:
  /// **'Employers see \"{name}\" until they confirm you.'**
  String seekerNameHelper(String name);

  /// No description provided for @seekerNameErrEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter your name.'**
  String get seekerNameErrEmpty;

  /// No description provided for @seekerNameErrChars.
  ///
  /// In en, this message translates to:
  /// **'Use letters only.'**
  String get seekerNameErrChars;

  /// No description provided for @seekerNameErrLong.
  ///
  /// In en, this message translates to:
  /// **'That name is too long. Use up to 40 letters.'**
  String get seekerNameErrLong;

  /// No description provided for @seekerNameErrReserved.
  ///
  /// In en, this message translates to:
  /// **'This name cannot be used. Enter your own name.'**
  String get seekerNameErrReserved;

  /// No description provided for @seekerAreaLabel.
  ///
  /// In en, this message translates to:
  /// **'Your area'**
  String get seekerAreaLabel;

  /// No description provided for @seekerAreaNone.
  ///
  /// In en, this message translates to:
  /// **'Choose your area'**
  String get seekerAreaNone;

  /// No description provided for @seekerAreaHelper.
  ///
  /// In en, this message translates to:
  /// **'We save your area, not your exact spot.'**
  String get seekerAreaHelper;

  /// No description provided for @seekerSkillsLabel.
  ///
  /// In en, this message translates to:
  /// **'Skills'**
  String get seekerSkillsLabel;

  /// No description provided for @seekerSkillsHelper.
  ///
  /// In en, this message translates to:
  /// **'Optional. Pick up to 5.'**
  String get seekerSkillsHelper;

  /// No description provided for @seekerSkillsHelperSetup.
  ///
  /// In en, this message translates to:
  /// **'Pick at least 1. Pick up to 5.'**
  String get seekerSkillsHelperSetup;

  /// No description provided for @seekerSkillsMax.
  ///
  /// In en, this message translates to:
  /// **'You can pick up to 5.'**
  String get seekerSkillsMax;

  /// No description provided for @seekerSkillsSemantics.
  ///
  /// In en, this message translates to:
  /// **'Skills, optional, pick up to 5, {count} picked'**
  String seekerSkillsSemantics(int count);

  /// No description provided for @skillCateringWaiter.
  ///
  /// In en, this message translates to:
  /// **'Waiter or catering'**
  String get skillCateringWaiter;

  /// No description provided for @skillKitchenHelper.
  ///
  /// In en, this message translates to:
  /// **'Kitchen helper'**
  String get skillKitchenHelper;

  /// No description provided for @skillWorkshopAssistant.
  ///
  /// In en, this message translates to:
  /// **'Workshop helper'**
  String get skillWorkshopAssistant;

  /// No description provided for @skillAutomotiveHelper.
  ///
  /// In en, this message translates to:
  /// **'Vehicle helper'**
  String get skillAutomotiveHelper;

  /// No description provided for @skillShopAssistant.
  ///
  /// In en, this message translates to:
  /// **'Shop helper'**
  String get skillShopAssistant;

  /// No description provided for @skillDelivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get skillDelivery;

  /// No description provided for @skillEventStaff.
  ///
  /// In en, this message translates to:
  /// **'Event work'**
  String get skillEventStaff;

  /// No description provided for @skillLoadingUnloading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get skillLoadingUnloading;

  /// No description provided for @skillFarmField.
  ///
  /// In en, this message translates to:
  /// **'Farm work'**
  String get skillFarmField;

  /// No description provided for @skillCleaning.
  ///
  /// In en, this message translates to:
  /// **'Cleaning'**
  String get skillCleaning;

  /// No description provided for @skillOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get skillOther;

  /// No description provided for @seekerRadiusLabel.
  ///
  /// In en, this message translates to:
  /// **'How far will you go?'**
  String get seekerRadiusLabel;

  /// No description provided for @seekerRadiusHelper.
  ///
  /// In en, this message translates to:
  /// **'Optional. You can change this later.'**
  String get seekerRadiusHelper;

  /// No description provided for @seekerRadiusKm.
  ///
  /// In en, this message translates to:
  /// **'{km} km'**
  String seekerRadiusKm(int km);

  /// No description provided for @seekerRadiusSemantics.
  ///
  /// In en, this message translates to:
  /// **'How far will you go, 5 choices, {km} kilometres selected'**
  String seekerRadiusSemantics(int km);

  /// No description provided for @seekerNeed.
  ///
  /// In en, this message translates to:
  /// **'Enter your name and choose your area to continue.'**
  String get seekerNeed;

  /// No description provided for @seekerNeedSetup.
  ///
  /// In en, this message translates to:
  /// **'Choose your area and pick a skill to continue.'**
  String get seekerNeedSetup;

  /// No description provided for @employerProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Your hiring details'**
  String get employerProfileTitle;

  /// No description provided for @employerNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Business or your name'**
  String get employerNameLabel;

  /// No description provided for @employerNameHelper.
  ///
  /// In en, this message translates to:
  /// **'Workers see this name on your jobs.'**
  String get employerNameHelper;

  /// No description provided for @employerNameHelperHome.
  ///
  /// In en, this message translates to:
  /// **'Workers see your first name and one letter of your last name.'**
  String get employerNameHelperHome;

  /// No description provided for @employerNameErrEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get employerNameErrEmpty;

  /// No description provided for @employerNameErrLong.
  ///
  /// In en, this message translates to:
  /// **'That name is too long. Use up to 60 letters.'**
  String get employerNameErrLong;

  /// No description provided for @employerTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'What kind of employer are you?'**
  String get employerTypeLabel;

  /// No description provided for @employerTypeSemantics.
  ///
  /// In en, this message translates to:
  /// **'What kind of employer are you, 8 choices'**
  String get employerTypeSemantics;

  /// No description provided for @employerTypeHotel.
  ///
  /// In en, this message translates to:
  /// **'Hotel or restaurant'**
  String get employerTypeHotel;

  /// No description provided for @employerTypeCaterer.
  ///
  /// In en, this message translates to:
  /// **'Caterer'**
  String get employerTypeCaterer;

  /// No description provided for @employerTypeWorkshop.
  ///
  /// In en, this message translates to:
  /// **'Workshop'**
  String get employerTypeWorkshop;

  /// No description provided for @employerTypeShop.
  ///
  /// In en, this message translates to:
  /// **'Shop'**
  String get employerTypeShop;

  /// No description provided for @employerTypeFarm.
  ///
  /// In en, this message translates to:
  /// **'Farm'**
  String get employerTypeFarm;

  /// No description provided for @employerTypeEvents.
  ///
  /// In en, this message translates to:
  /// **'Event organiser'**
  String get employerTypeEvents;

  /// No description provided for @employerTypeHousehold.
  ///
  /// In en, this message translates to:
  /// **'Household'**
  String get employerTypeHousehold;

  /// No description provided for @employerTypeOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get employerTypeOther;

  /// No description provided for @employerAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get employerAddressLabel;

  /// No description provided for @employerAddressHelper.
  ///
  /// In en, this message translates to:
  /// **'Street, building and area.'**
  String get employerAddressHelper;

  /// No description provided for @employerAddressErr.
  ///
  /// In en, this message translates to:
  /// **'Enter your address.'**
  String get employerAddressErr;

  /// No description provided for @employerAddressErrLong.
  ///
  /// In en, this message translates to:
  /// **'That address is too long. Use up to 120 letters.'**
  String get employerAddressErrLong;

  /// No description provided for @employerPinLabel.
  ///
  /// In en, this message translates to:
  /// **'Pin on the map'**
  String get employerPinLabel;

  /// No description provided for @employerPinNone.
  ///
  /// In en, this message translates to:
  /// **'Set the pin'**
  String get employerPinNone;

  /// No description provided for @employerPinSet.
  ///
  /// In en, this message translates to:
  /// **'Pin set near {area}'**
  String employerPinSet(String area);

  /// No description provided for @employerNotePremises.
  ///
  /// In en, this message translates to:
  /// **'Workers will see this address before they apply.'**
  String get employerNotePremises;

  /// No description provided for @employerNoteHome.
  ///
  /// In en, this message translates to:
  /// **'Workers see only an approximate area until you confirm them. Your exact address stays private.'**
  String get employerNoteHome;

  /// No description provided for @employerNoteEachJob.
  ///
  /// In en, this message translates to:
  /// **'Each job can use its own place when you post.'**
  String get employerNoteEachJob;

  /// No description provided for @employerNoteReview.
  ///
  /// In en, this message translates to:
  /// **'Your first job is checked before workers see it. This usually takes a short while.'**
  String get employerNoteReview;

  /// No description provided for @employerNeed.
  ///
  /// In en, this message translates to:
  /// **'Fill in the name, kind, address and pin to continue.'**
  String get employerNeed;

  /// No description provided for @pinTitle.
  ///
  /// In en, this message translates to:
  /// **'Set your location'**
  String get pinTitle;

  /// No description provided for @pinHelp.
  ///
  /// In en, this message translates to:
  /// **'Move the map so the pin is on your door.'**
  String get pinHelp;

  /// No description provided for @pinNear.
  ///
  /// In en, this message translates to:
  /// **'Near {area}'**
  String pinNear(String area);

  /// No description provided for @pinConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm location'**
  String get pinConfirm;

  /// No description provided for @pinLoading.
  ///
  /// In en, this message translates to:
  /// **'Map is loading'**
  String get pinLoading;

  /// No description provided for @pinTilesFail.
  ///
  /// In en, this message translates to:
  /// **'The map did not load. You can choose your area instead.'**
  String get pinTilesFail;

  /// No description provided for @pinChooseArea.
  ///
  /// In en, this message translates to:
  /// **'Choose my area instead'**
  String get pinChooseArea;

  /// No description provided for @pinFar.
  ///
  /// In en, this message translates to:
  /// **'This is outside {area}. {appName} works in {area} for now.'**
  String pinFar(String area, String appName);

  /// No description provided for @pinNudge.
  ///
  /// In en, this message translates to:
  /// **'Move pin with buttons'**
  String get pinNudge;

  /// No description provided for @pinMoveNorth.
  ///
  /// In en, this message translates to:
  /// **'Move north'**
  String get pinMoveNorth;

  /// No description provided for @pinMoveSouth.
  ///
  /// In en, this message translates to:
  /// **'Move south'**
  String get pinMoveSouth;

  /// No description provided for @pinMoveEast.
  ///
  /// In en, this message translates to:
  /// **'Move east'**
  String get pinMoveEast;

  /// No description provided for @pinMoveWest.
  ///
  /// In en, this message translates to:
  /// **'Move west'**
  String get pinMoveWest;

  /// No description provided for @pinZoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get pinZoomIn;

  /// No description provided for @pinZoomOut.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get pinZoomOut;

  /// No description provided for @pinSemantics.
  ///
  /// In en, this message translates to:
  /// **'Map. The pin is near {area}.'**
  String pinSemantics(String area);

  /// No description provided for @mapAttribution.
  ///
  /// In en, this message translates to:
  /// **'© OpenStreetMap contributors'**
  String get mapAttribution;

  /// No description provided for @meSetupHiring.
  ///
  /// In en, this message translates to:
  /// **'Set up hiring'**
  String get meSetupHiring;

  /// No description provided for @meSetupFinding.
  ///
  /// In en, this message translates to:
  /// **'Set up finding work'**
  String get meSetupFinding;

  /// No description provided for @spaceCardHiring.
  ///
  /// In en, this message translates to:
  /// **'Hiring side'**
  String get spaceCardHiring;

  /// No description provided for @spaceCardFinding.
  ///
  /// In en, this message translates to:
  /// **'Finding work side'**
  String get spaceCardFinding;

  /// No description provided for @spaceCardNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set up yet. Set up takes about a minute.'**
  String get spaceCardNotSet;

  /// No description provided for @spaceCardReady.
  ///
  /// In en, this message translates to:
  /// **'Set up and ready.'**
  String get spaceCardReady;

  /// No description provided for @spaceKeptApart.
  ///
  /// In en, this message translates to:
  /// **'The two sides are kept apart. You cannot apply to your own jobs.'**
  String get spaceKeptApart;

  /// No description provided for @spaceNowHiring.
  ///
  /// In en, this message translates to:
  /// **'You are now hiring.'**
  String get spaceNowHiring;

  /// No description provided for @spaceNowFinding.
  ///
  /// In en, this message translates to:
  /// **'You are now finding work.'**
  String get spaceNowFinding;

  /// No description provided for @setupTitleHiring.
  ///
  /// In en, this message translates to:
  /// **'Set up hiring'**
  String get setupTitleHiring;

  /// No description provided for @setupTitleFinding.
  ///
  /// In en, this message translates to:
  /// **'Set up finding work'**
  String get setupTitleFinding;

  /// No description provided for @setupIntro.
  ///
  /// In en, this message translates to:
  /// **'This takes about a minute. Your number and age are already saved.'**
  String get setupIntro;

  /// No description provided for @setupSavedLine.
  ///
  /// In en, this message translates to:
  /// **'Your number and age are already saved.'**
  String get setupSavedLine;

  /// No description provided for @setupStart.
  ///
  /// In en, this message translates to:
  /// **'Start setup'**
  String get setupStart;

  /// No description provided for @setupLater.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get setupLater;

  /// No description provided for @setupSave.
  ///
  /// In en, this message translates to:
  /// **'Save and switch'**
  String get setupSave;

  /// No description provided for @setupSavedHiring.
  ///
  /// In en, this message translates to:
  /// **'Saved. You are now hiring.'**
  String get setupSavedHiring;

  /// No description provided for @setupSavedFinding.
  ///
  /// In en, this message translates to:
  /// **'Saved. You are now finding work.'**
  String get setupSavedFinding;

  /// No description provided for @setupLeaveTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave setup?'**
  String get setupLeaveTitle;

  /// No description provided for @setupLeaveBody.
  ///
  /// In en, this message translates to:
  /// **'What you typed will not be saved.'**
  String get setupLeaveBody;

  /// No description provided for @setupLeaveStay.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get setupLeaveStay;

  /// No description provided for @setupLeaveGo.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get setupLeaveGo;

  /// No description provided for @logoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get logoutTitle;

  /// No description provided for @logoutBody.
  ///
  /// In en, this message translates to:
  /// **'You will need a new code to log in again. Your profile and jobs stay saved.'**
  String get logoutBody;

  /// No description provided for @logoutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logoutConfirm;

  /// No description provided for @logoutStay.
  ///
  /// In en, this message translates to:
  /// **'Stay logged in'**
  String get logoutStay;

  /// No description provided for @meSummaryArea.
  ///
  /// In en, this message translates to:
  /// **'Area: {area}'**
  String meSummaryArea(String area);

  /// No description provided for @meSummarySkills.
  ///
  /// In en, this message translates to:
  /// **'Skills: {skills}'**
  String meSummarySkills(String skills);

  /// No description provided for @meSummaryRadius.
  ///
  /// In en, this message translates to:
  /// **'Up to {km} km'**
  String meSummaryRadius(int km);

  /// No description provided for @meSummaryBusiness.
  ///
  /// In en, this message translates to:
  /// **'{name}, {type}'**
  String meSummaryBusiness(String name, String type);

  /// No description provided for @postCategoryHelper.
  ///
  /// In en, this message translates to:
  /// **'Pick the closest kind of work. We fill in the rest.'**
  String get postCategoryHelper;

  /// No description provided for @postFilledFrom.
  ///
  /// In en, this message translates to:
  /// **'Filled in from {category}. Change anything.'**
  String postFilledFrom(String category);

  /// No description provided for @postCategoryErr.
  ///
  /// In en, this message translates to:
  /// **'Pick a kind of work.'**
  String get postCategoryErr;

  /// No description provided for @postTitleHintCateringWaiter.
  ///
  /// In en, this message translates to:
  /// **'Waiter / server'**
  String get postTitleHintCateringWaiter;

  /// No description provided for @postTitleHintKitchenHelper.
  ///
  /// In en, this message translates to:
  /// **'Kitchen helper'**
  String get postTitleHintKitchenHelper;

  /// No description provided for @postTitleHintWorkshopAssistant.
  ///
  /// In en, this message translates to:
  /// **'Workshop assistant'**
  String get postTitleHintWorkshopAssistant;

  /// No description provided for @postTitleHintAutomotiveHelper.
  ///
  /// In en, this message translates to:
  /// **'Vehicle workshop helper'**
  String get postTitleHintAutomotiveHelper;

  /// No description provided for @postTitleHintShopAssistant.
  ///
  /// In en, this message translates to:
  /// **'Shop assistant'**
  String get postTitleHintShopAssistant;

  /// No description provided for @postTitleHintDelivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery helper'**
  String get postTitleHintDelivery;

  /// No description provided for @postTitleHintEventStaff.
  ///
  /// In en, this message translates to:
  /// **'Event helper'**
  String get postTitleHintEventStaff;

  /// No description provided for @postTitleHintLoadingUnloading.
  ///
  /// In en, this message translates to:
  /// **'Loading and unloading'**
  String get postTitleHintLoadingUnloading;

  /// No description provided for @postTitleHintFarmField.
  ///
  /// In en, this message translates to:
  /// **'Farm worker'**
  String get postTitleHintFarmField;

  /// No description provided for @postTitleHintCleaning.
  ///
  /// In en, this message translates to:
  /// **'Cleaning helper'**
  String get postTitleHintCleaning;

  /// No description provided for @postTitleHintOther.
  ///
  /// In en, this message translates to:
  /// **'Say the job in a few words'**
  String get postTitleHintOther;

  /// No description provided for @postTitleUseHint.
  ///
  /// In en, this message translates to:
  /// **'Use \"{title}\"'**
  String postTitleUseHint(String title);

  /// No description provided for @postDescDefaultCateringWaiter.
  ///
  /// In en, this message translates to:
  /// **'Help serve guests at an event.'**
  String get postDescDefaultCateringWaiter;

  /// No description provided for @postDescDefaultKitchenHelper.
  ///
  /// In en, this message translates to:
  /// **'Help in the kitchen with cutting and cleaning.'**
  String get postDescDefaultKitchenHelper;

  /// No description provided for @postDescDefaultWorkshopAssistant.
  ///
  /// In en, this message translates to:
  /// **'Help in the workshop.'**
  String get postDescDefaultWorkshopAssistant;

  /// No description provided for @postDescDefaultAutomotiveHelper.
  ///
  /// In en, this message translates to:
  /// **'Help with vehicle repair work.'**
  String get postDescDefaultAutomotiveHelper;

  /// No description provided for @postDescDefaultShopAssistant.
  ///
  /// In en, this message translates to:
  /// **'Help customers and keep the shop tidy.'**
  String get postDescDefaultShopAssistant;

  /// No description provided for @postDescDefaultDelivery.
  ///
  /// In en, this message translates to:
  /// **'Deliver items in and near Kottayam.'**
  String get postDescDefaultDelivery;

  /// No description provided for @postDescDefaultEventStaff.
  ///
  /// In en, this message translates to:
  /// **'Help set up and run an event.'**
  String get postDescDefaultEventStaff;

  /// No description provided for @postDescDefaultLoadingUnloading.
  ///
  /// In en, this message translates to:
  /// **'Load and unload goods.'**
  String get postDescDefaultLoadingUnloading;

  /// No description provided for @postDescDefaultFarmField.
  ///
  /// In en, this message translates to:
  /// **'Help with work in the field.'**
  String get postDescDefaultFarmField;

  /// No description provided for @postDescDefaultCleaning.
  ///
  /// In en, this message translates to:
  /// **'Clean the place and keep it tidy.'**
  String get postDescDefaultCleaning;

  /// No description provided for @postTitleErrShort.
  ///
  /// In en, this message translates to:
  /// **'Enter a title with at least 3 letters.'**
  String get postTitleErrShort;

  /// No description provided for @postTitleErrLong.
  ///
  /// In en, this message translates to:
  /// **'That title is too long. Use up to 80 letters.'**
  String get postTitleErrLong;

  /// No description provided for @postDatePick.
  ///
  /// In en, this message translates to:
  /// **'Pick a date'**
  String get postDatePick;

  /// No description provided for @postDateHelper.
  ///
  /// In en, this message translates to:
  /// **'You can post up to 60 days ahead.'**
  String get postDateHelper;

  /// No description provided for @postTodayLate.
  ///
  /// In en, this message translates to:
  /// **'Too late to post for today.'**
  String get postTodayLate;

  /// No description provided for @postStarts.
  ///
  /// In en, this message translates to:
  /// **'Starts'**
  String get postStarts;

  /// No description provided for @postEnds.
  ///
  /// In en, this message translates to:
  /// **'Ends'**
  String get postEnds;

  /// No description provided for @postStartSheet.
  ///
  /// In en, this message translates to:
  /// **'Start time'**
  String get postStartSheet;

  /// No description provided for @postEndSheet.
  ///
  /// In en, this message translates to:
  /// **'End time'**
  String get postEndSheet;

  /// No description provided for @postSlotSelected.
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get postSlotSelected;

  /// No description provided for @postSlotTooSoon.
  ///
  /// In en, this message translates to:
  /// **'Too soon'**
  String get postSlotTooSoon;

  /// No description provided for @postSlotTomorrow.
  ///
  /// In en, this message translates to:
  /// **'{time} tomorrow'**
  String postSlotTomorrow(String time);

  /// No description provided for @postSlotSemantics.
  ///
  /// In en, this message translates to:
  /// **'{time}'**
  String postSlotSemantics(String time);

  /// No description provided for @postSlotSemanticsSelected.
  ///
  /// In en, this message translates to:
  /// **'{time}, selected'**
  String postSlotSemanticsSelected(String time);

  /// No description provided for @postSlotSemanticsTooSoon.
  ///
  /// In en, this message translates to:
  /// **'{time}, too soon, not available'**
  String postSlotSemanticsTooSoon(String time);

  /// No description provided for @postLeadHelper.
  ///
  /// In en, this message translates to:
  /// **'New employers can post at least {lead} ahead.'**
  String postLeadHelper(String lead);

  /// No description provided for @postLeadHelperTrusted.
  ///
  /// In en, this message translates to:
  /// **'You can post at least {lead} ahead.'**
  String postLeadHelperTrusted(String lead);

  /// No description provided for @postEndsNextDay.
  ///
  /// In en, this message translates to:
  /// **'Ends tomorrow at {time}'**
  String postEndsNextDay(String time);

  /// No description provided for @postEndErr.
  ///
  /// In en, this message translates to:
  /// **'Pick an end time after the start time.'**
  String get postEndErr;

  /// No description provided for @postStartErrSoon.
  ///
  /// In en, this message translates to:
  /// **'Start time is too soon. The earliest is {time}.'**
  String postStartErrSoon(String time);

  /// No description provided for @postUseEarliest.
  ///
  /// In en, this message translates to:
  /// **'Use {time}'**
  String postUseEarliest(String time);

  /// No description provided for @postStartErrFar.
  ///
  /// In en, this message translates to:
  /// **'That is too far ahead. Pick a date within 60 days.'**
  String get postStartErrFar;

  /// No description provided for @postPayHelper.
  ///
  /// In en, this message translates to:
  /// **'One fixed amount. No ranges.'**
  String get postPayHelper;

  /// No description provided for @postPayTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Pay is'**
  String get postPayTypeLabel;

  /// No description provided for @postPayDay.
  ///
  /// In en, this message translates to:
  /// **'per day'**
  String get postPayDay;

  /// No description provided for @postPayHour.
  ///
  /// In en, this message translates to:
  /// **'per hour'**
  String get postPayHour;

  /// No description provided for @postPayFixed.
  ///
  /// In en, this message translates to:
  /// **'for the whole job'**
  String get postPayFixed;

  /// No description provided for @postPayErrEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter the pay.'**
  String get postPayErrEmpty;

  /// No description provided for @postPayErrMax.
  ///
  /// In en, this message translates to:
  /// **'That is too high. Enter up to Rs {max}.'**
  String postPayErrMax(int max);

  /// No description provided for @postPayWarnDay.
  ///
  /// In en, this message translates to:
  /// **'This is less than Rs {floor} a day. Workers may skip it. You can still post.'**
  String postPayWarnDay(int floor);

  /// No description provided for @postPayWarnHour.
  ///
  /// In en, this message translates to:
  /// **'This is less than Rs {floor} an hour. Workers may skip it. You can still post.'**
  String postPayWarnHour(int floor);

  /// No description provided for @postPayWarnFixed.
  ///
  /// In en, this message translates to:
  /// **'This is less than Rs {floor} for each hour of the job. Workers may skip it. You can still post.'**
  String postPayWarnFixed(int floor);

  /// No description provided for @postPayWarnHigh.
  ///
  /// In en, this message translates to:
  /// **'Check the amount. It is higher than usual pay near Kottayam. You can still post.'**
  String get postPayWarnHigh;

  /// No description provided for @postBackupsLowerFirst.
  ///
  /// In en, this message translates to:
  /// **'Lower backups first to add more workers.'**
  String get postBackupsLowerFirst;

  /// No description provided for @postCountsAnnounce.
  ///
  /// In en, this message translates to:
  /// **'{needed, plural, =1{1 worker needed} other{{needed} workers needed}}. {backups, plural, =0{No backups} =1{1 backup} other{{backups} backups}}.'**
  String postCountsAnnounce(int needed, int backups);

  /// No description provided for @postWhere.
  ///
  /// In en, this message translates to:
  /// **'Where'**
  String get postWhere;

  /// No description provided for @postWhereSaved.
  ///
  /// In en, this message translates to:
  /// **'My saved place'**
  String get postWhereSaved;

  /// No description provided for @postWhereOther.
  ///
  /// In en, this message translates to:
  /// **'Another place'**
  String get postWhereOther;

  /// No description provided for @postWhereNear.
  ///
  /// In en, this message translates to:
  /// **'Near {area}'**
  String postWhereNear(String area);

  /// No description provided for @postWhereChange.
  ///
  /// In en, this message translates to:
  /// **'Change place'**
  String get postWhereChange;

  /// No description provided for @postWherePick.
  ///
  /// In en, this message translates to:
  /// **'Choose the place on the map'**
  String get postWherePick;

  /// No description provided for @postKindLabel.
  ///
  /// In en, this message translates to:
  /// **'What kind of place is it?'**
  String get postKindLabel;

  /// No description provided for @postKindBusiness.
  ///
  /// In en, this message translates to:
  /// **'A business or shop'**
  String get postKindBusiness;

  /// No description provided for @postKindHome.
  ///
  /// In en, this message translates to:
  /// **'A home or private place'**
  String get postKindHome;

  /// No description provided for @postKindErr.
  ///
  /// In en, this message translates to:
  /// **'Pick one.'**
  String get postKindErr;

  /// No description provided for @postPlaceErr.
  ///
  /// In en, this message translates to:
  /// **'Choose the place on the map.'**
  String get postPlaceErr;

  /// No description provided for @postExpoExact.
  ///
  /// In en, this message translates to:
  /// **'Workers see this place on the map before they apply.'**
  String get postExpoExact;

  /// No description provided for @postExpoFirst.
  ///
  /// In en, this message translates to:
  /// **'Your first job shows an area. After we check it, a business can show its exact place.'**
  String get postExpoFirst;

  /// No description provided for @postExpoApprox.
  ///
  /// In en, this message translates to:
  /// **'Workers see only an area until you confirm them. Your exact address stays private.'**
  String get postExpoApprox;

  /// No description provided for @postHintLabel.
  ///
  /// In en, this message translates to:
  /// **'Landmark or directions (optional)'**
  String get postHintLabel;

  /// No description provided for @postHintLabelRequired.
  ///
  /// In en, this message translates to:
  /// **'Landmark or directions'**
  String get postHintLabelRequired;

  /// No description provided for @postHintHelper.
  ///
  /// In en, this message translates to:
  /// **'Only workers you confirm see this. We delete the exact place 7 days after the job.'**
  String get postHintHelper;

  /// No description provided for @postHintErrLong.
  ///
  /// In en, this message translates to:
  /// **'Use up to 200 letters.'**
  String get postHintErrLong;

  /// No description provided for @postHintErrRequired.
  ///
  /// In en, this message translates to:
  /// **'Add a landmark or directions for a home or private place.'**
  String get postHintErrRequired;

  /// No description provided for @postSavedAddressNote.
  ///
  /// In en, this message translates to:
  /// **'We use the address saved in your hiring details.'**
  String get postSavedAddressNote;

  /// No description provided for @postDetails.
  ///
  /// In en, this message translates to:
  /// **'Details and requirements'**
  String get postDetails;

  /// No description provided for @postDetailsSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No requirements} =1{1 requirement} other{{count} requirements}}'**
  String postDetailsSummary(int count);

  /// No description provided for @postDescLabel.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get postDescLabel;

  /// No description provided for @postDescHelper.
  ///
  /// In en, this message translates to:
  /// **'Do not add phone numbers or links. Workers get your contact after you confirm them.'**
  String get postDescHelper;

  /// No description provided for @postDescErrLong.
  ///
  /// In en, this message translates to:
  /// **'That is too long. Use up to 2000 letters.'**
  String get postDescErrLong;

  /// No description provided for @postReqLabel.
  ///
  /// In en, this message translates to:
  /// **'Good to know'**
  String get postReqLabel;

  /// No description provided for @postReqExperience.
  ///
  /// In en, this message translates to:
  /// **'Experience needed'**
  String get postReqExperience;

  /// No description provided for @postReqTransport.
  ///
  /// In en, this message translates to:
  /// **'Own transport'**
  String get postReqTransport;

  /// No description provided for @postReqNeat.
  ///
  /// In en, this message translates to:
  /// **'Neat clothes'**
  String get postReqNeat;

  /// No description provided for @postReqLift.
  ///
  /// In en, this message translates to:
  /// **'Can lift heavy things'**
  String get postReqLift;

  /// No description provided for @postReqTools.
  ///
  /// In en, this message translates to:
  /// **'Own tools'**
  String get postReqTools;

  /// No description provided for @postReqFood.
  ///
  /// In en, this message translates to:
  /// **'Food provided'**
  String get postReqFood;

  /// No description provided for @postReqLate.
  ///
  /// In en, this message translates to:
  /// **'Can work late'**
  String get postReqLate;

  /// No description provided for @postFixCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Fix 1 thing to continue} other{Fix {count} things to continue}}'**
  String postFixCount(int count);

  /// No description provided for @postDraftBack.
  ///
  /// In en, this message translates to:
  /// **'Your draft is back.'**
  String get postDraftBack;

  /// No description provided for @postDraftStartOver.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get postDraftStartOver;

  /// No description provided for @postErrMarked.
  ///
  /// In en, this message translates to:
  /// **'Check this text.'**
  String get postErrMarked;

  /// No description provided for @previewTitle.
  ///
  /// In en, this message translates to:
  /// **'Check your job'**
  String get previewTitle;

  /// No description provided for @previewIntro.
  ///
  /// In en, this message translates to:
  /// **'This is how workers see it.'**
  String get previewIntro;

  /// No description provided for @previewAreaLine.
  ///
  /// In en, this message translates to:
  /// **'Area near {area}'**
  String previewAreaLine(String area);

  /// No description provided for @previewNearLine.
  ///
  /// In en, this message translates to:
  /// **'Near {area}'**
  String previewNearLine(String area);

  /// No description provided for @previewNeeded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 worker needed} other{{count} workers needed}}'**
  String previewNeeded(int count);

  /// No description provided for @previewBackups.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No backups} =1{1 backup} other{{count} backups}}'**
  String previewBackups(int count);

  /// No description provided for @previewLandmarkNote.
  ///
  /// In en, this message translates to:
  /// **'Only confirmed workers see this.'**
  String get previewLandmarkNote;

  /// No description provided for @previewNoteFirst.
  ///
  /// In en, this message translates to:
  /// **'Your first job is checked before workers see it. This usually takes less than a day.'**
  String get previewNoteFirst;

  /// No description provided for @previewNoteStillChecked.
  ///
  /// In en, this message translates to:
  /// **'Jobs from new employers are checked until your first job is cleared.'**
  String get previewNoteStillChecked;

  /// No description provided for @previewNoteComp.
  ///
  /// In en, this message translates to:
  /// **'Pay is settled directly with workers. If you cancel late, you may owe them compensation.'**
  String get previewNoteComp;

  /// No description provided for @previewNoteNumberNew.
  ///
  /// In en, this message translates to:
  /// **'You see a worker\'s number after they tap \"Yes, I\'m coming\".'**
  String get previewNoteNumberNew;

  /// No description provided for @previewNoteNumberTrusted.
  ///
  /// In en, this message translates to:
  /// **'You see a worker\'s number as soon as you confirm them.'**
  String get previewNoteNumberTrusted;

  /// No description provided for @previewStale.
  ///
  /// In en, this message translates to:
  /// **'The start time is now too soon.'**
  String get previewStale;

  /// No description provided for @previewChangeTime.
  ///
  /// In en, this message translates to:
  /// **'Change time'**
  String get previewChangeTime;

  /// No description provided for @previewPost.
  ///
  /// In en, this message translates to:
  /// **'Post job'**
  String get previewPost;

  /// No description provided for @previewPosting.
  ///
  /// In en, this message translates to:
  /// **'Posting'**
  String get previewPosting;

  /// No description provided for @previewEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get previewEdit;

  /// No description provided for @postedTitle.
  ///
  /// In en, this message translates to:
  /// **'Posted.'**
  String get postedTitle;

  /// No description provided for @postedBody.
  ///
  /// In en, this message translates to:
  /// **'We will tell you when people apply.'**
  String get postedBody;

  /// No description provided for @postedSeePosts.
  ///
  /// In en, this message translates to:
  /// **'See my posts'**
  String get postedSeePosts;

  /// No description provided for @postedAnother.
  ///
  /// In en, this message translates to:
  /// **'Post another job'**
  String get postedAnother;

  /// No description provided for @postedSpoken.
  ///
  /// In en, this message translates to:
  /// **'Job posted.'**
  String get postedSpoken;

  /// No description provided for @heldTitle.
  ///
  /// In en, this message translates to:
  /// **'We are checking your job'**
  String get heldTitle;

  /// No description provided for @heldBody.
  ///
  /// In en, this message translates to:
  /// **'We are checking this job before workers see it. Your job is saved.'**
  String get heldBody;

  /// No description provided for @heldUsually.
  ///
  /// In en, this message translates to:
  /// **'This usually takes less than a day. We will tell you when it is done.'**
  String get heldUsually;

  /// No description provided for @heldNoRepost.
  ///
  /// In en, this message translates to:
  /// **'You do not need to post it again.'**
  String get heldNoRepost;

  /// No description provided for @heldStartPasses.
  ///
  /// In en, this message translates to:
  /// **'If your start time passes first, you will need to post again.'**
  String get heldStartPasses;

  /// No description provided for @heldSeePosts.
  ///
  /// In en, this message translates to:
  /// **'See my posts'**
  String get heldSeePosts;

  /// No description provided for @heldBanner.
  ///
  /// In en, this message translates to:
  /// **'Under review. Workers cannot see this job yet.'**
  String get heldBanner;

  /// No description provided for @postErrLead.
  ///
  /// In en, this message translates to:
  /// **'Start time is too soon. You can post at least {lead} ahead. The earliest is {time}.'**
  String postErrLead(String lead, String time);

  /// No description provided for @postErrHorizon.
  ///
  /// In en, this message translates to:
  /// **'That is too far ahead. Pick a date within 60 days.'**
  String get postErrHorizon;

  /// No description provided for @postErrRate.
  ///
  /// In en, this message translates to:
  /// **'You have reached today\'s limit for new jobs. Try again tomorrow. Your job is saved here.'**
  String get postErrRate;

  /// No description provided for @postErrActive.
  ///
  /// In en, this message translates to:
  /// **'You have {count} open jobs. Cancel one to post another.'**
  String postErrActive(int count);

  /// No description provided for @postErrPolicy.
  ///
  /// In en, this message translates to:
  /// **'We cannot post this job as written. Change the title or details and try again.'**
  String get postErrPolicy;

  /// No description provided for @postErrNewSlots.
  ///
  /// In en, this message translates to:
  /// **'New employers can book {total} people in total. Lower the numbers.'**
  String postErrNewSlots(int total);

  /// No description provided for @postErrNewHours.
  ///
  /// In en, this message translates to:
  /// **'New employers can post jobs up to {hours} hours long. Shorten the time.'**
  String postErrNewHours(int hours);

  /// No description provided for @postErrCounts.
  ///
  /// In en, this message translates to:
  /// **'Check the number of workers and backups.'**
  String get postErrCounts;

  /// No description provided for @postErrArea.
  ///
  /// In en, this message translates to:
  /// **'This place is outside Kottayam. Find My Work works in Kottayam for now. Choose another place.'**
  String get postErrArea;

  /// No description provided for @postErrProfile.
  ///
  /// In en, this message translates to:
  /// **'Finish your hiring details first.'**
  String get postErrProfile;

  /// No description provided for @postErrProfileCta.
  ///
  /// In en, this message translates to:
  /// **'Set up hiring'**
  String get postErrProfileCta;

  /// No description provided for @postErrSlow.
  ///
  /// In en, this message translates to:
  /// **'We are not sure the job was sent. Tap Post job again. It will not post twice.'**
  String get postErrSlow;

  /// No description provided for @postErrField.
  ///
  /// In en, this message translates to:
  /// **'Check this and try again.'**
  String get postErrField;

  /// No description provided for @postErrSeeMyPosts.
  ///
  /// In en, this message translates to:
  /// **'See my posts'**
  String get postErrSeeMyPosts;

  /// No description provided for @owedTitle.
  ///
  /// In en, this message translates to:
  /// **'You cannot post right now'**
  String get owedTitle;

  /// No description provided for @owedBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You owe Rs {total} to 1 worker for a job you cancelled late. You can post again when they say they received it.} other{You owe Rs {total} in total to {count} workers for jobs you cancelled late. You can post again when each one says they received it.}}'**
  String owedBody(int count, int total);

  /// No description provided for @owedCta.
  ///
  /// In en, this message translates to:
  /// **'See who is owed'**
  String get owedCta;

  /// No description provided for @myPostsSegActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get myPostsSegActive;

  /// No description provided for @myPostsSegFilled.
  ///
  /// In en, this message translates to:
  /// **'Filled'**
  String get myPostsSegFilled;

  /// No description provided for @myPostsSegPast.
  ///
  /// In en, this message translates to:
  /// **'Past'**
  String get myPostsSegPast;

  /// No description provided for @myPostsSegSemantics.
  ///
  /// In en, this message translates to:
  /// **'Show posts'**
  String get myPostsSegSemantics;

  /// No description provided for @myPostsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Post your first job'**
  String get myPostsEmptyTitle;

  /// No description provided for @myPostsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'It is free. It takes about a minute.'**
  String get myPostsEmptyBody;

  /// No description provided for @myPostsEmptyCta.
  ///
  /// In en, this message translates to:
  /// **'Post a job'**
  String get myPostsEmptyCta;

  /// No description provided for @myPostsEmptySeg.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet.'**
  String get myPostsEmptySeg;

  /// No description provided for @myPostsLoadError.
  ///
  /// In en, this message translates to:
  /// **'We could not load your posts. Retry.'**
  String get myPostsLoadError;

  /// No description provided for @myPostsUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated {time} ago'**
  String myPostsUpdated(String time);

  /// No description provided for @myPostsJustNow.
  ///
  /// In en, this message translates to:
  /// **'Updated just now'**
  String get myPostsJustNow;

  /// No description provided for @postStatusLive.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get postStatusLive;

  /// No description provided for @postStatusHeld.
  ///
  /// In en, this message translates to:
  /// **'Under review'**
  String get postStatusHeld;

  /// No description provided for @postStatusRemoved.
  ///
  /// In en, this message translates to:
  /// **'Not published'**
  String get postStatusRemoved;

  /// No description provided for @postStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get postStatusCancelled;

  /// No description provided for @postStatusExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get postStatusExpired;

  /// No description provided for @postStatusFilled.
  ///
  /// In en, this message translates to:
  /// **'Filled'**
  String get postStatusFilled;

  /// No description provided for @postStatusEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get postStatusEnded;

  /// No description provided for @postCardSemantics.
  ///
  /// In en, this message translates to:
  /// **'{title}, {status}, {when}, {counts}'**
  String postCardSemantics(String title, String status, String when, String counts);

  /// No description provided for @jobDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Your post'**
  String get jobDetailTitle;

  /// No description provided for @jobDetailNoEdit.
  ///
  /// In en, this message translates to:
  /// **'Need to change something? Cancel this job and post it again.'**
  String get jobDetailNoEdit;

  /// No description provided for @jobDetailPosted.
  ///
  /// In en, this message translates to:
  /// **'Posted {date}'**
  String jobDetailPosted(String date);

  /// No description provided for @jobDetailBackupsOf.
  ///
  /// In en, this message translates to:
  /// **'Backups {done} of {total}'**
  String jobDetailBackupsOf(int done, int total);

  /// No description provided for @jobDetailAddressSaved.
  ///
  /// In en, this message translates to:
  /// **'Address saved. Workers see it only after you accept them.'**
  String get jobDetailAddressSaved;

  /// No description provided for @jobDetailRemoved.
  ///
  /// In en, this message translates to:
  /// **'Not published. This post did not meet our posting rules.'**
  String get jobDetailRemoved;

  /// No description provided for @jobDetailExpired.
  ///
  /// In en, this message translates to:
  /// **'This job has ended. Post it again if you still need workers.'**
  String get jobDetailExpired;

  /// No description provided for @jobDetailExpiredReview.
  ///
  /// In en, this message translates to:
  /// **'Expired before review. Post again.'**
  String get jobDetailExpiredReview;

  /// No description provided for @jobDetailNotFound.
  ///
  /// In en, this message translates to:
  /// **'We could not find this job.'**
  String get jobDetailNotFound;

  /// No description provided for @cancelButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel job'**
  String get cancelButton;

  /// No description provided for @cancelBody.
  ///
  /// In en, this message translates to:
  /// **'Workers will not see it any more. It costs you nothing because no one is confirmed.'**
  String get cancelBody;

  /// No description provided for @cancelReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Why are you cancelling?'**
  String get cancelReasonLabel;

  /// No description provided for @cancelReasonNone.
  ///
  /// In en, this message translates to:
  /// **'I do not need workers now'**
  String get cancelReasonNone;

  /// No description provided for @cancelReasonWeather.
  ///
  /// In en, this message translates to:
  /// **'Bad weather'**
  String get cancelReasonWeather;

  /// No description provided for @cancelReasonVenue.
  ///
  /// In en, this message translates to:
  /// **'The place is not available'**
  String get cancelReasonVenue;

  /// No description provided for @cancelReasonElsewhere.
  ///
  /// In en, this message translates to:
  /// **'I found someone else'**
  String get cancelReasonElsewhere;

  /// No description provided for @cancelReasonEmergency.
  ///
  /// In en, this message translates to:
  /// **'Medical or family emergency'**
  String get cancelReasonEmergency;

  /// No description provided for @cancelReasonOther.
  ///
  /// In en, this message translates to:
  /// **'Another reason'**
  String get cancelReasonOther;

  /// No description provided for @cancelNeedReason.
  ///
  /// In en, this message translates to:
  /// **'Choose a reason to continue.'**
  String get cancelNeedReason;

  /// No description provided for @cancelKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep the job'**
  String get cancelKeep;

  /// No description provided for @cancelDone.
  ///
  /// In en, this message translates to:
  /// **'Job cancelled.'**
  String get cancelDone;

  /// No description provided for @cancelErrState.
  ///
  /// In en, this message translates to:
  /// **'This job cannot be cancelled now.'**
  String get cancelErrState;

  /// No description provided for @cancelErrNotFound.
  ///
  /// In en, this message translates to:
  /// **'We could not find this job.'**
  String get cancelErrNotFound;

  /// No description provided for @feedAreaNear.
  ///
  /// In en, this message translates to:
  /// **'Near {area}'**
  String feedAreaNear(String area);

  /// No description provided for @feedAreaChange.
  ///
  /// In en, this message translates to:
  /// **'Change area'**
  String get feedAreaChange;

  /// No description provided for @feedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 job} other{{count} jobs}}'**
  String feedCount(int count);

  /// No description provided for @filterTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get filterTomorrow;

  /// No description provided for @filterNext7.
  ///
  /// In en, this message translates to:
  /// **'Next 7 days'**
  String get filterNext7;

  /// No description provided for @feedChipWorkType.
  ///
  /// In en, this message translates to:
  /// **'Work type'**
  String get feedChipWorkType;

  /// No description provided for @feedChipWorkTypeMany.
  ///
  /// In en, this message translates to:
  /// **'{name} +{count}'**
  String feedChipWorkTypeMany(String name, int count);

  /// No description provided for @feedChipDistance.
  ///
  /// In en, this message translates to:
  /// **'Within {km} km'**
  String feedChipDistance(int km);

  /// No description provided for @feedChipDistanceAny.
  ///
  /// In en, this message translates to:
  /// **'Anywhere in Kottayam'**
  String get feedChipDistanceAny;

  /// No description provided for @feedChipFilters.
  ///
  /// In en, this message translates to:
  /// **'Filters {count}'**
  String feedChipFilters(int count);

  /// No description provided for @feedChipFiltersNone.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get feedChipFiltersNone;

  /// No description provided for @feedChipOpensHint.
  ///
  /// In en, this message translates to:
  /// **'Opens filters'**
  String get feedChipOpensHint;

  /// No description provided for @feedChipNoneChosen.
  ///
  /// In en, this message translates to:
  /// **'{label}, none chosen'**
  String feedChipNoneChosen(String label);

  /// No description provided for @feedRescueHeader.
  ///
  /// In en, this message translates to:
  /// **'Same-day work for you'**
  String get feedRescueHeader;

  /// No description provided for @jobDistanceBandUnder.
  ///
  /// In en, this message translates to:
  /// **'under {high} km'**
  String jobDistanceBandUnder(int high);

  /// No description provided for @jobDistanceBandUnderSpoken.
  ///
  /// In en, this message translates to:
  /// **'under {high} kilometres'**
  String jobDistanceBandUnderSpoken(int high);

  /// No description provided for @jobDistanceBandOver.
  ///
  /// In en, this message translates to:
  /// **'over {low} km'**
  String jobDistanceBandOver(int low);

  /// No description provided for @jobDistanceBandOverSpoken.
  ///
  /// In en, this message translates to:
  /// **'over {low} kilometres'**
  String jobDistanceBandOverSpoken(int low);

  /// No description provided for @feedPlaceLine.
  ///
  /// In en, this message translates to:
  /// **'{distance}, {area}'**
  String feedPlaceLine(String distance, String area);

  /// No description provided for @jobBackupSpotsLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 backup spot left} other{{count} backup spots left}}'**
  String jobBackupSpotsLeft(int count);

  /// No description provided for @jobBackupPill.
  ///
  /// In en, this message translates to:
  /// **'Backup spots'**
  String get jobBackupPill;

  /// No description provided for @feedNewSpoken.
  ///
  /// In en, this message translates to:
  /// **'New, no ratings yet'**
  String get feedNewSpoken;

  /// No description provided for @feedEmployerFallback.
  ///
  /// In en, this message translates to:
  /// **'Employer'**
  String get feedEmployerFallback;

  /// No description provided for @feedCardHint.
  ///
  /// In en, this message translates to:
  /// **'Opens job details'**
  String get feedCardHint;

  /// No description provided for @feedLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading jobs'**
  String get feedLoading;

  /// No description provided for @feedLoadingMore.
  ///
  /// In en, this message translates to:
  /// **'Loading more jobs'**
  String get feedLoadingMore;

  /// No description provided for @feedMoreError.
  ///
  /// In en, this message translates to:
  /// **'Could not load more jobs.'**
  String get feedMoreError;

  /// No description provided for @feedLoadMoreButton.
  ///
  /// In en, this message translates to:
  /// **'Load more jobs'**
  String get feedLoadMoreButton;

  /// No description provided for @feedEnd.
  ///
  /// In en, this message translates to:
  /// **'You have seen all jobs.'**
  String get feedEnd;

  /// No description provided for @feedOfflineCached.
  ///
  /// In en, this message translates to:
  /// **'Saved list from {time}. You are offline.'**
  String feedOfflineCached(String time);

  /// No description provided for @feedRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'We could not refresh. Your list is still here.'**
  String get feedRefreshFailed;

  /// No description provided for @feedOfflineTitle.
  ///
  /// In en, this message translates to:
  /// **'No internet'**
  String get feedOfflineTitle;

  /// No description provided for @feedOfflineBody.
  ///
  /// In en, this message translates to:
  /// **'Connect to see jobs near you.'**
  String get feedOfflineBody;

  /// No description provided for @feedErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'We could not load jobs'**
  String get feedErrorTitle;

  /// No description provided for @feedErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Your area and filters are saved. Try again.'**
  String get feedErrorBody;

  /// No description provided for @commonBackOnline.
  ///
  /// In en, this message translates to:
  /// **'Back online'**
  String get commonBackOnline;

  /// No description provided for @feedResultsNone.
  ///
  /// In en, this message translates to:
  /// **'No jobs found.'**
  String get feedResultsNone;

  /// No description provided for @feedResultsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 job found.} other{{count} jobs found.}}'**
  String feedResultsCount(int count);

  /// No description provided for @feedResultsMore.
  ///
  /// In en, this message translates to:
  /// **'{count} jobs found. More load as you scroll.'**
  String feedResultsMore(int count);

  /// No description provided for @feedRefreshAction.
  ///
  /// In en, this message translates to:
  /// **'Refresh jobs'**
  String get feedRefreshAction;

  /// No description provided for @feedNoAreaTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose your area'**
  String get feedNoAreaTitle;

  /// No description provided for @feedNoAreaBody.
  ///
  /// In en, this message translates to:
  /// **'Pick the town nearest you to see jobs.'**
  String get feedNoAreaBody;

  /// No description provided for @feedNoAreaCta.
  ///
  /// In en, this message translates to:
  /// **'Choose area'**
  String get feedNoAreaCta;

  /// No description provided for @timeAgoJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get timeAgoJustNow;

  /// No description provided for @timeAgoMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute ago} other{{count} minutes ago}}'**
  String timeAgoMinutes(int count);

  /// No description provided for @timeAgoHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour ago} other{{count} hours ago}}'**
  String timeAgoHours(int count);

  /// No description provided for @thinNoneTitle.
  ///
  /// In en, this message translates to:
  /// **'No jobs open right now'**
  String get thinNoneTitle;

  /// No description provided for @thinNoneBody.
  ///
  /// In en, this message translates to:
  /// **'Employers add jobs through the week.'**
  String get thinNoneBody;

  /// No description provided for @thinNoneRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get thinNoneRefresh;

  /// No description provided for @thinCloseTitle.
  ///
  /// In en, this message translates to:
  /// **'No jobs close to you right now'**
  String get thinCloseTitle;

  /// No description provided for @feedFartherTitle.
  ///
  /// In en, this message translates to:
  /// **'Farther away'**
  String get feedFartherTitle;

  /// No description provided for @feedFartherNote.
  ///
  /// In en, this message translates to:
  /// **'Jobs within 50 km. Check the travel cost before you apply.'**
  String get feedFartherNote;

  /// No description provided for @thinRangeTitle.
  ///
  /// In en, this message translates to:
  /// **'No jobs within {km} km'**
  String thinRangeTitle(int km);

  /// No description provided for @thinRangeBody.
  ///
  /// In en, this message translates to:
  /// **'Jobs may be open farther away.'**
  String get thinRangeBody;

  /// No description provided for @thinRangeCta.
  ///
  /// In en, this message translates to:
  /// **'Show farther'**
  String get thinRangeCta;

  /// No description provided for @thinFilteredTitle.
  ///
  /// In en, this message translates to:
  /// **'No jobs match'**
  String get thinFilteredTitle;

  /// No description provided for @thinFilteredBody.
  ///
  /// In en, this message translates to:
  /// **'Try fewer filters.'**
  String get thinFilteredBody;

  /// No description provided for @thinFilteredClear.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get thinFilteredClear;

  /// No description provided for @thinFilteredWeek.
  ///
  /// In en, this message translates to:
  /// **'See the next 7 days'**
  String get thinFilteredWeek;

  /// No description provided for @filterTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter jobs'**
  String get filterTitle;

  /// No description provided for @filterClose.
  ///
  /// In en, this message translates to:
  /// **'Close filters'**
  String get filterClose;

  /// No description provided for @filterDayTitle.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get filterDayTitle;

  /// No description provided for @filterDayGroup.
  ///
  /// In en, this message translates to:
  /// **'Day, single choice'**
  String get filterDayGroup;

  /// No description provided for @filterDayAny.
  ///
  /// In en, this message translates to:
  /// **'Any day'**
  String get filterDayAny;

  /// No description provided for @filterDayPick.
  ///
  /// In en, this message translates to:
  /// **'Pick a date'**
  String get filterDayPick;

  /// No description provided for @filterDayNext7Helper.
  ///
  /// In en, this message translates to:
  /// **'Next 7 days means today and the next 6 days.'**
  String get filterDayNext7Helper;

  /// No description provided for @filterWorkTitle.
  ///
  /// In en, this message translates to:
  /// **'Type of work'**
  String get filterWorkTitle;

  /// No description provided for @filterWorkGroup.
  ///
  /// In en, this message translates to:
  /// **'Type of work, choose any'**
  String get filterWorkGroup;

  /// No description provided for @filterWorkHelper.
  ///
  /// In en, this message translates to:
  /// **'Pick as many as you like.'**
  String get filterWorkHelper;

  /// No description provided for @filterPayTitle.
  ///
  /// In en, this message translates to:
  /// **'Pay'**
  String get filterPayTitle;

  /// No description provided for @filterPayAny.
  ///
  /// In en, this message translates to:
  /// **'Any pay'**
  String get filterPayAny;

  /// No description provided for @filterPayDay.
  ///
  /// In en, this message translates to:
  /// **'Per day'**
  String get filterPayDay;

  /// No description provided for @filterPayHour.
  ///
  /// In en, this message translates to:
  /// **'Per hour'**
  String get filterPayHour;

  /// No description provided for @filterPayJob.
  ///
  /// In en, this message translates to:
  /// **'Whole job'**
  String get filterPayJob;

  /// No description provided for @filterPayMinTitle.
  ///
  /// In en, this message translates to:
  /// **'At least'**
  String get filterPayMinTitle;

  /// No description provided for @filterPayMinAny.
  ///
  /// In en, this message translates to:
  /// **'Any amount'**
  String get filterPayMinAny;

  /// No description provided for @filterPayMinChip.
  ///
  /// In en, this message translates to:
  /// **'Rs {amount}'**
  String filterPayMinChip(String amount);

  /// No description provided for @filterPayHelper.
  ///
  /// In en, this message translates to:
  /// **'Pick how the job pays first. The amount compares only with that kind of pay.'**
  String get filterPayHelper;

  /// No description provided for @filterDistTitle.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get filterDistTitle;

  /// No description provided for @filterDistChip.
  ///
  /// In en, this message translates to:
  /// **'{km} km'**
  String filterDistChip(int km);

  /// No description provided for @filterDistHelper.
  ///
  /// In en, this message translates to:
  /// **'Measured from the middle of {area}.'**
  String filterDistHelper(String area);

  /// No description provided for @filterApply.
  ///
  /// In en, this message translates to:
  /// **'Show jobs'**
  String get filterApply;

  /// No description provided for @filterClear.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get filterClear;

  /// No description provided for @filterCategoriesLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading types of work'**
  String get filterCategoriesLoading;

  /// No description provided for @areaChangeTitle.
  ///
  /// In en, this message translates to:
  /// **'Change your area'**
  String get areaChangeTitle;

  /// No description provided for @areaChangeBody.
  ///
  /// In en, this message translates to:
  /// **'Jobs are measured from the middle of your area. We never use your exact location.'**
  String get areaChangeBody;

  /// No description provided for @areaChangeNeed.
  ///
  /// In en, this message translates to:
  /// **'Choose a different area to save.'**
  String get areaChangeNeed;

  /// No description provided for @areaChangeDone.
  ///
  /// In en, this message translates to:
  /// **'Area changed to {area}.'**
  String areaChangeDone(String area);

  /// No description provided for @workerJobDuration.
  ///
  /// In en, this message translates to:
  /// **'{hours, plural, =1{1 hour} other{{hours} hours}}'**
  String workerJobDuration(int hours);

  /// No description provided for @workerJobEndsNext.
  ///
  /// In en, this message translates to:
  /// **'Ends tomorrow at {time}'**
  String workerJobEndsNext(String time);

  /// No description provided for @workerJobPlaceTitle.
  ///
  /// In en, this message translates to:
  /// **'Place'**
  String get workerJobPlaceTitle;

  /// No description provided for @workerJobPlaceExact.
  ///
  /// In en, this message translates to:
  /// **'Near {area}'**
  String workerJobPlaceExact(String area);

  /// No description provided for @workerJobPlaceExactDistance.
  ///
  /// In en, this message translates to:
  /// **'{distance} from your area'**
  String workerJobPlaceExactDistance(String distance);

  /// No description provided for @workerJobPlaceApprox.
  ///
  /// In en, this message translates to:
  /// **'Area near {area}'**
  String workerJobPlaceApprox(String area);

  /// No description provided for @workerJobPlaceApproxBody.
  ///
  /// In en, this message translates to:
  /// **'The place is somewhere in this area.'**
  String get workerJobPlaceApproxBody;

  /// No description provided for @workerJobPlaceApproxSpoken.
  ///
  /// In en, this message translates to:
  /// **'Map. Area near {area}. The place is somewhere in this area.'**
  String workerJobPlaceApproxSpoken(String area);

  /// No description provided for @workerJobPlaceExactSpoken.
  ///
  /// In en, this message translates to:
  /// **'Map. Near {area}.'**
  String workerJobPlaceExactSpoken(String area);

  /// No description provided for @workerJobDistanceFrom.
  ///
  /// In en, this message translates to:
  /// **'Distance is from the middle of {area}.'**
  String workerJobDistanceFrom(String area);

  /// No description provided for @workerJobLockApprox.
  ///
  /// In en, this message translates to:
  /// **'Exact address after you are confirmed'**
  String get workerJobLockApprox;

  /// No description provided for @workerJobLockApproxWhy.
  ///
  /// In en, this message translates to:
  /// **'This keeps the employer\'s home private.'**
  String get workerJobLockApproxWhy;

  /// No description provided for @workerJobLockExact.
  ///
  /// In en, this message translates to:
  /// **'Landmark and directions after you are confirmed'**
  String get workerJobLockExact;

  /// No description provided for @workerJobLockedSpoken.
  ///
  /// In en, this message translates to:
  /// **'Locked. {text}'**
  String workerJobLockedSpoken(String text);

  /// No description provided for @workerJobMapUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Map not available.'**
  String get workerJobMapUnavailable;

  /// No description provided for @workerJobWalk.
  ///
  /// In en, this message translates to:
  /// **'Under 1 km. You can walk it.'**
  String get workerJobWalk;

  /// No description provided for @workerJobPlacesTitle.
  ///
  /// In en, this message translates to:
  /// **'Places'**
  String get workerJobPlacesTitle;

  /// No description provided for @workerJobPlaces.
  ///
  /// In en, this message translates to:
  /// **'{needed, plural, =1{1 worker needed.} other{{needed} workers needed.}} {left, plural, =1{1 spot left.} other{{left} spots left.}}'**
  String workerJobPlaces(int needed, int left);

  /// No description provided for @workerJobBackups.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 backup spot left.} other{{count} backup spots left.}}'**
  String workerJobBackups(int count);

  /// No description provided for @workerJobStandby.
  ///
  /// In en, this message translates to:
  /// **'All places are taken. Backup spots are open. Backups are called if a place opens.'**
  String get workerJobStandby;

  /// No description provided for @workerJobGoodToKnow.
  ///
  /// In en, this message translates to:
  /// **'Good to know'**
  String get workerJobGoodToKnow;

  /// No description provided for @workerJobGoodToKnowSpoken.
  ///
  /// In en, this message translates to:
  /// **'Good to know, {count, plural, =1{1 item} other{{count} items}}'**
  String workerJobGoodToKnowSpoken(int count);

  /// No description provided for @workerJobAbout.
  ///
  /// In en, this message translates to:
  /// **'About the job'**
  String get workerJobAbout;

  /// No description provided for @workerJobEmployer.
  ///
  /// In en, this message translates to:
  /// **'Employer'**
  String get workerJobEmployer;

  /// No description provided for @workerJobNoRatings.
  ///
  /// In en, this message translates to:
  /// **'No ratings yet'**
  String get workerJobNoRatings;

  /// No description provided for @workerJobPhoneLocked.
  ///
  /// In en, this message translates to:
  /// **'Phone numbers are shared after you are confirmed.'**
  String get workerJobPhoneLocked;

  /// No description provided for @workerJobPayNote.
  ///
  /// In en, this message translates to:
  /// **'Pay is settled directly with the employer, outside the app.'**
  String get workerJobPayNote;

  /// No description provided for @workerJobApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get workerJobApply;

  /// No description provided for @workerJobUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'This job is no longer available'**
  String get workerJobUnavailableTitle;

  /// No description provided for @workerJobUnavailableBody.
  ///
  /// In en, this message translates to:
  /// **'It may be filled, cancelled or already started.'**
  String get workerJobUnavailableBody;

  /// No description provided for @workerJobBack.
  ///
  /// In en, this message translates to:
  /// **'Back to jobs'**
  String get workerJobBack;

  /// No description provided for @workerJobOffline.
  ///
  /// In en, this message translates to:
  /// **'Connect to see the full details.'**
  String get workerJobOffline;

  /// No description provided for @workerJobLoadError.
  ///
  /// In en, this message translates to:
  /// **'We could not load this job. Try again.'**
  String get workerJobLoadError;

  /// No description provided for @jobDistanceVeryNear.
  ///
  /// In en, this message translates to:
  /// **'under 0.1 km'**
  String get jobDistanceVeryNear;

  /// No description provided for @jobDistanceVeryNearSpoken.
  ///
  /// In en, this message translates to:
  /// **'under 0.1 kilometres'**
  String get jobDistanceVeryNearSpoken;

  /// No description provided for @workerJobApplyBackup.
  ///
  /// In en, this message translates to:
  /// **'Apply as backup'**
  String get workerJobApplyBackup;

  /// No description provided for @workerJobBackupLine.
  ///
  /// In en, this message translates to:
  /// **'All places are taken. If a place opens, backups are called in order.'**
  String get workerJobBackupLine;

  /// No description provided for @workerJobAppliedLine.
  ///
  /// In en, this message translates to:
  /// **'You applied. Waiting for the employer.'**
  String get workerJobAppliedLine;

  /// No description provided for @workerJobWithdraw.
  ///
  /// In en, this message translates to:
  /// **'Withdraw application'**
  String get workerJobWithdraw;

  /// No description provided for @workerJobConfirmedLine.
  ///
  /// In en, this message translates to:
  /// **'You are confirmed for this job.'**
  String get workerJobConfirmedLine;

  /// No description provided for @workerJobStandbyLine.
  ///
  /// In en, this message translates to:
  /// **'You are on standby, number {n}.'**
  String workerJobStandbyLine(int n);

  /// No description provided for @workerJobOpenBooking.
  ///
  /// In en, this message translates to:
  /// **'Open my booking'**
  String get workerJobOpenBooking;

  /// No description provided for @workerJobNotSelected.
  ///
  /// In en, this message translates to:
  /// **'Not selected for this job.'**
  String get workerJobNotSelected;

  /// No description provided for @workerJobClosedLine.
  ///
  /// In en, this message translates to:
  /// **'Applications for this job are closed.'**
  String get workerJobClosedLine;

  /// No description provided for @workerJobStartedLine.
  ///
  /// In en, this message translates to:
  /// **'This job has started.'**
  String get workerJobStartedLine;

  /// No description provided for @workerJobEndedLine.
  ///
  /// In en, this message translates to:
  /// **'This job has ended.'**
  String get workerJobEndedLine;

  /// No description provided for @workerJobCancelledLine.
  ///
  /// In en, this message translates to:
  /// **'This job was cancelled.'**
  String get workerJobCancelledLine;

  /// No description provided for @applyTitle.
  ///
  /// In en, this message translates to:
  /// **'Apply for {title}'**
  String applyTitle(String title);

  /// No description provided for @applyBackupNote.
  ///
  /// In en, this message translates to:
  /// **'All places are taken now. You apply as a backup.'**
  String get applyBackupNote;

  /// No description provided for @applyNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Tell the employer (optional)'**
  String get applyNoteTitle;

  /// No description provided for @applyNoteReach.
  ///
  /// In en, this message translates to:
  /// **'I can reach on time'**
  String get applyNoteReach;

  /// No description provided for @applyNoteExperience.
  ///
  /// In en, this message translates to:
  /// **'I have experience'**
  String get applyNoteExperience;

  /// No description provided for @applyNoteBike.
  ///
  /// In en, this message translates to:
  /// **'I have a bike'**
  String get applyNoteBike;

  /// No description provided for @applyNumberNote.
  ///
  /// In en, this message translates to:
  /// **'Your phone number is shared only if the employer confirms you.'**
  String get applyNumberNote;

  /// No description provided for @applyPayNote.
  ///
  /// In en, this message translates to:
  /// **'Pay is settled directly with the employer, outside the app.'**
  String get applyPayNote;

  /// No description provided for @applyClash.
  ///
  /// In en, this message translates to:
  /// **'You already have a job at this time. If both employers confirm you, only one can stay.'**
  String get applyClash;

  /// No description provided for @applySend.
  ///
  /// In en, this message translates to:
  /// **'Send application'**
  String get applySend;

  /// No description provided for @applyNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get applyNotNow;

  /// No description provided for @applySentTitle.
  ///
  /// In en, this message translates to:
  /// **'Application sent'**
  String get applySentTitle;

  /// No description provided for @applySentBody.
  ///
  /// In en, this message translates to:
  /// **'We will show the answer in My Jobs. Pull down there to check.'**
  String get applySentBody;

  /// No description provided for @applySeeJobs.
  ///
  /// In en, this message translates to:
  /// **'See my jobs'**
  String get applySeeJobs;

  /// No description provided for @applyBackToJobs.
  ///
  /// In en, this message translates to:
  /// **'Back to jobs'**
  String get applyBackToJobs;

  /// No description provided for @applyAlready.
  ///
  /// In en, this message translates to:
  /// **'You already applied to this job.'**
  String get applyAlready;

  /// No description provided for @applyErrOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet. Your application was not sent. Connect and try again.'**
  String get applyErrOffline;

  /// No description provided for @applyErrFull.
  ///
  /// In en, this message translates to:
  /// **'This job just filled up.'**
  String get applyErrFull;

  /// No description provided for @applyErrClosed.
  ///
  /// In en, this message translates to:
  /// **'Applications for this job are closed.'**
  String get applyErrClosed;

  /// No description provided for @applyErrServer.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on our side. Your application was not sent. Try again.'**
  String get applyErrServer;

  /// No description provided for @applyErrAgain.
  ///
  /// In en, this message translates to:
  /// **'You cannot apply to this job again.'**
  String get applyErrAgain;

  /// No description provided for @applyErrTooMany.
  ///
  /// In en, this message translates to:
  /// **'You have too many open applications. Withdraw one, then try again.'**
  String get applyErrTooMany;

  /// No description provided for @withdrawTitle.
  ///
  /// In en, this message translates to:
  /// **'Withdraw your application?'**
  String get withdrawTitle;

  /// No description provided for @withdrawBody.
  ///
  /// In en, this message translates to:
  /// **'You can apply again if there is still room.'**
  String get withdrawBody;

  /// No description provided for @withdrawConfirm.
  ///
  /// In en, this message translates to:
  /// **'Withdraw'**
  String get withdrawConfirm;

  /// No description provided for @withdrawKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep application'**
  String get withdrawKeep;

  /// No description provided for @withdrawDone.
  ///
  /// In en, this message translates to:
  /// **'Application withdrawn.'**
  String get withdrawDone;

  /// No description provided for @applicationChanged.
  ///
  /// In en, this message translates to:
  /// **'This application has already changed.'**
  String get applicationChanged;

  /// No description provided for @myJobsChipConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed {count}'**
  String myJobsChipConfirmed(int count);

  /// No description provided for @myJobsChipPending.
  ///
  /// In en, this message translates to:
  /// **'Pending {count}'**
  String myJobsChipPending(int count);

  /// No description provided for @myJobsChipStandby.
  ///
  /// In en, this message translates to:
  /// **'Standby {count}'**
  String myJobsChipStandby(int count);

  /// No description provided for @myJobsChipClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get myJobsChipClosed;

  /// No description provided for @myJobsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No jobs yet'**
  String get myJobsEmptyTitle;

  /// No description provided for @myJobsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Jobs you apply for show here.'**
  String get myJobsEmptyBody;

  /// No description provided for @myJobsEmptyCta.
  ///
  /// In en, this message translates to:
  /// **'Find jobs'**
  String get myJobsEmptyCta;

  /// No description provided for @myJobsEmptyChip.
  ///
  /// In en, this message translates to:
  /// **'Nothing in {chip} right now.'**
  String myJobsEmptyChip(String chip);

  /// No description provided for @myJobsLoadError.
  ///
  /// In en, this message translates to:
  /// **'We could not load your jobs'**
  String get myJobsLoadError;

  /// No description provided for @myJobsLoadErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Try again.'**
  String get myJobsLoadErrorBody;

  /// No description provided for @myJobsOfflineTitle.
  ///
  /// In en, this message translates to:
  /// **'No internet'**
  String get myJobsOfflineTitle;

  /// No description provided for @myJobsOfflineBody.
  ///
  /// In en, this message translates to:
  /// **'Connect to see your jobs.'**
  String get myJobsOfflineBody;

  /// No description provided for @myJobsSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved list from {time}. You are offline.'**
  String myJobsSaved(String time);

  /// No description provided for @myJobsRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'We could not refresh. Your list is still here.'**
  String get myJobsRefreshFailed;

  /// No description provided for @myJobsUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get myJobsUpdated;

  /// No description provided for @myJobsUpdatedSpoken.
  ///
  /// In en, this message translates to:
  /// **'My jobs updated.'**
  String get myJobsUpdatedSpoken;

  /// No description provided for @myJobsNowConfirmed.
  ///
  /// In en, this message translates to:
  /// **'{title} is now confirmed.'**
  String myJobsNowConfirmed(String title);

  /// No description provided for @myJobsChipSpoken.
  ///
  /// In en, this message translates to:
  /// **'{label}, {count}'**
  String myJobsChipSpoken(String label, int count);

  /// No description provided for @myJobsMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get myJobsMore;

  /// No description provided for @stubPending.
  ///
  /// In en, this message translates to:
  /// **'Applied {time}.'**
  String stubPending(String time);

  /// No description provided for @stubPendingFull.
  ///
  /// In en, this message translates to:
  /// **'All places are taken now. You may be added as a backup.'**
  String get stubPendingFull;

  /// No description provided for @stubConfirmedAsk.
  ///
  /// In en, this message translates to:
  /// **'Tap to tell the employer you are coming.'**
  String get stubConfirmedAsk;

  /// No description provided for @stubConfirmedDone.
  ///
  /// In en, this message translates to:
  /// **'You told the employer you are coming.'**
  String get stubConfirmedDone;

  /// No description provided for @stubPromoted.
  ///
  /// In en, this message translates to:
  /// **'A place opened and you moved up.'**
  String get stubPromoted;

  /// No description provided for @stubStandbyFirst.
  ///
  /// In en, this message translates to:
  /// **'You are first in line.'**
  String get stubStandbyFirst;

  /// No description provided for @stubStandbyN.
  ///
  /// In en, this message translates to:
  /// **'You are number {n} in line. If a place opens, you move up.'**
  String stubStandbyN(int n);

  /// No description provided for @stubNotSelected.
  ///
  /// In en, this message translates to:
  /// **'Not selected.'**
  String get stubNotSelected;

  /// No description provided for @stubWithdrew.
  ///
  /// In en, this message translates to:
  /// **'You withdrew.'**
  String get stubWithdrew;

  /// No description provided for @stubLeftStandby.
  ///
  /// In en, this message translates to:
  /// **'You left standby.'**
  String get stubLeftStandby;

  /// No description provided for @stubICancelled.
  ///
  /// In en, this message translates to:
  /// **'You cancelled this booking.'**
  String get stubICancelled;

  /// No description provided for @stubRemoved.
  ///
  /// In en, this message translates to:
  /// **'The employer removed you from this job. This does not affect your reliability.'**
  String get stubRemoved;

  /// No description provided for @stubJobCancelled.
  ///
  /// In en, this message translates to:
  /// **'This job was cancelled.'**
  String get stubJobCancelled;

  /// No description provided for @stubJobEnded.
  ///
  /// In en, this message translates to:
  /// **'Job ended.'**
  String get stubJobEnded;

  /// No description provided for @leaveStandby.
  ///
  /// In en, this message translates to:
  /// **'Leave standby'**
  String get leaveStandby;

  /// No description provided for @bookingTitle.
  ///
  /// In en, this message translates to:
  /// **'My booking'**
  String get bookingTitle;

  /// No description provided for @bookingConfirmedTitle.
  ///
  /// In en, this message translates to:
  /// **'You are confirmed!'**
  String get bookingConfirmedTitle;

  /// No description provided for @bookingPendingLine.
  ///
  /// In en, this message translates to:
  /// **'Applied {time}. Waiting for the employer.'**
  String bookingPendingLine(String time);

  /// No description provided for @bookingStandbyContact.
  ///
  /// In en, this message translates to:
  /// **'Contact opens if a place opens for you.'**
  String get bookingStandbyContact;

  /// No description provided for @bookingComingButton.
  ///
  /// In en, this message translates to:
  /// **'Yes, I\'m coming'**
  String get bookingComingButton;

  /// No description provided for @bookingComingHelp.
  ///
  /// In en, this message translates to:
  /// **'Tap to tell the employer you are coming. Some employers see your number only after you tap.'**
  String get bookingComingHelp;

  /// No description provided for @bookingComingHint.
  ///
  /// In en, this message translates to:
  /// **'Tells the employer you will be there.'**
  String get bookingComingHint;

  /// No description provided for @bookingComingDoneAt.
  ///
  /// In en, this message translates to:
  /// **'You told the employer you are coming. {when}'**
  String bookingComingDoneAt(String when);

  /// No description provided for @bookingComingOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet. Not sent. Connect and try again.'**
  String get bookingComingOffline;

  /// No description provided for @bookingEmployer.
  ///
  /// In en, this message translates to:
  /// **'Employer'**
  String get bookingEmployer;

  /// No description provided for @bookingAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get bookingAddress;

  /// No description provided for @bookingDirections.
  ///
  /// In en, this message translates to:
  /// **'Directions'**
  String get bookingDirections;

  /// No description provided for @bookingAddressHidden.
  ///
  /// In en, this message translates to:
  /// **'Address hidden.'**
  String get bookingAddressHidden;

  /// No description provided for @bookingAddressLocked.
  ///
  /// In en, this message translates to:
  /// **'Locked. Address after you are confirmed.'**
  String get bookingAddressLocked;

  /// No description provided for @bookingContact.
  ///
  /// In en, this message translates to:
  /// **'Contact'**
  String get bookingContact;

  /// No description provided for @contactCall.
  ///
  /// In en, this message translates to:
  /// **'Call {first}'**
  String contactCall(String first);

  /// No description provided for @contactWhatsApp.
  ///
  /// In en, this message translates to:
  /// **'WhatsApp {first}'**
  String contactWhatsApp(String first);

  /// No description provided for @contactUntil.
  ///
  /// In en, this message translates to:
  /// **'You can call until {when}.'**
  String contactUntil(String when);

  /// No description provided for @contactUseNote.
  ///
  /// In en, this message translates to:
  /// **'Use this number only for this job.'**
  String get contactUseNote;

  /// No description provided for @contactClosed.
  ///
  /// In en, this message translates to:
  /// **'Contact closed. Phone numbers are shared only until 48 hours after the job.'**
  String get contactClosed;

  /// No description provided for @contactDenied.
  ///
  /// In en, this message translates to:
  /// **'Contact is not available now.'**
  String get contactDenied;

  /// No description provided for @contactHeld.
  ///
  /// In en, this message translates to:
  /// **'Contact is not available right now.'**
  String get contactHeld;

  /// No description provided for @contactOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet. Connect and try again.'**
  String get contactOffline;

  /// No description provided for @contactLoadError.
  ///
  /// In en, this message translates to:
  /// **'We could not load the contact details. Try again.'**
  String get contactLoadError;

  /// No description provided for @contactFallbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get contactFallbackTitle;

  /// No description provided for @contactFallbackBody.
  ///
  /// In en, this message translates to:
  /// **'We could not open the phone app. The number is {number}.'**
  String contactFallbackBody(String number);

  /// No description provided for @contactFallbackSpoken.
  ///
  /// In en, this message translates to:
  /// **'We could not open the phone app. Copy the number to use it.'**
  String get contactFallbackSpoken;

  /// No description provided for @contactFallbackCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy number'**
  String get contactFallbackCopy;

  /// No description provided for @contactFallbackCopied.
  ///
  /// In en, this message translates to:
  /// **'Number copied.'**
  String get contactFallbackCopied;

  /// No description provided for @contactFallbackClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get contactFallbackClose;

  /// No description provided for @bookingOffline.
  ///
  /// In en, this message translates to:
  /// **'Connect to see the address and contact details.'**
  String get bookingOffline;

  /// No description provided for @bookingLoadError.
  ///
  /// In en, this message translates to:
  /// **'We could not load this booking. Try again.'**
  String get bookingLoadError;

  /// No description provided for @bookingPayNote.
  ///
  /// In en, this message translates to:
  /// **'Pay is settled directly with the employer, outside the app.'**
  String get bookingPayNote;

  /// No description provided for @cancelBookingButton.
  ///
  /// In en, this message translates to:
  /// **'Cancel my booking'**
  String get cancelBookingButton;

  /// No description provided for @cancelBkTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel your booking?'**
  String get cancelBkTitle;

  /// No description provided for @cancelBkEarly.
  ///
  /// In en, this message translates to:
  /// **'More than 24 hours away. This is an early cancel. Your reliability drops a little.'**
  String get cancelBkEarly;

  /// No description provided for @cancelBkLate.
  ///
  /// In en, this message translates to:
  /// **'Less than 24 hours away. This is a late cancel. Your reliability drops more. The employer may not find someone in time.'**
  String get cancelBkLate;

  /// No description provided for @cancelBkFree.
  ///
  /// In en, this message translates to:
  /// **'You were confirmed a short while ago. You can cancel now without affecting your reliability.'**
  String get cancelBkFree;

  /// No description provided for @cancelBkPlain.
  ///
  /// In en, this message translates to:
  /// **'If you cancel less than 24 hours before the start, it counts as a late cancel.'**
  String get cancelBkPlain;

  /// No description provided for @cancelBkDeadline.
  ///
  /// In en, this message translates to:
  /// **'Cancel before {when} to count as early.'**
  String cancelBkDeadline(String when);

  /// No description provided for @cancelBkExcusedGeneral.
  ///
  /// In en, this message translates to:
  /// **'Your first cancel in any 30 days does not count against you.'**
  String get cancelBkExcusedGeneral;

  /// No description provided for @cancelBkExcusedThis.
  ///
  /// In en, this message translates to:
  /// **'This is your first cancel in 30 days. It will not count against you.'**
  String get cancelBkExcusedThis;

  /// No description provided for @cancelBkReason.
  ///
  /// In en, this message translates to:
  /// **'Why are you cancelling?'**
  String get cancelBkReason;

  /// No description provided for @cancelBkReasonEmergency.
  ///
  /// In en, this message translates to:
  /// **'Medical or family emergency'**
  String get cancelBkReasonEmergency;

  /// No description provided for @cancelBkReasonUnsafe.
  ///
  /// In en, this message translates to:
  /// **'I feel unsafe'**
  String get cancelBkReasonUnsafe;

  /// No description provided for @cancelBkReasonTransport.
  ///
  /// In en, this message translates to:
  /// **'Transport problem'**
  String get cancelBkReasonTransport;

  /// No description provided for @cancelBkReasonJob.
  ///
  /// In en, this message translates to:
  /// **'Got another job'**
  String get cancelBkReasonJob;

  /// No description provided for @cancelBkReasonOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get cancelBkReasonOther;

  /// No description provided for @cancelBkReview.
  ///
  /// In en, this message translates to:
  /// **'We will review this.'**
  String get cancelBkReview;

  /// No description provided for @cancelBkNeedReason.
  ///
  /// In en, this message translates to:
  /// **'Choose a reason to continue.'**
  String get cancelBkNeedReason;

  /// No description provided for @cancelBkKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep my booking'**
  String get cancelBkKeep;

  /// No description provided for @cancelBkConfirm.
  ///
  /// In en, this message translates to:
  /// **'Cancel booking'**
  String get cancelBkConfirm;

  /// No description provided for @cancelBkDoneExcused.
  ///
  /// In en, this message translates to:
  /// **'Booking cancelled. The employer has been told. This cancel did not affect your reliability.'**
  String get cancelBkDoneExcused;

  /// No description provided for @cancelBkDoneEarly.
  ///
  /// In en, this message translates to:
  /// **'Booking cancelled. The employer has been told. Your reliability drops a little.'**
  String get cancelBkDoneEarly;

  /// No description provided for @cancelBkDoneLate.
  ///
  /// In en, this message translates to:
  /// **'Booking cancelled. The employer has been told. Your reliability will drop. Attend jobs to build it back.'**
  String get cancelBkDoneLate;

  /// No description provided for @cancelBkDoneReview.
  ///
  /// In en, this message translates to:
  /// **'Booking cancelled. The employer has been told. We will review this.'**
  String get cancelBkDoneReview;

  /// No description provided for @cancelBkOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet. Your booking is not cancelled. Connect and try again.'**
  String get cancelBkOffline;

  /// No description provided for @cancelBkClosed.
  ///
  /// In en, this message translates to:
  /// **'This booking is already closed.'**
  String get cancelBkClosed;

  /// No description provided for @leaveStandbyTitle.
  ///
  /// In en, this message translates to:
  /// **'Leave standby?'**
  String get leaveStandbyTitle;

  /// No description provided for @leaveStandbyBody.
  ///
  /// In en, this message translates to:
  /// **'You will leave the waiting list. This does not affect your reliability.'**
  String get leaveStandbyBody;

  /// No description provided for @leaveStandbyConfirm.
  ///
  /// In en, this message translates to:
  /// **'Leave standby'**
  String get leaveStandbyConfirm;

  /// No description provided for @leaveStandbyStay.
  ///
  /// In en, this message translates to:
  /// **'Stay on standby'**
  String get leaveStandbyStay;

  /// No description provided for @postsWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count} waiting'**
  String postsWaiting(int count);

  /// No description provided for @postsSeeApplicants.
  ///
  /// In en, this message translates to:
  /// **'See applicants'**
  String get postsSeeApplicants;

  /// No description provided for @postsSeeApplicantsWaiting.
  ///
  /// In en, this message translates to:
  /// **'See applicants, {count} waiting'**
  String postsSeeApplicantsWaiting(int count);

  /// No description provided for @postsCancelApplied.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person has applied. They will see that the job was cancelled.} other{{count} people have applied. They will see that the job was cancelled.}}'**
  String postsCancelApplied(int count);

  /// No description provided for @applicantsCounts.
  ///
  /// In en, this message translates to:
  /// **'Confirmed {confirmed} of {needed}. Backups {backups} of {limit}.'**
  String applicantsCounts(int confirmed, int needed, int backups, int limit);

  /// No description provided for @applicantsFullBackupsOpen.
  ///
  /// In en, this message translates to:
  /// **'All places are taken. Backups are open.'**
  String get applicantsFullBackupsOpen;

  /// No description provided for @applicantsChipPending.
  ///
  /// In en, this message translates to:
  /// **'Pending {count}'**
  String applicantsChipPending(int count);

  /// No description provided for @applicantsChipConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed {count}'**
  String applicantsChipConfirmed(int count);

  /// No description provided for @applicantsChipBackups.
  ///
  /// In en, this message translates to:
  /// **'Backups {count}'**
  String applicantsChipBackups(int count);

  /// No description provided for @applicantsChipClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get applicantsChipClosed;

  /// No description provided for @applicantsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No applicants yet'**
  String get applicantsEmptyTitle;

  /// No description provided for @applicantsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Workers who apply show here.'**
  String get applicantsEmptyBody;

  /// No description provided for @applicantsEmptyChip.
  ///
  /// In en, this message translates to:
  /// **'Nothing in {chip} right now.'**
  String applicantsEmptyChip(String chip);

  /// No description provided for @applicantsLoadError.
  ///
  /// In en, this message translates to:
  /// **'We could not load your applicants'**
  String get applicantsLoadError;

  /// No description provided for @applicantsOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet. Connect to see your applicants.'**
  String get applicantsOffline;

  /// No description provided for @applicantsUpdatedSpoken.
  ///
  /// In en, this message translates to:
  /// **'Applicants updated.'**
  String get applicantsUpdatedSpoken;

  /// No description provided for @applicantsTitle.
  ///
  /// In en, this message translates to:
  /// **'Applicants'**
  String get applicantsTitle;

  /// No description provided for @applicantJobsDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 job done} other{{count} jobs done}}'**
  String applicantJobsDone(int count);

  /// No description provided for @applicantApplied.
  ///
  /// In en, this message translates to:
  /// **'Applied {time}.'**
  String applicantApplied(String time);

  /// No description provided for @applicantLockNew.
  ///
  /// In en, this message translates to:
  /// **'Number opens after you accept and they say they are coming.'**
  String get applicantLockNew;

  /// No description provided for @applicantLockTrusted.
  ///
  /// In en, this message translates to:
  /// **'Number opens when you accept.'**
  String get applicantLockTrusted;

  /// No description provided for @applicantAcceptBackup.
  ///
  /// In en, this message translates to:
  /// **'Accept as backup'**
  String get applicantAcceptBackup;

  /// No description provided for @applicantAcceptBackupNote.
  ///
  /// In en, this message translates to:
  /// **'All places are taken. This worker becomes a backup.'**
  String get applicantAcceptBackupNote;

  /// No description provided for @applicantFull.
  ///
  /// In en, this message translates to:
  /// **'Spots and backups are full.'**
  String get applicantFull;

  /// No description provided for @applicantAccepting.
  ///
  /// In en, this message translates to:
  /// **'Accepting {name}'**
  String applicantAccepting(String name);

  /// No description provided for @applicantRejecting.
  ///
  /// In en, this message translates to:
  /// **'Rejecting {name}'**
  String applicantRejecting(String name);

  /// No description provided for @applicantSending.
  ///
  /// In en, this message translates to:
  /// **'Sending in 5 seconds.'**
  String get applicantSending;

  /// No description provided for @applicantUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get applicantUndo;

  /// No description provided for @applicantAcceptedNew.
  ///
  /// In en, this message translates to:
  /// **'{name} is confirmed. You see their number after they say they are coming.'**
  String applicantAcceptedNew(String name);

  /// No description provided for @applicantAcceptedTrusted.
  ///
  /// In en, this message translates to:
  /// **'{name} is confirmed. You can call them now.'**
  String applicantAcceptedTrusted(String name);

  /// No description provided for @applicantAcceptedBackup.
  ///
  /// In en, this message translates to:
  /// **'{name} is a backup. If a confirmed worker cancels, they take the place.'**
  String applicantAcceptedBackup(String name);

  /// No description provided for @applicantRejected.
  ///
  /// In en, this message translates to:
  /// **'{name} was not selected.'**
  String applicantRejected(String name);

  /// No description provided for @applicantErrFull.
  ///
  /// In en, this message translates to:
  /// **'Places changed while you were deciding. We updated the list.'**
  String get applicantErrFull;

  /// No description provided for @applicantErrUnavailable.
  ///
  /// In en, this message translates to:
  /// **'{name} cannot take this job right now. Choose someone else.'**
  String applicantErrUnavailable(String name);

  /// No description provided for @applicantErrJob.
  ///
  /// In en, this message translates to:
  /// **'You cannot accept for this job now.'**
  String get applicantErrJob;

  /// No description provided for @applicantErrGone.
  ///
  /// In en, this message translates to:
  /// **'This application is no longer there.'**
  String get applicantErrGone;

  /// No description provided for @applicantErrOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet. Your choice was not sent. Connect and try again.'**
  String get applicantErrOffline;

  /// No description provided for @applicantWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {first} to confirm.'**
  String applicantWaiting(String first);

  /// No description provided for @applicantWaitingHelp.
  ///
  /// In en, this message translates to:
  /// **'You see their number after they say they are coming.'**
  String get applicantWaitingHelp;

  /// No description provided for @applicantSaidYes.
  ///
  /// In en, this message translates to:
  /// **'Said yes'**
  String get applicantSaidYes;

  /// No description provided for @applicantBackupNumber.
  ///
  /// In en, this message translates to:
  /// **'Backup #{n}'**
  String applicantBackupNumber(int n);

  /// No description provided for @applicantBackupContact.
  ///
  /// In en, this message translates to:
  /// **'Contact opens if a place opens.'**
  String get applicantBackupContact;

  /// No description provided for @backupsHeader.
  ///
  /// In en, this message translates to:
  /// **'Backups wait in order. If a confirmed worker cancels, the first backup takes the place. Backups cannot see your phone number.'**
  String get backupsHeader;

  /// No description provided for @backupsOn.
  ///
  /// In en, this message translates to:
  /// **'Backups are on for this job.'**
  String get backupsOn;

  /// No description provided for @backupsHow.
  ///
  /// In en, this message translates to:
  /// **'How backups work'**
  String get backupsHow;

  /// No description provided for @backupsGotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get backupsGotIt;

  /// No description provided for @closedNotSelected.
  ///
  /// In en, this message translates to:
  /// **'{name}, not selected'**
  String closedNotSelected(String name);

  /// No description provided for @closedCancelled.
  ///
  /// In en, this message translates to:
  /// **'{name}, cancelled'**
  String closedCancelled(String name);

  /// No description provided for @closedRemoved.
  ///
  /// In en, this message translates to:
  /// **'{name}, you removed them'**
  String closedRemoved(String name);

  /// No description provided for @workerCancelledNote.
  ///
  /// In en, this message translates to:
  /// **'{name} cancelled.'**
  String workerCancelledNote(String name);

  /// No description provided for @backupMovedUp.
  ///
  /// In en, this message translates to:
  /// **'{backup} moved up.'**
  String backupMovedUp(String backup);

  /// No description provided for @swapButton.
  ///
  /// In en, this message translates to:
  /// **'Swap in {backup}'**
  String swapButton(String backup);

  /// No description provided for @swapTitle.
  ///
  /// In en, this message translates to:
  /// **'Swap in {backup}?'**
  String swapTitle(String backup);

  /// No description provided for @swapBody.
  ///
  /// In en, this message translates to:
  /// **'{name} moves to standby. No cost to you and no effect on their reliability. {backup} takes the place.'**
  String swapBody(String name, String backup);

  /// No description provided for @swapConfirm.
  ///
  /// In en, this message translates to:
  /// **'Swap'**
  String get swapConfirm;

  /// No description provided for @swapKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep {name}'**
  String swapKeep(String name);

  /// No description provided for @underReviewShort.
  ///
  /// In en, this message translates to:
  /// **'Under review'**
  String get underReviewShort;

  /// No description provided for @removeButton.
  ///
  /// In en, this message translates to:
  /// **'Remove from job'**
  String get removeButton;

  /// No description provided for @removeTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from this job?'**
  String removeTitle(String name);

  /// No description provided for @removeTier0.
  ///
  /// In en, this message translates to:
  /// **'Free to remove. {name} will be told. No cost to you.'**
  String removeTier0(String name);

  /// No description provided for @removeTier1.
  ///
  /// In en, this message translates to:
  /// **'This is under 24 hours before the start. It is recorded on your profile. You do not pay {name}.'**
  String removeTier1(String name);

  /// No description provided for @removeTier2.
  ///
  /// In en, this message translates to:
  /// **'This is under 8 hours before the start. It is recorded on your profile. You may owe {name} Rs {amount}, a quarter of the pay, up to Rs {cap}. You pay them directly. You cannot post new jobs until they say they received it.'**
  String removeTier2(String name, int amount, int cap);

  /// No description provided for @removeTier3.
  ///
  /// In en, this message translates to:
  /// **'This is under 2 hours before the start. It is recorded on your profile. You may owe {name} Rs {amount}, half of the pay, up to Rs {cap}. You pay them directly. You cannot post new jobs until they say they received it.'**
  String removeTier3(String name, int amount, int cap);

  /// No description provided for @removeTierOff.
  ///
  /// In en, this message translates to:
  /// **'It is too close to the start to remove {name} here. Contact support.'**
  String removeTierOff(String name);

  /// No description provided for @removeTierChanged.
  ///
  /// In en, this message translates to:
  /// **'This changed because time passed.'**
  String get removeTierChanged;

  /// No description provided for @removeWhy.
  ///
  /// In en, this message translates to:
  /// **'Why?'**
  String get removeWhy;

  /// No description provided for @removeWhySpoken.
  ///
  /// In en, this message translates to:
  /// **'Why are you removing'**
  String get removeWhySpoken;

  /// No description provided for @removeReasonNotResponding.
  ///
  /// In en, this message translates to:
  /// **'Not responding'**
  String get removeReasonNotResponding;

  /// No description provided for @removeReasonElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Found someone else'**
  String get removeReasonElsewhere;

  /// No description provided for @removeReasonAsked.
  ///
  /// In en, this message translates to:
  /// **'Worker asked to cancel'**
  String get removeReasonAsked;

  /// No description provided for @removeReasonChanged.
  ///
  /// In en, this message translates to:
  /// **'Job details changed'**
  String get removeReasonChanged;

  /// No description provided for @removeReasonEmergency.
  ///
  /// In en, this message translates to:
  /// **'Emergency'**
  String get removeReasonEmergency;

  /// No description provided for @removeReasonOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get removeReasonOther;

  /// No description provided for @removeEmergencyNote.
  ///
  /// In en, this message translates to:
  /// **'We will review this. You may not have to pay.'**
  String get removeEmergencyNote;

  /// No description provided for @removeToldNote.
  ///
  /// In en, this message translates to:
  /// **'{first} will be told. They are not blamed and their reliability is not affected.'**
  String removeToldNote(String first);

  /// No description provided for @removeBackupNote.
  ///
  /// In en, this message translates to:
  /// **'{backup} moves up to take the place.'**
  String removeBackupNote(String backup);

  /// No description provided for @removeNoBackup.
  ///
  /// In en, this message translates to:
  /// **'Nobody is on standby. The place opens again for new workers.'**
  String get removeNoBackup;

  /// No description provided for @removeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String removeConfirm(String name);

  /// No description provided for @removeConfirmOwe.
  ///
  /// In en, this message translates to:
  /// **'Remove and owe Rs {amount}'**
  String removeConfirmOwe(int amount);

  /// No description provided for @removeDoneBackup.
  ///
  /// In en, this message translates to:
  /// **'{name} removed. {backup} moved up.'**
  String removeDoneBackup(String name, String backup);

  /// No description provided for @removeDoneOpen.
  ///
  /// In en, this message translates to:
  /// **'{name} removed. The place is open again.'**
  String removeDoneOpen(String name);

  /// No description provided for @removeErrCancelled.
  ///
  /// In en, this message translates to:
  /// **'{name} already cancelled.'**
  String removeErrCancelled(String name);

  /// No description provided for @removeErrStarted.
  ///
  /// In en, this message translates to:
  /// **'This job has started. You cannot remove workers now.'**
  String get removeErrStarted;

  /// No description provided for @alertsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No alerts yet'**
  String get alertsEmptyTitle;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @myJobsChipStandbyPlain.
  ///
  /// In en, this message translates to:
  /// **'Standby'**
  String get myJobsChipStandbyPlain;

  /// No description provided for @applicantsChipBackupsPlain.
  ///
  /// In en, this message translates to:
  /// **'Backups'**
  String get applicantsChipBackupsPlain;

  /// No description provided for @attnOwe.
  ///
  /// In en, this message translates to:
  /// **'You owe Rs {total}. Posting is paused.'**
  String attnOwe(int total);

  /// No description provided for @attnMark.
  ///
  /// In en, this message translates to:
  /// **'{title} needs attendance.'**
  String attnMark(String title);

  /// No description provided for @attnMore.
  ///
  /// In en, this message translates to:
  /// **'{count} more'**
  String attnMore(int count);

  /// No description provided for @pillNeedsAttendance.
  ///
  /// In en, this message translates to:
  /// **'Needs attendance'**
  String get pillNeedsAttendance;

  /// No description provided for @pillAutoClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed automatically.'**
  String get pillAutoClosed;

  /// No description provided for @cardOwe.
  ///
  /// In en, this message translates to:
  /// **'You owe Rs {amount}'**
  String cardOwe(int amount);

  /// No description provided for @cardCancelledReview.
  ///
  /// In en, this message translates to:
  /// **'Cancelled, under review'**
  String get cardCancelledReview;

  /// No description provided for @e07SeeAttendance.
  ///
  /// In en, this message translates to:
  /// **'See attendance'**
  String get e07SeeAttendance;

  /// No description provided for @e07MarkAttendance.
  ///
  /// In en, this message translates to:
  /// **'Mark who came'**
  String get e07MarkAttendance;

  /// No description provided for @e07Started.
  ///
  /// In en, this message translates to:
  /// **'This job has started.'**
  String get e07Started;

  /// No description provided for @e07NeedsAttendanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Needs attendance.'**
  String get e07NeedsAttendanceTitle;

  /// No description provided for @e07NeedsAttendanceBody.
  ///
  /// In en, this message translates to:
  /// **'The job has ended. Mark who came by {when}. After that it closes by itself and nobody is marked.'**
  String e07NeedsAttendanceBody(String when);

  /// No description provided for @e07Completed.
  ///
  /// In en, this message translates to:
  /// **'Job completed. You can change attendance until {when}.'**
  String e07Completed(String when);

  /// No description provided for @e07AutoClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed automatically. Attendance was not marked.'**
  String get e07AutoClosed;

  /// No description provided for @e07CancelledOwe.
  ///
  /// In en, this message translates to:
  /// **'You cancelled this job. You owe Rs {total} in total.'**
  String e07CancelledOwe(int total);

  /// No description provided for @e07CancelledFree.
  ///
  /// In en, this message translates to:
  /// **'You cancelled this job.'**
  String get e07CancelledFree;

  /// No description provided for @e07CancelledReview.
  ///
  /// In en, this message translates to:
  /// **'You cancelled this job. We are checking it.'**
  String get e07CancelledReview;

  /// No description provided for @e07SeeOwed.
  ///
  /// In en, this message translates to:
  /// **'See who is owed'**
  String get e07SeeOwed;

  /// No description provided for @cancelJobSpoken.
  ///
  /// In en, this message translates to:
  /// **'Cancel job, opens the cost'**
  String get cancelJobSpoken;

  /// No description provided for @cancelJobTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel {title}?'**
  String cancelJobTitle(String title);

  /// No description provided for @cancelJobStarts.
  ///
  /// In en, this message translates to:
  /// **'Starts {when}'**
  String cancelJobStarts(String when);

  /// No description provided for @cancelJobTold.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 confirmed worker will be told.} other{{count} confirmed workers will be told.}}'**
  String cancelJobTold(int count);

  /// No description provided for @cancelJobBackups.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 backup is told. It does not affect them.} other{{count} backups are told. It does not affect them.}}'**
  String cancelJobBackups(int count);

  /// No description provided for @cancelTier0.
  ///
  /// In en, this message translates to:
  /// **'Free to cancel. Workers will be told. No cost to you.'**
  String get cancelTier0;

  /// No description provided for @cancelTier1.
  ///
  /// In en, this message translates to:
  /// **'This is under 24 hours before the start. It is logged on your profile. You do not pay the workers.'**
  String get cancelTier1;

  /// No description provided for @cancelTier2.
  ///
  /// In en, this message translates to:
  /// **'This is under 8 hours before the start. You will owe each confirmed worker Rs {amount}, a quarter of the pay, up to Rs {cap}. You pay them directly. You cannot post new jobs until each worker says they received it.'**
  String cancelTier2(int amount, int cap);

  /// No description provided for @cancelTier3.
  ///
  /// In en, this message translates to:
  /// **'This is under 2 hours before the start. You will owe each confirmed worker Rs {amount}, half of the pay, up to Rs {cap}. You pay them directly. You cannot post new jobs until each worker says they received it.'**
  String cancelTier3(int amount, int cap);

  /// No description provided for @cancelRecord.
  ///
  /// In en, this message translates to:
  /// **'Repeated late cancels show as \"Cancels late\" on your profile.'**
  String get cancelRecord;

  /// No description provided for @cancelBaseHourly.
  ///
  /// In en, this message translates to:
  /// **'For hourly jobs the pay counts up to 8 hours.'**
  String get cancelBaseHourly;

  /// No description provided for @cancelPerWorker.
  ///
  /// In en, this message translates to:
  /// **'{name} Rs {amount}'**
  String cancelPerWorker(String name, int amount);

  /// No description provided for @cancelShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all {count} workers'**
  String cancelShowAll(int count);

  /// No description provided for @cancelTotal.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Total Rs {total} for 1 worker} other{Total Rs {total} for {count} workers}}'**
  String cancelTotal(int count, int total);

  /// No description provided for @cancelEmergencyNote.
  ///
  /// In en, this message translates to:
  /// **'We will review this. You may not have to pay. Until we decide, you can still post jobs.'**
  String get cancelEmergencyNote;

  /// No description provided for @cancelEmergencyIf.
  ///
  /// In en, this message translates to:
  /// **'If we decide you owe it: Rs {amount} each, Rs {total} in total.'**
  String cancelEmergencyIf(int amount, int total);

  /// No description provided for @cancelEmergencyUsed.
  ///
  /// In en, this message translates to:
  /// **'Emergency reviews are used up for now. The normal amount applies.'**
  String get cancelEmergencyUsed;

  /// No description provided for @cancelConfirmOwe.
  ///
  /// In en, this message translates to:
  /// **'Cancel job and owe Rs {total}'**
  String cancelConfirmOwe(int total);

  /// No description provided for @cancelChanged.
  ///
  /// In en, this message translates to:
  /// **'This changed because time passed.'**
  String get cancelChanged;

  /// No description provided for @cancelDoneLate.
  ///
  /// In en, this message translates to:
  /// **'Job cancelled. It is logged on your profile.'**
  String get cancelDoneLate;

  /// No description provided for @cancelDoneOwe.
  ///
  /// In en, this message translates to:
  /// **'Job cancelled. You owe Rs {total}.'**
  String cancelDoneOwe(int total);

  /// No description provided for @cancelDoneReview.
  ///
  /// In en, this message translates to:
  /// **'Job cancelled. We will review this.'**
  String get cancelDoneReview;

  /// No description provided for @cancelErrStarted.
  ///
  /// In en, this message translates to:
  /// **'This job has started. You cannot cancel it now.'**
  String get cancelErrStarted;

  /// No description provided for @cancelErrOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet. Your job is not cancelled. Connect and try again.'**
  String get cancelErrOffline;

  /// No description provided for @cancelErrLoad.
  ///
  /// In en, this message translates to:
  /// **'We could not load the cost of cancelling. Try again.'**
  String get cancelErrLoad;

  /// No description provided for @removeDoneOwe.
  ///
  /// In en, this message translates to:
  /// **'{name} removed. You owe Rs {amount}.'**
  String removeDoneOwe(String name, int amount);

  /// No description provided for @removeSeeOwed.
  ///
  /// In en, this message translates to:
  /// **'See who is owed'**
  String get removeSeeOwed;

  /// No description provided for @removeDoneReview.
  ///
  /// In en, this message translates to:
  /// **'{name} removed. We will review this.'**
  String removeDoneReview(String name);

  /// No description provided for @compEmployerTitle.
  ///
  /// In en, this message translates to:
  /// **'Pay your workers'**
  String get compEmployerTitle;

  /// No description provided for @compEmployerTotal.
  ///
  /// In en, this message translates to:
  /// **'You owe Rs {total} in total.'**
  String compEmployerTotal(int total);

  /// No description provided for @compEmployerNote.
  ///
  /// In en, this message translates to:
  /// **'You pay each worker directly. They tell us when they receive it.'**
  String get compEmployerNote;

  /// No description provided for @compPostingPaused.
  ///
  /// In en, this message translates to:
  /// **'Posting is paused until every worker shows Received.'**
  String get compPostingPaused;

  /// No description provided for @compRecordLine.
  ///
  /// In en, this message translates to:
  /// **'Workers see \"Cancels late\" on your jobs.'**
  String get compRecordLine;

  /// No description provided for @pillCancelsLate.
  ///
  /// In en, this message translates to:
  /// **'Cancels late'**
  String get pillCancelsLate;

  /// No description provided for @compRowJob.
  ///
  /// In en, this message translates to:
  /// **'{title}, {when}'**
  String compRowJob(String title, String when);

  /// No description provided for @compIPaid.
  ///
  /// In en, this message translates to:
  /// **'I paid'**
  String get compIPaid;

  /// No description provided for @compIPaidTitle.
  ///
  /// In en, this message translates to:
  /// **'Did you pay {name} Rs {amount}?'**
  String compIPaidTitle(String name, int amount);

  /// No description provided for @compIPaidBody.
  ///
  /// In en, this message translates to:
  /// **'We will ask {first} to confirm. We do not check payments.'**
  String compIPaidBody(String first);

  /// No description provided for @compIPaidYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, I paid'**
  String get compIPaidYes;

  /// No description provided for @compIPaidNo.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get compIPaidNo;

  /// No description provided for @compWaitingWorker.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {first} to confirm.'**
  String compWaitingWorker(String first);

  /// No description provided for @compAutoNote.
  ///
  /// In en, this message translates to:
  /// **'If {first} does not answer by {when}, this closes by itself.'**
  String compAutoNote(String first, String when);

  /// No description provided for @compAutoClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed automatically on {when}.'**
  String compAutoClosed(String when);

  /// No description provided for @compReview.
  ///
  /// In en, this message translates to:
  /// **'We are checking this cancel. It does not stop you posting.'**
  String get compReview;

  /// No description provided for @compStatusReview.
  ///
  /// In en, this message translates to:
  /// **'Under review'**
  String get compStatusReview;

  /// No description provided for @compNumberLocked.
  ///
  /// In en, this message translates to:
  /// **'{first} has not shared their number. They can call you.'**
  String compNumberLocked(String first);

  /// No description provided for @compContactClosed.
  ///
  /// In en, this message translates to:
  /// **'Contact closed.'**
  String get compContactClosed;

  /// No description provided for @compEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'You owe nothing right now.'**
  String get compEmptyTitle;

  /// No description provided for @compEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Amounts you owe after a late cancel show here.'**
  String get compEmptyBody;

  /// No description provided for @compLoadError.
  ///
  /// In en, this message translates to:
  /// **'We could not load what you owe.'**
  String get compLoadError;

  /// No description provided for @compOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet. Connect to see what you owe.'**
  String get compOffline;

  /// No description provided for @compErrState.
  ///
  /// In en, this message translates to:
  /// **'This amount has already changed.'**
  String get compErrState;

  /// No description provided for @compErrOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet. Not sent. Connect and try again.'**
  String get compErrOffline;

  /// No description provided for @compMeTitle.
  ///
  /// In en, this message translates to:
  /// **'Owed'**
  String get compMeTitle;

  /// No description provided for @owedMore.
  ///
  /// In en, this message translates to:
  /// **'{count} more'**
  String owedMore(int count);

  /// No description provided for @owedExisting.
  ///
  /// In en, this message translates to:
  /// **'Your existing posts stay as they are. Your draft is saved.'**
  String get owedExisting;

  /// No description provided for @compWorkerHeader.
  ///
  /// In en, this message translates to:
  /// **'Owed to you'**
  String get compWorkerHeader;

  /// No description provided for @compWorkerCancelled.
  ///
  /// In en, this message translates to:
  /// **'{employer} cancelled {title}, {when}.'**
  String compWorkerCancelled(String employer, String title, String when);

  /// No description provided for @compWorkerRemoved.
  ///
  /// In en, this message translates to:
  /// **'{employer} removed you from {title}, {when}.'**
  String compWorkerRemoved(String employer, String title, String when);

  /// No description provided for @compOwedLine.
  ///
  /// In en, this message translates to:
  /// **'Owed, to be paid directly by employer'**
  String get compOwedLine;

  /// No description provided for @compEmployerSaysPaid.
  ///
  /// In en, this message translates to:
  /// **'{employer} says they paid you.'**
  String compEmployerSaysPaid(String employer);

  /// No description provided for @compReceivedButton.
  ///
  /// In en, this message translates to:
  /// **'I received it'**
  String get compReceivedButton;

  /// No description provided for @compReceivedTitle.
  ///
  /// In en, this message translates to:
  /// **'Did you get Rs {amount}?'**
  String compReceivedTitle(int amount);

  /// No description provided for @compReceivedBody.
  ///
  /// In en, this message translates to:
  /// **'Say yes only if you have the money. We do not check payments.'**
  String get compReceivedBody;

  /// No description provided for @compReceivedYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, I received it'**
  String get compReceivedYes;

  /// No description provided for @compReceivedNo.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get compReceivedNo;

  /// No description provided for @compReceivedDone.
  ///
  /// In en, this message translates to:
  /// **'Settled. You told us you received Rs {amount}.'**
  String compReceivedDone(int amount);

  /// No description provided for @compWorkerAuto.
  ///
  /// In en, this message translates to:
  /// **'If you do not answer by {when}, this closes by itself.'**
  String compWorkerAuto(String when);

  /// No description provided for @compWorkerAutoClosed.
  ///
  /// In en, this message translates to:
  /// **'This was closed automatically on {when}.'**
  String compWorkerAutoClosed(String when);

  /// No description provided for @compWorkerReview.
  ///
  /// In en, this message translates to:
  /// **'We are checking this cancel. If something is owed to you, it shows here.'**
  String get compWorkerReview;

  /// No description provided for @compWorkerOffline.
  ///
  /// In en, this message translates to:
  /// **'Connect to see what is owed to you.'**
  String get compWorkerOffline;

  /// No description provided for @myJobsOwedSpoken.
  ///
  /// In en, this message translates to:
  /// **'Money is owed to you'**
  String get myJobsOwedSpoken;

  /// No description provided for @bookingCancelledTitle.
  ///
  /// In en, this message translates to:
  /// **'Job cancelled'**
  String get bookingCancelledTitle;

  /// No description provided for @bookingRemovedTitle.
  ///
  /// In en, this message translates to:
  /// **'Removed from this job'**
  String get bookingRemovedTitle;

  /// No description provided for @bookingDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Job finished'**
  String get bookingDoneTitle;

  /// No description provided for @stubCancelledBooked.
  ///
  /// In en, this message translates to:
  /// **'The employer cancelled this job. This does not affect your reliability.'**
  String get stubCancelledBooked;

  /// No description provided for @stubCancelledOwed.
  ///
  /// In en, this message translates to:
  /// **'The employer cancelled this job. Owed, to be paid directly by employer.'**
  String get stubCancelledOwed;

  /// No description provided for @stubRemovedOwed.
  ///
  /// In en, this message translates to:
  /// **'The employer removed you from this job. Owed, to be paid directly by employer.'**
  String get stubRemovedOwed;

  /// No description provided for @stubCancelledReview.
  ///
  /// In en, this message translates to:
  /// **'The employer cancelled this job. We are checking it.'**
  String get stubCancelledReview;

  /// No description provided for @rescueLine.
  ///
  /// In en, this message translates to:
  /// **'If jobs are open {day}, they show first in your Jobs tab.'**
  String rescueLine(String day);

  /// No description provided for @rescueDayToday.
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get rescueDayToday;

  /// No description provided for @rescueDayTomorrow.
  ///
  /// In en, this message translates to:
  /// **'tomorrow'**
  String get rescueDayTomorrow;

  /// No description provided for @myJobsChipDone.
  ///
  /// In en, this message translates to:
  /// **'Done {count}'**
  String myJobsChipDone(int count);

  /// No description provided for @stubDonePresent.
  ///
  /// In en, this message translates to:
  /// **'The employer marked you as present.'**
  String get stubDonePresent;

  /// No description provided for @stubDoneNoShow.
  ///
  /// In en, this message translates to:
  /// **'The employer marked you as not there.'**
  String get stubDoneNoShow;

  /// No description provided for @stubDoneAuto.
  ///
  /// In en, this message translates to:
  /// **'This job was closed automatically.'**
  String get stubDoneAuto;

  /// No description provided for @stubBackupReleased.
  ///
  /// In en, this message translates to:
  /// **'You were not needed for this job. This does not affect your reliability.'**
  String get stubBackupReleased;

  /// No description provided for @stubAwaitingMark.
  ///
  /// In en, this message translates to:
  /// **'The job has ended. The employer has not marked attendance yet.'**
  String get stubAwaitingMark;

  /// No description provided for @attTitle.
  ///
  /// In en, this message translates to:
  /// **'Who came?'**
  String get attTitle;

  /// No description provided for @attJob.
  ///
  /// In en, this message translates to:
  /// **'{title}, {when}'**
  String attJob(String title, String when);

  /// No description provided for @attAllCame.
  ///
  /// In en, this message translates to:
  /// **'All came'**
  String get attAllCame;

  /// No description provided for @attCame.
  ///
  /// In en, this message translates to:
  /// **'Came'**
  String get attCame;

  /// No description provided for @attNoShow.
  ///
  /// In en, this message translates to:
  /// **'No-show'**
  String get attNoShow;

  /// No description provided for @attNote.
  ///
  /// In en, this message translates to:
  /// **'A no-show is recorded for the worker. You can change your answer for 48 hours.'**
  String get attNote;

  /// No description provided for @attSummary.
  ///
  /// In en, this message translates to:
  /// **'{came} came, {noshow} no-show.'**
  String attSummary(int came, int noshow);

  /// No description provided for @attNeedAll.
  ///
  /// In en, this message translates to:
  /// **'Choose for every worker to finish.'**
  String get attNeedAll;

  /// No description provided for @attComplete.
  ///
  /// In en, this message translates to:
  /// **'Mark job completed'**
  String get attComplete;

  /// No description provided for @attNoShowTitle.
  ///
  /// In en, this message translates to:
  /// **'Mark {name} as no-show?'**
  String attNoShowTitle(String name);

  /// No description provided for @attNoShowTitleMany.
  ///
  /// In en, this message translates to:
  /// **'Mark {count} workers as no-show?'**
  String attNoShowTitleMany(int count);

  /// No description provided for @attNoShowBody.
  ///
  /// In en, this message translates to:
  /// **'This is recorded for {first}. You can change it until {when}.'**
  String attNoShowBody(String first, String when);

  /// No description provided for @attNoShowBodyMany.
  ///
  /// In en, this message translates to:
  /// **'This is recorded for each of them. You can change it until {when}.'**
  String attNoShowBodyMany(String when);

  /// No description provided for @attNoShowConfirm.
  ///
  /// In en, this message translates to:
  /// **'Mark no-show'**
  String get attNoShowConfirm;

  /// No description provided for @attNoShowKeep.
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get attNoShowKeep;

  /// No description provided for @attDone.
  ///
  /// In en, this message translates to:
  /// **'Job completed. You can change attendance until {when}.'**
  String attDone(String when);

  /// No description provided for @attCorrectUntil.
  ///
  /// In en, this message translates to:
  /// **'You can change this until {when}.'**
  String attCorrectUntil(String when);

  /// No description provided for @attClosed.
  ///
  /// In en, this message translates to:
  /// **'Attendance is closed.'**
  String get attClosed;

  /// No description provided for @attChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get attChange;

  /// No description provided for @attChangeTitle.
  ///
  /// In en, this message translates to:
  /// **'Change {name} to {mark}?'**
  String attChangeTitle(String name, String mark);

  /// No description provided for @attChangeConfirm.
  ///
  /// In en, this message translates to:
  /// **'Change to {mark}'**
  String attChangeConfirm(String mark);

  /// No description provided for @attErrNotEnded.
  ///
  /// In en, this message translates to:
  /// **'This job has not ended yet. You can mark who came after {when}.'**
  String attErrNotEnded(String when);

  /// No description provided for @attErrIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Choose for every confirmed worker.'**
  String get attErrIncomplete;

  /// No description provided for @attErrClosed.
  ///
  /// In en, this message translates to:
  /// **'The time to change attendance has passed.'**
  String get attErrClosed;

  /// No description provided for @attErrDone.
  ///
  /// In en, this message translates to:
  /// **'This job is already completed.'**
  String get attErrDone;

  /// No description provided for @attErrOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet. Not saved. Connect and try again.'**
  String get attErrOffline;

  /// No description provided for @attOffline.
  ///
  /// In en, this message translates to:
  /// **'No internet. Connect to mark who came.'**
  String get attOffline;

  /// No description provided for @attLoadError.
  ///
  /// In en, this message translates to:
  /// **'We could not load the workers. Try again.'**
  String get attLoadError;

  /// No description provided for @attNoWorkers.
  ///
  /// In en, this message translates to:
  /// **'Nobody was confirmed for this job.'**
  String get attNoWorkers;

  /// No description provided for @attNoShowWindow.
  ///
  /// In en, this message translates to:
  /// **'48 hours from now'**
  String get attNoShowWindow;

  /// No description provided for @attChoiceSpoken.
  ///
  /// In en, this message translates to:
  /// **'{name}, {mark}'**
  String attChoiceSpoken(String name, String mark);

  /// No description provided for @attChoiceSelected.
  ///
  /// In en, this message translates to:
  /// **'{name}, {mark}, selected'**
  String attChoiceSelected(String name, String mark);

  /// No description provided for @approvalSend.
  ///
  /// In en, this message translates to:
  /// **'Send for checking'**
  String get approvalSend;

  /// No description provided for @approvalSendAgain.
  ///
  /// In en, this message translates to:
  /// **'Send again'**
  String get approvalSendAgain;

  /// No description provided for @approvalStatusWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get approvalStatusWaiting;

  /// No description provided for @approvalStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Not approved'**
  String get approvalStatusRejected;

  /// No description provided for @approvalStatusRecheck.
  ///
  /// In en, this message translates to:
  /// **'Checking'**
  String get approvalStatusRecheck;

  /// No description provided for @approvalStatusRecheckRejected.
  ///
  /// In en, this message translates to:
  /// **'Change not approved'**
  String get approvalStatusRecheckRejected;

  /// No description provided for @approvalStatusPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get approvalStatusPaused;

  /// No description provided for @approvalWaitingTitle.
  ///
  /// In en, this message translates to:
  /// **'Waiting for verification by our team'**
  String get approvalWaitingTitle;

  /// No description provided for @approvalWaitingBody.
  ///
  /// In en, this message translates to:
  /// **'We will call {phone} within one working day.'**
  String approvalWaitingBody(String phone);

  /// No description provided for @approvalWaitingBodyNoPhone.
  ///
  /// In en, this message translates to:
  /// **'We will call you within one working day.'**
  String get approvalWaitingBodyNoPhone;

  /// No description provided for @approvalHours.
  ///
  /// In en, this message translates to:
  /// **'Our hours: {hours}.'**
  String approvalHours(String hours);

  /// No description provided for @approvalHoursValue.
  ///
  /// In en, this message translates to:
  /// **'{days}, {open} to {close}'**
  String approvalHoursValue(String days, String open, String close);

  /// No description provided for @approvalDaysRange.
  ///
  /// In en, this message translates to:
  /// **'{first} to {last}'**
  String approvalDaysRange(String first, String last);

  /// No description provided for @approvalListJoin.
  ///
  /// In en, this message translates to:
  /// **'{first}, {next}'**
  String approvalListJoin(String first, String next);

  /// No description provided for @approvalAsk.
  ///
  /// In en, this message translates to:
  /// **'On the call we ask what work you hire for and where your place is.'**
  String get approvalAsk;

  /// No description provided for @approvalAskHome.
  ///
  /// In en, this message translates to:
  /// **'On the call we ask what help you need and where your home is.'**
  String get approvalAskHome;

  /// No description provided for @approvalNoId.
  ///
  /// In en, this message translates to:
  /// **'We never ask for ID or Aadhaar.'**
  String get approvalNoId;

  /// No description provided for @approvalWriteNow.
  ///
  /// In en, this message translates to:
  /// **'Write a job now'**
  String get approvalWriteNow;

  /// No description provided for @approvalGoPosts.
  ///
  /// In en, this message translates to:
  /// **'Go to my posts'**
  String get approvalGoPosts;

  /// No description provided for @approvalWriteJob.
  ///
  /// In en, this message translates to:
  /// **'Write a job'**
  String get approvalWriteJob;

  /// No description provided for @approvalCardWaiting.
  ///
  /// In en, this message translates to:
  /// **'You can post after our team approves you.'**
  String get approvalCardWaiting;

  /// No description provided for @approvalMissed.
  ///
  /// In en, this message translates to:
  /// **'We called but could not reach you. We will try again.'**
  String get approvalMissed;

  /// No description provided for @approvalMissedCall.
  ///
  /// In en, this message translates to:
  /// **'Or call us.'**
  String get approvalMissedCall;

  /// No description provided for @approvalLate.
  ///
  /// In en, this message translates to:
  /// **'This is taking longer than we said.'**
  String get approvalLate;

  /// No description provided for @approvalCallUs.
  ///
  /// In en, this message translates to:
  /// **'Call us'**
  String get approvalCallUs;

  /// No description provided for @approvalCallFailed.
  ///
  /// In en, this message translates to:
  /// **'This phone could not open the dialler.'**
  String get approvalCallFailed;

  /// No description provided for @approvalApprovedTitle.
  ///
  /// In en, this message translates to:
  /// **'You are approved'**
  String get approvalApprovedTitle;

  /// No description provided for @approvalApprovedBody.
  ///
  /// In en, this message translates to:
  /// **'You can post jobs now.'**
  String get approvalApprovedBody;

  /// No description provided for @approvalOpenDraft.
  ///
  /// In en, this message translates to:
  /// **'Open my draft'**
  String get approvalOpenDraft;

  /// No description provided for @approvalDraftBanner.
  ///
  /// In en, this message translates to:
  /// **'You can write your job now. You can post it after approval.'**
  String get approvalDraftBanner;

  /// No description provided for @approvalPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get approvalPreview;

  /// No description provided for @approvalPostReason.
  ///
  /// In en, this message translates to:
  /// **'You can post after our team approves you.'**
  String get approvalPostReason;

  /// No description provided for @approvalDraftDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get approvalDraftDone;

  /// No description provided for @approvalDraftSaved.
  ///
  /// In en, this message translates to:
  /// **'Draft saved on this phone.'**
  String get approvalDraftSaved;

  /// No description provided for @approvalRejectedTitle.
  ///
  /// In en, this message translates to:
  /// **'We could not approve you yet'**
  String get approvalRejectedTitle;

  /// No description provided for @approvalRejectedFinalTitle.
  ///
  /// In en, this message translates to:
  /// **'We could not approve this account'**
  String get approvalRejectedFinalTitle;

  /// No description provided for @approvalReasonDetails.
  ///
  /// In en, this message translates to:
  /// **'Some of your details did not match what we heard.'**
  String get approvalReasonDetails;

  /// No description provided for @approvalReasonPlace.
  ///
  /// In en, this message translates to:
  /// **'We could not find your place at the pin. Check the pin and address.'**
  String get approvalReasonPlace;

  /// No description provided for @approvalReasonConfirm.
  ///
  /// In en, this message translates to:
  /// **'We could not confirm your business. Check your details.'**
  String get approvalReasonConfirm;

  /// No description provided for @approvalReasonConfirmHome.
  ///
  /// In en, this message translates to:
  /// **'We could not confirm your home. Check your details.'**
  String get approvalReasonConfirmHome;

  /// No description provided for @approvalReasonWork.
  ///
  /// In en, this message translates to:
  /// **'We cannot list this kind of work.'**
  String get approvalReasonWork;

  /// No description provided for @approvalReasonDuplicate.
  ///
  /// In en, this message translates to:
  /// **'You already have another account.'**
  String get approvalReasonDuplicate;

  /// No description provided for @approvalReasonOtherCall.
  ///
  /// In en, this message translates to:
  /// **'Call us to find out what to fix.'**
  String get approvalReasonOtherCall;

  /// No description provided for @approvalReasonOther.
  ///
  /// In en, this message translates to:
  /// **'Check your details and send them again.'**
  String get approvalReasonOther;

  /// No description provided for @approvalFix.
  ///
  /// In en, this message translates to:
  /// **'Fix details'**
  String get approvalFix;

  /// No description provided for @approvalEditNote.
  ///
  /// In en, this message translates to:
  /// **'Changing your name, kind or place pauses posting until we check it.'**
  String get approvalEditNote;

  /// No description provided for @approvalNoteReview.
  ///
  /// In en, this message translates to:
  /// **'Our team calls you before you can post.'**
  String get approvalNoteReview;

  /// No description provided for @approvalWarnTitle.
  ///
  /// In en, this message translates to:
  /// **'Posting will pause'**
  String get approvalWarnTitle;

  /// No description provided for @approvalWarnChanged.
  ///
  /// In en, this message translates to:
  /// **'You changed: {fields}.'**
  String approvalWarnChanged(String fields);

  /// No description provided for @approvalFieldName.
  ///
  /// In en, this message translates to:
  /// **'name'**
  String get approvalFieldName;

  /// No description provided for @approvalFieldKind.
  ///
  /// In en, this message translates to:
  /// **'kind'**
  String get approvalFieldKind;

  /// No description provided for @approvalFieldPlace.
  ///
  /// In en, this message translates to:
  /// **'place'**
  String get approvalFieldPlace;

  /// No description provided for @approvalWarnBody.
  ///
  /// In en, this message translates to:
  /// **'We will call you to check. Until then you cannot post new jobs.'**
  String get approvalWarnBody;

  /// No description provided for @approvalWarnJobs.
  ///
  /// In en, this message translates to:
  /// **'Your jobs and booked workers stay as they are.'**
  String get approvalWarnJobs;

  /// No description provided for @approvalWarnKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get approvalWarnKeep;

  /// No description provided for @approvalWarnSave.
  ///
  /// In en, this message translates to:
  /// **'Save and pause posting'**
  String get approvalWarnSave;

  /// No description provided for @approvalRecheckTitle.
  ///
  /// In en, this message translates to:
  /// **'Checking your new details'**
  String get approvalRecheckTitle;

  /// No description provided for @approvalRecheckBody.
  ///
  /// In en, this message translates to:
  /// **'We will call {phone} within one working day. Your jobs stay as they are.'**
  String approvalRecheckBody(String phone);

  /// No description provided for @approvalRecheckBodyNoPhone.
  ///
  /// In en, this message translates to:
  /// **'We will call you within one working day. Your jobs stay as they are.'**
  String get approvalRecheckBodyNoPhone;

  /// No description provided for @approvalOldShown.
  ///
  /// In en, this message translates to:
  /// **'Workers still see your old details.'**
  String get approvalOldShown;

  /// No description provided for @approvalRecheckRejectedTitle.
  ///
  /// In en, this message translates to:
  /// **'We could not approve your change'**
  String get approvalRecheckRejectedTitle;

  /// No description provided for @approvalUseOld.
  ///
  /// In en, this message translates to:
  /// **'Use my old details'**
  String get approvalUseOld;

  /// No description provided for @approvalUsedOld.
  ///
  /// In en, this message translates to:
  /// **'Your old details are back. You can post now.'**
  String get approvalUsedOld;

  /// No description provided for @approvalUsedOldPlain.
  ///
  /// In en, this message translates to:
  /// **'Your old details are back.'**
  String get approvalUsedOldPlain;

  /// No description provided for @hiringPausedTitle.
  ///
  /// In en, this message translates to:
  /// **'Hiring is paused'**
  String get hiringPausedTitle;

  /// No description provided for @hiringPausedBody.
  ///
  /// In en, this message translates to:
  /// **'You cannot post jobs or accept workers right now.'**
  String get hiringPausedBody;

  /// No description provided for @hiringPausedKept.
  ///
  /// In en, this message translates to:
  /// **'Your booked workers, attendance and payments work as before.'**
  String get hiringPausedKept;

  /// No description provided for @hiringPostReasonPaused.
  ///
  /// In en, this message translates to:
  /// **'Hiring is paused. You cannot post right now.'**
  String get hiringPostReasonPaused;

  /// No description provided for @hiringAcceptPaused.
  ///
  /// In en, this message translates to:
  /// **'Hiring is paused. You cannot accept workers right now.'**
  String get hiringAcceptPaused;

  /// No description provided for @hiringDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Hiring details'**
  String get hiringDetailsTitle;

  /// No description provided for @hiringDetailsSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get hiringDetailsSave;

  /// No description provided for @hiringDetailsSaved.
  ///
  /// In en, this message translates to:
  /// **'Details saved.'**
  String get hiringDetailsSaved;

  /// No description provided for @hiringDetailsLoadError.
  ///
  /// In en, this message translates to:
  /// **'We could not load your details.'**
  String get hiringDetailsLoadError;

  /// No description provided for @approvalExpoFirst.
  ///
  /// In en, this message translates to:
  /// **'Workers see an area until your first job is done.'**
  String get approvalExpoFirst;

  /// No description provided for @notifOpenBody.
  ///
  /// In en, this message translates to:
  /// **'Tap to see the details.'**
  String get notifOpenBody;

  /// No description provided for @notifUpdateTitle.
  ///
  /// In en, this message translates to:
  /// **'You have an update'**
  String get notifUpdateTitle;

  /// No description provided for @notifConfirmedTitle.
  ///
  /// In en, this message translates to:
  /// **'You are confirmed'**
  String get notifConfirmedTitle;

  /// No description provided for @notifConfirmedBody.
  ///
  /// In en, this message translates to:
  /// **'{job}, {when}. Tap to see the details.'**
  String notifConfirmedBody(String job, String when);

  /// No description provided for @notifConfirmedNewBody.
  ///
  /// In en, this message translates to:
  /// **'{job}, {when}. Tap to say you are coming.'**
  String notifConfirmedNewBody(String job, String when);

  /// No description provided for @notifStandbyTitle.
  ///
  /// In en, this message translates to:
  /// **'You are on standby'**
  String get notifStandbyTitle;

  /// No description provided for @notifStandbyBody.
  ///
  /// In en, this message translates to:
  /// **'{job}, {when}. We will tell you if a spot opens.'**
  String notifStandbyBody(String job, String when);

  /// No description provided for @notifSwappedBody.
  ///
  /// In en, this message translates to:
  /// **'The employer is covering {job}, {when}. We will tell you if a spot opens.'**
  String notifSwappedBody(String job, String when);

  /// No description provided for @notifRejectedTitle.
  ///
  /// In en, this message translates to:
  /// **'Not selected'**
  String get notifRejectedTitle;

  /// No description provided for @notifRejectedBody.
  ///
  /// In en, this message translates to:
  /// **'{job}, {when}.'**
  String notifRejectedBody(String job, String when);

  /// No description provided for @notifPromotedTitle.
  ///
  /// In en, this message translates to:
  /// **'A spot opened'**
  String get notifPromotedTitle;

  /// No description provided for @notifPromotedBody.
  ///
  /// In en, this message translates to:
  /// **'You are confirmed for {job}, {when}. Tap to answer.'**
  String notifPromotedBody(String job, String when);

  /// No description provided for @notifPromotedNewBody.
  ///
  /// In en, this message translates to:
  /// **'You are confirmed for {job}, {when}. Tap to say you can come.'**
  String notifPromotedNewBody(String job, String when);

  /// No description provided for @notifStillComingTitle.
  ///
  /// In en, this message translates to:
  /// **'Still coming?'**
  String get notifStillComingTitle;

  /// No description provided for @notifStillComingBody.
  ///
  /// In en, this message translates to:
  /// **'{job}, {when}. Tap to answer.'**
  String notifStillComingBody(String job, String when);

  /// No description provided for @notifStillComingNudgeTitle.
  ///
  /// In en, this message translates to:
  /// **'Please answer: still coming?'**
  String get notifStillComingNudgeTitle;

  /// No description provided for @notifReminderTitle.
  ///
  /// In en, this message translates to:
  /// **'Job starts at {time}'**
  String notifReminderTitle(String time);

  /// No description provided for @notifReminderBody.
  ///
  /// In en, this message translates to:
  /// **'{job} at {place}. Tap for details.'**
  String notifReminderBody(String job, String place);

  /// No description provided for @notifReminderAnswerBody.
  ///
  /// In en, this message translates to:
  /// **'{job} at {place}. Tap to say you are coming.'**
  String notifReminderAnswerBody(String job, String place);

  /// No description provided for @notifReminderSoonTitle.
  ///
  /// In en, this message translates to:
  /// **'Starting soon'**
  String get notifReminderSoonTitle;

  /// No description provided for @notifReminderSoonBody.
  ///
  /// In en, this message translates to:
  /// **'{job} starts at {time}. Tap to say you are coming.'**
  String notifReminderSoonBody(String job, String time);

  /// No description provided for @notifCancelledTitle.
  ///
  /// In en, this message translates to:
  /// **'Job cancelled'**
  String get notifCancelledTitle;

  /// No description provided for @notifRemovedTitle.
  ///
  /// In en, this message translates to:
  /// **'Removed from a job'**
  String get notifRemovedTitle;

  /// No description provided for @notifCancelledHead.
  ///
  /// In en, this message translates to:
  /// **'{place} cancelled {job}.'**
  String notifCancelledHead(String place, String job);

  /// No description provided for @notifRemovedHead.
  ///
  /// In en, this message translates to:
  /// **'{place} removed you from {job}.'**
  String notifRemovedHead(String place, String job);

  /// No description provided for @notifTailReliability.
  ///
  /// In en, this message translates to:
  /// **'This does not affect your reliability.'**
  String get notifTailReliability;

  /// No description provided for @notifTailOwed.
  ///
  /// In en, this message translates to:
  /// **'Owed Rs {amount}, paid directly by the employer.'**
  String notifTailOwed(int amount);

  /// No description provided for @notifTailReview.
  ///
  /// In en, this message translates to:
  /// **'We are checking this.'**
  String get notifTailReview;

  /// No description provided for @notifRescueTitle.
  ///
  /// In en, this message translates to:
  /// **'Same-day work'**
  String get notifRescueTitle;

  /// No description provided for @notifRescueBody.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{1 job is} other{{n} jobs are}} open {day} near you.'**
  String notifRescueBody(int n, String day);

  /// No description provided for @notifCompOwedTitle.
  ///
  /// In en, this message translates to:
  /// **'Rs {amount} is owed to you'**
  String notifCompOwedTitle(int amount);

  /// No description provided for @notifCompOwedBody.
  ///
  /// In en, this message translates to:
  /// **'{place} owes you for {job}.'**
  String notifCompOwedBody(String place, String job);

  /// No description provided for @notifCompPaidTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment marked as paid'**
  String get notifCompPaidTitle;

  /// No description provided for @notifCompPaidBody.
  ///
  /// In en, this message translates to:
  /// **'{job}: Rs {amount}. Tap to say you received it.'**
  String notifCompPaidBody(String job, int amount);

  /// No description provided for @notifCompSettledTitle.
  ///
  /// In en, this message translates to:
  /// **'Marked as settled'**
  String get notifCompSettledTitle;

  /// No description provided for @notifCompSettledBody.
  ///
  /// In en, this message translates to:
  /// **'Rs {amount} for {job} is marked settled.'**
  String notifCompSettledBody(int amount, String job);

  /// No description provided for @notifBackupReleasedTitle.
  ///
  /// In en, this message translates to:
  /// **'Standby ended'**
  String get notifBackupReleasedTitle;

  /// No description provided for @notifBackupReleasedBody.
  ///
  /// In en, this message translates to:
  /// **'{job}, {when}. Your standby has ended.'**
  String notifBackupReleasedBody(String job, String when);

  /// No description provided for @notifApplicantTitle.
  ///
  /// In en, this message translates to:
  /// **'New applicant'**
  String get notifApplicantTitle;

  /// No description provided for @notifApplicantsTitle.
  ///
  /// In en, this message translates to:
  /// **'{n} new applicants'**
  String notifApplicantsTitle(int n);

  /// No description provided for @notifApplicantBody.
  ///
  /// In en, this message translates to:
  /// **'{job}, {when}. Tap to review.'**
  String notifApplicantBody(String job, String when);

  /// No description provided for @notifWorkerCancelledTitle.
  ///
  /// In en, this message translates to:
  /// **'A worker cancelled'**
  String get notifWorkerCancelledTitle;

  /// No description provided for @notifWorkerCancelledBody.
  ///
  /// In en, this message translates to:
  /// **'{job}, {when}.'**
  String notifWorkerCancelledBody(String job, String when);

  /// No description provided for @notifNoReplyTitle.
  ///
  /// In en, this message translates to:
  /// **'A worker has not answered'**
  String get notifNoReplyTitle;

  /// No description provided for @notifNoReplyBody.
  ///
  /// In en, this message translates to:
  /// **'{job}, {when}. You can use a backup.'**
  String notifNoReplyBody(String job, String when);

  /// No description provided for @notifNoReplyNoBackupBody.
  ///
  /// In en, this message translates to:
  /// **'{job}, {when}. You can call or remove them.'**
  String notifNoReplyNoBackupBody(String job, String when);

  /// No description provided for @notifAttendance24Title.
  ///
  /// In en, this message translates to:
  /// **'Did everyone come?'**
  String get notifAttendance24Title;

  /// No description provided for @notifAttendance24Body.
  ///
  /// In en, this message translates to:
  /// **'Mark attendance for {job}. It closes by itself in 2 days.'**
  String notifAttendance24Body(String job);

  /// No description provided for @notifAttendance48Title.
  ///
  /// In en, this message translates to:
  /// **'Mark attendance'**
  String get notifAttendance48Title;

  /// No description provided for @notifAttendance48Body.
  ///
  /// In en, this message translates to:
  /// **'{job} closes by itself tomorrow, with no ratings.'**
  String notifAttendance48Body(String job);

  /// No description provided for @notifAutoClosedTitle.
  ///
  /// In en, this message translates to:
  /// **'Job closed'**
  String get notifAutoClosedTitle;

  /// No description provided for @notifAutoClosedBody.
  ///
  /// In en, this message translates to:
  /// **'{job} was closed automatically. Attendance was not marked.'**
  String notifAutoClosedBody(String job);

  /// No description provided for @notifCompReceivedTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment marked received'**
  String get notifCompReceivedTitle;

  /// No description provided for @notifCompReceivedBody.
  ///
  /// In en, this message translates to:
  /// **'A worker marked your payment as received.'**
  String get notifCompReceivedBody;

  /// No description provided for @notifCompReminderTitle.
  ///
  /// In en, this message translates to:
  /// **'A payment is still owed'**
  String get notifCompReminderTitle;

  /// No description provided for @notifCompReminderBody.
  ///
  /// In en, this message translates to:
  /// **'You cannot post until this is settled. Tap to see who.'**
  String get notifCompReminderBody;

  /// No description provided for @notifJobHeldTitle.
  ///
  /// In en, this message translates to:
  /// **'Your job is being checked'**
  String get notifJobHeldTitle;

  /// No description provided for @notifJobHeldBody.
  ///
  /// In en, this message translates to:
  /// **'{job}. We will review it soon.'**
  String notifJobHeldBody(String job);

  /// No description provided for @notifJobUpTitle.
  ///
  /// In en, this message translates to:
  /// **'Your job is up'**
  String get notifJobUpTitle;

  /// No description provided for @notifJobUpBody.
  ///
  /// In en, this message translates to:
  /// **'Workers near you can see {job} now.'**
  String notifJobUpBody(String job);

  /// No description provided for @notifJobRemovedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your job was removed'**
  String get notifJobRemovedTitle;

  /// No description provided for @notifJobRemovedBody.
  ///
  /// In en, this message translates to:
  /// **'{job} did not meet our rules. Tap for details.'**
  String notifJobRemovedBody(String job);

  /// No description provided for @notifApprovedTitle.
  ///
  /// In en, this message translates to:
  /// **'You are approved'**
  String get notifApprovedTitle;

  /// No description provided for @notifApprovedBody.
  ///
  /// In en, this message translates to:
  /// **'You can post jobs now.'**
  String get notifApprovedBody;

  /// No description provided for @notifRecheckApprovedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your changes are approved'**
  String get notifRecheckApprovedTitle;

  /// No description provided for @notifRecheckApprovedBody.
  ///
  /// In en, this message translates to:
  /// **'You can post jobs again.'**
  String get notifRecheckApprovedBody;

  /// No description provided for @notifRefusedTitle.
  ///
  /// In en, this message translates to:
  /// **'We could not approve you'**
  String get notifRefusedTitle;

  /// No description provided for @notifRefusedBody.
  ///
  /// In en, this message translates to:
  /// **'Open the app to see what to fix.'**
  String get notifRefusedBody;

  /// No description provided for @notifRecheckRefusedTitle.
  ///
  /// In en, this message translates to:
  /// **'We could not approve your change'**
  String get notifRecheckRefusedTitle;

  /// No description provided for @notifRecheckRefusedBody.
  ///
  /// In en, this message translates to:
  /// **'Open the app to see your options. Your jobs stay as they are.'**
  String get notifRecheckRefusedBody;

  /// No description provided for @notifCallMissedTitle.
  ///
  /// In en, this message translates to:
  /// **'We could not reach you'**
  String get notifCallMissedTitle;

  /// No description provided for @notifCallMissedBody.
  ///
  /// In en, this message translates to:
  /// **'We will try again. Open the app for details.'**
  String get notifCallMissedBody;

  /// No description provided for @notifPausedTitle.
  ///
  /// In en, this message translates to:
  /// **'Hiring is paused'**
  String get notifPausedTitle;

  /// No description provided for @notifPausedBody.
  ///
  /// In en, this message translates to:
  /// **'Your booked workers keep their contact. Open the app.'**
  String get notifPausedBody;

  /// No description provided for @notifResumedTitle.
  ///
  /// In en, this message translates to:
  /// **'Hiring is open again'**
  String get notifResumedTitle;

  /// No description provided for @notifResumedBody.
  ///
  /// In en, this message translates to:
  /// **'You can accept workers again.'**
  String get notifResumedBody;

  /// No description provided for @notifHiddenTitle.
  ///
  /// In en, this message translates to:
  /// **'Find My Work'**
  String get notifHiddenTitle;

  /// No description provided for @notifHiddenBody.
  ///
  /// In en, this message translates to:
  /// **'You have a new alert.'**
  String get notifHiddenBody;

  /// No description provided for @notifHiddenAction.
  ///
  /// In en, this message translates to:
  /// **'Please answer a question about a job.'**
  String get notifHiddenAction;

  /// No description provided for @notifHiddenAccount.
  ///
  /// In en, this message translates to:
  /// **'You have an update about your account.'**
  String get notifHiddenAccount;

  /// No description provided for @alertWhenToday.
  ///
  /// In en, this message translates to:
  /// **'today {time}'**
  String alertWhenToday(String time);

  /// No description provided for @alertPlaceFallback.
  ///
  /// In en, this message translates to:
  /// **'The employer'**
  String get alertPlaceFallback;

  /// No description provided for @alertsMarkAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get alertsMarkAllRead;

  /// No description provided for @alertsMarkedAllRead.
  ///
  /// In en, this message translates to:
  /// **'All alerts marked read'**
  String get alertsMarkedAllRead;

  /// No description provided for @alertsNewWord.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get alertsNewWord;

  /// No description provided for @alertsUnreadSpoken.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get alertsUnreadSpoken;

  /// No description provided for @alertsMarkReadAction.
  ///
  /// In en, this message translates to:
  /// **'Mark as read'**
  String get alertsMarkReadAction;

  /// No description provided for @alertsDeleteAction.
  ///
  /// In en, this message translates to:
  /// **'Delete alert'**
  String get alertsDeleteAction;

  /// No description provided for @alertsDayToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get alertsDayToday;

  /// No description provided for @alertsDayYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get alertsDayYesterday;

  /// No description provided for @alertsFooter.
  ///
  /// In en, this message translates to:
  /// **'Alerts older than 90 days are removed.'**
  String get alertsFooter;

  /// No description provided for @alertsRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh. Pull down to try again.'**
  String get alertsRefreshFailed;

  /// No description provided for @alertsErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not load your alerts'**
  String get alertsErrorTitle;

  /// No description provided for @alertsErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Check your internet and try again.'**
  String get alertsErrorBody;

  /// No description provided for @alertsLoadMoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load more alerts.'**
  String get alertsLoadMoreFailed;

  /// No description provided for @alertsDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this alert?'**
  String get alertsDeleteTitle;

  /// No description provided for @alertsDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'It will be removed from your list.'**
  String get alertsDeleteBody;

  /// No description provided for @alertsDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get alertsDeleteConfirm;

  /// No description provided for @alertsDeleteKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get alertsDeleteKeep;

  /// No description provided for @alertsDeleted.
  ///
  /// In en, this message translates to:
  /// **'Alert deleted'**
  String get alertsDeleted;

  /// No description provided for @alertsDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not delete. Try again.'**
  String get alertsDeleteFailed;

  /// No description provided for @alertsOtherHiring.
  ///
  /// In en, this message translates to:
  /// **'{n} new in Hiring'**
  String alertsOtherHiring(int n);

  /// No description provided for @alertsOtherFinding.
  ///
  /// In en, this message translates to:
  /// **'{n} new in Finding work'**
  String alertsOtherFinding(int n);

  /// No description provided for @alertsNewAnnounce.
  ///
  /// In en, this message translates to:
  /// **'New alert: {title}'**
  String alertsNewAnnounce(String title);

  /// No description provided for @alertTargetGone.
  ///
  /// In en, this message translates to:
  /// **'That job is no longer available.'**
  String get alertTargetGone;

  /// No description provided for @alertsOffBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Alerts are off on this phone.'**
  String get alertsOffBannerTitle;

  /// No description provided for @alertsOffBannerBody.
  ///
  /// In en, this message translates to:
  /// **'You can still see everything here. Open the app before your jobs to check.'**
  String get alertsOffBannerBody;

  /// No description provided for @alertsOffBannerCta.
  ///
  /// In en, this message translates to:
  /// **'Turn on alerts'**
  String get alertsOffBannerCta;

  /// No description provided for @alertsOffBannerClose.
  ///
  /// In en, this message translates to:
  /// **'Hide for now'**
  String get alertsOffBannerClose;

  /// No description provided for @switchSpaceTitleHiring.
  ///
  /// In en, this message translates to:
  /// **'This is for your Hiring space'**
  String get switchSpaceTitleHiring;

  /// No description provided for @switchSpaceTitleWork.
  ///
  /// In en, this message translates to:
  /// **'This is for your Finding work space'**
  String get switchSpaceTitleWork;

  /// No description provided for @switchSpaceBody.
  ///
  /// In en, this message translates to:
  /// **'Switch to see it.'**
  String get switchSpaceBody;

  /// No description provided for @switchSpaceSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get switchSpaceSwitch;

  /// No description provided for @switchSpaceNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get switchSpaceNotNow;

  /// No description provided for @permAskTitle.
  ///
  /// In en, this message translates to:
  /// **'Get alerts about your jobs'**
  String get permAskTitle;

  /// No description provided for @permAskBodyWorker.
  ///
  /// In en, this message translates to:
  /// **'We will tell you when an employer replies, and before a job starts.'**
  String get permAskBodyWorker;

  /// No description provided for @permAskBodyEmployer.
  ///
  /// In en, this message translates to:
  /// **'We will tell you when our team has checked your details, and when workers reply.'**
  String get permAskBodyEmployer;

  /// No description provided for @permAskAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow alerts'**
  String get permAskAllow;

  /// No description provided for @permAskLater.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get permAskLater;

  /// No description provided for @permDeniedSnack.
  ///
  /// In en, this message translates to:
  /// **'Alerts are off. You can still see everything in the Alerts tab.'**
  String get permDeniedSnack;

  /// No description provided for @settingsAlertsRow.
  ///
  /// In en, this message translates to:
  /// **'Alerts on this phone'**
  String get settingsAlertsRow;

  /// No description provided for @settingsAlertsOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get settingsAlertsOn;

  /// No description provided for @settingsAlertsOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsAlertsOff;

  /// No description provided for @settingsAlertDetails.
  ///
  /// In en, this message translates to:
  /// **'Show job details in alerts'**
  String get settingsAlertDetails;

  /// No description provided for @settingsAlertDetailsHelp.
  ///
  /// In en, this message translates to:
  /// **'Turn off to show only \'You have a new alert\' on the lock screen.'**
  String get settingsAlertDetailsHelp;

  /// No description provided for @settingsBatteryRow.
  ///
  /// In en, this message translates to:
  /// **'Make sure alerts arrive'**
  String get settingsBatteryRow;

  /// No description provided for @settingsAlertsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Try again.'**
  String get settingsAlertsSaveFailed;

  /// No description provided for @batteryTitle.
  ///
  /// In en, this message translates to:
  /// **'Make sure alerts arrive'**
  String get batteryTitle;

  /// No description provided for @batteryBody.
  ///
  /// In en, this message translates to:
  /// **'Some phones stop apps to save battery. Then alerts come late. You can stop that for Find My Work.'**
  String get batteryBody;

  /// No description provided for @batteryStep1.
  ///
  /// In en, this message translates to:
  /// **'1. Open Settings, then Apps, then Find My Work.'**
  String get batteryStep1;

  /// No description provided for @batteryStep2.
  ///
  /// In en, this message translates to:
  /// **'2. Tap Battery.'**
  String get batteryStep2;

  /// No description provided for @batteryStep3.
  ///
  /// In en, this message translates to:
  /// **'3. Choose Unrestricted, or Don\'t optimise.'**
  String get batteryStep3;

  /// No description provided for @batteryOpen.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get batteryOpen;

  /// No description provided for @batteryLater.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get batteryLater;

  /// No description provided for @batteryNote.
  ///
  /// In en, this message translates to:
  /// **'Menus look different on each phone.'**
  String get batteryNote;

  /// No description provided for @stillComingTitle.
  ///
  /// In en, this message translates to:
  /// **'Still coming?'**
  String get stillComingTitle;

  /// No description provided for @stillComingJobLine.
  ///
  /// In en, this message translates to:
  /// **'{job}, {when}'**
  String stillComingJobLine(String job, String when);

  /// No description provided for @stillComingYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, I\'m coming'**
  String get stillComingYes;

  /// No description provided for @stillComingNo.
  ///
  /// In en, this message translates to:
  /// **'I cannot come'**
  String get stillComingNo;

  /// No description provided for @stillComingEarly.
  ///
  /// In en, this message translates to:
  /// **'Cancel before {by} to count as early.'**
  String stillComingEarly(String by);

  /// No description provided for @stillComingAnswerBy.
  ///
  /// In en, this message translates to:
  /// **'Please answer by {by}. If we do not hear, the employer may use a backup.'**
  String stillComingAnswerBy(String by);

  /// No description provided for @stillComingAlertsOff.
  ///
  /// In en, this message translates to:
  /// **'Alerts are off, so open the app before {time}.'**
  String stillComingAlertsOff(String time);

  /// No description provided for @stillComingThanks.
  ///
  /// In en, this message translates to:
  /// **'Thanks. Your answer is saved.'**
  String get stillComingThanks;

  /// No description provided for @stillComingError.
  ///
  /// In en, this message translates to:
  /// **'Could not save your answer. Try again.'**
  String get stillComingError;

  /// No description provided for @rescueNone.
  ///
  /// In en, this message translates to:
  /// **'No jobs are open {day} yet. Check Jobs later.'**
  String rescueNone(String day);

  /// No description provided for @rescueLineOpen.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, one{1 job is} other{{n} jobs are}} open {day}. They show first in your Jobs tab.'**
  String rescueLineOpen(int n, String day);

  /// No description provided for @rescueStripHide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get rescueStripHide;

  /// No description provided for @rescueStripHidden.
  ///
  /// In en, this message translates to:
  /// **'Hidden.'**
  String get rescueStripHidden;

  /// No description provided for @rescueStripUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get rescueStripUndo;

  /// No description provided for @approvalWaitingAlertsLine.
  ///
  /// In en, this message translates to:
  /// **'We will also post the result in Alerts.'**
  String get approvalWaitingAlertsLine;

  /// No description provided for @chBookings.
  ///
  /// In en, this message translates to:
  /// **'Job updates'**
  String get chBookings;

  /// No description provided for @chReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get chReminders;

  /// No description provided for @chHiring.
  ///
  /// In en, this message translates to:
  /// **'Hiring updates'**
  String get chHiring;

  /// No description provided for @chAccount.
  ///
  /// In en, this message translates to:
  /// **'Account and approval'**
  String get chAccount;

  /// No description provided for @settingsAlertDetailsOff.
  ///
  /// In en, this message translates to:
  /// **'Alerts now say: {title}. {body}'**
  String settingsAlertDetailsOff(String title, String body);

  /// No description provided for @notifWaitingTitle.
  ///
  /// In en, this message translates to:
  /// **'We got your details'**
  String get notifWaitingTitle;

  /// No description provided for @notifWaitingBody.
  ///
  /// In en, this message translates to:
  /// **'We will call within one working day.'**
  String get notifWaitingBody;

  /// No description provided for @notifRecheckWaitingTitle.
  ///
  /// In en, this message translates to:
  /// **'Checking your new details'**
  String get notifRecheckWaitingTitle;

  /// No description provided for @notifRecheckWaitingBody.
  ///
  /// In en, this message translates to:
  /// **'We will call within one working day. Your jobs stay as they are.'**
  String get notifRecheckWaitingBody;

  /// No description provided for @remindButton.
  ///
  /// In en, this message translates to:
  /// **'Remind'**
  String get remindButton;

  /// No description provided for @remindedAgo.
  ///
  /// In en, this message translates to:
  /// **'Reminded {ago}'**
  String remindedAgo(String ago);

  /// No description provided for @remindSent.
  ///
  /// In en, this message translates to:
  /// **'Reminder sent.'**
  String get remindSent;

  /// No description provided for @remindTooSoon.
  ///
  /// In en, this message translates to:
  /// **'You reminded this worker a moment ago. Try again later.'**
  String get remindTooSoon;

  /// No description provided for @remindInvalid.
  ///
  /// In en, this message translates to:
  /// **'This worker cannot be reminded now.'**
  String get remindInvalid;

  /// No description provided for @remindGone.
  ///
  /// In en, this message translates to:
  /// **'This worker is no longer on this job.'**
  String get remindGone;

  /// No description provided for @remindRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many reminders today. Try again tomorrow.'**
  String get remindRateLimited;

  /// No description provided for @remindFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send the reminder. Try again.'**
  String get remindFailed;

  /// No description provided for @stillComingCardBody.
  ///
  /// In en, this message translates to:
  /// **'{job}, {when}. Please answer by {by}.'**
  String stillComingCardBody(String job, String when, String by);

  /// No description provided for @stillComingCardCta.
  ///
  /// In en, this message translates to:
  /// **'Answer now'**
  String get stillComingCardCta;

  /// No description provided for @notifRemindTitle.
  ///
  /// In en, this message translates to:
  /// **'{place} is waiting'**
  String notifRemindTitle(String place);

  /// No description provided for @notifRemindBody.
  ///
  /// In en, this message translates to:
  /// **'Tap to say you are coming to {job}.'**
  String notifRemindBody(String job);

  /// No description provided for @paidTitle.
  ///
  /// In en, this message translates to:
  /// **'Did {place} pay you?'**
  String paidTitle(String place);

  /// No description provided for @paidJobLine.
  ///
  /// In en, this message translates to:
  /// **'{job}, {when}.'**
  String paidJobLine(String job, String when);

  /// No description provided for @paidNote.
  ///
  /// In en, this message translates to:
  /// **'We keep a note of your answer. We do not check payments.'**
  String get paidNote;

  /// No description provided for @paidYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, I was paid'**
  String get paidYes;

  /// No description provided for @paidNotYet.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get paidNotYet;

  /// No description provided for @paidAnsweredYes.
  ///
  /// In en, this message translates to:
  /// **'You said you were paid. Thank you.'**
  String get paidAnsweredYes;

  /// No description provided for @paidAnsweredNotYet.
  ///
  /// In en, this message translates to:
  /// **'You said not yet.'**
  String get paidAnsweredNotYet;

  /// No description provided for @paidYesNow.
  ///
  /// In en, this message translates to:
  /// **'I was paid now'**
  String get paidYesNow;

  /// No description provided for @paidNotYetTitle.
  ///
  /// In en, this message translates to:
  /// **'Not paid yet?'**
  String get paidNotYetTitle;

  /// No description provided for @paidNotYetOpen.
  ///
  /// In en, this message translates to:
  /// **'Ask {place} for your pay. You can call them until {when}.'**
  String paidNotYetOpen(String place, String when);

  /// No description provided for @paidNotYetClosedSoon.
  ///
  /// In en, this message translates to:
  /// **'The call window has closed. A way to report this is coming.'**
  String get paidNotYetClosedSoon;

  /// No description provided for @paidNotYetClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get paidNotYetClose;

  /// No description provided for @paidError.
  ///
  /// In en, this message translates to:
  /// **'We could not send your answer. Try again.'**
  String get paidError;

  /// No description provided for @paidSaved.
  ///
  /// In en, this message translates to:
  /// **'Answer saved.'**
  String get paidSaved;

  /// No description provided for @noInternetSend.
  ///
  /// In en, this message translates to:
  /// **'No internet. Connect to send.'**
  String get noInternetSend;

  /// No description provided for @doneAskPaid.
  ///
  /// In en, this message translates to:
  /// **'Answer: were you paid?'**
  String get doneAskPaid;

  /// No description provided for @doneSaidPaid.
  ///
  /// In en, this message translates to:
  /// **'You said you were paid.'**
  String get doneSaidPaid;

  /// No description provided for @doneSaidNotYet.
  ///
  /// In en, this message translates to:
  /// **'You said not yet.'**
  String get doneSaidNotYet;

  /// No description provided for @doneNotRated.
  ///
  /// In en, this message translates to:
  /// **'Not rated yet.'**
  String get doneNotRated;

  /// No description provided for @doneRated.
  ///
  /// In en, this message translates to:
  /// **'You rated this job.'**
  String get doneRated;

  /// No description provided for @rateCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Rate {place}'**
  String rateCardTitle(String place);

  /// No description provided for @rateCardCloses.
  ///
  /// In en, this message translates to:
  /// **'Rating closes {when}.'**
  String rateCardCloses(String when);

  /// No description provided for @rateOpen.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get rateOpen;

  /// No description provided for @rateCardDone.
  ///
  /// In en, this message translates to:
  /// **'You rated {place}. It stays private until they rate you, or {when}.'**
  String rateCardDone(String place, String when);

  /// No description provided for @rateCardClosed.
  ///
  /// In en, this message translates to:
  /// **'Rating closed.'**
  String get rateCardClosed;

  /// No description provided for @rateTitle.
  ///
  /// In en, this message translates to:
  /// **'Rate {name}'**
  String rateTitle(String name);

  /// No description provided for @rateWord1.
  ///
  /// In en, this message translates to:
  /// **'Poor'**
  String get rateWord1;

  /// No description provided for @rateWord2.
  ///
  /// In en, this message translates to:
  /// **'Fair'**
  String get rateWord2;

  /// No description provided for @rateWord3.
  ///
  /// In en, this message translates to:
  /// **'Okay'**
  String get rateWord3;

  /// No description provided for @rateWord4.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get rateWord4;

  /// No description provided for @rateWord5.
  ///
  /// In en, this message translates to:
  /// **'Great'**
  String get rateWord5;

  /// No description provided for @rateValue.
  ///
  /// In en, this message translates to:
  /// **'{n} of 5, {word}'**
  String rateValue(int n, String word);

  /// No description provided for @rateStarsLabel.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get rateStarsLabel;

  /// No description provided for @rateTagsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tag (optional, pick one)'**
  String get rateTagsTitle;

  /// No description provided for @tagPay.
  ///
  /// In en, this message translates to:
  /// **'On-time pay'**
  String get tagPay;

  /// No description provided for @tagRespect.
  ///
  /// In en, this message translates to:
  /// **'Respectful'**
  String get tagRespect;

  /// No description provided for @tagClear.
  ///
  /// In en, this message translates to:
  /// **'Clear instructions'**
  String get tagClear;

  /// No description provided for @tagSafe.
  ///
  /// In en, this message translates to:
  /// **'Safe place'**
  String get tagSafe;

  /// No description provided for @tagOnTime.
  ///
  /// In en, this message translates to:
  /// **'On time'**
  String get tagOnTime;

  /// No description provided for @tagHardWorking.
  ///
  /// In en, this message translates to:
  /// **'Hard-working'**
  String get tagHardWorking;

  /// No description provided for @tagPolite.
  ///
  /// In en, this message translates to:
  /// **'Polite'**
  String get tagPolite;

  /// No description provided for @tagSkilled.
  ///
  /// In en, this message translates to:
  /// **'Skilled'**
  String get tagSkilled;

  /// No description provided for @ratePrivate.
  ///
  /// In en, this message translates to:
  /// **'Your rating is private until {name} has rated you, or until {when}.'**
  String ratePrivate(String name, String when);

  /// No description provided for @rateFinal.
  ///
  /// In en, this message translates to:
  /// **'You cannot change it after you send it.'**
  String get rateFinal;

  /// No description provided for @rateSend.
  ///
  /// In en, this message translates to:
  /// **'Send rating'**
  String get rateSend;

  /// No description provided for @rateNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get rateNotNow;

  /// No description provided for @rateChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a rating first'**
  String get rateChoose;

  /// No description provided for @rateSent.
  ///
  /// In en, this message translates to:
  /// **'Rating sent. It stays private until {when} or until they rate you.'**
  String rateSent(String when);

  /// No description provided for @rateClosed.
  ///
  /// In en, this message translates to:
  /// **'The time to rate has passed.'**
  String get rateClosed;

  /// No description provided for @rateAlready.
  ///
  /// In en, this message translates to:
  /// **'You already rated this job.'**
  String get rateAlready;

  /// No description provided for @rateNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'This job cannot be rated.'**
  String get rateNotAvailable;

  /// No description provided for @rateError.
  ///
  /// In en, this message translates to:
  /// **'We could not send your rating. Try again.'**
  String get rateError;

  /// No description provided for @rateProgress.
  ///
  /// In en, this message translates to:
  /// **'{n} of {total}'**
  String rateProgress(int n, int total);

  /// No description provided for @rateWorkersTitle.
  ///
  /// In en, this message translates to:
  /// **'Rate your workers'**
  String get rateWorkersTitle;

  /// No description provided for @rateRowRate.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get rateRowRate;

  /// No description provided for @rateRowDone.
  ///
  /// In en, this message translates to:
  /// **'You rated this worker.'**
  String get rateRowDone;

  /// No description provided for @rateRowClosed.
  ///
  /// In en, this message translates to:
  /// **'Rating closed.'**
  String get rateRowClosed;

  /// No description provided for @paidConfirmedLine.
  ///
  /// In en, this message translates to:
  /// **'Paid confirmed {n} of {total}'**
  String paidConfirmedLine(int n, int total);

  /// No description provided for @paidConfirmedInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'What is this?'**
  String get paidConfirmedInfoTitle;

  /// No description provided for @paidConfirmedInfo.
  ///
  /// In en, this message translates to:
  /// **'Workers tell us when you paid them. We keep a note of their answers. We do not check payments. Workers who have not answered are not counted.'**
  String get paidConfirmedInfo;

  /// No description provided for @paidEmployerHint.
  ///
  /// In en, this message translates to:
  /// **'Have you paid everyone? Pay directly, as agreed.'**
  String get paidEmployerHint;

  /// No description provided for @paidConfirmedInfoOpen.
  ///
  /// In en, this message translates to:
  /// **'What does Paid confirmed mean?'**
  String get paidConfirmedInfoOpen;

  /// No description provided for @disputeOpen.
  ///
  /// In en, this message translates to:
  /// **'I was there. Dispute this.'**
  String get disputeOpen;

  /// No description provided for @disputeTitle.
  ///
  /// In en, this message translates to:
  /// **'Dispute this mark'**
  String get disputeTitle;

  /// No description provided for @disputeBody.
  ///
  /// In en, this message translates to:
  /// **'If the employer marked you as not there by mistake, tell us. We will look at it. Until then it does not affect your reliability.'**
  String get disputeBody;

  /// No description provided for @disputeReasonThere.
  ///
  /// In en, this message translates to:
  /// **'I was there on time'**
  String get disputeReasonThere;

  /// No description provided for @disputeReasonSent.
  ///
  /// In en, this message translates to:
  /// **'The employer sent me away'**
  String get disputeReasonSent;

  /// No description provided for @disputeReasonWrong.
  ///
  /// In en, this message translates to:
  /// **'Wrong person marked'**
  String get disputeReasonWrong;

  /// No description provided for @disputeReasonOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get disputeReasonOther;

  /// No description provided for @disputeSend.
  ///
  /// In en, this message translates to:
  /// **'Send dispute'**
  String get disputeSend;

  /// No description provided for @disputeCancel.
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get disputeCancel;

  /// No description provided for @disputeOnce.
  ///
  /// In en, this message translates to:
  /// **'You can only dispute once.'**
  String get disputeOnce;

  /// No description provided for @disputeSent.
  ///
  /// In en, this message translates to:
  /// **'We are looking at this. This mark does not affect your reliability while we look.'**
  String get disputeSent;

  /// No description provided for @disputeRejected.
  ///
  /// In en, this message translates to:
  /// **'We reviewed this. The mark stands.'**
  String get disputeRejected;

  /// No description provided for @disputeError.
  ///
  /// In en, this message translates to:
  /// **'We could not send this. Try again.'**
  String get disputeError;

  /// No description provided for @disputeClosed.
  ///
  /// In en, this message translates to:
  /// **'The time to dispute has passed.'**
  String get disputeClosed;

  /// No description provided for @disputeTooMany.
  ///
  /// In en, this message translates to:
  /// **'You already have 2 disputes waiting for a decision.'**
  String get disputeTooMany;

  /// No description provided for @disputeEmployerNote.
  ///
  /// In en, this message translates to:
  /// **'A worker has asked us to look at an attendance mark. You can still change it until {when}.'**
  String disputeEmployerNote(String when);

  /// No description provided for @meRatings.
  ///
  /// In en, this message translates to:
  /// **'Your ratings'**
  String get meRatings;

  /// No description provided for @ratingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Your ratings'**
  String get ratingsTitle;

  /// No description provided for @ratingsSummary.
  ///
  /// In en, this message translates to:
  /// **'{avg} from {count, plural, one{1 rating} other{{count} ratings}}'**
  String ratingsSummary(String avg, int count);

  /// No description provided for @ratingsNone.
  ///
  /// In en, this message translates to:
  /// **'No ratings yet.'**
  String get ratingsNone;

  /// No description provided for @ratingsPrivacy.
  ///
  /// In en, this message translates to:
  /// **'You see only the stars, the tag and the month. Never who rated or which job.'**
  String get ratingsPrivacy;

  /// No description provided for @ratingsStars.
  ///
  /// In en, this message translates to:
  /// **'{n} of 5'**
  String ratingsStars(int n);

  /// No description provided for @ratingsError.
  ///
  /// In en, this message translates to:
  /// **'We could not load your ratings. Try again.'**
  String get ratingsError;

  /// No description provided for @notifPaidAskTitle.
  ///
  /// In en, this message translates to:
  /// **'Did {place} pay you?'**
  String notifPaidAskTitle(String place);

  /// No description provided for @notifPaidAskTitleNoPlace.
  ///
  /// In en, this message translates to:
  /// **'Did they pay you?'**
  String get notifPaidAskTitleNoPlace;

  /// No description provided for @notifPaidAskBody.
  ///
  /// In en, this message translates to:
  /// **'{job}. Tap to answer.'**
  String notifPaidAskBody(String job);

  /// No description provided for @notifPaidReminderTitle.
  ///
  /// In en, this message translates to:
  /// **'Were you paid?'**
  String get notifPaidReminderTitle;

  /// No description provided for @notifPaidRepeatTitle.
  ///
  /// In en, this message translates to:
  /// **'Have you been paid yet?'**
  String get notifPaidRepeatTitle;

  /// No description provided for @notifPaidRepeatBody.
  ///
  /// In en, this message translates to:
  /// **'{job}. Tap to update your answer.'**
  String notifPaidRepeatBody(String job);

  /// No description provided for @notifRateAskTitle.
  ///
  /// In en, this message translates to:
  /// **'Rate {place}'**
  String notifRateAskTitle(String place);

  /// No description provided for @notifRateAskTitleNoPlace.
  ///
  /// In en, this message translates to:
  /// **'Rate the job'**
  String get notifRateAskTitleNoPlace;

  /// No description provided for @notifRateAskTitleEmployer.
  ///
  /// In en, this message translates to:
  /// **'Rate your workers'**
  String get notifRateAskTitleEmployer;

  /// No description provided for @notifRateAskBody.
  ///
  /// In en, this message translates to:
  /// **'{job}. Rating closes {date}.'**
  String notifRateAskBody(String job, String date);

  /// No description provided for @notifRatingInTitle.
  ///
  /// In en, this message translates to:
  /// **'You have a new rating'**
  String get notifRatingInTitle;

  /// No description provided for @notifRatingInBody.
  ///
  /// In en, this message translates to:
  /// **'Tap to see your rating.'**
  String get notifRatingInBody;

  /// No description provided for @notifDisputeOpenedTitle.
  ///
  /// In en, this message translates to:
  /// **'A mark was questioned'**
  String get notifDisputeOpenedTitle;

  /// No description provided for @notifDisputeOpenedBody.
  ///
  /// In en, this message translates to:
  /// **'{job}. You can change attendance for now. Tap to open.'**
  String notifDisputeOpenedBody(String job);

  /// No description provided for @notifDisputeUpheldTitle.
  ///
  /// In en, this message translates to:
  /// **'Your dispute was accepted'**
  String get notifDisputeUpheldTitle;

  /// No description provided for @notifDisputeUpheldBody.
  ///
  /// In en, this message translates to:
  /// **'{job}. You are marked as present.'**
  String notifDisputeUpheldBody(String job);

  /// No description provided for @notifDisputeRejectedTitle.
  ///
  /// In en, this message translates to:
  /// **'We reviewed your dispute'**
  String get notifDisputeRejectedTitle;

  /// No description provided for @notifDisputeRejectedBody.
  ///
  /// In en, this message translates to:
  /// **'{job}. The mark stands. Tap for details.'**
  String notifDisputeRejectedBody(String job);

  /// No description provided for @ratingSummarySpoken.
  ///
  /// In en, this message translates to:
  /// **'Rating {avg} from {count, plural, one{1 rating} other{{count} ratings}}'**
  String ratingSummarySpoken(String avg, int count);

  /// No description provided for @rateCardDoneNoDate.
  ///
  /// In en, this message translates to:
  /// **'You rated {place}.'**
  String rateCardDoneNoDate(String place);

  /// No description provided for @reliabLowBanner.
  ///
  /// In en, this message translates to:
  /// **'Your reliability is low. Employers can see a Low reliability tag. Go to jobs you accept to improve it.'**
  String get reliabLowBanner;

  /// No description provided for @reliabLimitedBanner.
  ///
  /// In en, this message translates to:
  /// **'Limited for now. You can have 1 active booking, and cannot take jobs starting within 24 hours.'**
  String get reliabLimitedBanner;

  /// No description provided for @reliabPausedBanner.
  ///
  /// In en, this message translates to:
  /// **'Applications are paused until {date}. You can still look at jobs and go to jobs you have already booked.'**
  String reliabPausedBanner(String date);

  /// No description provided for @reliabBannerDetails.
  ///
  /// In en, this message translates to:
  /// **'See details'**
  String get reliabBannerDetails;

  /// No description provided for @reliabBannerClose.
  ///
  /// In en, this message translates to:
  /// **'Hide for now'**
  String get reliabBannerClose;

  /// No description provided for @reliabTitle.
  ///
  /// In en, this message translates to:
  /// **'My reliability'**
  String get reliabTitle;

  /// No description provided for @reliabStepNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get reliabStepNew;

  /// No description provided for @reliabStepGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get reliabStepGood;

  /// No description provided for @reliabStepLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get reliabStepLow;

  /// No description provided for @reliabStepLimited.
  ///
  /// In en, this message translates to:
  /// **'Limited'**
  String get reliabStepLimited;

  /// No description provided for @reliabStepPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get reliabStepPaused;

  /// No description provided for @reliabMeterHere.
  ///
  /// In en, this message translates to:
  /// **'{step}, you are here'**
  String reliabMeterHere(String step);

  /// No description provided for @reliabMeterLabel.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get reliabMeterLabel;

  /// No description provided for @reliabWhere.
  ///
  /// In en, this message translates to:
  /// **'Where you stand: {step}'**
  String reliabWhere(String step);

  /// No description provided for @reliabNameNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get reliabNameNew;

  /// No description provided for @reliabNameGood.
  ///
  /// In en, this message translates to:
  /// **'Good standing'**
  String get reliabNameGood;

  /// No description provided for @reliabNameLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get reliabNameLow;

  /// No description provided for @reliabNameLimited.
  ///
  /// In en, this message translates to:
  /// **'Limited'**
  String get reliabNameLimited;

  /// No description provided for @reliabNamePaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get reliabNamePaused;

  /// No description provided for @reliabNewBody.
  ///
  /// In en, this message translates to:
  /// **'Complete a few jobs to build your reliability.'**
  String get reliabNewBody;

  /// No description provided for @reliabGoodBody.
  ///
  /// In en, this message translates to:
  /// **'You are in good standing. Keep going to jobs you accept.'**
  String get reliabGoodBody;

  /// No description provided for @reliabLowBody.
  ///
  /// In en, this message translates to:
  /// **'Employers can see a Low reliability tag. Going to jobs you accept raises it over time.'**
  String get reliabLowBody;

  /// No description provided for @reliabLimitedBody.
  ///
  /// In en, this message translates to:
  /// **'For now you can have 1 active booking, and not jobs starting within 24 hours.'**
  String get reliabLimitedBody;

  /// No description provided for @reliabPausedBody.
  ///
  /// In en, this message translates to:
  /// **'You cannot apply until {date}. Your booked jobs stay.'**
  String reliabPausedBody(String date);

  /// No description provided for @reliabRecover.
  ///
  /// In en, this message translates to:
  /// **'Each job you attend helps. Older events count less after 90 days.'**
  String get reliabRecover;

  /// No description provided for @reliabRatingLine.
  ///
  /// In en, this message translates to:
  /// **'Your rating: {avg} ({count})'**
  String reliabRatingLine(String avg, int count);

  /// No description provided for @reliabNoRating.
  ///
  /// In en, this message translates to:
  /// **'Your rating: none yet'**
  String get reliabNoRating;

  /// No description provided for @reliabHelpsTitle.
  ///
  /// In en, this message translates to:
  /// **'What helps'**
  String get reliabHelpsTitle;

  /// No description provided for @reliabHurtsTitle.
  ///
  /// In en, this message translates to:
  /// **'What hurts'**
  String get reliabHurtsTitle;

  /// No description provided for @reliabNoEffectTitle.
  ///
  /// In en, this message translates to:
  /// **'No effect'**
  String get reliabNoEffectTitle;

  /// No description provided for @reliabHelpAttend.
  ///
  /// In en, this message translates to:
  /// **'Go to jobs you accept'**
  String get reliabHelpAttend;

  /// No description provided for @reliabHelpCancelEarly.
  ///
  /// In en, this message translates to:
  /// **'Cancel early (24 hours or more before)'**
  String get reliabHelpCancelEarly;

  /// No description provided for @reliabHelpStillComing.
  ///
  /// In en, this message translates to:
  /// **'Answer \"Still coming?\" and \"Yes, I am coming\"'**
  String get reliabHelpStillComing;

  /// No description provided for @reliabHurtNoShow.
  ///
  /// In en, this message translates to:
  /// **'Not turning up'**
  String get reliabHurtNoShow;

  /// No description provided for @reliabHurtCancelLate.
  ///
  /// In en, this message translates to:
  /// **'Cancelling under 24 hours before'**
  String get reliabHurtCancelLate;

  /// No description provided for @reliabHurtCancelEarly.
  ///
  /// In en, this message translates to:
  /// **'Cancelling early (a little)'**
  String get reliabHurtCancelEarly;

  /// No description provided for @reliabNoEffFirstCancel.
  ///
  /// In en, this message translates to:
  /// **'Your first cancel in 30 days'**
  String get reliabNoEffFirstCancel;

  /// No description provided for @reliabNoEffEmployerCancel.
  ///
  /// In en, this message translates to:
  /// **'The employer cancelling or removing you'**
  String get reliabNoEffEmployerCancel;

  /// No description provided for @reliabNoEffStandby.
  ///
  /// In en, this message translates to:
  /// **'Being moved to standby'**
  String get reliabNoEffStandby;

  /// No description provided for @reliabNoEffUnusedStandby.
  ///
  /// In en, this message translates to:
  /// **'Standby you did not use'**
  String get reliabNoEffUnusedStandby;

  /// No description provided for @reliabNoEffDeclined.
  ///
  /// In en, this message translates to:
  /// **'Declining a changed job'**
  String get reliabNoEffDeclined;

  /// No description provided for @reliabNoEffDisputed.
  ///
  /// In en, this message translates to:
  /// **'A no-show you are disputing'**
  String get reliabNoEffDisputed;

  /// No description provided for @reliabDisputeTitle.
  ///
  /// In en, this message translates to:
  /// **'I was marked no-show by mistake'**
  String get reliabDisputeTitle;

  /// No description provided for @reliabError.
  ///
  /// In en, this message translates to:
  /// **'We could not load this. Try again.'**
  String get reliabError;

  /// No description provided for @reliabCardLimit1.
  ///
  /// In en, this message translates to:
  /// **'You have 1 booking already. Limited for now.'**
  String get reliabCardLimit1;

  /// No description provided for @reliabCardLimit24.
  ///
  /// In en, this message translates to:
  /// **'Starts within 24 hours. Not open to you right now.'**
  String get reliabCardLimit24;

  /// No description provided for @reliabCardPaused.
  ///
  /// In en, this message translates to:
  /// **'Applications are paused for now.'**
  String get reliabCardPaused;

  /// No description provided for @reliabApplySheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Not open to you right now'**
  String get reliabApplySheetTitle;

  /// No description provided for @reliabApplyPausedTitle.
  ///
  /// In en, this message translates to:
  /// **'Applications are paused'**
  String get reliabApplyPausedTitle;

  /// No description provided for @reliabPausedButton.
  ///
  /// In en, this message translates to:
  /// **'Applications paused until {date}'**
  String reliabPausedButton(String date);

  /// No description provided for @reliabPausedButtonNoDate.
  ///
  /// In en, this message translates to:
  /// **'Applications are paused'**
  String get reliabPausedButtonNoDate;

  /// No description provided for @reliabPausedSheetBody.
  ///
  /// In en, this message translates to:
  /// **'You cannot apply until {date}. You can still look at jobs and go to jobs you have already booked.'**
  String reliabPausedSheetBody(String date);

  /// No description provided for @reliabPausedSheetBodyNoDate.
  ///
  /// In en, this message translates to:
  /// **'You cannot apply for now. You can still look at jobs and go to jobs you have already booked.'**
  String get reliabPausedSheetBodyNoDate;

  /// No description provided for @reliabSeeMine.
  ///
  /// In en, this message translates to:
  /// **'See my reliability'**
  String get reliabSeeMine;

  /// No description provided for @cancelsLateTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancels late'**
  String get cancelsLateTitle;

  /// No description provided for @cancelsLateBody.
  ///
  /// In en, this message translates to:
  /// **'This employer has cancelled jobs close to the start time recently. If that happens to you, you may be owed money. See the job rules.'**
  String get cancelsLateBody;

  /// No description provided for @cancelsLateBodyPay.
  ///
  /// In en, this message translates to:
  /// **'This employer has not yet paid money owed to workers after a cancelled job. See the job rules.'**
  String get cancelsLateBodyPay;

  /// No description provided for @cancelsLateBodyBoth.
  ///
  /// In en, this message translates to:
  /// **'This employer has cancelled jobs close to the start time recently and has not yet paid money owed to workers. If that happens to you, you may be owed money. See the job rules.'**
  String get cancelsLateBodyBoth;

  /// No description provided for @cancelsLateOpen.
  ///
  /// In en, this message translates to:
  /// **'What does Cancels late mean?'**
  String get cancelsLateOpen;

  /// No description provided for @notifReliabLowTitle.
  ///
  /// In en, this message translates to:
  /// **'Your reliability is low'**
  String get notifReliabLowTitle;

  /// No description provided for @notifReliabLowBody.
  ///
  /// In en, this message translates to:
  /// **'Employers can see a Low reliability tag. Tap to see how to improve.'**
  String get notifReliabLowBody;

  /// No description provided for @notifReliabLimitedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your bookings are limited'**
  String get notifReliabLimitedTitle;

  /// No description provided for @notifReliabLimitedBody.
  ///
  /// In en, this message translates to:
  /// **'You can have 1 active booking for now. Tap to see why.'**
  String get notifReliabLimitedBody;

  /// No description provided for @notifReliabGoodTitle.
  ///
  /// In en, this message translates to:
  /// **'Your reliability is back to normal'**
  String get notifReliabGoodTitle;

  /// No description provided for @notifReliabGoodBody.
  ///
  /// In en, this message translates to:
  /// **'Tap to see where you stand.'**
  String get notifReliabGoodBody;

  /// No description provided for @notifReliabBackTitle.
  ///
  /// In en, this message translates to:
  /// **'You can apply again'**
  String get notifReliabBackTitle;

  /// No description provided for @notifReliabBackBody.
  ///
  /// In en, this message translates to:
  /// **'Your pause has ended. Tap to see where you stand.'**
  String get notifReliabBackBody;

  /// No description provided for @notifAppsPausedTitle.
  ///
  /// In en, this message translates to:
  /// **'Applications are paused'**
  String get notifAppsPausedTitle;

  /// No description provided for @notifAppsPausedBody.
  ///
  /// In en, this message translates to:
  /// **'You can apply again on {date}.'**
  String notifAppsPausedBody(String date);

  /// No description provided for @reliabPausedBodyNoDateBanner.
  ///
  /// In en, this message translates to:
  /// **'Applications are paused for now. You can still look at jobs and go to jobs you have already booked.'**
  String get reliabPausedBodyNoDateBanner;

  /// No description provided for @reliabOlder.
  ///
  /// In en, this message translates to:
  /// **'Older events count less after 90 days.'**
  String get reliabOlder;

  /// No description provided for @reportMenuJob.
  ///
  /// In en, this message translates to:
  /// **'Report this job'**
  String get reportMenuJob;

  /// No description provided for @reportMenuEmployer.
  ///
  /// In en, this message translates to:
  /// **'Report this employer'**
  String get reportMenuEmployer;

  /// No description provided for @reportMenuPerson.
  ///
  /// In en, this message translates to:
  /// **'Report this person'**
  String get reportMenuPerson;

  /// No description provided for @reportMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options for {title}'**
  String reportMoreOptions(String title);

  /// No description provided for @reportTitleJob.
  ///
  /// In en, this message translates to:
  /// **'Report this job'**
  String get reportTitleJob;

  /// No description provided for @reportTitlePerson.
  ///
  /// In en, this message translates to:
  /// **'Report this person'**
  String get reportTitlePerson;

  /// No description provided for @reportHelp.
  ///
  /// In en, this message translates to:
  /// **'Pick the closest reason.'**
  String get reportHelp;

  /// No description provided for @reportReasonScam.
  ///
  /// In en, this message translates to:
  /// **'Looks like a scam'**
  String get reportReasonScam;

  /// No description provided for @reportReasonFee.
  ///
  /// In en, this message translates to:
  /// **'Asked for money'**
  String get reportReasonFee;

  /// No description provided for @reportReasonInappropriate.
  ///
  /// In en, this message translates to:
  /// **'Not appropriate'**
  String get reportReasonInappropriate;

  /// No description provided for @reportReasonUnderagePerson.
  ///
  /// In en, this message translates to:
  /// **'Someone looks under 18'**
  String get reportReasonUnderagePerson;

  /// No description provided for @reportReasonUnderageJob.
  ///
  /// In en, this message translates to:
  /// **'Asks for someone under 18'**
  String get reportReasonUnderageJob;

  /// No description provided for @reportReasonUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Did not pay'**
  String get reportReasonUnpaid;

  /// No description provided for @reportReasonOther.
  ///
  /// In en, this message translates to:
  /// **'Something else'**
  String get reportReasonOther;

  /// No description provided for @reportNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Anything to add? (optional)'**
  String get reportNoteLabel;

  /// No description provided for @reportNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Please leave out phone numbers. We remove them.'**
  String get reportNoteHint;

  /// No description provided for @reportNoteCount.
  ///
  /// In en, this message translates to:
  /// **'{count} of 300'**
  String reportNoteCount(int count);

  /// No description provided for @reportNoteLooksPhone.
  ///
  /// In en, this message translates to:
  /// **'That looks like a phone number. We will remove it.'**
  String get reportNoteLooksPhone;

  /// No description provided for @reportSend.
  ///
  /// In en, this message translates to:
  /// **'Send report'**
  String get reportSend;

  /// No description provided for @reportCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get reportCancel;

  /// No description provided for @reportDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Thank you. We have your report.'**
  String get reportDoneTitle;

  /// No description provided for @reportDoneBody.
  ///
  /// In en, this message translates to:
  /// **'We look at every report. We may not be able to tell you what we decide.'**
  String get reportDoneBody;

  /// No description provided for @reportBlockOfferPerson.
  ///
  /// In en, this message translates to:
  /// **'Block this person too?'**
  String get reportBlockOfferPerson;

  /// No description provided for @reportBlockOfferEmployer.
  ///
  /// In en, this message translates to:
  /// **'Block this employer too?'**
  String get reportBlockOfferEmployer;

  /// No description provided for @reportBlockOfferYes.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get reportBlockOfferYes;

  /// No description provided for @reportBlockOfferNo.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get reportBlockOfferNo;

  /// No description provided for @reportDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get reportDone;

  /// No description provided for @reportErrLimit.
  ///
  /// In en, this message translates to:
  /// **'You have sent many reports today. Try again tomorrow.'**
  String get reportErrLimit;

  /// No description provided for @reportContactLink.
  ///
  /// In en, this message translates to:
  /// **'Report a problem'**
  String get reportContactLink;

  /// No description provided for @paidReport.
  ///
  /// In en, this message translates to:
  /// **'Report this'**
  String get paidReport;

  /// No description provided for @paidNotYetClosedReport.
  ///
  /// In en, this message translates to:
  /// **'The call window has closed. If you are still not paid, you can report it.'**
  String get paidNotYetClosedReport;

  /// No description provided for @rateProblem.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong? You can report a problem.'**
  String get rateProblem;

  /// No description provided for @rateProblemButton.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get rateProblemButton;

  /// No description provided for @blockMenuPerson.
  ///
  /// In en, this message translates to:
  /// **'Block this person'**
  String get blockMenuPerson;

  /// No description provided for @blockMenuEmployer.
  ///
  /// In en, this message translates to:
  /// **'Block this employer'**
  String get blockMenuEmployer;

  /// No description provided for @blockTitle.
  ///
  /// In en, this message translates to:
  /// **'Block {name}?'**
  String blockTitle(String name);

  /// No description provided for @blockBody.
  ///
  /// In en, this message translates to:
  /// **'You will not see each other\'s jobs, applications or profile.'**
  String get blockBody;

  /// No description provided for @blockBody2.
  ///
  /// In en, this message translates to:
  /// **'Any application between you is cancelled. Phone numbers stop working between you, once any money owed is settled.'**
  String get blockBody2;

  /// No description provided for @blockBodySilent.
  ///
  /// In en, this message translates to:
  /// **'They will not be told that you blocked them.'**
  String get blockBodySilent;

  /// No description provided for @blockWorkerCancels.
  ///
  /// In en, this message translates to:
  /// **'This also cancels your booking. It counts the same as cancelling it yourself.'**
  String get blockWorkerCancels;

  /// No description provided for @blockWorkerNoRecord.
  ///
  /// In en, this message translates to:
  /// **'Nothing is recorded against you for this booking.'**
  String get blockWorkerNoRecord;

  /// No description provided for @blockBookingStarted.
  ///
  /// In en, this message translates to:
  /// **'This job has already started. The booking stays as it is.'**
  String get blockBookingStarted;

  /// No description provided for @blockWorkerEffectLoading.
  ///
  /// In en, this message translates to:
  /// **'Checking your booking'**
  String get blockWorkerEffectLoading;

  /// No description provided for @blockWorkerEffectFailed.
  ///
  /// In en, this message translates to:
  /// **'We could not check what this does to your booking. Try again.'**
  String get blockWorkerEffectFailed;

  /// No description provided for @blockOwesLine.
  ///
  /// In en, this message translates to:
  /// **'You have booked this worker. Blocking works like removing them, so the same cost applies.'**
  String get blockOwesLine;

  /// No description provided for @blockConfirm.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get blockConfirm;

  /// No description provided for @blockCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get blockCancel;

  /// No description provided for @blockDone.
  ///
  /// In en, this message translates to:
  /// **'{name} is blocked. You can undo this in Settings.'**
  String blockDone(String name);

  /// No description provided for @blockErrLimit.
  ///
  /// In en, this message translates to:
  /// **'You have blocked as many people as we allow. Unblock someone first.'**
  String get blockErrLimit;

  /// No description provided for @blockErr.
  ///
  /// In en, this message translates to:
  /// **'We could not block right now. Try again.'**
  String get blockErr;

  /// No description provided for @blockCostLoading.
  ///
  /// In en, this message translates to:
  /// **'Checking the cost'**
  String get blockCostLoading;

  /// No description provided for @blockCostFailed.
  ///
  /// In en, this message translates to:
  /// **'We could not check the cost. Try again.'**
  String get blockCostFailed;

  /// No description provided for @blockListTitle.
  ///
  /// In en, this message translates to:
  /// **'Blocked people'**
  String get blockListTitle;

  /// No description provided for @blockListEmployers.
  ///
  /// In en, this message translates to:
  /// **'Employers'**
  String get blockListEmployers;

  /// No description provided for @blockListWorkers.
  ///
  /// In en, this message translates to:
  /// **'Workers'**
  String get blockListWorkers;

  /// No description provided for @blockListRoleEmployer.
  ///
  /// In en, this message translates to:
  /// **'Employer'**
  String get blockListRoleEmployer;

  /// No description provided for @blockListRoleWorker.
  ///
  /// In en, this message translates to:
  /// **'Worker'**
  String get blockListRoleWorker;

  /// No description provided for @blockListOn.
  ///
  /// In en, this message translates to:
  /// **'Blocked {date}'**
  String blockListOn(String date);

  /// No description provided for @blockListUnblock.
  ///
  /// In en, this message translates to:
  /// **'Unblock'**
  String get blockListUnblock;

  /// No description provided for @blockListUnblockTitle.
  ///
  /// In en, this message translates to:
  /// **'Unblock {name}?'**
  String blockListUnblockTitle(String name);

  /// No description provided for @blockListUnblockBody.
  ///
  /// In en, this message translates to:
  /// **'You will see each other\'s jobs again. Applications we cancelled stay cancelled.'**
  String get blockListUnblockBody;

  /// No description provided for @blockListEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'You have not blocked anyone.'**
  String get blockListEmptyTitle;

  /// No description provided for @blockListEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'If someone bothers you, open their job or profile and tap the three dots.'**
  String get blockListEmptyBody;

  /// No description provided for @blockListLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load this list. Try again.'**
  String get blockListLoadFailed;

  /// No description provided for @blockListSpoken.
  ///
  /// In en, this message translates to:
  /// **'{name}, {role}, {when}. Unblock button.'**
  String blockListSpoken(String name, String role, String when);

  /// No description provided for @meBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked people'**
  String get meBlocked;

  /// No description provided for @legalDraftStrip.
  ///
  /// In en, this message translates to:
  /// **'Draft text. Not final.'**
  String get legalDraftStrip;

  /// No description provided for @legalTextStatus.
  ///
  /// In en, this message translates to:
  /// **'draft'**
  String get legalTextStatus;

  /// No description provided for @safetyHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'If you are in danger'**
  String get safetyHelpTitle;

  /// No description provided for @safetyHelpEmergency.
  ///
  /// In en, this message translates to:
  /// **'Call {number} now. It is free and works on every phone.'**
  String safetyHelpEmergency(String number);

  /// No description provided for @safetyHelpWomen.
  ///
  /// In en, this message translates to:
  /// **'Women\'s helpline {number}.'**
  String safetyHelpWomen(String number);

  /// No description provided for @safetyHelpChild.
  ///
  /// In en, this message translates to:
  /// **'Child helpline {number}.'**
  String safetyHelpChild(String number);

  /// No description provided for @safetyHelpCyber.
  ///
  /// In en, this message translates to:
  /// **'Cyber fraud, money lost online: {number}.'**
  String safetyHelpCyber(String number);

  /// No description provided for @safetyHelpCall.
  ///
  /// In en, this message translates to:
  /// **'Call {number}'**
  String safetyHelpCall(String number);

  /// No description provided for @safetyHelpCallSpoken.
  ///
  /// In en, this message translates to:
  /// **'Call {number}, button, opens the phone app'**
  String safetyHelpCallSpoken(String number);

  /// No description provided for @safetyHelpNote.
  ///
  /// In en, this message translates to:
  /// **'We are not an emergency service. We cannot send help to you.'**
  String get safetyHelpNote;

  /// No description provided for @safetyHelpUnchecked.
  ///
  /// In en, this message translates to:
  /// **'Test build only. These numbers have not been checked yet.'**
  String get safetyHelpUnchecked;

  /// No description provided for @safetyHelpNoDial.
  ///
  /// In en, this message translates to:
  /// **'Could not open the phone app. The number is {number}.'**
  String safetyHelpNoDial(String number);

  /// No description provided for @safetyTipsTitle.
  ///
  /// In en, this message translates to:
  /// **'Stay safe'**
  String get safetyTipsTitle;

  /// No description provided for @safetyTipPublic.
  ///
  /// In en, this message translates to:
  /// **'Meet in a public place the first time.'**
  String get safetyTipPublic;

  /// No description provided for @safetyTipFee.
  ///
  /// In en, this message translates to:
  /// **'Never pay money to get a job.'**
  String get safetyTipFee;

  /// No description provided for @safetyTipOtp.
  ///
  /// In en, this message translates to:
  /// **'Do not share your OTP code with anyone.'**
  String get safetyTipOtp;

  /// No description provided for @safetyTipTell.
  ///
  /// In en, this message translates to:
  /// **'Tell someone where you are going.'**
  String get safetyTipTell;

  /// No description provided for @reportNeedHelp.
  ///
  /// In en, this message translates to:
  /// **'Need help right now?'**
  String get reportNeedHelp;

  /// No description provided for @delRow.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get delRow;

  /// No description provided for @delTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account'**
  String get delTitle;

  /// No description provided for @delIntro.
  ///
  /// In en, this message translates to:
  /// **'Your account will close right away. Your details are deleted after 7 days. You can change your mind during those 7 days.'**
  String get delIntro;

  /// No description provided for @delGoneHeading.
  ///
  /// In en, this message translates to:
  /// **'What is deleted'**
  String get delGoneHeading;

  /// No description provided for @delGoneBody.
  ///
  /// In en, this message translates to:
  /// **'Your name, area, skills, business details and phone number. Your applications and jobs that are not finished.'**
  String get delGoneBody;

  /// No description provided for @delStaysHeading.
  ///
  /// In en, this message translates to:
  /// **'What stays'**
  String get delStaysHeading;

  /// No description provided for @delStaysRatings.
  ///
  /// In en, this message translates to:
  /// **'Ratings you gave and got stay, with your name removed.'**
  String get delStaysRatings;

  /// No description provided for @delStaysHash.
  ///
  /// In en, this message translates to:
  /// **'A short record that your number was used, so the number cannot start again with a clean history.'**
  String get delStaysHash;

  /// No description provided for @delStaysOwed.
  ///
  /// In en, this message translates to:
  /// **'Money owed for a late cancel stays on record until it is settled.'**
  String get delStaysOwed;

  /// No description provided for @delPrivacyLink.
  ///
  /// In en, this message translates to:
  /// **'Read the Privacy notice'**
  String get delPrivacyLink;

  /// No description provided for @delContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get delContinue;

  /// No description provided for @delKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep my account'**
  String get delKeep;

  /// No description provided for @delActiveTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You have 1 active job.} other{You have {count} active jobs.}}'**
  String delActiveTitle(int count);

  /// No description provided for @delActiveWorkerEarly.
  ///
  /// In en, this message translates to:
  /// **'Cancelled. Counts as an early cancel.'**
  String get delActiveWorkerEarly;

  /// No description provided for @delActiveWorkerLate.
  ///
  /// In en, this message translates to:
  /// **'Cancelled. Counts as a late cancel.'**
  String get delActiveWorkerLate;

  /// No description provided for @delActiveWorkerWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'Withdrawn.'**
  String get delActiveWorkerWithdrawn;

  /// No description provided for @delActiveEmployerFree.
  ///
  /// In en, this message translates to:
  /// **'No cost.'**
  String get delActiveEmployerFree;

  /// No description provided for @delActiveEmployerLogged.
  ///
  /// In en, this message translates to:
  /// **'Logged on your record.'**
  String get delActiveEmployerLogged;

  /// No description provided for @delActiveEmployerOwes25.
  ///
  /// In en, this message translates to:
  /// **'You owe each worker 25 percent of the day\'s pay, up to Rs {cap}.'**
  String delActiveEmployerOwes25(int cap);

  /// No description provided for @delActiveEmployerOwes50.
  ///
  /// In en, this message translates to:
  /// **'You owe each worker 50 percent of the day\'s pay, up to Rs {cap}.'**
  String delActiveEmployerOwes50(int cap);

  /// No description provided for @delActiveEmployerTotal.
  ///
  /// In en, this message translates to:
  /// **'You would owe about Rs {amount}.'**
  String delActiveEmployerTotal(int amount);

  /// No description provided for @delActiveLateNote.
  ///
  /// In en, this message translates to:
  /// **'The employer may not find someone in time.'**
  String get delActiveLateNote;

  /// No description provided for @delFinishFirst.
  ///
  /// In en, this message translates to:
  /// **'Finish or cancel my jobs first'**
  String get delFinishFirst;

  /// No description provided for @delOwedBlock.
  ///
  /// In en, this message translates to:
  /// **'You owe money to workers. Settle it first, then you can delete your account.'**
  String get delOwedBlock;

  /// No description provided for @delOwedSee.
  ///
  /// In en, this message translates to:
  /// **'See what I owe'**
  String get delOwedSee;

  /// No description provided for @delOtpTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm it is you'**
  String get delOtpTitle;

  /// No description provided for @delOtpBody.
  ///
  /// In en, this message translates to:
  /// **'We sent a code to the number ending {last}. Enter it to continue.'**
  String delOtpBody(String last);

  /// No description provided for @delOtpResend.
  ///
  /// In en, this message translates to:
  /// **'Send a new code'**
  String get delOtpResend;

  /// No description provided for @delOtpResendIn.
  ///
  /// In en, this message translates to:
  /// **'Send a new code in {seconds} s'**
  String delOtpResendIn(int seconds);

  /// No description provided for @delStep.
  ///
  /// In en, this message translates to:
  /// **'Step {n} of 3'**
  String delStep(int n);

  /// No description provided for @delStepSpoken.
  ///
  /// In en, this message translates to:
  /// **'Step {n} of 3, {name}'**
  String delStepSpoken(int n, String name);

  /// No description provided for @delErrCode.
  ///
  /// In en, this message translates to:
  /// **'That code is not right. Try again.'**
  String get delErrCode;

  /// No description provided for @delErrExpired.
  ///
  /// In en, this message translates to:
  /// **'That code has expired. Send a new one.'**
  String get delErrExpired;

  /// No description provided for @delErrLocked.
  ///
  /// In en, this message translates to:
  /// **'Too many tries. Wait 10 minutes and try again.'**
  String get delErrLocked;

  /// No description provided for @delErrChanged.
  ///
  /// In en, this message translates to:
  /// **'Your jobs changed. Check them and try again.'**
  String get delErrChanged;

  /// No description provided for @delConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete my account?'**
  String get delConfirmTitle;

  /// No description provided for @delConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This closes your account now and deletes your details on {date}.'**
  String delConfirmBody(String date);

  /// No description provided for @delConfirmButton.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get delConfirmButton;

  /// No description provided for @delClosedTitle.
  ///
  /// In en, this message translates to:
  /// **'Your account is closed.'**
  String get delClosedTitle;

  /// No description provided for @delClosedBody.
  ///
  /// In en, this message translates to:
  /// **'Your details will be deleted on {date}. To change your mind, log in with your number before then.'**
  String delClosedBody(String date);

  /// No description provided for @delGraceTitle.
  ///
  /// In en, this message translates to:
  /// **'Your account is closing.'**
  String get delGraceTitle;

  /// No description provided for @delGraceBody.
  ///
  /// In en, this message translates to:
  /// **'It will be deleted on {date}.'**
  String delGraceBody(String date);

  /// No description provided for @delGraceKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep my account'**
  String get delGraceKeep;

  /// No description provided for @delGraceLogout.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get delGraceLogout;

  /// No description provided for @delGraceNote.
  ///
  /// In en, this message translates to:
  /// **'Jobs and applications we cancelled stay cancelled.'**
  String get delGraceNote;

  /// No description provided for @delGraceKept.
  ///
  /// In en, this message translates to:
  /// **'Welcome back. Your account is open again.'**
  String get delGraceKept;

  /// No description provided for @contactPartyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'{name} cannot be reached right now. Try again later.'**
  String contactPartyUnavailable(String name);

  /// No description provided for @notifPartyOffTitle.
  ///
  /// In en, this message translates to:
  /// **'Employer cannot be reached'**
  String get notifPartyOffTitle;

  /// No description provided for @notifPartyOffBody.
  ///
  /// In en, this message translates to:
  /// **'You cannot call or message about {job} for now. We will tell you when that changes.'**
  String notifPartyOffBody(String job);

  /// No description provided for @notifPartyOnTitle.
  ///
  /// In en, this message translates to:
  /// **'Employer can be reached again'**
  String get notifPartyOnTitle;

  /// No description provided for @notifPartyOnBody.
  ///
  /// In en, this message translates to:
  /// **'You can call or message about {job} again.'**
  String notifPartyOnBody(String job);
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en'].contains(locale.languageCode);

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
