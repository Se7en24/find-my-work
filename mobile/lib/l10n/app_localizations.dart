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

  /// No description provided for @modeSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'How do you want to use {appName}?'**
  String modeSheetTitle(String appName);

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

  /// No description provided for @modeSwitchNote.
  ///
  /// In en, this message translates to:
  /// **'You can switch any time.'**
  String get modeSwitchNote;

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
  String whenSemantics(String day, String to, String from);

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

  /// No description provided for @filterThisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get filterThisWeek;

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

  /// No description provided for @snackDetailLater.
  ///
  /// In en, this message translates to:
  /// **'Job details come in a later slice.'**
  String get snackDetailLater;

  /// No description provided for @snackLater.
  ///
  /// In en, this message translates to:
  /// **'This screen is not built yet.'**
  String get snackLater;

  /// No description provided for @snackShellOnly.
  ///
  /// In en, this message translates to:
  /// **'This is the app shell. Nothing was posted.'**
  String get snackShellOnly;

  /// No description provided for @snackAccepted.
  ///
  /// In en, this message translates to:
  /// **'{name} accepted (shell only).'**
  String snackAccepted(String name);

  /// No description provided for @snackRejected.
  ///
  /// In en, this message translates to:
  /// **'{name} rejected (shell only).'**
  String snackRejected(String name);

  /// No description provided for @emptyFeedTitle.
  ///
  /// In en, this message translates to:
  /// **'No jobs match'**
  String get emptyFeedTitle;

  /// No description provided for @emptyFeedBody.
  ///
  /// In en, this message translates to:
  /// **'Try removing a filter.'**
  String get emptyFeedBody;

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

  /// No description provided for @emptyMyJobsTitle.
  ///
  /// In en, this message translates to:
  /// **'No jobs yet'**
  String get emptyMyJobsTitle;

  /// No description provided for @emptyMyJobsBody.
  ///
  /// In en, this message translates to:
  /// **'Jobs you apply for will show up here.'**
  String get emptyMyJobsBody;

  /// No description provided for @emptyMyJobsAction.
  ///
  /// In en, this message translates to:
  /// **'Find jobs'**
  String get emptyMyJobsAction;

  /// No description provided for @emptyAlertsTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing new'**
  String get emptyAlertsTitle;

  /// No description provided for @emptyAlertsBody.
  ///
  /// In en, this message translates to:
  /// **'We will tell you when something changes.'**
  String get emptyAlertsBody;

  /// No description provided for @emptyEmployerAlertsTitle.
  ///
  /// In en, this message translates to:
  /// **'No alerts yet'**
  String get emptyEmployerAlertsTitle;

  /// No description provided for @emptyEmployerAlertsBody.
  ///
  /// In en, this message translates to:
  /// **'You will see replies to your posts here.'**
  String get emptyEmployerAlertsBody;

  /// No description provided for @alertNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get alertNew;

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

  /// No description provided for @postsWaitingHeader.
  ///
  /// In en, this message translates to:
  /// **'Waiting for your reply: {title}'**
  String postsWaitingHeader(String title);

  /// No description provided for @postsConfirmedOf.
  ///
  /// In en, this message translates to:
  /// **'Confirmed {done} of {total}'**
  String postsConfirmedOf(int done, int total);

  /// No description provided for @postsPendingCount.
  ///
  /// In en, this message translates to:
  /// **'{count} waiting'**
  String postsPendingCount(int count);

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

  /// No description provided for @applicantLocked.
  ///
  /// In en, this message translates to:
  /// **'Number opens when they say yes'**
  String get applicantLocked;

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

  /// No description provided for @postJobTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Waiter / server'**
  String get postJobTitleHint;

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
  /// **'You have reached the limit of {total} people for new employers'**
  String postCapReached(int total);

  /// No description provided for @postBackupsAutoNote.
  ///
  /// In en, this message translates to:
  /// **'Backups set to 0: new employers can book {total} people in total'**
  String postBackupsAutoNote(int total);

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

  /// No description provided for @otpError.
  ///
  /// In en, this message translates to:
  /// **'That code is not right. Try again.'**
  String get otpError;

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

  /// No description provided for @galleryGreyedReason.
  ///
  /// In en, this message translates to:
  /// **'Starts within 24 hours. Not open to you right now'**
  String get galleryGreyedReason;

  /// No description provided for @galleryApplicantCard.
  ///
  /// In en, this message translates to:
  /// **'Applicant card'**
  String get galleryApplicantCard;

  /// No description provided for @galleryAcceptDisabled.
  ///
  /// In en, this message translates to:
  /// **'Spots and backups are full'**
  String get galleryAcceptDisabled;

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

  /// No description provided for @galleryAlertRows.
  ///
  /// In en, this message translates to:
  /// **'Alert rows'**
  String get galleryAlertRows;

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
