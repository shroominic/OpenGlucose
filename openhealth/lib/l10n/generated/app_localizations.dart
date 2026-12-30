import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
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
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
    Locale('es'),
    Locale('de'),
    Locale('fr'),
  ];

  /// No description provided for @eraseLocal.
  ///
  /// In en, this message translates to:
  /// **'Delete local data'**
  String get eraseLocal;

  /// No description provided for @eraseRetention.
  ///
  /// In en, this message translates to:
  /// **'Data stays on this device until you remove it.'**
  String get eraseRetention;

  /// No description provided for @eraseScope.
  ///
  /// In en, this message translates to:
  /// **'Permanently delete all sensor history, Log entries, AI summaries, keys and settings on this device. The sensor stays paired. Copies in health apps, exports, backups and other devices remain.'**
  String get eraseScope;

  /// No description provided for @eraseAndroid.
  ///
  /// In en, this message translates to:
  /// **'Android will close the app and reset its permissions.'**
  String get eraseAndroid;

  /// No description provided for @eraseApple.
  ///
  /// In en, this message translates to:
  /// **'Deletion runs when you quit and reopen the app.'**
  String get eraseApple;

  /// No description provided for @eraseConsent.
  ///
  /// In en, this message translates to:
  /// **'I understand this cannot be undone.'**
  String get eraseConsent;

  /// No description provided for @eraseConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete all local data'**
  String get eraseConfirm;

  /// No description provided for @eraseFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t start deletion. Finish any sensor transfer or health export and try again.'**
  String get eraseFailed;

  /// No description provided for @eraseRestart.
  ///
  /// In en, this message translates to:
  /// **'Deletion requested. Fully quit OpenGlucose and reopen it to finish.'**
  String get eraseRestart;

  /// No description provided for @eraseIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Deletion is incomplete. Unlock this device and try again.'**
  String get eraseIncomplete;

  /// No description provided for @healthSleepGaps.
  ///
  /// In en, this message translates to:
  /// **'Gaps'**
  String get healthSleepGaps;

  /// No description provided for @journalDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get journalDuration;

  /// No description provided for @peakMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get peakMore;

  /// No description provided for @peakLess.
  ///
  /// In en, this message translates to:
  /// **'Fewer options'**
  String get peakLess;

  /// No description provided for @peakMatchTime.
  ///
  /// In en, this message translates to:
  /// **'Choose a time closer to this rise.'**
  String get peakMatchTime;

  /// No description provided for @apkCheck.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get apkCheck;

  /// No description provided for @apkOffer.
  ///
  /// In en, this message translates to:
  /// **'Download the update from GitHub ({mb} MB)?'**
  String apkOffer(int mb);

  /// No description provided for @apkAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow installs from OpenGlucose in Android settings to continue.'**
  String get apkAllow;

  /// No description provided for @apkCurrent.
  ///
  /// In en, this message translates to:
  /// **'OpenGlucose is up to date.'**
  String get apkCurrent;

  /// No description provided for @apkDenied.
  ///
  /// In en, this message translates to:
  /// **'Installation is off for OpenGlucose. Tap Update to allow it.'**
  String get apkDenied;

  /// No description provided for @apkCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t check GitHub for updates.'**
  String get apkCheckFailed;

  /// No description provided for @apkFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t complete the update. Your current app is unchanged.'**
  String get apkFailed;

  /// No description provided for @apkDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading · {percent}%'**
  String apkDownloading(int percent);

  /// No description provided for @apkVerifying.
  ///
  /// In en, this message translates to:
  /// **'Verifying update…'**
  String get apkVerifying;

  /// No description provided for @apkAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Check GitHub daily'**
  String get apkAutomatic;

  /// No description provided for @apkUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get apkUpdate;

  /// No description provided for @apkLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get apkLater;

  /// No description provided for @sensorEnterSerial.
  ///
  /// In en, this message translates to:
  /// **'Enter serial number'**
  String get sensorEnterSerial;

  /// No description provided for @sensorSerialHint.
  ///
  /// In en, this message translates to:
  /// **'10 letters or digits'**
  String get sensorSerialHint;

  /// No description provided for @sensorPickLabel.
  ///
  /// In en, this message translates to:
  /// **'Choose photo'**
  String get sensorPickLabel;

  /// No description provided for @sensorPhotoFailed.
  ///
  /// In en, this message translates to:
  /// **'Choose a photo with one package code or enter the serial number.'**
  String get sensorPhotoFailed;

  /// No description provided for @sensorKnown.
  ///
  /// In en, this message translates to:
  /// **'Previously connected'**
  String get sensorKnown;

  /// No description provided for @sensorLocalPair.
  ///
  /// In en, this message translates to:
  /// **'Paired with this phone'**
  String get sensorLocalPair;

  /// No description provided for @sensorLocalConnection.
  ///
  /// In en, this message translates to:
  /// **'Connected to this device'**
  String get sensorLocalConnection;

  /// No description provided for @sensorUnavailableNow.
  ///
  /// In en, this message translates to:
  /// **'Unavailable right now'**
  String get sensorUnavailableNow;

  /// No description provided for @sensorUnknownSerial.
  ///
  /// In en, this message translates to:
  /// **'Serial number unavailable'**
  String get sensorUnknownSerial;

  /// No description provided for @sensorMatchOptions.
  ///
  /// In en, this message translates to:
  /// **'Enter the full serial number or use a label photo.'**
  String get sensorMatchOptions;

  /// No description provided for @sensorShowSerial.
  ///
  /// In en, this message translates to:
  /// **'Show serial number'**
  String get sensorShowSerial;

  /// No description provided for @sensorHideSerial.
  ///
  /// In en, this message translates to:
  /// **'Hide serial number'**
  String get sensorHideSerial;

  /// No description provided for @experimentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Experiments'**
  String get experimentsTitle;

  /// No description provided for @experimentsGuided.
  ///
  /// In en, this message translates to:
  /// **'Guided experiments'**
  String get experimentsGuided;

  /// No description provided for @experimentsPreferenceHint.
  ///
  /// In en, this message translates to:
  /// **'Compare meals or try a walk after lunch. Start in Trends.'**
  String get experimentsPreferenceHint;

  /// No description provided for @experimentsDisableHint.
  ///
  /// In en, this message translates to:
  /// **'Turning this off pauses guidance and cancels reminders. Your log entries stay in place.'**
  String get experimentsDisableHint;

  /// No description provided for @experimentsPreferenceError.
  ///
  /// In en, this message translates to:
  /// **'Could not save this choice. Try again.'**
  String get experimentsPreferenceError;

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'OpenGlucose'**
  String get appTitle;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saveSettings.
  ///
  /// In en, this message translates to:
  /// **'Save settings'**
  String get saveSettings;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @connect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get connect;

  /// No description provided for @disconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get disconnect;

  /// No description provided for @disconnectSummary.
  ///
  /// In en, this message translates to:
  /// **'Stop live readings and keep the Bluetooth pairing.'**
  String get disconnectSummary;

  /// No description provided for @disconnectSensorQuestion.
  ///
  /// In en, this message translates to:
  /// **'Disconnect this sensor?'**
  String get disconnectSensorQuestion;

  /// No description provided for @disconnectSensorDescription.
  ///
  /// In en, this message translates to:
  /// **'OpenGlucose will stop receiving readings and won’t reconnect automatically. Your Bluetooth pairing and saved readings stay on this device.'**
  String get disconnectSensorDescription;

  /// No description provided for @sensorMoveGuide.
  ///
  /// In en, this message translates to:
  /// **'Switching devices'**
  String get sensorMoveGuide;

  /// No description provided for @sensorMoveBusy.
  ///
  /// In en, this message translates to:
  /// **'Checking the sensor. Keep it nearby.'**
  String get sensorMoveBusy;

  /// No description provided for @moveSensorSummary.
  ///
  /// In en, this message translates to:
  /// **'Unpair and disconnect so you can set up the sensor on another device.'**
  String get moveSensorSummary;

  /// No description provided for @moveDeviceUnsupported.
  ///
  /// In en, this message translates to:
  /// **'OpenGlucose can’t remove the pairing on this device. Disconnect leaves the sensor paired.'**
  String get moveDeviceUnsupported;

  /// No description provided for @sensorSessionChanged.
  ///
  /// In en, this message translates to:
  /// **'The connection changed. Review the current sensor and try again.'**
  String get sensorSessionChanged;

  /// No description provided for @moveHistoryLocal.
  ///
  /// In en, this message translates to:
  /// **'Saved readings stay on this device. Your new device syncs the readings still stored on the sensor.'**
  String get moveHistoryLocal;

  /// No description provided for @removeAllSensorPairings.
  ///
  /// In en, this message translates to:
  /// **'Remove all pairings'**
  String get removeAllSensorPairings;

  /// No description provided for @unpairAppleCleanup.
  ///
  /// In en, this message translates to:
  /// **'If the sensor is still listed as paired in this device’s Bluetooth settings, choose “Forget This Device”.'**
  String get unpairAppleCleanup;

  /// No description provided for @unpairAppleDescription.
  ///
  /// In en, this message translates to:
  /// **'The sensor will remove only this device’s pairing and disconnect. The sensor session continues. Keep the sensor nearby. Do not retry if an error appears.'**
  String get unpairAppleDescription;

  /// No description provided for @unpairAccepted.
  ///
  /// In en, this message translates to:
  /// **'Sensor disconnected'**
  String get unpairAccepted;

  /// No description provided for @unpairCleanupLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get unpairCleanupLater;

  /// No description provided for @moveDestination.
  ///
  /// In en, this message translates to:
  /// **'On the new device, open OpenGlucose and select “Find my sensor”.'**
  String get moveDestination;

  /// No description provided for @moveMatchSensor.
  ///
  /// In en, this message translates to:
  /// **'Match the sensor to its package label, then select “Connect”.'**
  String get moveMatchSensor;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @scanAgain.
  ///
  /// In en, this message translates to:
  /// **'Scan again'**
  String get scanAgain;

  /// No description provided for @findMySensor.
  ///
  /// In en, this message translates to:
  /// **'Find my sensor'**
  String get findMySensor;

  /// No description provided for @scanning.
  ///
  /// In en, this message translates to:
  /// **'Scanning…'**
  String get scanning;

  /// No description provided for @signalWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak Bluetooth signal'**
  String get signalWeak;

  /// No description provided for @signalFair.
  ///
  /// In en, this message translates to:
  /// **'Fair Bluetooth signal'**
  String get signalFair;

  /// No description provided for @signalGood.
  ///
  /// In en, this message translates to:
  /// **'Good Bluetooth signal'**
  String get signalGood;

  /// No description provided for @signalStrong.
  ///
  /// In en, this message translates to:
  /// **'Strong Bluetooth signal'**
  String get signalStrong;

  /// No description provided for @signalUnknown.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth signal unavailable'**
  String get signalUnknown;

  /// No description provided for @scanReadyHint.
  ///
  /// In en, this message translates to:
  /// **'Keep your sensor nearby and turn on Bluetooth.'**
  String get scanReadyHint;

  /// No description provided for @scanMatchHint.
  ///
  /// In en, this message translates to:
  /// **'Check the last four characters against the label on your sensor or its packaging.'**
  String get scanMatchHint;

  /// No description provided for @scanOtherDevices.
  ///
  /// In en, this message translates to:
  /// **'Other devices'**
  String get scanOtherDevices;

  /// No description provided for @nearbySensors.
  ///
  /// In en, this message translates to:
  /// **'Nearby sensors'**
  String get nearbySensors;

  /// No description provided for @sensorsFound.
  ///
  /// In en, this message translates to:
  /// **'{count} found'**
  String sensorsFound(int count);

  /// No description provided for @noSensorsFound.
  ///
  /// In en, this message translates to:
  /// **'No sensors found yet. Move closer to your sensor and try again.'**
  String get noSensorsFound;

  /// No description provided for @exploreSampleData.
  ///
  /// In en, this message translates to:
  /// **'Explore sample data'**
  String get exploreSampleData;

  /// No description provided for @sampleDataNotSensor.
  ///
  /// In en, this message translates to:
  /// **'Sample data — not from a sensor'**
  String get sampleDataNotSensor;

  /// No description provided for @sensor.
  ///
  /// In en, this message translates to:
  /// **'Sensor'**
  String get sensor;

  /// No description provided for @sensors.
  ///
  /// In en, this message translates to:
  /// **'Sensors'**
  String get sensors;

  /// No description provided for @currentSensor.
  ///
  /// In en, this message translates to:
  /// **'Current sensor'**
  String get currentSensor;

  /// No description provided for @connectSensor.
  ///
  /// In en, this message translates to:
  /// **'Connect a sensor'**
  String get connectSensor;

  /// No description provided for @sensorCompatibility.
  ///
  /// In en, this message translates to:
  /// **'Sensor compatibility'**
  String get sensorCompatibility;

  /// No description provided for @sensorRevisionUnsupported.
  ///
  /// In en, this message translates to:
  /// **'OpenGlucose could not verify this sensor version. Check Sensor compatibility before connecting again.'**
  String get sensorRevisionUnsupported;

  /// No description provided for @sensorGuideSearch.
  ///
  /// In en, this message translates to:
  /// **'Search by brand or model'**
  String get sensorGuideSearch;

  /// No description provided for @sensorGuideEmpty.
  ///
  /// In en, this message translates to:
  /// **'No match in this guide. Try the brand name on the box.'**
  String get sensorGuideEmpty;

  /// No description provided for @sensorGuideLive.
  ///
  /// In en, this message translates to:
  /// **'Readings and history'**
  String get sensorGuideLive;

  /// No description provided for @sensorGuideLiveDetails.
  ///
  /// In en, this message translates to:
  /// **'Connect one sensor at a time. Past sessions stay in the sensor archive.'**
  String get sensorGuideLiveDetails;

  /// No description provided for @sensorGuideCheck.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth check only'**
  String get sensorGuideCheck;

  /// No description provided for @sensorGuideCheckDetails.
  ///
  /// In en, this message translates to:
  /// **'With your permission, the app checks Bluetooth services and disconnects. No glucose readings or history.'**
  String get sensorGuideCheckDetails;

  /// No description provided for @sensorGuideDiscovery.
  ///
  /// In en, this message translates to:
  /// **'Discovery only'**
  String get sensorGuideDiscovery;

  /// No description provided for @sensorGuideDiscoveryDetails.
  ///
  /// In en, this message translates to:
  /// **'A scan can suggest the sensor family. It cannot identify the generation, connect or read glucose.'**
  String get sensorGuideDiscoveryDetails;

  /// No description provided for @sensorGuidePlatforms.
  ///
  /// In en, this message translates to:
  /// **'Device requirements'**
  String get sensorGuidePlatforms;

  /// No description provided for @sensorGuideRequirements.
  ///
  /// In en, this message translates to:
  /// **'Android 8+, iOS or iPadOS 14+, or a Mac with Apple silicon. We recommend macOS 13 or later. Compatibility with macOS 11 and 12 is unverified.'**
  String get sensorGuideRequirements;

  /// No description provided for @sensorGuideVariants.
  ///
  /// In en, this message translates to:
  /// **'Support varies by model, region and firmware. Finding a sensor in a scan does not confirm compatibility.'**
  String get sensorGuideVariants;

  /// No description provided for @sensorGuideSample.
  ///
  /// In en, this message translates to:
  /// **'This demo uses sample data and cannot connect to a physical sensor.'**
  String get sensorGuideSample;

  /// No description provided for @sensorArchive.
  ///
  /// In en, this message translates to:
  /// **'Sensor archive'**
  String get sensorArchive;

  /// No description provided for @glucoseAndDisplay.
  ///
  /// In en, this message translates to:
  /// **'Glucose & display'**
  String get glucoseAndDisplay;

  /// No description provided for @appleHealth.
  ///
  /// In en, this message translates to:
  /// **'Apple Health'**
  String get appleHealth;

  /// No description provided for @privacyAndData.
  ///
  /// In en, this message translates to:
  /// **'Privacy & data'**
  String get privacyAndData;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicy;

  /// No description provided for @contactSupport.
  ///
  /// In en, this message translates to:
  /// **'Contact support'**
  String get contactSupport;

  /// No description provided for @supportPrivacyHint.
  ///
  /// In en, this message translates to:
  /// **'Report problems on GitHub. Issues are public. Leave out health data and device details.'**
  String get supportPrivacyHint;

  /// No description provided for @aboutOpenGlucose.
  ///
  /// In en, this message translates to:
  /// **'About OpenGlucose'**
  String get aboutOpenGlucose;

  /// No description provided for @advanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get advanced;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @appLanguage.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get appLanguage;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'Follow device language'**
  String get languageSystem;

  /// No description provided for @languageSystemDescription.
  ///
  /// In en, this message translates to:
  /// **'Uses the first supported device language. Defaults to English.'**
  String get languageSystemDescription;

  /// No description provided for @languageSpanish.
  ///
  /// In en, this message translates to:
  /// **'Spanish'**
  String get languageSpanish;

  /// No description provided for @languageGerman.
  ///
  /// In en, this message translates to:
  /// **'German'**
  String get languageGerman;

  /// No description provided for @languageFrench.
  ///
  /// In en, this message translates to:
  /// **'French'**
  String get languageFrench;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageSimplifiedChinese.
  ///
  /// In en, this message translates to:
  /// **'Simplified Chinese'**
  String get languageSimplifiedChinese;

  /// No description provided for @languageSimplifiedChineseNative.
  ///
  /// In en, this message translates to:
  /// **'简体中文'**
  String get languageSimplifiedChineseNative;

  /// No description provided for @languageCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current: {language}'**
  String languageCurrent(String language);

  /// No description provided for @languageChangeDescription.
  ///
  /// In en, this message translates to:
  /// **'Choose the language used throughout OpenGlucose. This does not change your sensor data.'**
  String get languageChangeDescription;

  /// No description provided for @sensorStatusSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Status, life, identity, and connection'**
  String get sensorStatusSubtitle;

  /// No description provided for @noSensorActive.
  ///
  /// In en, this message translates to:
  /// **'No sensor is active'**
  String get noSensorActive;

  /// No description provided for @sensorArchiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Previous sensor sessions and exports'**
  String get sensorArchiveSubtitle;

  /// No description provided for @displaySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Units, reference range and chart style'**
  String get displaySubtitle;

  /// No description provided for @appleHealthSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sleep, food, workouts and glucose export'**
  String get appleHealthSubtitle;

  /// No description provided for @privacySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Local storage and retention'**
  String get privacySubtitle;

  /// No description provided for @aboutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Version, purpose, and open-source project'**
  String get aboutSubtitle;

  /// No description provided for @advancedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics and developer tools'**
  String get advancedSubtitle;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @noPostWarmupHistory.
  ///
  /// In en, this message translates to:
  /// **'No readings after warmup yet.'**
  String get noPostWarmupHistory;

  /// No description provided for @syncingSensorHistory.
  ///
  /// In en, this message translates to:
  /// **'Syncing sensor history…'**
  String get syncingSensorHistory;

  /// No description provided for @patterns.
  ///
  /// In en, this message translates to:
  /// **'Patterns'**
  String get patterns;

  /// No description provided for @weeklyRecap.
  ///
  /// In en, this message translates to:
  /// **'Weekly recap'**
  String get weeklyRecap;

  /// No description provided for @viewWeeklyRecap.
  ///
  /// In en, this message translates to:
  /// **'View weekly recap'**
  String get viewWeeklyRecap;

  /// No description provided for @latestReadingAt.
  ///
  /// In en, this message translates to:
  /// **'Latest reading at {time}'**
  String latestReadingAt(String time);

  /// No description provided for @connectionDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Connection diagnostics'**
  String get connectionDiagnostics;

  /// No description provided for @diagnosticScan.
  ///
  /// In en, this message translates to:
  /// **'Sensor search'**
  String get diagnosticScan;

  /// No description provided for @diagnosticConnect.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth connection'**
  String get diagnosticConnect;

  /// No description provided for @diagnosticPair.
  ///
  /// In en, this message translates to:
  /// **'Pairing'**
  String get diagnosticPair;

  /// No description provided for @diagnosticServices.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth service check'**
  String get diagnosticServices;

  /// No description provided for @diagnosticUpdates.
  ///
  /// In en, this message translates to:
  /// **'Live update setup'**
  String get diagnosticUpdates;

  /// No description provided for @diagnosticVerify.
  ///
  /// In en, this message translates to:
  /// **'Sensor identification'**
  String get diagnosticVerify;

  /// No description provided for @diagnosticSetup.
  ///
  /// In en, this message translates to:
  /// **'Sensor setup'**
  String get diagnosticSetup;

  /// No description provided for @diagnosticHistory.
  ///
  /// In en, this message translates to:
  /// **'History sync'**
  String get diagnosticHistory;

  /// No description provided for @diagnosticPairIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Pairing incomplete'**
  String get diagnosticPairIncomplete;

  /// No description provided for @diagnosticTimeout.
  ///
  /// In en, this message translates to:
  /// **'Timed out'**
  String get diagnosticTimeout;

  /// No description provided for @diagnosticInUse.
  ///
  /// In en, this message translates to:
  /// **'Sensor may be in use'**
  String get diagnosticInUse;

  /// No description provided for @diagnosticIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t finish this step'**
  String get diagnosticIncomplete;

  /// No description provided for @diagnosticWorking.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get diagnosticWorking;

  /// No description provided for @diagnosticAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow OpenGlucose to use Bluetooth in system settings. On Android, check Nearby devices or Location permissions too.'**
  String get diagnosticAllow;

  /// No description provided for @diagnosticEnable.
  ///
  /// In en, this message translates to:
  /// **'Check that Bluetooth is on in system settings. Keep the sensor nearby and try again.'**
  String get diagnosticEnable;

  /// No description provided for @diagnosticPairHelp.
  ///
  /// In en, this message translates to:
  /// **'Keep the sensor nearby. Check whether another device is connected. Accept a pairing request only for your own sensor.'**
  String get diagnosticPairHelp;

  /// No description provided for @diagnosticWait.
  ///
  /// In en, this message translates to:
  /// **'Keep OpenGlucose open and stay near the sensor until this step finishes.'**
  String get diagnosticWait;

  /// No description provided for @diagnosticRetry.
  ///
  /// In en, this message translates to:
  /// **'Bring the sensor closer and check for another connected device. If the problem continues, copy the summary for support. Do not reset an active sensor.'**
  String get diagnosticRetry;

  /// No description provided for @diagnosticPreview.
  ///
  /// In en, this message translates to:
  /// **'Support summary'**
  String get diagnosticPreview;

  /// No description provided for @diagnosticPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Only the text above goes to your clipboard. It excludes readings and device IDs. Nothing is sent automatically.'**
  String get diagnosticPrivacy;

  /// No description provided for @diagnosticCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy summary'**
  String get diagnosticCopy;

  /// No description provided for @diagnosticCopied.
  ///
  /// In en, this message translates to:
  /// **'Summary copied'**
  String get diagnosticCopied;

  /// No description provided for @diagnosticCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t copy the summary. Check clipboard access and try again.'**
  String get diagnosticCopyFailed;

  /// No description provided for @supportCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Support code copied'**
  String get supportCodeCopied;

  /// No description provided for @copySupportCode.
  ///
  /// In en, this message translates to:
  /// **'Copy support code'**
  String get copySupportCode;

  /// No description provided for @chooseAnotherSensor.
  ///
  /// In en, this message translates to:
  /// **'Choose another sensor'**
  String get chooseAnotherSensor;

  /// No description provided for @reviewMove.
  ///
  /// In en, this message translates to:
  /// **'Review unpairing'**
  String get reviewMove;

  /// No description provided for @moveNeedsSupport.
  ///
  /// In en, this message translates to:
  /// **'Unpairing needs support'**
  String get moveNeedsSupport;

  /// No description provided for @moveSensorToAnotherPhone.
  ///
  /// In en, this message translates to:
  /// **'Unpair sensor'**
  String get moveSensorToAnotherPhone;

  /// No description provided for @sensorDetails.
  ///
  /// In en, this message translates to:
  /// **'Sensor details'**
  String get sensorDetails;

  /// No description provided for @sensorAmbiguous.
  ///
  /// In en, this message translates to:
  /// **'We can’t identify this sensor uniquely. Move away from other sensors and scan again.'**
  String get sensorAmbiguous;

  /// No description provided for @sensorScanExpired.
  ///
  /// In en, this message translates to:
  /// **'These results are out of date. Scan again.'**
  String get sensorScanExpired;

  /// No description provided for @serial.
  ///
  /// In en, this message translates to:
  /// **'Serial'**
  String get serial;

  /// No description provided for @model.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get model;

  /// No description provided for @firmware.
  ///
  /// In en, this message translates to:
  /// **'Firmware'**
  String get firmware;

  /// No description provided for @sensorSoftware.
  ///
  /// In en, this message translates to:
  /// **'Software'**
  String get sensorSoftware;

  /// No description provided for @sensorHardware.
  ///
  /// In en, this message translates to:
  /// **'Hardware'**
  String get sensorHardware;

  /// No description provided for @sensorRegion.
  ///
  /// In en, this message translates to:
  /// **'Sensor region'**
  String get sensorRegion;

  /// No description provided for @sensorStart.
  ///
  /// In en, this message translates to:
  /// **'Sensor start'**
  String get sensorStart;

  /// No description provided for @readingCount.
  ///
  /// In en, this message translates to:
  /// **'{count} {count, plural, one{reading} other{readings}}'**
  String readingCount(int count);

  /// No description provided for @showGlucoseInLiveNotification.
  ///
  /// In en, this message translates to:
  /// **'Show glucose in live notification'**
  String get showGlucoseInLiveNotification;

  /// No description provided for @showGlucoseInLiveNotificationDescription.
  ///
  /// In en, this message translates to:
  /// **'Allows glucose values, trends, and update times to appear in the Android live notification or iOS Live Activity. Anyone who can view your lock screen may see this health data.'**
  String get showGlucoseInLiveNotificationDescription;

  /// No description provided for @showSampleDashboard.
  ///
  /// In en, this message translates to:
  /// **'Open sample dashboard'**
  String get showSampleDashboard;

  /// No description provided for @sampleDashboard.
  ///
  /// In en, this message translates to:
  /// **'Sample dashboard'**
  String get sampleDashboard;

  /// No description provided for @openSampleWeeklyRecap.
  ///
  /// In en, this message translates to:
  /// **'Open sample weekly recap'**
  String get openSampleWeeklyRecap;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to OpenGlucose'**
  String get welcomeTitle;

  /// No description provided for @welcomeBody.
  ///
  /// In en, this message translates to:
  /// **'An open-source, local-first way to watch your glucose. Built for wellness, sport and self-experimentation — not as a medical device.'**
  String get welcomeBody;

  /// No description provided for @storedLocallyTitle.
  ///
  /// In en, this message translates to:
  /// **'Stored locally by default'**
  String get storedLocallyTitle;

  /// No description provided for @storedLocallyBody.
  ///
  /// In en, this message translates to:
  /// **'History is stored on this device. You choose whether to export data or enable integrations and AI features.'**
  String get storedLocallyBody;

  /// No description provided for @openSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Open source & hackable'**
  String get openSourceTitle;

  /// No description provided for @openSourceBody.
  ///
  /// In en, this message translates to:
  /// **'MIT-licensed. Inspect it, extend it, make it yours.'**
  String get openSourceBody;

  /// No description provided for @wellnessDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'OpenGlucose is for wellness only. Check readings with the manufacturer’s app and consult a doctor before making medical decisions. Never use this app for dosing, treatment or emergencies.'**
  String get wellnessDisclaimer;

  /// No description provided for @howItWorksTitle.
  ///
  /// In en, this message translates to:
  /// **'How it works'**
  String get howItWorksTitle;

  /// No description provided for @howItWorksBody.
  ///
  /// In en, this message translates to:
  /// **'Connect a supported sensor over Bluetooth. OpenGlucose shows each reading as it arrives.'**
  String get howItWorksBody;

  /// No description provided for @applySensorTitle.
  ///
  /// In en, this message translates to:
  /// **'Apply the sensor'**
  String get applySensorTitle;

  /// No description provided for @applySensorBody.
  ///
  /// In en, this message translates to:
  /// **'Follow the instructions that came with your sensor.'**
  String get applySensorBody;

  /// No description provided for @warmupTitle.
  ///
  /// In en, this message translates to:
  /// **'Sensor warmup'**
  String get warmupTitle;

  /// No description provided for @warmupBody.
  ///
  /// In en, this message translates to:
  /// **'Some sensors need time to warm up before the first reading.'**
  String get warmupBody;

  /// No description provided for @readingEveryMinuteTitle.
  ///
  /// In en, this message translates to:
  /// **'Live readings'**
  String get readingEveryMinuteTitle;

  /// No description provided for @readingEveryMinuteBody.
  ///
  /// In en, this message translates to:
  /// **'Your sensor determines how often readings arrive.'**
  String get readingEveryMinuteBody;

  /// No description provided for @targetRangeTitle.
  ///
  /// In en, this message translates to:
  /// **'Set your reference range'**
  String get targetRangeTitle;

  /// No description provided for @targetRangeBody.
  ///
  /// In en, this message translates to:
  /// **'The chart and Trends use this range. You can change it any time in Settings.'**
  String get targetRangeBody;

  /// No description provided for @targetRangeHint.
  ///
  /// In en, this message translates to:
  /// **'The default display range is 70–120 mg/dL (3.9–6.7 mmol/L).'**
  String get targetRangeHint;

  /// No description provided for @readyTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re all set'**
  String get readyTitle;

  /// No description provided for @readyBody.
  ///
  /// In en, this message translates to:
  /// **'Keep your sensor nearby. Choose Connect next to a supported sensor in the Bluetooth results.'**
  String get readyBody;

  /// No description provided for @turnOnBluetoothTitle.
  ///
  /// In en, this message translates to:
  /// **'Turn on Bluetooth'**
  String get turnOnBluetoothTitle;

  /// No description provided for @turnOnBluetoothBody.
  ///
  /// In en, this message translates to:
  /// **'Keep your phone close to the sensor while it pairs.'**
  String get turnOnBluetoothBody;

  /// No description provided for @watchItComeAliveTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch it come alive'**
  String get watchItComeAliveTitle;

  /// No description provided for @watchItComeAliveBody.
  ///
  /// In en, this message translates to:
  /// **'The chart updates as readings arrive.'**
  String get watchItComeAliveBody;

  /// No description provided for @connectMySensor.
  ///
  /// In en, this message translates to:
  /// **'Connect my sensor'**
  String get connectMySensor;

  /// No description provided for @lifeRemainingUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Life remaining unavailable'**
  String get lifeRemainingUnavailable;

  /// No description provided for @sensorExpired.
  ///
  /// In en, this message translates to:
  /// **'Sensor expired'**
  String get sensorExpired;

  /// No description provided for @hoursLeft.
  ///
  /// In en, this message translates to:
  /// **'{count} {count, plural, one{hour} other{hours}} left'**
  String hoursLeft(int count);

  /// No description provided for @daysLeft.
  ///
  /// In en, this message translates to:
  /// **'{count} {count, plural, one{day} other{days}} left'**
  String daysLeft(int count);

  /// No description provided for @minutesShort.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get minutesShort;

  /// No description provided for @waitingForFirstReading.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the first reading'**
  String get waitingForFirstReading;

  /// No description provided for @warmingUp.
  ///
  /// In en, this message translates to:
  /// **'Warming up'**
  String get warmingUp;

  /// No description provided for @warmupComplete.
  ///
  /// In en, this message translates to:
  /// **'Warmup complete'**
  String get warmupComplete;

  /// No description provided for @warmup.
  ///
  /// In en, this message translates to:
  /// **'Warmup'**
  String get warmup;

  /// No description provided for @waiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get waiting;

  /// No description provided for @notSyncedYet.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get notSyncedYet;

  /// No description provided for @syncedJustNow.
  ///
  /// In en, this message translates to:
  /// **'Synced just now'**
  String get syncedJustNow;

  /// No description provided for @syncedMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'Synced {count} min ago'**
  String syncedMinutesAgo(int count);

  /// No description provided for @syncedHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'Synced {count} {count, plural, one{hour} other{hours}} ago'**
  String syncedHoursAgo(int count);

  /// No description provided for @syncedDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'Synced {count} {count, plural, one{day} other{days}} ago'**
  String syncedDaysAgo(int count);

  /// No description provided for @stageError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get stageError;

  /// No description provided for @stageDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get stageDisconnected;

  /// No description provided for @stageReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting'**
  String get stageReconnecting;

  /// No description provided for @stageSettingUp.
  ///
  /// In en, this message translates to:
  /// **'Setting up'**
  String get stageSettingUp;

  /// No description provided for @stageConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get stageConnected;

  /// No description provided for @stageConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get stageConnecting;

  /// No description provided for @stageLive.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get stageLive;

  /// No description provided for @attentionNeeded.
  ///
  /// In en, this message translates to:
  /// **'Attention needed'**
  String get attentionNeeded;

  /// No description provided for @updatedAt.
  ///
  /// In en, this message translates to:
  /// **'Updated {time}'**
  String updatedAt(String time);

  /// No description provided for @openAppToViewGlucose.
  ///
  /// In en, this message translates to:
  /// **'Open the app to view your glucose'**
  String get openAppToViewGlucose;

  /// No description provided for @sensorFirstDayHint.
  ///
  /// In en, this message translates to:
  /// **'First day · readings may vary'**
  String get sensorFirstDayHint;

  /// No description provided for @sensorWarmingUp.
  ///
  /// In en, this message translates to:
  /// **'Sensor warming up'**
  String get sensorWarmingUp;

  /// No description provided for @waitingForSensor.
  ///
  /// In en, this message translates to:
  /// **'Waiting for sensor'**
  String get waitingForSensor;

  /// No description provided for @waitingForGlucoseUpdate.
  ///
  /// In en, this message translates to:
  /// **'Waiting for glucose update'**
  String get waitingForGlucoseUpdate;

  /// No description provided for @unverifiedSensorReading.
  ///
  /// In en, this message translates to:
  /// **'Can’t verify the latest reading. Retrying automatically.'**
  String get unverifiedSensorReading;

  /// No description provided for @sensorReportedFault.
  ///
  /// In en, this message translates to:
  /// **'Sensor reports a fault'**
  String get sensorReportedFault;

  /// No description provided for @stale.
  ///
  /// In en, this message translates to:
  /// **'Stale'**
  String get stale;

  /// No description provided for @glucoseUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Glucose unavailable'**
  String get glucoseUnavailable;

  /// No description provided for @warmupWaitingUnit.
  ///
  /// In en, this message translates to:
  /// **'waiting for first reading'**
  String get warmupWaitingUnit;

  /// No description provided for @scanFailed.
  ///
  /// In en, this message translates to:
  /// **'Sensor scan could not be completed. Check Bluetooth and try again.'**
  String get scanFailed;

  /// No description provided for @sensorConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'The sensor could not be connected. Check Bluetooth, keep the phone close, and try again.'**
  String get sensorConnectionFailed;

  /// No description provided for @sensorRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh sensor data. Keep the phone close and try again.'**
  String get sensorRefreshFailed;

  /// No description provided for @sensorSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update sensor data. Keep the phone close and try again.'**
  String get sensorSyncFailed;

  /// No description provided for @sensorHistoryRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update sensor history. Keep the phone close and try again.'**
  String get sensorHistoryRefreshFailed;

  /// No description provided for @sensorDetailsFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load sensor details. Try again.'**
  String get sensorDetailsFailed;

  /// No description provided for @sensorMoveCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check if the sensor can be unpaired. Check Bluetooth settings before trying again.'**
  String get sensorMoveCheckFailed;

  /// No description provided for @sensorMoveStopped.
  ///
  /// In en, this message translates to:
  /// **'Unpairing stopped. Do not retry. Check the sensor status in Settings.'**
  String get sensorMoveStopped;

  /// No description provided for @sessionCleanupFailed.
  ///
  /// In en, this message translates to:
  /// **'The sensor disconnected, but the app could not finish local cleanup. Review Settings before trying again.'**
  String get sessionCleanupFailed;

  /// No description provided for @localHistoryFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update local sensor history. Try again.'**
  String get localHistoryFailed;

  /// No description provided for @clearSelectionFailed.
  ///
  /// In en, this message translates to:
  /// **'The selected sensor could not be cleared safely. Try again.'**
  String get clearSelectionFailed;

  /// No description provided for @clearSensorMoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not clear the unpairing status. Check Settings before you continue.'**
  String get clearSensorMoveFailed;

  /// No description provided for @lockPrivacyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update lock-screen privacy. Sensitive values remain hidden.'**
  String get lockPrivacyFailed;

  /// No description provided for @lockDisplayFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update the lock-screen display. Sensitive values remain hidden.'**
  String get lockDisplayFailed;

  /// No description provided for @saveSelectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save this sensor on the phone. Keep the app open and try again.'**
  String get saveSelectionFailed;

  /// No description provided for @saveSensorHistoryFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the latest sensor data on this phone. It will be retried.'**
  String get saveSensorHistoryFailed;

  /// No description provided for @clearLockStateFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not clear the private lock-screen state. Try again from Settings.'**
  String get clearLockStateFailed;

  /// No description provided for @appActionFailed.
  ///
  /// In en, this message translates to:
  /// **'The app could not complete this action. Try again.'**
  String get appActionFailed;

  /// No description provided for @moveAndroidOnly.
  ///
  /// In en, this message translates to:
  /// **'OpenGlucose can’t unpair a sensor on this device.'**
  String get moveAndroidOnly;

  /// No description provided for @moveConnectFirst.
  ///
  /// In en, this message translates to:
  /// **'Connect to the sensor before unpairing it.'**
  String get moveConnectFirst;

  /// No description provided for @moveUnauthenticated.
  ///
  /// In en, this message translates to:
  /// **'The sensor connection is not authenticated.'**
  String get moveUnauthenticated;

  /// No description provided for @moveNoLocalBond.
  ///
  /// In en, this message translates to:
  /// **'This device does not have the active sensor pairing.'**
  String get moveNoLocalBond;

  /// No description provided for @moveBondUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Android could not confirm the sensor bond.'**
  String get moveBondUnconfirmed;

  /// No description provided for @moveUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This sensor does not offer a supported way to unpair in OpenGlucose.'**
  String get moveUnsupported;

  /// No description provided for @moveCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'This sensor requires an authorization code that the app does not have.'**
  String get moveCodeRequired;

  /// No description provided for @moveFeatureChanged.
  ///
  /// In en, this message translates to:
  /// **'The sensor’s unpairing options changed. Reopen Settings and check them again.'**
  String get moveFeatureChanged;

  /// No description provided for @moveSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'The app could not save the unpairing status. Do not retry.'**
  String get moveSaveFailed;

  /// No description provided for @moveRejected.
  ///
  /// In en, this message translates to:
  /// **'The sensor did not accept the unpairing request.'**
  String get moveRejected;

  /// No description provided for @moveDisconnectUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'The sensor accepted the request, but disconnection was not confirmed. Do not retry.'**
  String get moveDisconnectUnconfirmed;

  /// No description provided for @moveOldBondRemains.
  ///
  /// In en, this message translates to:
  /// **'The sensor accepted the request, but Android still has the old bond. Forget the sensor in Android Bluetooth settings. Do not retry.'**
  String get moveOldBondRemains;

  /// No description provided for @interruptedMoveUnknown.
  ///
  /// In en, this message translates to:
  /// **'The sensor’s response is unknown. Do not reconnect, forget the sensor, disconnect or retry. Contact support for help.'**
  String get interruptedMoveUnknown;

  /// No description provided for @interruptedMoveAccepted.
  ///
  /// In en, this message translates to:
  /// **'The sensor accepted the unpairing request. Do not retry. Check Bluetooth settings and finish unpairing in OpenGlucose.'**
  String get interruptedMoveAccepted;

  /// No description provided for @interruptedMoveReview.
  ///
  /// In en, this message translates to:
  /// **'Check the unpairing status in Bluetooth settings. Do not retry.'**
  String get interruptedMoveReview;

  /// No description provided for @timeframeMinutesShort.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m'**
  String timeframeMinutesShort(int minutes);

  /// No description provided for @bluetoothPermissionRequired.
  ///
  /// In en, this message translates to:
  /// **'OpenGlucose needs Bluetooth access. In your phone settings, allow Bluetooth and any nearby-device permissions requested by the app. Some phones also require Location to be allowed and turned on for scanning. Then try again.'**
  String get bluetoothPermissionRequired;

  /// No description provided for @bluetoothOff.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is off. Turn it on in your phone\'s quick settings or Settings, then try scanning again.'**
  String get bluetoothOff;

  /// No description provided for @bluetoothUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is not available on this phone right now. Restart Bluetooth or the phone, then try again.'**
  String get bluetoothUnavailable;

  /// No description provided for @pairingRejected.
  ///
  /// In en, this message translates to:
  /// **'The phone did not complete pairing. Keep it close and accept the pairing prompt. If this sensor is already bonded or connected to another phone, stop that connection before trying again. Do not reset an active sensor.'**
  String get pairingRejected;

  /// No description provided for @pairingTimedOut.
  ///
  /// In en, this message translates to:
  /// **'Pairing timed out. Keep the phone close and accept the system pairing prompt. If another phone is using this sensor, stop that connection before trying again.'**
  String get pairingTimedOut;

  /// No description provided for @sensorPossiblyInUse.
  ///
  /// In en, this message translates to:
  /// **'The sensor became unavailable during setup. It may be out of range or already bonded or connected to another phone. Keep it close and stop the other connection, if applicable, before trying again. Do not reset an active sensor.'**
  String get sensorPossiblyInUse;

  /// No description provided for @sensorDisconnected.
  ///
  /// In en, this message translates to:
  /// **'The sensor disconnected. Bring this device within Bluetooth range.'**
  String get sensorDisconnected;

  /// No description provided for @bluetoothSetupTimedOut.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth setup timed out. Bring this device within Bluetooth range.'**
  String get bluetoothSetupTimedOut;

  /// No description provided for @bluetoothSetupFailed.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth setup could not be completed. Restart Bluetooth and try again.'**
  String get bluetoothSetupFailed;

  /// No description provided for @appPurpose.
  ///
  /// In en, this message translates to:
  /// **'OpenGlucose is wellness/reference software, not a medical device. Do not use it for diagnosis, medication or insulin dosing, treatment decisions, or emergency monitoring.'**
  String get appPurpose;

  /// No description provided for @unit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get unit;

  /// No description provided for @chartStyle.
  ///
  /// In en, this message translates to:
  /// **'Chart style'**
  String get chartStyle;

  /// No description provided for @chartLineHint.
  ///
  /// In en, this message translates to:
  /// **'Lines connect readings in Now and the archive, and medians in Trends.'**
  String get chartLineHint;

  /// No description provided for @chartDotsHint.
  ///
  /// In en, this message translates to:
  /// **'Dots show readings in Now and the archive, and medians in Trends. Choose a shorter time range to see more detail.'**
  String get chartDotsHint;

  /// No description provided for @chartCandlesHint.
  ///
  /// In en, this message translates to:
  /// **'In Now and the archive, hollow candles show a rise and solid ones a fall. Wicks show the low and high. Trends shows medians and spread.'**
  String get chartCandlesHint;

  /// No description provided for @targetLow.
  ///
  /// In en, this message translates to:
  /// **'Target low (mg/dL)'**
  String get targetLow;

  /// No description provided for @targetHigh.
  ///
  /// In en, this message translates to:
  /// **'Target high (mg/dL)'**
  String get targetHigh;

  /// No description provided for @targetRangeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter two positive limits. The upper limit must be higher than the lower limit.'**
  String get targetRangeInvalid;

  /// No description provided for @line.
  ///
  /// In en, this message translates to:
  /// **'Line'**
  String get line;

  /// No description provided for @dots.
  ///
  /// In en, this message translates to:
  /// **'Dots'**
  String get dots;

  /// No description provided for @candles.
  ///
  /// In en, this message translates to:
  /// **'Candles'**
  String get candles;

  /// No description provided for @preferencesSection.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get preferencesSection;

  /// No description provided for @dataAndIntegrationsSection.
  ///
  /// In en, this message translates to:
  /// **'Data & integrations'**
  String get dataAndIntegrationsSection;

  /// No description provided for @appSection.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get appSection;

  /// No description provided for @archivedSensorsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} previous {count, plural, one{sensor} other{sensors}}'**
  String archivedSensorsCount(int count);

  /// No description provided for @aiAndModels.
  ///
  /// In en, this message translates to:
  /// **'AI & models'**
  String get aiAndModels;

  /// No description provided for @noActiveSensor.
  ///
  /// In en, this message translates to:
  /// **'No active sensor'**
  String get noActiveSensor;

  /// No description provided for @previousDataStaysOnThisPhone.
  ///
  /// In en, this message translates to:
  /// **'Your previous data stays on this phone.'**
  String get previousDataStaysOnThisPhone;

  /// No description provided for @inactiveSensorExpired.
  ///
  /// In en, this message translates to:
  /// **'Your last sensor expired. Your previous readings are still here—connect a new sensor to resume live glucose.'**
  String get inactiveSensorExpired;

  /// No description provided for @inactiveSensorReplaced.
  ///
  /// In en, this message translates to:
  /// **'Your previous sensor was replaced. Its readings are still here—connect your new sensor to resume live glucose.'**
  String get inactiveSensorReplaced;

  /// No description provided for @inactiveSensorDisconnected.
  ///
  /// In en, this message translates to:
  /// **'No sensor is active. Your previous readings are still here—connect a sensor to resume live glucose.'**
  String get inactiveSensorDisconnected;

  /// No description provided for @inactiveSensorWelcome.
  ///
  /// In en, this message translates to:
  /// **'Your glucose, on your terms. Connect your sensor to see live readings and trends.'**
  String get inactiveSensorWelcome;

  /// No description provided for @bluetoothOffTitle.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is off'**
  String get bluetoothOffTitle;

  /// No description provided for @bluetoothPermissionTitle.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth access needed'**
  String get bluetoothPermissionTitle;

  /// No description provided for @bluetoothUnavailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth is unavailable'**
  String get bluetoothUnavailableTitle;

  /// No description provided for @scanSensorsFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Could not scan for sensors'**
  String get scanSensorsFailedTitle;

  /// No description provided for @scanSensorHelp.
  ///
  /// In en, this message translates to:
  /// **'Check Bluetooth, keep the sensor nearby, and try again.'**
  String get scanSensorHelp;

  /// No description provided for @scanSensorHelpShort.
  ///
  /// In en, this message translates to:
  /// **'Check Bluetooth and try scanning again.'**
  String get scanSensorHelpShort;

  /// No description provided for @yourGlucoseHistory.
  ///
  /// In en, this message translates to:
  /// **'Your glucose history'**
  String get yourGlucoseHistory;

  /// No description provided for @firstReading.
  ///
  /// In en, this message translates to:
  /// **'First reading'**
  String get firstReading;

  /// No description provided for @latestReading.
  ///
  /// In en, this message translates to:
  /// **'Latest reading'**
  String get latestReading;

  /// No description provided for @storedSessions.
  ///
  /// In en, this message translates to:
  /// **'Stored sessions'**
  String get storedSessions;

  /// No description provided for @historySessionSeparation.
  ///
  /// In en, this message translates to:
  /// **'Each sensor keeps its own chart in Sensor archive, so separate sessions are never joined into one line.'**
  String get historySessionSeparation;

  /// No description provided for @demoDataWarning.
  ///
  /// In en, this message translates to:
  /// **'DEMO DATA — NOT REAL GLUCOSE'**
  String get demoDataWarning;

  /// No description provided for @lastAt.
  ///
  /// In en, this message translates to:
  /// **'last {time}'**
  String lastAt(String time);

  /// No description provided for @failedToStart.
  ///
  /// In en, this message translates to:
  /// **'OpenGlucose could not start. Please try again.'**
  String get failedToStart;

  /// No description provided for @sensorHistoryRecovery.
  ///
  /// In en, this message translates to:
  /// **'OpenGlucose stopped to protect your saved sensor history. Keep the app installed and do not clear its data. Try again. If this message returns, contact support without sharing your readings.'**
  String get sensorHistoryRecovery;

  /// No description provided for @counter.
  ///
  /// In en, this message translates to:
  /// **'Counter {count}'**
  String counter(int count);

  /// No description provided for @demoTransport.
  ///
  /// In en, this message translates to:
  /// **'Demo transport'**
  String get demoTransport;

  /// No description provided for @reviewInterruptedSensorMove.
  ///
  /// In en, this message translates to:
  /// **'Finish unpairing'**
  String get reviewInterruptedSensorMove;

  /// No description provided for @interruptedSensorMoveReview.
  ///
  /// In en, this message translates to:
  /// **'In Bluetooth settings, wait until the sensor is disconnected. If it’s still paired, forget it there. Continue only when it’s no longer paired. OpenGlucose will clear the warning without contacting the sensor.'**
  String get interruptedSensorMoveReview;

  /// No description provided for @interruptedSelectedSensorMoveReview.
  ///
  /// In en, this message translates to:
  /// **'In Bluetooth settings, wait until the sensor is disconnected. If it’s still paired, forget it there. Continue only when it’s no longer paired. OpenGlucose will archive this session and clear the warning without contacting the sensor.'**
  String get interruptedSelectedSensorMoveReview;

  /// No description provided for @checkedBluetooth.
  ///
  /// In en, this message translates to:
  /// **'I checked Bluetooth'**
  String get checkedBluetooth;

  /// No description provided for @interruptedSensorMoveCouldNotClear.
  ///
  /// In en, this message translates to:
  /// **'Could not finish unpairing in OpenGlucose.'**
  String get interruptedSensorMoveCouldNotClear;

  /// No description provided for @sensorNoLongerActive.
  ///
  /// In en, this message translates to:
  /// **'This sensor is no longer active'**
  String get sensorNoLongerActive;

  /// No description provided for @inactiveSensorSettingsDescription.
  ///
  /// In en, this message translates to:
  /// **'Return to Settings to review Sensor archive or connect another sensor.'**
  String get inactiveSensorSettingsDescription;

  /// No description provided for @backToSettings.
  ///
  /// In en, this message translates to:
  /// **'Back to Settings'**
  String get backToSettings;

  /// No description provided for @sensorArchiveEmpty.
  ///
  /// In en, this message translates to:
  /// **'Previous sensors will appear here after they expire or are replaced.'**
  String get sensorArchiveEmpty;

  /// No description provided for @previousSensor.
  ///
  /// In en, this message translates to:
  /// **'Previous sensor'**
  String get previousSensor;

  /// No description provided for @archiveSessionSummary.
  ///
  /// In en, this message translates to:
  /// **'{reason} · {readings}{date}'**
  String archiveSessionSummary(String reason, String readings, String date);

  /// No description provided for @archiveHistoryOnly.
  ///
  /// In en, this message translates to:
  /// **'{reason} · history only, not connected'**
  String archiveHistoryOnly(String reason);

  /// No description provided for @readings.
  ///
  /// In en, this message translates to:
  /// **'Readings'**
  String get readings;

  /// No description provided for @started.
  ///
  /// In en, this message translates to:
  /// **'Started'**
  String get started;

  /// No description provided for @ended.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get ended;

  /// No description provided for @recapThisSensor.
  ///
  /// In en, this message translates to:
  /// **'Recap this sensor'**
  String get recapThisSensor;

  /// No description provided for @exportData.
  ///
  /// In en, this message translates to:
  /// **'Export data'**
  String get exportData;

  /// No description provided for @exportRawReadings.
  ///
  /// In en, this message translates to:
  /// **'Export raw readings'**
  String get exportRawReadings;

  /// No description provided for @exportCurrentSensorData.
  ///
  /// In en, this message translates to:
  /// **'Current sensor readings'**
  String get exportCurrentSensorData;

  /// No description provided for @currentSensorExportPreview.
  ///
  /// In en, this message translates to:
  /// **'Original values, without display adjustments or smoothing.'**
  String get currentSensorExportPreview;

  /// No description provided for @exportArchivedSensorData.
  ///
  /// In en, this message translates to:
  /// **'Archived readings'**
  String get exportArchivedSensorData;

  /// No description provided for @storedGlucoseReadings.
  ///
  /// In en, this message translates to:
  /// **'{count} glucose {count, plural, one{reading} other{readings}}'**
  String storedGlucoseReadings(int count);

  /// No description provided for @hiddenWarmupDisclosure.
  ///
  /// In en, this message translates to:
  /// **'{count} from warmup'**
  String hiddenWarmupDisclosure(int count);

  /// No description provided for @dateRangeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Date range unavailable'**
  String get dateRangeUnavailable;

  /// No description provided for @includedInFile.
  ///
  /// In en, this message translates to:
  /// **'File details'**
  String get includedInFile;

  /// No description provided for @exportIncludesGlucose.
  ///
  /// In en, this message translates to:
  /// **'• Glucose values in mg/dL and mmol/L'**
  String get exportIncludesGlucose;

  /// No description provided for @exportIncludesTiming.
  ///
  /// In en, this message translates to:
  /// **'• Reading times, source, and sensor minute'**
  String get exportIncludesTiming;

  /// No description provided for @exportIncludesQuality.
  ///
  /// In en, this message translates to:
  /// **'• Raw quality fields and provisional state'**
  String get exportIncludesQuality;

  /// No description provided for @exportIncludesArchive.
  ///
  /// In en, this message translates to:
  /// **'• Archive reason and session timing'**
  String get exportIncludesArchive;

  /// No description provided for @exportIncludesSession.
  ///
  /// In en, this message translates to:
  /// **'• Session start and last reading time'**
  String get exportIncludesSession;

  /// No description provided for @exportIncludeActivities.
  ///
  /// In en, this message translates to:
  /// **'Include activities in CSV'**
  String get exportIncludeActivities;

  /// No description provided for @reviewRecentRises.
  ///
  /// In en, this message translates to:
  /// **'Review recent rises'**
  String get reviewRecentRises;

  /// No description provided for @exportPersonalActivities.
  ///
  /// In en, this message translates to:
  /// **'Include Apple Health and Log activities in my CSV'**
  String get exportPersonalActivities;

  /// No description provided for @exportPersonalCsvDetails.
  ///
  /// In en, this message translates to:
  /// **'Times, types and nutrition only. For a local copy, choose “On My iPhone” or “On My iPad” in Files.'**
  String get exportPersonalCsvDetails;

  /// No description provided for @exportSaveCsvToFiles.
  ///
  /// In en, this message translates to:
  /// **'Save CSV to Files'**
  String get exportSaveCsvToFiles;

  /// No description provided for @exportSavingCsv.
  ///
  /// In en, this message translates to:
  /// **'Saving CSV…'**
  String get exportSavingCsv;

  /// No description provided for @exportActivityDetails.
  ///
  /// In en, this message translates to:
  /// **'Times, types and nutrition from Log and health apps. No names or note text.'**
  String get exportActivityDetails;

  /// No description provided for @exportActivitiesChanged.
  ///
  /// In en, this message translates to:
  /// **'Activities changed. Review the export again.'**
  String get exportActivitiesChanged;

  /// No description provided for @exportExcludesIdentity.
  ///
  /// In en, this message translates to:
  /// **'No sensor or device IDs'**
  String get exportExcludesIdentity;

  /// No description provided for @shareFormat.
  ///
  /// In en, this message translates to:
  /// **'Share {format}'**
  String shareFormat(String format);

  /// No description provided for @archivedSensorExportPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing export…'**
  String get archivedSensorExportPreparing;

  /// No description provided for @archivedSensorExportSharing.
  ///
  /// In en, this message translates to:
  /// **'Sharing export…'**
  String get archivedSensorExportSharing;

  /// No description provided for @archivedSensorExportFinishing.
  ///
  /// In en, this message translates to:
  /// **'Finishing export…'**
  String get archivedSensorExportFinishing;

  /// No description provided for @sensorExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed.'**
  String get sensorExportFailed;

  /// No description provided for @archiveReasonExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get archiveReasonExpired;

  /// No description provided for @archiveReasonReplaced.
  ///
  /// In en, this message translates to:
  /// **'Replaced'**
  String get archiveReasonReplaced;

  /// No description provided for @archiveReasonDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get archiveReasonDisconnected;

  /// No description provided for @storedInMacAppContainer.
  ///
  /// In en, this message translates to:
  /// **'Stored in this Mac app container'**
  String get storedInMacAppContainer;

  /// No description provided for @storedOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Stored on this device'**
  String get storedOnDevice;

  /// No description provided for @localDataMacDescription.
  ///
  /// In en, this message translates to:
  /// **'The app stores sensor identity and glucose history on this Mac. Backup exclusion is not verified for this preview. Check this Mac’s backup settings.'**
  String get localDataMacDescription;

  /// No description provided for @localDataDeviceDescription.
  ///
  /// In en, this message translates to:
  /// **'The app stores sensor identity and glucose history locally and excludes these records from device backups.'**
  String get localDataDeviceDescription;

  /// No description provided for @noOpenGlucoseCloud.
  ///
  /// In en, this message translates to:
  /// **'No OpenGlucose cloud'**
  String get noOpenGlucoseCloud;

  /// No description provided for @noOpenGlucoseCloudDescription.
  ///
  /// In en, this message translates to:
  /// **'You control integrations and file exports. Each CSV includes activities only if you select that option.'**
  String get noOpenGlucoseCloudDescription;

  /// No description provided for @appVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String appVersion(String version);

  /// No description provided for @aboutAppDescription.
  ///
  /// In en, this message translates to:
  /// **'A local-first, open-source wellness app for viewing your own glucose data. OpenGlucose is not a medical device and does not provide diagnosis or treatment advice.'**
  String get aboutAppDescription;

  /// No description provided for @referenceRange.
  ///
  /// In en, this message translates to:
  /// **'Reference range'**
  String get referenceRange;

  /// No description provided for @referenceLow.
  ///
  /// In en, this message translates to:
  /// **'Lower limit'**
  String get referenceLow;

  /// No description provided for @referenceHigh.
  ///
  /// In en, this message translates to:
  /// **'Upper limit'**
  String get referenceHigh;

  /// No description provided for @referenceReset.
  ///
  /// In en, this message translates to:
  /// **'Use default'**
  String get referenceReset;

  /// No description provided for @displaySaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save display settings. Try again.'**
  String get displaySaveError;

  /// No description provided for @sampleDisplayNote.
  ///
  /// In en, this message translates to:
  /// **'Changes to units, range and chart style apply only to this sample.'**
  String get sampleDisplayNote;

  /// No description provided for @displaySettings.
  ///
  /// In en, this message translates to:
  /// **'Display settings'**
  String get displaySettings;

  /// No description provided for @targetLowMgdl.
  ///
  /// In en, this message translates to:
  /// **'Target low (mg/dL)'**
  String get targetLowMgdl;

  /// No description provided for @targetHighMgdl.
  ///
  /// In en, this message translates to:
  /// **'Target high (mg/dL)'**
  String get targetHighMgdl;

  /// No description provided for @reviewSelectedInterruptedMove.
  ///
  /// In en, this message translates to:
  /// **'Review unpairing'**
  String get reviewSelectedInterruptedMove;

  /// No description provided for @removeAllSensorPhoneBonds.
  ///
  /// In en, this message translates to:
  /// **'Remove all sensor pairings?'**
  String get removeAllSensorPhoneBonds;

  /// No description provided for @moveSensorToAnotherPhoneQuestion.
  ///
  /// In en, this message translates to:
  /// **'Unpair sensor?'**
  String get moveSensorToAnotherPhoneQuestion;

  /// No description provided for @removeAllSensorPhoneBondsDescription.
  ///
  /// In en, this message translates to:
  /// **'This sensor can only remove all Bluetooth LE pairings at once. It will unpair from this device and all other paired devices, then disconnect. The sensor session continues. Keep the sensor nearby. Do not retry if an error appears.'**
  String get removeAllSensorPhoneBondsDescription;

  /// No description provided for @moveSensorToAnotherPhoneDescription.
  ///
  /// In en, this message translates to:
  /// **'This disconnects the sensor and removes the pairing from the sensor and this Android device. The sensor session continues. Keep the sensor nearby. Do not retry if an error appears.'**
  String get moveSensorToAnotherPhoneDescription;

  /// No description provided for @moveSensor.
  ///
  /// In en, this message translates to:
  /// **'Unpair sensor'**
  String get moveSensor;

  /// No description provided for @sensorReadyToPairAnotherPhone.
  ///
  /// In en, this message translates to:
  /// **'Ready to pair on your new device'**
  String get sensorReadyToPairAnotherPhone;

  /// No description provided for @sensorCannotMoveSafely.
  ///
  /// In en, this message translates to:
  /// **'OpenGlucose can’t safely unpair this sensor.'**
  String get sensorCannotMoveSafely;

  /// No description provided for @sensorTransferStopped.
  ///
  /// In en, this message translates to:
  /// **'Unpairing stopped. Do not retry.'**
  String get sensorTransferStopped;

  /// No description provided for @developer.
  ///
  /// In en, this message translates to:
  /// **'Developer'**
  String get developer;

  /// No description provided for @mockScenario.
  ///
  /// In en, this message translates to:
  /// **'Mock scenario'**
  String get mockScenario;

  /// No description provided for @simulatedSensorState.
  ///
  /// In en, this message translates to:
  /// **'Simulated sensor state'**
  String get simulatedSensorState;

  /// No description provided for @engineeringControls.
  ///
  /// In en, this message translates to:
  /// **'Engineering controls'**
  String get engineeringControls;

  /// No description provided for @engineeringControlsDescription.
  ///
  /// In en, this message translates to:
  /// **'Advanced corrections for diagnostics and sensor-data troubleshooting.'**
  String get engineeringControlsDescription;

  /// No description provided for @calibrationScale.
  ///
  /// In en, this message translates to:
  /// **'Calibration scale'**
  String get calibrationScale;

  /// No description provided for @calibrationOffset.
  ///
  /// In en, this message translates to:
  /// **'Calibration offset'**
  String get calibrationOffset;

  /// No description provided for @cropFirstSamples.
  ///
  /// In en, this message translates to:
  /// **'Crop first N samples'**
  String get cropFirstSamples;

  /// No description provided for @engineeringValuesInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter valid engineering correction values.'**
  String get engineeringValuesInvalid;

  /// No description provided for @engineeringSettingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Engineering settings saved.'**
  String get engineeringSettingsSaved;

  /// No description provided for @saveEngineeringSettings.
  ///
  /// In en, this message translates to:
  /// **'Save engineering settings'**
  String get saveEngineeringSettings;

  /// No description provided for @clearActiveSensorCache.
  ///
  /// In en, this message translates to:
  /// **'Clear active sensor cache'**
  String get clearActiveSensorCache;

  /// No description provided for @clearActiveSensorCacheDescription.
  ///
  /// In en, this message translates to:
  /// **'Clears only the active sensor’s local cache. Sensor archive is not deleted, and available readings may download again from the sensor.'**
  String get clearActiveSensorCacheDescription;

  /// No description provided for @metadata.
  ///
  /// In en, this message translates to:
  /// **'Metadata'**
  String get metadata;

  /// No description provided for @diagnostics.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get diagnostics;

  /// No description provided for @noDiagnosticsLoaded.
  ///
  /// In en, this message translates to:
  /// **'No diagnostics loaded yet.'**
  String get noDiagnosticsLoaded;

  /// No description provided for @calibrations.
  ///
  /// In en, this message translates to:
  /// **'Calibrations'**
  String get calibrations;

  /// No description provided for @noCalibrationEntries.
  ///
  /// In en, this message translates to:
  /// **'No calibration entries loaded.'**
  String get noCalibrationEntries;

  /// No description provided for @logs.
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get logs;

  /// No description provided for @noLogs.
  ///
  /// In en, this message translates to:
  /// **'No logs yet.'**
  String get noLogs;

  /// No description provided for @clearActiveSensorCacheQuestion.
  ///
  /// In en, this message translates to:
  /// **'Clear active sensor cache?'**
  String get clearActiveSensorCacheQuestion;

  /// No description provided for @clearActiveSensorCacheReview.
  ///
  /// In en, this message translates to:
  /// **'This removes only the locally cached history for the active sensor. Archived sensors are kept, and available readings may download again.'**
  String get clearActiveSensorCacheReview;

  /// No description provided for @clearCache.
  ///
  /// In en, this message translates to:
  /// **'Clear cache'**
  String get clearCache;

  /// No description provided for @activeSensorCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Active sensor cache cleared.'**
  String get activeSensorCacheCleared;

  /// No description provided for @noActiveSensorCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'No active sensor cache was cleared.'**
  String get noActiveSensorCacheCleared;

  /// No description provided for @timeframeHoursShort.
  ///
  /// In en, this message translates to:
  /// **'{hours}h'**
  String timeframeHoursShort(int hours);

  /// No description provided for @timeframeDaysShort.
  ///
  /// In en, this message translates to:
  /// **'{days}d'**
  String timeframeDaysShort(int days);

  /// No description provided for @timeframeAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get timeframeAll;

  /// No description provided for @chartMinute.
  ///
  /// In en, this message translates to:
  /// **'Minute {minute}'**
  String chartMinute(int minute);

  /// No description provided for @chartAxisMinute.
  ///
  /// In en, this message translates to:
  /// **'m{minute}'**
  String chartAxisMinute(int minute);

  /// No description provided for @patternsDescription.
  ///
  /// In en, this message translates to:
  /// **'Observations for self-experimentation, not medical metrics.'**
  String get patternsDescription;

  /// No description provided for @timeInRange.
  ///
  /// In en, this message translates to:
  /// **'Time in range'**
  String get timeInRange;

  /// No description provided for @trendsReadingsInRange.
  ///
  /// In en, this message translates to:
  /// **'Readings in range'**
  String get trendsReadingsInRange;

  /// No description provided for @belowAbove.
  ///
  /// In en, this message translates to:
  /// **'Below / above'**
  String get belowAbove;

  /// No description provided for @belowAboveRange.
  ///
  /// In en, this message translates to:
  /// **'Below / above range'**
  String get belowAboveRange;

  /// No description provided for @average.
  ///
  /// In en, this message translates to:
  /// **'Average'**
  String get average;

  /// No description provided for @variabilityCv.
  ///
  /// In en, this message translates to:
  /// **'Variability (CV)'**
  String get variabilityCv;

  /// No description provided for @estimatedGmi.
  ///
  /// In en, this message translates to:
  /// **'Estimated GMI'**
  String get estimatedGmi;

  /// No description provided for @spikes.
  ///
  /// In en, this message translates to:
  /// **'Spikes'**
  String get spikes;

  /// No description provided for @unavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get unavailable;

  /// No description provided for @timeInRangeExplanation.
  ///
  /// In en, this message translates to:
  /// **'Share of readings between {low} and {high}.'**
  String timeInRangeExplanation(String low, String high);

  /// No description provided for @belowAboveExplanation.
  ///
  /// In en, this message translates to:
  /// **'How often readings were below the low mark or above the high mark.'**
  String get belowAboveExplanation;

  /// No description provided for @averageExplanation.
  ///
  /// In en, this message translates to:
  /// **'Mean of all readings in this time window.'**
  String get averageExplanation;

  /// No description provided for @variabilityExplanation.
  ///
  /// In en, this message translates to:
  /// **'How spread out readings are around the average (SD {standardDeviation}). Lower looks steadier.'**
  String variabilityExplanation(String standardDeviation);

  /// No description provided for @estimatedGmiExplanation.
  ///
  /// In en, this message translates to:
  /// **'A rough indicator derived from the 14-day average glucose. Not a lab result.'**
  String get estimatedGmiExplanation;

  /// No description provided for @spikesExplanation.
  ///
  /// In en, this message translates to:
  /// **'Times readings rose past {high}.'**
  String spikesExplanation(String high);

  /// No description provided for @patternsInsufficientCoverage.
  ///
  /// In en, this message translates to:
  /// **'Not enough readings in this {timeframe} window yet. {readingCount, plural, =0{No readings} one{{readingCount} reading} other{{readingCount} readings}} across {activeDays, plural, =0{0 days} one{{activeDays} day} other{{activeDays} days}}; patterns appear after at least {minimumReadings} readings across {minimumActiveDays, plural, one{{minimumActiveDays} day} other{{minimumActiveDays} days}}.'**
  String patternsInsufficientCoverage(
    String timeframe,
    int readingCount,
    int activeDays,
    int minimumReadings,
    int minimumActiveDays,
  );

  /// No description provided for @samplePreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'See how OpenGlucose works'**
  String get samplePreviewTitle;

  /// No description provided for @samplePreviewDescription.
  ///
  /// In en, this message translates to:
  /// **'This private preview is generated in memory. It cannot connect, export, notify, or be mixed with your real glucose history.'**
  String get samplePreviewDescription;

  /// No description provided for @glucoseHistory.
  ///
  /// In en, this message translates to:
  /// **'Glucose history'**
  String get glucoseHistory;

  /// No description provided for @sampleBadge.
  ///
  /// In en, this message translates to:
  /// **'SAMPLE'**
  String get sampleBadge;

  /// No description provided for @sampleWeeklyRecap.
  ///
  /// In en, this message translates to:
  /// **'Sample weekly recap'**
  String get sampleWeeklyRecap;

  /// No description provided for @sensorLifecycle.
  ///
  /// In en, this message translates to:
  /// **'Sensor lifecycle'**
  String get sensorLifecycle;

  /// No description provided for @sensorLifecycleUnknownBody.
  ///
  /// In en, this message translates to:
  /// **'The sensor start time or expected wear time is unavailable.'**
  String get sensorLifecycleUnknownBody;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @expiringSoon.
  ///
  /// In en, this message translates to:
  /// **'Expiring soon'**
  String get expiringSoon;

  /// No description provided for @expired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get expired;

  /// No description provided for @lifeUsed.
  ///
  /// In en, this message translates to:
  /// **'used'**
  String get lifeUsed;

  /// No description provided for @warmupTimeLeft.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min left'**
  String warmupTimeLeft(int minutes);

  /// No description provided for @sensorAge.
  ///
  /// In en, this message translates to:
  /// **'Sensor age'**
  String get sensorAge;

  /// No description provided for @timeRemaining.
  ///
  /// In en, this message translates to:
  /// **'Time remaining'**
  String get timeRemaining;

  /// No description provided for @totalLife.
  ///
  /// In en, this message translates to:
  /// **'Total life'**
  String get totalLife;

  /// No description provided for @sensorTotalLife.
  ///
  /// In en, this message translates to:
  /// **'{days} {days, plural, one{day} other{days}}'**
  String sensorTotalLife(int days);

  /// No description provided for @lastSync.
  ///
  /// In en, this message translates to:
  /// **'Last sync'**
  String get lastSync;

  /// No description provided for @notYet.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get notYet;

  /// No description provided for @justNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get justNow;

  /// No description provided for @minutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} min ago'**
  String minutesAgo(int count);

  /// No description provided for @hoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} {count, plural, one{hour} other{hours}} ago'**
  String hoursAgo(int count);

  /// No description provided for @daysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count} {count, plural, one{day} other{days}} ago'**
  String daysAgo(int count);

  /// No description provided for @sensorWarmupLifecycleBanner.
  ///
  /// In en, this message translates to:
  /// **'Keep your device close to the sensor during warmup.'**
  String get sensorWarmupLifecycleBanner;

  /// No description provided for @sensorExpiringSoonBanner.
  ///
  /// In en, this message translates to:
  /// **'This sensor expires in {remaining}. Have a replacement ready so you do not miss readings.'**
  String sensorExpiringSoonBanner(String remaining);

  /// No description provided for @sensorExpiredDetails.
  ///
  /// In en, this message translates to:
  /// **'This sensor session has ended. Your previous readings are saved in history.'**
  String get sensorExpiredDetails;

  /// No description provided for @lastReadingPreservedBelow.
  ///
  /// In en, this message translates to:
  /// **'Last reading is preserved below.'**
  String get lastReadingPreservedBelow;

  /// No description provided for @lastReadingAndHistoryPreserved.
  ///
  /// In en, this message translates to:
  /// **'Last reading {time}. Your history is preserved.'**
  String lastReadingAndHistoryPreserved(String time);

  /// No description provided for @nextSteps.
  ///
  /// In en, this message translates to:
  /// **'Next steps'**
  String get nextSteps;

  /// No description provided for @replaceExpiredSensorStep.
  ///
  /// In en, this message translates to:
  /// **'Remove and dispose of the expired sensor.'**
  String get replaceExpiredSensorStep;

  /// No description provided for @applyReplacementSensorStep.
  ///
  /// In en, this message translates to:
  /// **'Follow the instructions for your replacement sensor.'**
  String get applyReplacementSensorStep;

  /// No description provided for @startNewSensorSessionStep.
  ///
  /// In en, this message translates to:
  /// **'Tap below to start a new sensor session.'**
  String get startNewSensorSessionStep;

  /// No description provided for @replaceSensor.
  ///
  /// In en, this message translates to:
  /// **'Replace sensor'**
  String get replaceSensor;

  /// No description provided for @weeklyRecapDescription.
  ///
  /// In en, this message translates to:
  /// **'Patterns and observations from your last 7 days — for self-experimentation, not medical advice.'**
  String get weeklyRecapDescription;

  /// No description provided for @weeklyOverviewTitle.
  ///
  /// In en, this message translates to:
  /// **'This week at a glance'**
  String get weeklyOverviewTitle;

  /// No description provided for @weeklyOverviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{activeDays} of 7 days with readings · {readingCount, plural, one{{readingCount} reading} other{{readingCount} readings}}.'**
  String weeklyOverviewSubtitle(int activeDays, int readingCount);

  /// No description provided for @belowAboveRangeExplanation.
  ///
  /// In en, this message translates to:
  /// **'Share of readings below your low mark and above your high mark.'**
  String get belowAboveRangeExplanation;

  /// No description provided for @weeklyAverageExplanation.
  ///
  /// In en, this message translates to:
  /// **'Mean of every reading this week.'**
  String get weeklyAverageExplanation;

  /// No description provided for @lowestHighest.
  ///
  /// In en, this message translates to:
  /// **'Lowest / highest'**
  String get lowestHighest;

  /// No description provided for @observedRangeExplanation.
  ///
  /// In en, this message translates to:
  /// **'Observed range inside this seven-day window.'**
  String get observedRangeExplanation;

  /// No description provided for @variabilityExplanationNoSd.
  ///
  /// In en, this message translates to:
  /// **'How spread out readings are around the average. Lower looks steadier.'**
  String get variabilityExplanationNoSd;

  /// No description provided for @dataCoverage.
  ///
  /// In en, this message translates to:
  /// **'Data coverage'**
  String get dataCoverage;

  /// No description provided for @dataCoverageDescription.
  ///
  /// In en, this message translates to:
  /// **'How much information this recap is based on.'**
  String get dataCoverageDescription;

  /// No description provided for @timestampedReadingsExplanation.
  ///
  /// In en, this message translates to:
  /// **'Timestamped readings inside this seven-day window.'**
  String get timestampedReadingsExplanation;

  /// No description provided for @daysRepresented.
  ///
  /// In en, this message translates to:
  /// **'Days represented'**
  String get daysRepresented;

  /// No description provided for @daysRepresentedExplanation.
  ///
  /// In en, this message translates to:
  /// **'Calendar days containing at least one reading.'**
  String get daysRepresentedExplanation;

  /// No description provided for @observedSpan.
  ///
  /// In en, this message translates to:
  /// **'Observed span'**
  String get observedSpan;

  /// No description provided for @observedSpanExplanation.
  ///
  /// In en, this message translates to:
  /// **'Time between the first and last included reading.'**
  String get observedSpanExplanation;

  /// No description provided for @durationDays.
  ///
  /// In en, this message translates to:
  /// **'{value} days'**
  String durationDays(String value);

  /// No description provided for @durationHours.
  ///
  /// In en, this message translates to:
  /// **'{value} {value, plural, one{hour} other{hours}}'**
  String durationHours(int value);

  /// No description provided for @daysOfSeven.
  ///
  /// In en, this message translates to:
  /// **'{activeDays} of 7'**
  String daysOfSeven(int activeDays);

  /// No description provided for @versusLastWeek.
  ///
  /// In en, this message translates to:
  /// **'Versus last week'**
  String get versusLastWeek;

  /// No description provided for @weekOverWeekChange.
  ///
  /// In en, this message translates to:
  /// **'Week-over-week change.'**
  String get weekOverWeekChange;

  /// No description provided for @previousWeekComparisonDescription.
  ///
  /// In en, this message translates to:
  /// **'The previous week has {readingCount, plural, =0{no readings} one{{readingCount} reading} other{{readingCount} readings}} across {activeDays, plural, =0{0 days} one{{activeDays} day} other{{activeDays} days}}. Comparisons appear only when both weeks have enough coverage.'**
  String previousWeekComparisonDescription(int readingCount, int activeDays);

  /// No description provided for @versusLastWeekDescription.
  ///
  /// In en, this message translates to:
  /// **'How this week compares with the seven days before.'**
  String get versusLastWeekDescription;

  /// No description provided for @noPriorWeek.
  ///
  /// In en, this message translates to:
  /// **'no prior week'**
  String get noPriorWeek;

  /// No description provided for @aboutTheSame.
  ///
  /// In en, this message translates to:
  /// **'about the same'**
  String get aboutTheSame;

  /// No description provided for @percentagePoints.
  ///
  /// In en, this message translates to:
  /// **'{value} pts'**
  String percentagePoints(String value);

  /// No description provided for @daysByTimeInRange.
  ///
  /// In en, this message translates to:
  /// **'Days by time in range'**
  String get daysByTimeInRange;

  /// No description provided for @daysByTimeInRangeDescription.
  ///
  /// In en, this message translates to:
  /// **'Ranked by time spent in range.'**
  String get daysByTimeInRangeDescription;

  /// No description provided for @mostInRange.
  ///
  /// In en, this message translates to:
  /// **'Most in range'**
  String get mostInRange;

  /// No description provided for @leastInRange.
  ///
  /// In en, this message translates to:
  /// **'Least in range'**
  String get leastInRange;

  /// No description provided for @weekdayRangeSummary.
  ///
  /// In en, this message translates to:
  /// **'{day} · {percent}% in range · avg {average}'**
  String weekdayRangeSummary(String day, int percent, String average);

  /// No description provided for @topSpikes.
  ///
  /// In en, this message translates to:
  /// **'Top spikes'**
  String get topSpikes;

  /// No description provided for @topSpikesDescription.
  ///
  /// In en, this message translates to:
  /// **'Biggest upward swings this week.'**
  String get topSpikesDescription;

  /// No description provided for @noSpikesThisWeek.
  ///
  /// In en, this message translates to:
  /// **'No readings rose past {high} this week.'**
  String noSpikesThisWeek(String high);

  /// No description provided for @spikeRiseExplanation.
  ///
  /// In en, this message translates to:
  /// **'Rose {amount} from {baseline}.'**
  String spikeRiseExplanation(String amount, String baseline);

  /// No description provided for @weeklyDailyAveragesTitle.
  ///
  /// In en, this message translates to:
  /// **'This week\'s daily averages'**
  String get weeklyDailyAveragesTitle;

  /// No description provided for @weeklyDailyAveragesDescription.
  ///
  /// In en, this message translates to:
  /// **'Average reading for each day in this seven-day window.'**
  String get weeklyDailyAveragesDescription;

  /// No description provided for @notEnoughReadingsYet.
  ///
  /// In en, this message translates to:
  /// **'Not enough readings yet'**
  String get notEnoughReadingsYet;

  /// No description provided for @weeklyInsufficientCoverage.
  ///
  /// In en, this message translates to:
  /// **'This seven-day window currently has {readingCount, plural, =0{no readings} one{{readingCount} reading} other{{readingCount} readings}} across {activeDays, plural, =0{0 days} one{{activeDays} day} other{{activeDays} days}}. Patterns appear after at least {minimumReadings} readings across {minimumActiveDays, plural, one{{minimumActiveDays} day} other{{minimumActiveDays} days}}, so sparse history is not presented as a reliable trend.'**
  String weeklyInsufficientCoverage(
    int readingCount,
    int activeDays,
    int minimumReadings,
    int minimumActiveDays,
  );

  /// No description provided for @weeklyRecapDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'These are wellness observations for self-experimentation. OpenGlucose is not a medical device, and this recap is not a diagnosis or medical advice. Consult a qualified professional for health decisions.'**
  String get weeklyRecapDisclaimer;

  /// No description provided for @aiInsights.
  ///
  /// In en, this message translates to:
  /// **'AI insights'**
  String get aiInsights;

  /// No description provided for @aiWellnessPrivacyNotice.
  ///
  /// In en, this message translates to:
  /// **'Cloud AI is off by default. A connection test sends no health data. Only an approved summary shares statistics. For wellness only.'**
  String get aiWellnessPrivacyNotice;

  /// No description provided for @customCloudProvider.
  ///
  /// In en, this message translates to:
  /// **'Custom cloud provider'**
  String get customCloudProvider;

  /// No description provided for @advancedSendsAggregatesOffDevice.
  ///
  /// In en, this message translates to:
  /// **'Advanced · sends aggregates off-device'**
  String get advancedSendsAggregatesOffDevice;

  /// No description provided for @enableCloudAi.
  ///
  /// In en, this message translates to:
  /// **'Enable cloud AI'**
  String get enableCloudAi;

  /// No description provided for @cloudAiDisabledByDefault.
  ///
  /// In en, this message translates to:
  /// **'Off by default. Requires your own API key.'**
  String get cloudAiDisabledByDefault;

  /// No description provided for @apiBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'OpenAI-compatible base URL'**
  String get apiBaseUrl;

  /// No description provided for @aiModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get aiModel;

  /// No description provided for @authScheme.
  ///
  /// In en, this message translates to:
  /// **'Auth scheme'**
  String get authScheme;

  /// No description provided for @authSchemeBearer.
  ///
  /// In en, this message translates to:
  /// **'Bearer (OpenAI-compatible)'**
  String get authSchemeBearer;

  /// No description provided for @authSchemeXApiKey.
  ///
  /// In en, this message translates to:
  /// **'x-api-key'**
  String get authSchemeXApiKey;

  /// No description provided for @apiKeyStoredSecurely.
  ///
  /// In en, this message translates to:
  /// **'API key (stored securely)'**
  String get apiKeyStoredSecurely;

  /// No description provided for @aiSessionKey.
  ///
  /// In en, this message translates to:
  /// **'API key for this session'**
  String get aiSessionKey;

  /// No description provided for @aiSessionKeyHint.
  ///
  /// In en, this message translates to:
  /// **'This build can’t save keys in Keychain. Enter a key each time you launch the app.'**
  String get aiSessionKeyHint;

  /// No description provided for @aiSessionKeyActive.
  ///
  /// In en, this message translates to:
  /// **'Key in memory. Leave blank to keep it for this provider.'**
  String get aiSessionKeyActive;

  /// No description provided for @aiSessionWarning.
  ///
  /// In en, this message translates to:
  /// **'Keychain is unavailable. OpenGlucose keeps the key in memory until you remove it or quit the app. Closing the window keeps the app running.'**
  String get aiSessionWarning;

  /// No description provided for @aiSessionConfirm.
  ///
  /// In en, this message translates to:
  /// **'Use this key for this session?'**
  String get aiSessionConfirm;

  /// No description provided for @aiSessionAccept.
  ///
  /// In en, this message translates to:
  /// **'Use for this session'**
  String get aiSessionAccept;

  /// No description provided for @aiSessionLocal.
  ///
  /// In en, this message translates to:
  /// **'Saving the provider sends nothing.'**
  String get aiSessionLocal;

  /// No description provided for @aiSessionSaved.
  ///
  /// In en, this message translates to:
  /// **'Provider saved. The key is available until you quit.'**
  String get aiSessionSaved;

  /// No description provided for @aiSessionPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Cloud AI is optional. Only an approved summary shares statistics. Individual readings and note text stay on this Mac. For wellness only.'**
  String get aiSessionPrivacy;

  /// No description provided for @aiSendTitle.
  ///
  /// In en, this message translates to:
  /// **'Send a 24-hour summary?'**
  String get aiSendTitle;

  /// No description provided for @aiSendDetails.
  ///
  /// In en, this message translates to:
  /// **'This provider receives your API key for authentication, glucose statistics, event counts and total logged carbohydrates. Its retention policy applies. OpenGlucose saves the result on this device.'**
  String get aiSendDetails;

  /// No description provided for @aiSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'24-hour glucose summary'**
  String get aiSummaryTitle;

  /// No description provided for @aiSummaryAverage.
  ///
  /// In en, this message translates to:
  /// **'Average glucose'**
  String get aiSummaryAverage;

  /// No description provided for @aiSummaryRange.
  ///
  /// In en, this message translates to:
  /// **'Lowest to highest'**
  String get aiSummaryRange;

  /// No description provided for @aiSummarySpread.
  ///
  /// In en, this message translates to:
  /// **'Standard deviation'**
  String get aiSummarySpread;

  /// No description provided for @aiSummaryDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'The provider selected these statistics. OpenGlucose calculated the values on this device. For wellness only.'**
  String get aiSummaryDisclaimer;

  /// No description provided for @aiSendAction.
  ///
  /// In en, this message translates to:
  /// **'Send summary'**
  String get aiSendAction;

  /// No description provided for @aiProviderChanged.
  ///
  /// In en, this message translates to:
  /// **'Enter a new key for the changed provider or authentication method.'**
  String get aiProviderChanged;

  /// No description provided for @aiInvalidProvider.
  ///
  /// In en, this message translates to:
  /// **'Enter a model and an HTTPS URL without credentials, a query or a fragment. Keep your key in the API key field only.'**
  String get aiInvalidProvider;

  /// No description provided for @aiSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save the provider settings. Try again.'**
  String get aiSaveFailed;

  /// No description provided for @aiStorageFailed.
  ///
  /// In en, this message translates to:
  /// **'Secure storage is unavailable. Try again after unlocking your device.'**
  String get aiStorageFailed;

  /// No description provided for @aiMissingCoverage.
  ///
  /// In en, this message translates to:
  /// **'A summary needs at least 24 readings spanning 12 hours in the past day. Nothing was sent.'**
  String get aiMissingCoverage;

  /// No description provided for @aiNeedsKey.
  ///
  /// In en, this message translates to:
  /// **'Enter an API key to enable cloud AI for this session.'**
  String get aiNeedsKey;

  /// No description provided for @apiKeySavedMask.
  ///
  /// In en, this message translates to:
  /// **'•••••••• (saved)'**
  String get apiKeySavedMask;

  /// No description provided for @pasteApiKey.
  ///
  /// In en, this message translates to:
  /// **'Paste your key'**
  String get pasteApiKey;

  /// No description provided for @apiKeySavedHint.
  ///
  /// In en, this message translates to:
  /// **'A key is saved. Leave blank to keep it.'**
  String get apiKeySavedHint;

  /// No description provided for @apiKeyPlainTextHint.
  ///
  /// In en, this message translates to:
  /// **'Never stored in plain text.'**
  String get apiKeyPlainTextHint;

  /// No description provided for @saveProvider.
  ///
  /// In en, this message translates to:
  /// **'Save provider'**
  String get saveProvider;

  /// No description provided for @removeKey.
  ///
  /// In en, this message translates to:
  /// **'Remove key'**
  String get removeKey;

  /// No description provided for @aiGenerateSummary.
  ///
  /// In en, this message translates to:
  /// **'Generate summary'**
  String get aiGenerateSummary;

  /// No description provided for @aiTestConnection.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get aiTestConnection;

  /// No description provided for @aiTestTitle.
  ///
  /// In en, this message translates to:
  /// **'Save provider and test connection?'**
  String get aiTestTitle;

  /// No description provided for @aiTestDetails.
  ///
  /// In en, this message translates to:
  /// **'The provider receives your API key, model name and a request to reply “OK”. No health data is sent.'**
  String get aiTestDetails;

  /// No description provided for @aiTestAccept.
  ///
  /// In en, this message translates to:
  /// **'Save and test'**
  String get aiTestAccept;

  /// No description provided for @aiTesting.
  ///
  /// In en, this message translates to:
  /// **'Testing connection…'**
  String get aiTesting;

  /// No description provided for @aiTestPassed.
  ///
  /// In en, this message translates to:
  /// **'Connection verified.'**
  String get aiTestPassed;

  /// No description provided for @aiTestFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t verify the connection. Check the provider settings.'**
  String get aiTestFailed;

  /// No description provided for @providerSettingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved.'**
  String get providerSettingsSaved;

  /// No description provided for @apiKeyRemoved.
  ///
  /// In en, this message translates to:
  /// **'API key removed.'**
  String get apiKeyRemoved;

  /// No description provided for @savingProviderSettings.
  ///
  /// In en, this message translates to:
  /// **'Saving provider settings…'**
  String get savingProviderSettings;

  /// No description provided for @enableCloudAiBeforeTesting.
  ///
  /// In en, this message translates to:
  /// **'Enable cloud AI before testing.'**
  String get enableCloudAiBeforeTesting;

  /// No description provided for @addApiKeyBeforeTesting.
  ///
  /// In en, this message translates to:
  /// **'Enter an API key first.'**
  String get addApiKeyBeforeTesting;

  /// No description provided for @generatingAiInsight.
  ///
  /// In en, this message translates to:
  /// **'Generating…'**
  String get generatingAiInsight;

  /// No description provided for @aiDisabledOrNoKey.
  ///
  /// In en, this message translates to:
  /// **'AI is disabled or no key set.'**
  String get aiDisabledOrNoKey;

  /// No description provided for @generatedAndSaved.
  ///
  /// In en, this message translates to:
  /// **'Generated & saved: \"{title}\".'**
  String generatedAndSaved(String title);

  /// No description provided for @couldNotGenerateAiInsight.
  ///
  /// In en, this message translates to:
  /// **'Could not generate the AI insight.'**
  String get couldNotGenerateAiInsight;

  /// No description provided for @integrations.
  ///
  /// In en, this message translates to:
  /// **'Integrations'**
  String get integrations;

  /// No description provided for @integrationsIntro.
  ///
  /// In en, this message translates to:
  /// **'Choose what to show on your chart and what to share with Apple Health.'**
  String get integrationsIntro;

  /// No description provided for @healthChartTitle.
  ///
  /// In en, this message translates to:
  /// **'Show on chart'**
  String get healthChartTitle;

  /// No description provided for @healthChartAppleIntro.
  ///
  /// In en, this message translates to:
  /// **'Read the last 24 hours from Apple Health. Expand a group to choose individual items.'**
  String get healthChartAppleIntro;

  /// No description provided for @healthChartAllowAll.
  ///
  /// In en, this message translates to:
  /// **'Allow all'**
  String get healthChartAllowAll;

  /// No description provided for @healthChartTurnOffAll.
  ///
  /// In en, this message translates to:
  /// **'Turn off all'**
  String get healthChartTurnOffAll;

  /// No description provided for @healthChartPeriods.
  ///
  /// In en, this message translates to:
  /// **'Sleep & workouts'**
  String get healthChartPeriods;

  /// No description provided for @healthChartFoodDrinks.
  ///
  /// In en, this message translates to:
  /// **'Food & drinks'**
  String get healthChartFoodDrinks;

  /// No description provided for @healthConnect.
  ///
  /// In en, this message translates to:
  /// **'Health Connect'**
  String get healthConnect;

  /// No description provided for @healthConnectSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sleep, food, workouts and more'**
  String get healthConnectSubtitle;

  /// No description provided for @healthConnectIntro.
  ///
  /// In en, this message translates to:
  /// **'Show activity on your chart or share glucose with Health Connect.'**
  String get healthConnectIntro;

  /// No description provided for @healthActivities.
  ///
  /// In en, this message translates to:
  /// **'Activities'**
  String get healthActivities;

  /// No description provided for @samsungHealthTitle.
  ///
  /// In en, this message translates to:
  /// **'Samsung Health & Galaxy Watch'**
  String get samsungHealthTitle;

  /// No description provided for @samsungHealthSetup.
  ///
  /// In en, this message translates to:
  /// **'In Samsung Health → Settings → Health Connect, allow Samsung Health to write sleep and exercise data. Turn on Sleep and Workouts here to see them on the Now chart.'**
  String get samsungHealthSetup;

  /// No description provided for @samsungHealthSync.
  ///
  /// In en, this message translates to:
  /// **'Pull down in Samsung Health to sync your watch, then refresh the chart here.'**
  String get samsungHealthSync;

  /// No description provided for @healthConnectExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export to Health Connect'**
  String get healthConnectExportTitle;

  /// No description provided for @healthConnectExportDescription.
  ///
  /// In en, this message translates to:
  /// **'Tap Sync now to share confirmed sensor glucose readings and times. Samsung Health can read them if you allow it in Health Connect.'**
  String get healthConnectExportDescription;

  /// No description provided for @healthConnectEnableFirst.
  ///
  /// In en, this message translates to:
  /// **'Turn on Health Connect export before syncing.'**
  String get healthConnectEnableFirst;

  /// No description provided for @healthConnectGlucoseDenied.
  ///
  /// In en, this message translates to:
  /// **'Allow glucose writes in Health Connect, then try again.'**
  String get healthConnectGlucoseDenied;

  /// No description provided for @healthConnectGlucoseFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not sync glucose. Check Health Connect and try again.'**
  String get healthConnectGlucoseFailed;

  /// No description provided for @wearGlucoseTitle.
  ///
  /// In en, this message translates to:
  /// **'Glucose on Wear OS'**
  String get wearGlucoseTitle;

  /// No description provided for @wearGlucoseSetup.
  ///
  /// In en, this message translates to:
  /// **'Install OpenGlucose and add its complication to your watch face. All nearby paired watches with this complication can show each glucose reading for up to 10 minutes, even when locked or disconnected. Google Play services may relay readings through Google’s servers.'**
  String get wearGlucoseSetup;

  /// No description provided for @wearGlucoseDisableFailed.
  ///
  /// In en, this message translates to:
  /// **'Sharing stopped. It may resume after restart. Retry turning it off.'**
  String get wearGlucoseDisableFailed;

  /// No description provided for @wearGlucoseRetryDisable.
  ///
  /// In en, this message translates to:
  /// **'Retry turning off'**
  String get wearGlucoseRetryDisable;

  /// No description provided for @wearGlucoseUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t reach your watch. Check the watch app and connection.'**
  String get wearGlucoseUnavailable;

  /// No description provided for @wearGlucoseWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for a recent reading.'**
  String get wearGlucoseWaiting;

  /// No description provided for @wearGlucoseFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save your watch preference.'**
  String get wearGlucoseFailed;

  /// No description provided for @wearGlucoseSent.
  ///
  /// In en, this message translates to:
  /// **'Sent to watch'**
  String get wearGlucoseSent;

  /// No description provided for @wearGlucoseRetry.
  ///
  /// In en, this message translates to:
  /// **'Send again'**
  String get wearGlucoseRetry;

  /// No description provided for @healthConnectPermissions.
  ///
  /// In en, this message translates to:
  /// **'Turn a category off to remove it from the chart. Android may group related permissions. Manage access in Health Connect.'**
  String get healthConnectPermissions;

  /// No description provided for @healthConnectOpen.
  ///
  /// In en, this message translates to:
  /// **'Open Health Connect'**
  String get healthConnectOpen;

  /// No description provided for @healthConnectUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Health Connect is unavailable. Check for an update or install it on a supported device.'**
  String get healthConnectUnavailable;

  /// No description provided for @healthConnectDenied.
  ///
  /// In en, this message translates to:
  /// **'Allow access in Health Connect, then try again.'**
  String get healthConnectDenied;

  /// No description provided for @healthConnectReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read only. Manage this record in Health Connect.'**
  String get healthConnectReadOnly;

  /// No description provided for @healthConnectSleepDetail.
  ///
  /// In en, this message translates to:
  /// **'Sleep stages up to 30 minutes apart form one session. Breaks don’t count toward sleep. Without stage data, the full recorded time counts.'**
  String get healthConnectSleepDetail;

  /// No description provided for @healthChartDemo.
  ///
  /// In en, this message translates to:
  /// **'Health data is unavailable with simulated glucose.'**
  String get healthChartDemo;

  /// No description provided for @healthChartRecords.
  ///
  /// In en, this message translates to:
  /// **'View records'**
  String get healthChartRecords;

  /// No description provided for @healthChartFood.
  ///
  /// In en, this message translates to:
  /// **'Food & calories'**
  String get healthChartFood;

  /// No description provided for @healthChartFoodDetail.
  ///
  /// In en, this message translates to:
  /// **'Food names when available, calories, carbs, protein, fat, sugar and fiber.'**
  String get healthChartFoodDetail;

  /// No description provided for @healthChartWater.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get healthChartWater;

  /// No description provided for @healthChartCaffeine.
  ///
  /// In en, this message translates to:
  /// **'Caffeine'**
  String get healthChartCaffeine;

  /// No description provided for @healthChartActiveEnergy.
  ///
  /// In en, this message translates to:
  /// **'Active calories'**
  String get healthChartActiveEnergy;

  /// No description provided for @healthChartBasalEnergy.
  ///
  /// In en, this message translates to:
  /// **'Resting calories'**
  String get healthChartBasalEnergy;

  /// No description provided for @healthChartBasalEstimate.
  ///
  /// In en, this message translates to:
  /// **'Health Connect may estimate resting calories from your basal metabolic rate.'**
  String get healthChartBasalEstimate;

  /// No description provided for @healthChartSteps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get healthChartSteps;

  /// No description provided for @healthChartDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get healthChartDistance;

  /// No description provided for @healthChartWalkingRunning.
  ///
  /// In en, this message translates to:
  /// **'Walking & running distance'**
  String get healthChartWalkingRunning;

  /// No description provided for @healthChartExerciseTime.
  ///
  /// In en, this message translates to:
  /// **'Exercise minutes'**
  String get healthChartExerciseTime;

  /// No description provided for @healthChartFlights.
  ///
  /// In en, this message translates to:
  /// **'Flights climbed'**
  String get healthChartFlights;

  /// No description provided for @healthChartHeartRate.
  ///
  /// In en, this message translates to:
  /// **'Heart rate'**
  String get healthChartHeartRate;

  /// No description provided for @healthChartRestingHeartRate.
  ///
  /// In en, this message translates to:
  /// **'Resting heart rate'**
  String get healthChartRestingHeartRate;

  /// No description provided for @healthChartHrv.
  ///
  /// In en, this message translates to:
  /// **'Heart rate variability'**
  String get healthChartHrv;

  /// No description provided for @healthChartRespiratoryRate.
  ///
  /// In en, this message translates to:
  /// **'Breathing rate'**
  String get healthChartRespiratoryRate;

  /// No description provided for @healthChartOxygen.
  ///
  /// In en, this message translates to:
  /// **'Blood oxygen'**
  String get healthChartOxygen;

  /// No description provided for @healthChartWeight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get healthChartWeight;

  /// No description provided for @healthChartBodyFat.
  ///
  /// In en, this message translates to:
  /// **'Body fat'**
  String get healthChartBodyFat;

  /// No description provided for @healthChartMindful.
  ///
  /// In en, this message translates to:
  /// **'Mindfulness'**
  String get healthChartMindful;

  /// No description provided for @healthChartCalories.
  ///
  /// In en, this message translates to:
  /// **'Calories eaten'**
  String get healthChartCalories;

  /// No description provided for @healthChartCarbs.
  ///
  /// In en, this message translates to:
  /// **'Carbohydrates'**
  String get healthChartCarbs;

  /// No description provided for @healthChartProtein.
  ///
  /// In en, this message translates to:
  /// **'Protein'**
  String get healthChartProtein;

  /// No description provided for @healthChartFat.
  ///
  /// In en, this message translates to:
  /// **'Fat'**
  String get healthChartFat;

  /// No description provided for @healthChartSugar.
  ///
  /// In en, this message translates to:
  /// **'Sugar'**
  String get healthChartSugar;

  /// No description provided for @healthChartFiber.
  ///
  /// In en, this message translates to:
  /// **'Fiber'**
  String get healthChartFiber;

  /// No description provided for @healthChartDrinks.
  ///
  /// In en, this message translates to:
  /// **'Water & caffeine'**
  String get healthChartDrinks;

  /// No description provided for @healthChartActivity.
  ///
  /// In en, this message translates to:
  /// **'Movement & energy'**
  String get healthChartActivity;

  /// No description provided for @healthChartBody.
  ///
  /// In en, this message translates to:
  /// **'Body & mindfulness'**
  String get healthChartBody;

  /// No description provided for @healthChartHourlyTotal.
  ///
  /// In en, this message translates to:
  /// **'Total for this time period.'**
  String get healthChartHourlyTotal;

  /// No description provided for @healthChartHourlyAverage.
  ///
  /// In en, this message translates to:
  /// **'Average for this time period.'**
  String get healthChartHourlyAverage;

  /// No description provided for @healthChartBreathsUnit.
  ///
  /// In en, this message translates to:
  /// **'breaths/min'**
  String get healthChartBreathsUnit;

  /// No description provided for @healthChartStepUnit.
  ///
  /// In en, this message translates to:
  /// **'steps'**
  String get healthChartStepUnit;

  /// No description provided for @healthChartFlightUnit.
  ///
  /// In en, this message translates to:
  /// **'flights'**
  String get healthChartFlightUnit;

  /// No description provided for @healthChartMinuteUnit.
  ///
  /// In en, this message translates to:
  /// **'min'**
  String get healthChartMinuteUnit;

  /// No description provided for @healthChartBeatUnit.
  ///
  /// In en, this message translates to:
  /// **'bpm'**
  String get healthChartBeatUnit;

  /// No description provided for @healthGlucoseExport.
  ///
  /// In en, this message translates to:
  /// **'Glucose export'**
  String get healthGlucoseExport;

  /// No description provided for @healthChartIntro.
  ///
  /// In en, this message translates to:
  /// **'The last 24 hours refresh when you open the app and every 5 minutes while active. These records stay out of Log.'**
  String get healthChartIntro;

  /// No description provided for @healthChartSleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get healthChartSleep;

  /// No description provided for @healthChartWorkout.
  ///
  /// In en, this message translates to:
  /// **'Workouts'**
  String get healthChartWorkout;

  /// No description provided for @healthChartRefreshing.
  ///
  /// In en, this message translates to:
  /// **'Refreshing…'**
  String get healthChartRefreshing;

  /// No description provided for @healthChartAuthorizing.
  ///
  /// In en, this message translates to:
  /// **'Waiting for permission…'**
  String get healthChartAuthorizing;

  /// No description provided for @healthChartAuthorizationTimeout.
  ///
  /// In en, this message translates to:
  /// **'The permission request timed out. Check your health permissions and try again.'**
  String get healthChartAuthorizationTimeout;

  /// No description provided for @healthChartRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh chart'**
  String get healthChartRefresh;

  /// No description provided for @healthChartEmpty.
  ///
  /// In en, this message translates to:
  /// **'No accessible data in the last 24 hours. Check your sharing settings.'**
  String get healthChartEmpty;

  /// No description provided for @healthChartUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Apple Health is unavailable on this device.'**
  String get healthChartUnavailable;

  /// No description provided for @healthChartFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh. Unlock your phone and try again.'**
  String get healthChartFailed;

  /// No description provided for @healthChartSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save this choice. Check system permissions before reopening the app.'**
  String get healthChartSaveFailed;

  /// No description provided for @healthChartEventsHidden.
  ///
  /// In en, this message translates to:
  /// **'In Settings → Design, turn on Show events on chart to see these periods.'**
  String get healthChartEventsHidden;

  /// No description provided for @healthChartReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read only. Manage this record in Apple Health.'**
  String get healthChartReadOnly;

  /// No description provided for @healthChartSleepDetail.
  ///
  /// In en, this message translates to:
  /// **'Sleep stages up to 30 minutes apart form one session. Breaks and time marked as in bed don’t count toward sleep.'**
  String get healthChartSleepDetail;

  /// No description provided for @healthChartWorkoutDetail.
  ///
  /// In en, this message translates to:
  /// **'Matching workout times appear once. Other workouts are shown separately.'**
  String get healthChartWorkoutDetail;

  /// No description provided for @healthChartPermissions.
  ///
  /// In en, this message translates to:
  /// **'Checkmarks show your chart choices. Manage read access in the Health app.'**
  String get healthChartPermissions;

  /// No description provided for @chartMissingReading.
  ///
  /// In en, this message translates to:
  /// **'No reading at this time'**
  String get chartMissingReading;

  /// No description provided for @appleHealthExportDescription.
  ///
  /// In en, this message translates to:
  /// **'Turn on export and tap Sync now to send confirmed sensor glucose and timestamps to Apple Health. Display adjustments do not apply. A retry after an interruption may create duplicates.'**
  String get appleHealthExportDescription;

  /// No description provided for @appleHealthOnlyOnIos.
  ///
  /// In en, this message translates to:
  /// **'Apple Health is only available on iOS.'**
  String get appleHealthOnlyOnIos;

  /// No description provided for @appleHealthDisabledWithSimulatedData.
  ///
  /// In en, this message translates to:
  /// **'Apple Health export is disabled while using simulated or mock sensor data.'**
  String get appleHealthDisabledWithSimulatedData;

  /// No description provided for @exportToAppleHealth.
  ///
  /// In en, this message translates to:
  /// **'Export to Apple Health'**
  String get exportToAppleHealth;

  /// No description provided for @neverSynced.
  ///
  /// In en, this message translates to:
  /// **'Never synced'**
  String get neverSynced;

  /// No description provided for @lastSyncedAt.
  ///
  /// In en, this message translates to:
  /// **'Last synced {time}'**
  String lastSyncedAt(String time);

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @appleHealthExportUnavailableInThisMode.
  ///
  /// In en, this message translates to:
  /// **'Apple Health export is unavailable in this mode.'**
  String get appleHealthExportUnavailableInThisMode;

  /// No description provided for @appleHealthAccessNotGranted.
  ///
  /// In en, this message translates to:
  /// **'Apple Health access was not granted.'**
  String get appleHealthAccessNotGranted;

  /// No description provided for @turnOnAppleHealthBeforeSyncing.
  ///
  /// In en, this message translates to:
  /// **'Turn on Apple Health export before syncing.'**
  String get turnOnAppleHealthBeforeSyncing;

  /// No description provided for @appleHealthSyncedReadings.
  ///
  /// In en, this message translates to:
  /// **'Synced {count} {count, plural, one{reading} other{readings}}.'**
  String appleHealthSyncedReadings(int count);

  /// No description provided for @appleHealthSyncPartial.
  ///
  /// In en, this message translates to:
  /// **'Synced {count} {count, plural, one{reading} other{readings}}, then export stopped.'**
  String appleHealthSyncPartial(int count);

  /// No description provided for @appleHealthSyncPartialWithReason.
  ///
  /// In en, this message translates to:
  /// **'Synced {count} {count, plural, one{reading} other{readings}}, then export stopped: {reason}'**
  String appleHealthSyncPartialWithReason(int count, String reason);

  /// No description provided for @appleHealthAlreadyUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Already up to date.'**
  String get appleHealthAlreadyUpToDate;

  /// No description provided for @appleHealthExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed.'**
  String get appleHealthExportFailed;

  /// No description provided for @appleHealthSampleRejected.
  ///
  /// In en, this message translates to:
  /// **'HealthKit rejected a glucose sample.'**
  String get appleHealthSampleRejected;

  /// No description provided for @appleHealthCouldNotSaveSample.
  ///
  /// In en, this message translates to:
  /// **'Apple Health could not save a glucose sample.'**
  String get appleHealthCouldNotSaveSample;

  /// No description provided for @appleHealthExportCouldNotComplete.
  ///
  /// In en, this message translates to:
  /// **'Apple Health export could not be completed.'**
  String get appleHealthExportCouldNotComplete;

  /// No description provided for @appleHealthWritesDisabled.
  ///
  /// In en, this message translates to:
  /// **'Apple Health writes are disabled for this mode.'**
  String get appleHealthWritesDisabled;

  /// No description provided for @macosWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'OpenGlucose for Mac'**
  String get macosWelcomeTitle;

  /// No description provided for @macosWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'Explore glucose trends with sample readings. The sample dashboard works without a sensor. Sensor compatibility depends on the Mac and sensor firmware.'**
  String get macosWelcomeBody;

  /// No description provided for @macosWelcomeContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue to OpenGlucose'**
  String get macosWelcomeContinue;

  /// No description provided for @macosMenuBarAdjusted.
  ///
  /// In en, this message translates to:
  /// **'Adjusted'**
  String get macosMenuBarAdjusted;

  /// No description provided for @macosWelcomeSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save your choice. Please try again.'**
  String get macosWelcomeSaveFailed;

  /// No description provided for @macosPreviewLimitations.
  ///
  /// In en, this message translates to:
  /// **'macOS limitations'**
  String get macosPreviewLimitations;

  /// No description provided for @macosTransportPreview.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth on Mac'**
  String get macosTransportPreview;

  /// No description provided for @macosTransportPreviewDescription.
  ///
  /// In en, this message translates to:
  /// **'Sync was tested with one Mac and one sensor. Other setups are unverified. “Unpair sensor” is experimental. OpenGlucose cannot remove a system Bluetooth bond on your Mac.'**
  String get macosTransportPreviewDescription;

  /// No description provided for @messageWarmupTitle.
  ///
  /// In en, this message translates to:
  /// **'Warming up'**
  String get messageWarmupTitle;

  /// No description provided for @messageWarmupBody.
  ///
  /// In en, this message translates to:
  /// **'Readings will appear after the sensor finishes warming up.'**
  String get messageWarmupBody;

  /// No description provided for @messageTapReadingTitle.
  ///
  /// In en, this message translates to:
  /// **'Tip'**
  String get messageTapReadingTitle;

  /// No description provided for @messageTapReadingBody.
  ///
  /// In en, this message translates to:
  /// **'Tap a point on the chart to see the exact reading and time.'**
  String get messageTapReadingBody;

  /// No description provided for @scenarioWarmup.
  ///
  /// In en, this message translates to:
  /// **'Warmup'**
  String get scenarioWarmup;

  /// No description provided for @scenarioActiveNormal.
  ///
  /// In en, this message translates to:
  /// **'Active — normal'**
  String get scenarioActiveNormal;

  /// No description provided for @scenarioActiveHigh.
  ///
  /// In en, this message translates to:
  /// **'Active — high (alert)'**
  String get scenarioActiveHigh;

  /// No description provided for @scenarioActiveLow.
  ///
  /// In en, this message translates to:
  /// **'Active — low (alert)'**
  String get scenarioActiveLow;

  /// No description provided for @scenarioRapidRise.
  ///
  /// In en, this message translates to:
  /// **'Rapid rise'**
  String get scenarioRapidRise;

  /// No description provided for @scenarioRapidFall.
  ///
  /// In en, this message translates to:
  /// **'Rapid fall'**
  String get scenarioRapidFall;

  /// No description provided for @scenarioExpiringSoon.
  ///
  /// In en, this message translates to:
  /// **'Expiring soon'**
  String get scenarioExpiringSoon;

  /// No description provided for @scenarioExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get scenarioExpired;

  /// No description provided for @scenarioSignalLoss.
  ///
  /// In en, this message translates to:
  /// **'Signal loss'**
  String get scenarioSignalLoss;

  /// No description provided for @scenarioDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get scenarioDisconnected;

  /// No description provided for @scenarioMultiSensorHistory.
  ///
  /// In en, this message translates to:
  /// **'Multi-sensor history'**
  String get scenarioMultiSensorHistory;

  /// No description provided for @scenarioError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get scenarioError;

  /// No description provided for @scenarioWarmupDescription.
  ///
  /// In en, this message translates to:
  /// **'Inside the ~1h warmup window — no readings yet.'**
  String get scenarioWarmupDescription;

  /// No description provided for @scenarioActiveNormalDescription.
  ///
  /// In en, this message translates to:
  /// **'Healthy in-range glucose, gently waving.'**
  String get scenarioActiveNormalDescription;

  /// No description provided for @scenarioActiveHighDescription.
  ///
  /// In en, this message translates to:
  /// **'Sustained high glucose — triggers a high alert.'**
  String get scenarioActiveHighDescription;

  /// No description provided for @scenarioActiveLowDescription.
  ///
  /// In en, this message translates to:
  /// **'Sustained low glucose — triggers a low alert.'**
  String get scenarioActiveLowDescription;

  /// No description provided for @scenarioRapidRiseDescription.
  ///
  /// In en, this message translates to:
  /// **'Glucose climbing fast (rising trend).'**
  String get scenarioRapidRiseDescription;

  /// No description provided for @scenarioRapidFallDescription.
  ///
  /// In en, this message translates to:
  /// **'Glucose dropping fast (falling trend).'**
  String get scenarioRapidFallDescription;

  /// No description provided for @scenarioExpiringSoonDescription.
  ///
  /// In en, this message translates to:
  /// **'A few hours left on the 15-day sensor.'**
  String get scenarioExpiringSoonDescription;

  /// No description provided for @scenarioExpiredDescription.
  ///
  /// In en, this message translates to:
  /// **'Sensor expired — offboarding state.'**
  String get scenarioExpiredDescription;

  /// No description provided for @scenarioSignalLossDescription.
  ///
  /// In en, this message translates to:
  /// **'Connected but signal lost — readings are stale.'**
  String get scenarioSignalLossDescription;

  /// No description provided for @scenarioDisconnectedDescription.
  ///
  /// In en, this message translates to:
  /// **'Disconnected with last-known data.'**
  String get scenarioDisconnectedDescription;

  /// No description provided for @scenarioMultiSensorHistoryDescription.
  ///
  /// In en, this message translates to:
  /// **'Current sensor with carried-over previous-sensor history.'**
  String get scenarioMultiSensorHistoryDescription;

  /// No description provided for @scenarioErrorDescription.
  ///
  /// In en, this message translates to:
  /// **'Hard error with no usable data.'**
  String get scenarioErrorDescription;

  /// No description provided for @glanceNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get glanceNow;

  /// No description provided for @glanceTrends.
  ///
  /// In en, this message translates to:
  /// **'Trends'**
  String get glanceTrends;

  /// No description provided for @glanceLog.
  ///
  /// In en, this message translates to:
  /// **'Log'**
  String get glanceLog;

  /// No description provided for @glanceInRange.
  ///
  /// In en, this message translates to:
  /// **'In range'**
  String get glanceInRange;

  /// No description provided for @glanceHigh.
  ///
  /// In en, this message translates to:
  /// **'Above range'**
  String get glanceHigh;

  /// No description provided for @glanceLow.
  ///
  /// In en, this message translates to:
  /// **'Below range'**
  String get glanceLow;

  /// No description provided for @glanceDelayed.
  ///
  /// In en, this message translates to:
  /// **'Reading delayed'**
  String get glanceDelayed;

  /// No description provided for @glanceUnknownTime.
  ///
  /// In en, this message translates to:
  /// **'Time unavailable'**
  String get glanceUnknownTime;

  /// No description provided for @glanceFuture.
  ///
  /// In en, this message translates to:
  /// **'Check reading time'**
  String get glanceFuture;

  /// No description provided for @glanceHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get glanceHistory;

  /// No description provided for @glanceDesign.
  ///
  /// In en, this message translates to:
  /// **'Design'**
  String get glanceDesign;

  /// No description provided for @glanceDesignCaption.
  ///
  /// In en, this message translates to:
  /// **'Appearance, text and chart'**
  String get glanceDesignCaption;

  /// No description provided for @glanceMode.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get glanceMode;

  /// No description provided for @glanceLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get glanceLight;

  /// No description provided for @glanceDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get glanceDark;

  /// No description provided for @glanceSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get glanceSystem;

  /// No description provided for @glanceText.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get glanceText;

  /// No description provided for @glanceStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get glanceStandard;

  /// No description provided for @glanceLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get glanceLarge;

  /// No description provided for @glanceLarger.
  ///
  /// In en, this message translates to:
  /// **'Larger'**
  String get glanceLarger;

  /// No description provided for @glanceDefaultWindow.
  ///
  /// In en, this message translates to:
  /// **'Default time range'**
  String get glanceDefaultWindow;

  /// No description provided for @glanceRangeBand.
  ///
  /// In en, this message translates to:
  /// **'Shade reference range'**
  String get glanceRangeBand;

  /// No description provided for @glanceRangeColors.
  ///
  /// In en, this message translates to:
  /// **'Glucose status colors'**
  String get glanceRangeColors;

  /// No description provided for @glanceEventColors.
  ///
  /// In en, this message translates to:
  /// **'Event colors'**
  String get glanceEventColors;

  /// No description provided for @glanceEvents.
  ///
  /// In en, this message translates to:
  /// **'Show events on chart'**
  String get glanceEvents;

  /// No description provided for @glanceSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save design changes.'**
  String get glanceSaveError;

  /// No description provided for @glanceAdjusted.
  ///
  /// In en, this message translates to:
  /// **'Adjusted'**
  String get glanceAdjusted;

  /// No description provided for @glanceDemo.
  ///
  /// In en, this message translates to:
  /// **'Demo'**
  String get glanceDemo;

  /// No description provided for @glanceReturn.
  ///
  /// In en, this message translates to:
  /// **'Back to latest'**
  String get glanceReturn;

  /// No description provided for @glanceSteady.
  ///
  /// In en, this message translates to:
  /// **'Steady'**
  String get glanceSteady;

  /// No description provided for @glanceRising.
  ///
  /// In en, this message translates to:
  /// **'Rising'**
  String get glanceRising;

  /// No description provided for @glanceFalling.
  ///
  /// In en, this message translates to:
  /// **'Falling'**
  String get glanceFalling;

  /// No description provided for @glanceSample.
  ///
  /// In en, this message translates to:
  /// **'Sample data'**
  String get glanceSample;

  /// No description provided for @glanceReset.
  ///
  /// In en, this message translates to:
  /// **'Reset design'**
  String get glanceReset;

  /// No description provided for @glanceSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing'**
  String get glanceSyncing;

  /// No description provided for @chartNoReadings.
  ///
  /// In en, this message translates to:
  /// **'No readings in this period'**
  String get chartNoReadings;

  /// No description provided for @chartMorePeriods.
  ///
  /// In en, this message translates to:
  /// **'More time ranges'**
  String get chartMorePeriods;

  /// No description provided for @chartProvisional.
  ///
  /// In en, this message translates to:
  /// **'Provisional'**
  String get chartProvisional;

  /// No description provided for @chartEventGroup.
  ///
  /// In en, this message translates to:
  /// **'{count} events'**
  String chartEventGroup(int count);

  /// No description provided for @peakAtSelection.
  ///
  /// In en, this message translates to:
  /// **'At peak'**
  String get peakAtSelection;

  /// No description provided for @peakIntervalEndHint.
  ///
  /// In en, this message translates to:
  /// **'For sleep and exercise, this is the end time.'**
  String get peakIntervalEndHint;

  /// No description provided for @peakUnlabeledRise.
  ///
  /// In en, this message translates to:
  /// **'Unlabeled rise'**
  String get peakUnlabeledRise;

  /// No description provided for @peakRise.
  ///
  /// In en, this message translates to:
  /// **'{change} in {duration}'**
  String peakRise(String change, String duration);

  /// No description provided for @peakTimeBefore.
  ///
  /// In en, this message translates to:
  /// **'{duration} before peak'**
  String peakTimeBefore(String duration);

  /// No description provided for @fastingTitle.
  ///
  /// In en, this message translates to:
  /// **'Fasting'**
  String get fastingTitle;

  /// No description provided for @fastingEatingWindow.
  ///
  /// In en, this message translates to:
  /// **'Eating window'**
  String get fastingEatingWindow;

  /// No description provided for @fastingElapsed.
  ///
  /// In en, this message translates to:
  /// **'Fasting {duration}'**
  String fastingElapsed(String duration);

  /// No description provided for @fastingAbout.
  ///
  /// In en, this message translates to:
  /// **'Fasting about {duration}'**
  String fastingAbout(String duration);

  /// No description provided for @fastingUpTo.
  ///
  /// In en, this message translates to:
  /// **'Fasting up to {duration}'**
  String fastingUpTo(String duration);

  /// No description provided for @fastingOpens.
  ///
  /// In en, this message translates to:
  /// **'Eat from {time}'**
  String fastingOpens(String time);

  /// No description provided for @fastingCloses.
  ///
  /// In en, this message translates to:
  /// **'Eat until {time}'**
  String fastingCloses(String time);

  /// No description provided for @fastingUnknown.
  ///
  /// In en, this message translates to:
  /// **'Log your last meal'**
  String get fastingUnknown;

  /// No description provided for @fastingLow.
  ///
  /// In en, this message translates to:
  /// **'Below your range'**
  String get fastingLow;

  /// No description provided for @fastingLowDetail.
  ///
  /// In en, this message translates to:
  /// **'Fasting timer hidden'**
  String get fastingLowDetail;

  /// No description provided for @fastingGoal.
  ///
  /// In en, this message translates to:
  /// **'Goal {duration}'**
  String fastingGoal(String duration);

  /// No description provided for @fastingSince.
  ///
  /// In en, this message translates to:
  /// **'Last food {time}'**
  String fastingSince(String time);

  /// No description provided for @fastingGuess.
  ///
  /// In en, this message translates to:
  /// **'Estimated from a glucose rise'**
  String get fastingGuess;

  /// No description provided for @fastingReview.
  ///
  /// In en, this message translates to:
  /// **'Not food? Review the rise'**
  String get fastingReview;

  /// No description provided for @fastingGap.
  ///
  /// In en, this message translates to:
  /// **'Some readings are missing, so you may have eaten more recently.'**
  String get fastingGap;

  /// No description provided for @fastingStarts.
  ///
  /// In en, this message translates to:
  /// **'Opens at'**
  String get fastingStarts;

  /// No description provided for @fastingPossibleMeal.
  ///
  /// In en, this message translates to:
  /// **'Possible meal'**
  String get fastingPossibleMeal;

  /// No description provided for @fastingDetect.
  ///
  /// In en, this message translates to:
  /// **'A clear rise can change the fasting estimate even below {limit}. Tap ? to confirm or rule out a meal. Log meals that cause no rise.'**
  String fastingDetect(String limit);

  /// No description provided for @fastingSafety.
  ///
  /// In en, this message translates to:
  /// **'Fasting can cause low glucose. Talk to your clinician first if you take diabetes medicine, are pregnant or have had an eating disorder.'**
  String get fastingSafety;

  /// No description provided for @fastingOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get fastingOff;

  /// No description provided for @peakAsk.
  ///
  /// In en, this message translates to:
  /// **'Rise to {value}. Add what happened'**
  String peakAsk(String value);

  /// No description provided for @peakEarlier.
  ///
  /// In en, this message translates to:
  /// **'5 minutes earlier'**
  String get peakEarlier;

  /// No description provided for @peakLater.
  ///
  /// In en, this message translates to:
  /// **'5 minutes later'**
  String get peakLater;

  /// No description provided for @peakNotFood.
  ///
  /// In en, this message translates to:
  /// **'I didn’t eat'**
  String get peakNotFood;

  /// No description provided for @peakNotFoodNote.
  ///
  /// In en, this message translates to:
  /// **'Rise without food'**
  String get peakNotFoodNote;

  /// No description provided for @peakUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get peakUndo;

  /// No description provided for @peakEventAt.
  ///
  /// In en, this message translates to:
  /// **'Event time {time}'**
  String peakEventAt(String time);

  /// No description provided for @peakTitle.
  ///
  /// In en, this message translates to:
  /// **'Peak'**
  String get peakTitle;

  /// No description provided for @peakPosition.
  ///
  /// In en, this message translates to:
  /// **'Peak {index} of {count}'**
  String peakPosition(int index, int count);

  /// No description provided for @peakPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous peak'**
  String get peakPrevious;

  /// No description provided for @peakNext.
  ///
  /// In en, this message translates to:
  /// **'Next peak'**
  String get peakNext;

  /// No description provided for @peakEventSaved.
  ///
  /// In en, this message translates to:
  /// **'Event saved to Log.'**
  String get peakEventSaved;

  /// No description provided for @peakChange.
  ///
  /// In en, this message translates to:
  /// **'{change} from {start} at {time}'**
  String peakChange(String change, String start, String time);

  /// No description provided for @journalAddEvent.
  ///
  /// In en, this message translates to:
  /// **'Add event'**
  String get journalAddEvent;

  /// No description provided for @mealName.
  ///
  /// In en, this message translates to:
  /// **'Meal name'**
  String get mealName;

  /// No description provided for @mealCarbs.
  ///
  /// In en, this message translates to:
  /// **'Carbs'**
  String get mealCarbs;

  /// No description provided for @mealCalories.
  ///
  /// In en, this message translates to:
  /// **'Calories'**
  String get mealCalories;

  /// No description provided for @mealFieldsOptional.
  ///
  /// In en, this message translates to:
  /// **'All fields are optional.'**
  String get mealFieldsOptional;

  /// No description provided for @mealInvalidAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter a number of 0 or more.'**
  String get mealInvalidAmount;

  /// No description provided for @mealAddFavorite.
  ///
  /// In en, this message translates to:
  /// **'Add to favorite meals'**
  String get mealAddFavorite;

  /// No description provided for @mealRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorite meals'**
  String get mealRemoveFavorite;

  /// No description provided for @mealFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite meal'**
  String get mealFavorite;

  /// No description provided for @journalMeal.
  ///
  /// In en, this message translates to:
  /// **'Meal'**
  String get journalMeal;

  /// No description provided for @mealGlucoseTitle.
  ///
  /// In en, this message translates to:
  /// **'Glucose around this meal'**
  String get mealGlucoseTitle;

  /// No description provided for @mealGlucoseBaseline.
  ///
  /// In en, this message translates to:
  /// **'30 min before · average'**
  String get mealGlucoseBaseline;

  /// No description provided for @mealGlucosePeak.
  ///
  /// In en, this message translates to:
  /// **'2 hours after · highest'**
  String get mealGlucosePeak;

  /// No description provided for @mealGlucoseChange.
  ///
  /// In en, this message translates to:
  /// **'Change from average'**
  String get mealGlucoseChange;

  /// No description provided for @mealGlucoseWaiting.
  ///
  /// In en, this message translates to:
  /// **'Check again two hours after this meal.'**
  String get mealGlucoseWaiting;

  /// No description provided for @mealGlucoseInsufficient.
  ///
  /// In en, this message translates to:
  /// **'There aren’t enough confirmed readings around this meal, or there is a gap in the data.'**
  String get mealGlucoseInsufficient;

  /// No description provided for @mealGlucoseCaveat.
  ///
  /// In en, this message translates to:
  /// **'Timing alone cannot show what caused a change.'**
  String get mealGlucoseCaveat;

  /// No description provided for @mealGlucoseAtPeak.
  ///
  /// In en, this message translates to:
  /// **'Peak time'**
  String get mealGlucoseAtPeak;

  /// No description provided for @mealGlucoseOverlap.
  ///
  /// In en, this message translates to:
  /// **'Another meal was logged in this window.'**
  String get mealGlucoseOverlap;

  /// No description provided for @journalExercise.
  ///
  /// In en, this message translates to:
  /// **'Exercise'**
  String get journalExercise;

  /// No description provided for @journalSleep.
  ///
  /// In en, this message translates to:
  /// **'Sleep'**
  String get journalSleep;

  /// No description provided for @journalCoffee.
  ///
  /// In en, this message translates to:
  /// **'Coffee'**
  String get journalCoffee;

  /// No description provided for @journalMood.
  ///
  /// In en, this message translates to:
  /// **'Mood'**
  String get journalMood;

  /// No description provided for @journalNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get journalNote;

  /// No description provided for @journalEvent.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get journalEvent;

  /// No description provided for @journalEvents.
  ///
  /// In en, this message translates to:
  /// **'Events'**
  String get journalEvents;

  /// No description provided for @chartWindowEvents.
  ///
  /// In en, this message translates to:
  /// **'View events in this period'**
  String get chartWindowEvents;

  /// No description provided for @journalDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get journalDelete;

  /// No description provided for @journalDeleteQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete this event?'**
  String get journalDeleteQuestion;

  /// No description provided for @journalLoadError.
  ///
  /// In en, this message translates to:
  /// **'Unable to open your log.'**
  String get journalLoadError;

  /// No description provided for @journalSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save the event. Try again.'**
  String get journalSaveError;

  /// No description provided for @journalDeleteError.
  ///
  /// In en, this message translates to:
  /// **'Could not delete the event. Try again.'**
  String get journalDeleteError;

  /// No description provided for @journalEmpty.
  ///
  /// In en, this message translates to:
  /// **'No events yet'**
  String get journalEmpty;

  /// No description provided for @journalStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get journalStart;

  /// No description provided for @journalEnd.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get journalEnd;

  /// No description provided for @journalTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get journalTime;

  /// No description provided for @journalInvalidRange.
  ///
  /// In en, this message translates to:
  /// **'End must be after start.'**
  String get journalInvalidRange;

  /// No description provided for @journalFuture.
  ///
  /// In en, this message translates to:
  /// **'Choose a time that has already passed.'**
  String get journalFuture;

  /// No description provided for @copyPreviousMeal.
  ///
  /// In en, this message translates to:
  /// **'Copy previous meal'**
  String get copyPreviousMeal;

  /// No description provided for @previousMeals.
  ///
  /// In en, this message translates to:
  /// **'Previous meals'**
  String get previousMeals;

  /// No description provided for @mealFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get mealFavorites;

  /// No description provided for @recentMeals.
  ///
  /// In en, this message translates to:
  /// **'Recent meals'**
  String get recentMeals;

  /// No description provided for @searchMeals.
  ///
  /// In en, this message translates to:
  /// **'Search meals'**
  String get searchMeals;

  /// No description provided for @noMatchingMeals.
  ///
  /// In en, this message translates to:
  /// **'No matching meals'**
  String get noMatchingMeals;

  /// No description provided for @noMealsToCopy.
  ///
  /// In en, this message translates to:
  /// **'No meals to copy'**
  String get noMealsToCopy;

  /// No description provided for @journalToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get journalToday;

  /// No description provided for @journalFilter.
  ///
  /// In en, this message translates to:
  /// **'Filter by event type'**
  String get journalFilter;

  /// No description provided for @journalAllEvents.
  ///
  /// In en, this message translates to:
  /// **'All events'**
  String get journalAllEvents;

  /// No description provided for @journalSample.
  ///
  /// In en, this message translates to:
  /// **'Sample only · Changes are temporary'**
  String get journalSample;

  /// No description provided for @journalMoodPrompt.
  ///
  /// In en, this message translates to:
  /// **'How do you feel?'**
  String get journalMoodPrompt;

  /// No description provided for @journalNotePrompt.
  ///
  /// In en, this message translates to:
  /// **'Write a note'**
  String get journalNotePrompt;

  /// No description provided for @journalInvalidTime.
  ///
  /// In en, this message translates to:
  /// **'That local time does not exist. Choose another time.'**
  String get journalInvalidTime;

  /// No description provided for @trendsProfile.
  ///
  /// In en, this message translates to:
  /// **'Daily profile'**
  String get trendsProfile;

  /// No description provided for @trendsDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get trendsDetails;

  /// No description provided for @trendsDailyDescription.
  ///
  /// In en, this message translates to:
  /// **'Half-hour medians by local time. Shading shows the middle 50% and 90% of daily values. Gaps mark missing data.'**
  String get trendsDailyDescription;

  /// No description provided for @trendsDayDescription.
  ///
  /// In en, this message translates to:
  /// **'Median glucose for each half hour in the last 24 hours. Gaps mark missing data.'**
  String get trendsDayDescription;

  /// No description provided for @trendsDayCandlesDescription.
  ///
  /// In en, this message translates to:
  /// **'Each half hour shows the median reading. Boxes show the middle 50% of readings and whiskers show the middle 90%. Gaps mark missing data.'**
  String get trendsDayCandlesDescription;

  /// No description provided for @trendsDailyCandlesDescription.
  ///
  /// In en, this message translates to:
  /// **'Each half hour shows the median of the daily medians. Boxes show the middle 50% of daily medians and whiskers show the middle 90%. Gaps mark missing data.'**
  String get trendsDailyCandlesDescription;

  /// No description provided for @trendsAdjusted.
  ///
  /// In en, this message translates to:
  /// **'Display adjustment applied'**
  String get trendsAdjusted;

  /// No description provided for @trendsRangeSummary.
  ///
  /// In en, this message translates to:
  /// **'{below}% below · {inside}% in range · {above}% above'**
  String trendsRangeSummary(int below, int inside, int above);

  /// No description provided for @trendsEmpty.
  ///
  /// In en, this message translates to:
  /// **'More history is needed for this window.'**
  String get trendsEmpty;

  /// No description provided for @betaLabel.
  ///
  /// In en, this message translates to:
  /// **'Beta'**
  String get betaLabel;

  /// No description provided for @betaPossibleSensor.
  ///
  /// In en, this message translates to:
  /// **'Possible {family} sensor'**
  String betaPossibleSensor(String family);

  /// No description provided for @betaServicesOnly.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth check only. No glucose readings or history.'**
  String get betaServicesOnly;

  /// No description provided for @betaDiscoveryOnly.
  ///
  /// In en, this message translates to:
  /// **'Discovery only. This app can’t connect to this sensor.'**
  String get betaDiscoveryOnly;

  /// No description provided for @betaCheckConnection.
  ///
  /// In en, this message translates to:
  /// **'Check connection'**
  String get betaCheckConnection;

  /// No description provided for @betaCheckTitle.
  ///
  /// In en, this message translates to:
  /// **'Check the connection to {family}?'**
  String betaCheckTitle(String family);

  /// No description provided for @betaCheckWarning.
  ///
  /// In en, this message translates to:
  /// **'This beta feature may have bugs and could interrupt another receiver’s connection. Only check your own sensor.'**
  String get betaCheckWarning;

  /// No description provided for @betaCheckScope.
  ///
  /// In en, this message translates to:
  /// **'OpenGlucose briefly connects, checks Bluetooth services, then disconnects. It does not read glucose or history. Do not use this check for medical decisions.'**
  String get betaCheckScope;

  /// No description provided for @betaChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking connection…'**
  String get betaChecking;

  /// No description provided for @betaCheckMatched.
  ///
  /// In en, this message translates to:
  /// **'Expected Bluetooth services found. This does not confirm the model or enable glucose readings.'**
  String get betaCheckMatched;

  /// No description provided for @betaCheckMismatch.
  ///
  /// In en, this message translates to:
  /// **'The Bluetooth services did not match. This device may be a different model.'**
  String get betaCheckMismatch;

  /// No description provided for @betaCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'The check could not finish. Check Bluetooth and keep the sensor nearby.'**
  String get betaCheckFailed;

  /// No description provided for @betaCheckUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This device is no longer available for a check. Scan again.'**
  String get betaCheckUnavailable;

  /// No description provided for @trendsCoverageHint.
  ///
  /// In en, this message translates to:
  /// **'Trends appear when all requirements are met.'**
  String get trendsCoverageHint;

  /// No description provided for @trendsCoverageSpan.
  ///
  /// In en, this message translates to:
  /// **'First to last reading'**
  String get trendsCoverageSpan;

  /// No description provided for @trendsGapSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} {count, plural, one{gap} other{gaps}} ≥ {threshold} · longest {longest}'**
  String trendsGapSummary(int count, String threshold, String longest);

  /// No description provided for @trendsGapDescription.
  ///
  /// In en, this message translates to:
  /// **'{count} {count, plural, one{gap} other{gaps}} of at least {threshold} between readings. Longest gap {longest}.'**
  String trendsGapDescription(int count, String threshold, String longest);

  /// No description provided for @trendsCoverageValue.
  ///
  /// In en, this message translates to:
  /// **'Recorded {current}. Minimum {minimum}.'**
  String trendsCoverageValue(String current, String minimum);

  /// No description provided for @trendsCoverageMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} {minutes, plural, one{minute} other{minutes}}'**
  String trendsCoverageMinutes(int minutes);

  /// No description provided for @betaMultipleNearby.
  ///
  /// In en, this message translates to:
  /// **'Several devices match. Move away from other sensors and scan again.'**
  String get betaMultipleNearby;

  /// No description provided for @sensorQrScan.
  ///
  /// In en, this message translates to:
  /// **'Scan package code'**
  String get sensorQrScan;

  /// No description provided for @sensorQrHint.
  ///
  /// In en, this message translates to:
  /// **'Center one code from your sensor package in the camera view.'**
  String get sensorQrHint;

  /// No description provided for @sensorQrUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This code does not contain a serial number that OpenGlucose can use. Compare the last four characters on the label instead.'**
  String get sensorQrUnsupported;

  /// No description provided for @sensorQrDenied.
  ///
  /// In en, this message translates to:
  /// **'Camera access is off. Allow it in system settings, or compare the label yourself.'**
  String get sensorQrDenied;

  /// No description provided for @sensorQrFailed.
  ///
  /// In en, this message translates to:
  /// **'The code could not be scanned. Try again, or compare the label yourself.'**
  String get sensorQrFailed;

  /// No description provided for @sensorQrMissing.
  ///
  /// In en, this message translates to:
  /// **'Sensor not found'**
  String get sensorQrMissing;

  /// No description provided for @sensorQrMatched.
  ///
  /// In en, this message translates to:
  /// **'Sensor found'**
  String get sensorQrMatched;

  /// No description provided for @sensorQrNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No nearby sensor matches this serial number. Keep it close and try again.'**
  String get sensorQrNoMatch;

  /// No description provided for @sensorQrConfirm.
  ///
  /// In en, this message translates to:
  /// **'The serial number matches. Connect to this sensor?'**
  String get sensorQrConfirm;

  /// No description provided for @libreNfcAction.
  ///
  /// In en, this message translates to:
  /// **'Check Libre sensor'**
  String get libreNfcAction;

  /// No description provided for @libreNfcHold.
  ///
  /// In en, this message translates to:
  /// **'Hold the top of your phone against the sensor and keep it still.'**
  String get libreNfcHold;

  /// No description provided for @libreNfcFound.
  ///
  /// In en, this message translates to:
  /// **'This is a FreeStyle Libre 2 sensor (Gen1). OpenGlucose cannot read glucose from it yet.'**
  String get libreNfcFound;

  /// No description provided for @libreNfcOff.
  ///
  /// In en, this message translates to:
  /// **'NFC is off. Turn it on in system settings and try again.'**
  String get libreNfcOff;

  /// No description provided for @libreNfcUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This sensor or phone does not support the check.'**
  String get libreNfcUnsupported;

  /// No description provided for @libreNfcFailed.
  ///
  /// In en, this message translates to:
  /// **'The sensor could not be read. Hold the phone still and try again.'**
  String get libreNfcFailed;

  /// No description provided for @libreNfcScope.
  ///
  /// In en, this message translates to:
  /// **'This beta check reads only the sensor model. It does not start the sensor, change its connection or read glucose.'**
  String get libreNfcScope;

  /// No description provided for @betaModelScope.
  ///
  /// In en, this message translates to:
  /// **'If the sensor shares its model name and firmware version, the check shows them.'**
  String get betaModelScope;

  /// No description provided for @betaModelReported.
  ///
  /// In en, this message translates to:
  /// **'The sensor reports {model}. This does not enable glucose readings.'**
  String betaModelReported(String model);

  /// No description provided for @signalCleanupTitle.
  ///
  /// In en, this message translates to:
  /// **'Signal cleanup'**
  String get signalCleanupTitle;

  /// No description provided for @signalCleanupOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get signalCleanupOff;

  /// No description provided for @signalCleanupSpikes.
  ///
  /// In en, this message translates to:
  /// **'Remove spikes'**
  String get signalCleanupSpikes;

  /// No description provided for @signalCleanupSmooth.
  ///
  /// In en, this message translates to:
  /// **'Smooth'**
  String get signalCleanupSmooth;

  /// No description provided for @signalCleanupOffHint.
  ///
  /// In en, this message translates to:
  /// **'Shows every reading without cleanup.'**
  String get signalCleanupOffHint;

  /// No description provided for @signalCleanupSpikesHint.
  ///
  /// In en, this message translates to:
  /// **'Bridges single readings that jump away from both neighbors. Values below your reference range are never changed.'**
  String get signalCleanupSpikesHint;

  /// No description provided for @signalCleanupSmoothHint.
  ///
  /// In en, this message translates to:
  /// **'Removes single spikes and reduces noise in the line. Values below your reference range are never changed.'**
  String get signalCleanupSmoothHint;

  /// No description provided for @signalCleanupCandles.
  ///
  /// In en, this message translates to:
  /// **'Candles always show the original readings.'**
  String get signalCleanupCandles;

  /// No description provided for @signalCleanupActive.
  ///
  /// In en, this message translates to:
  /// **'Cleaned line. Readings are unchanged.'**
  String get signalCleanupActive;

  /// No description provided for @trialUnavailable.
  ///
  /// In en, this message translates to:
  /// **'A meal is missing or has an invalid time. Check the entries in Log.'**
  String get trialUnavailable;

  /// No description provided for @trialSeparateDays.
  ///
  /// In en, this message translates to:
  /// **'Use meals from separate days with no overlap between their reading windows.'**
  String get trialSeparateDays;

  /// No description provided for @trialMixedSources.
  ///
  /// In en, this message translates to:
  /// **'These meals use different reading sources. Choose meals from the same source.'**
  String get trialMixedSources;

  /// No description provided for @trialChartTitle.
  ///
  /// In en, this message translates to:
  /// **'Change from the 30-minute pre-meal average'**
  String get trialChartTitle;

  /// No description provided for @trialFirstBite.
  ///
  /// In en, this message translates to:
  /// **'First bite'**
  String get trialFirstBite;

  /// No description provided for @trialPeakChange.
  ///
  /// In en, this message translates to:
  /// **'Peak change in the first two hours'**
  String get trialPeakChange;

  /// No description provided for @trialDifference.
  ///
  /// In en, this message translates to:
  /// **'Difference in peak change (B − A)'**
  String get trialDifference;

  /// No description provided for @trialRepeats.
  ///
  /// In en, this message translates to:
  /// **'Comparable pairs'**
  String get trialRepeats;

  /// No description provided for @trialAverageDifference.
  ///
  /// In en, this message translates to:
  /// **'Average difference (B − A)'**
  String get trialAverageDifference;

  /// No description provided for @trialSmallerCount.
  ///
  /// In en, this message translates to:
  /// **'Pairs with a smaller change for B'**
  String get trialSmallerCount;

  /// No description provided for @trialNoCause.
  ///
  /// In en, this message translates to:
  /// **'Other differences between days can affect the readings. Repeat both meals to see if the pattern holds.'**
  String get trialNoCause;

  /// No description provided for @sleepReviewEmpty.
  ///
  /// In en, this message translates to:
  /// **'Log sleep on at least two days in the last 14 days. Each entry needs at least three hours of sleep and confirmed readings with no gaps over 15 minutes. Each night also needs 10 minutes of readings no more than five minutes apart.'**
  String get sleepReviewEmpty;

  /// No description provided for @sleepReviewRepeated.
  ///
  /// In en, this message translates to:
  /// **'Readings below your range on multiple nights'**
  String get sleepReviewRepeated;

  /// No description provided for @sleepReviewNoPattern.
  ///
  /// In en, this message translates to:
  /// **'No repeated dips in the available sleep entries'**
  String get sleepReviewNoPattern;

  /// No description provided for @sleepReviewCount.
  ///
  /// In en, this message translates to:
  /// **'Nights with a dip / nights compared'**
  String get sleepReviewCount;

  /// No description provided for @sleepReviewRule.
  ///
  /// In en, this message translates to:
  /// **'A dip means readings stayed below your lower reference limit for at least 10 minutes during logged sleep.'**
  String get sleepReviewRule;

  /// No description provided for @sleepReviewCaution.
  ///
  /// In en, this message translates to:
  /// **'Pressure on a sensor during sleep can affect readings. A dip alone cannot explain what happened.'**
  String get sleepReviewCaution;

  /// No description provided for @sleepReviewChart.
  ///
  /// In en, this message translates to:
  /// **'Time since sleep started'**
  String get sleepReviewChart;

  /// No description provided for @sleepReviewMinimum.
  ///
  /// In en, this message translates to:
  /// **'Lowest reading'**
  String get sleepReviewMinimum;

  /// No description provided for @experimentReminderBody.
  ///
  /// In en, this message translates to:
  /// **'Your next step is ready.'**
  String get experimentReminderBody;

  /// No description provided for @expWalk.
  ///
  /// In en, this message translates to:
  /// **'Walk after lunch'**
  String get expWalk;

  /// No description provided for @expOrder.
  ///
  /// In en, this message translates to:
  /// **'Same plate, different order'**
  String get expOrder;

  /// No description provided for @expBreakfast.
  ///
  /// In en, this message translates to:
  /// **'Two breakfasts'**
  String get expBreakfast;

  /// No description provided for @expMeditate.
  ///
  /// In en, this message translates to:
  /// **'A quiet five minutes'**
  String get expMeditate;

  /// No description provided for @expSquats.
  ///
  /// In en, this message translates to:
  /// **'Squats before lunch'**
  String get expSquats;

  /// No description provided for @expMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning review'**
  String get expMorning;

  /// No description provided for @expSuggested.
  ///
  /// In en, this message translates to:
  /// **'Suggested for you'**
  String get expSuggested;

  /// No description provided for @expMore.
  ///
  /// In en, this message translates to:
  /// **'More to try'**
  String get expMore;

  /// No description provided for @expSeePlan.
  ///
  /// In en, this message translates to:
  /// **'See the plan'**
  String get expSeePlan;

  /// No description provided for @expUsual.
  ///
  /// In en, this message translates to:
  /// **'Usual routine'**
  String get expUsual;

  /// No description provided for @expTogether.
  ///
  /// In en, this message translates to:
  /// **'Mixed bites'**
  String get expTogether;

  /// No description provided for @expLast.
  ///
  /// In en, this message translates to:
  /// **'Carbs last'**
  String get expLast;

  /// No description provided for @expBreakfastA.
  ///
  /// In en, this message translates to:
  /// **'Usual breakfast'**
  String get expBreakfastA;

  /// No description provided for @expBreakfastB.
  ///
  /// In en, this message translates to:
  /// **'Another breakfast'**
  String get expBreakfastB;

  /// No description provided for @expQuiet.
  ///
  /// In en, this message translates to:
  /// **'5 minutes of meditation'**
  String get expQuiet;

  /// No description provided for @expReps.
  ///
  /// In en, this message translates to:
  /// **'10 squats'**
  String get expReps;

  /// No description provided for @expStroll.
  ///
  /// In en, this message translates to:
  /// **'10-minute walk'**
  String get expStroll;

  /// No description provided for @expWalkHelp.
  ///
  /// In en, this message translates to:
  /// **'Repeat lunch on another day. If it suits you, take a 10-minute walk after the second lunch.'**
  String get expWalkHelp;

  /// No description provided for @expOrderHelp.
  ///
  /// In en, this message translates to:
  /// **'Keep the portions the same. Eat the foods together one day. On another day, start with vegetables and protein, then eat the starchy food.'**
  String get expOrderHelp;

  /// No description provided for @expBreakfastHelp.
  ///
  /// In en, this message translates to:
  /// **'Compare two familiar breakfasts on different days. Keep the time and your other routines similar.'**
  String get expBreakfastHelp;

  /// No description provided for @expMeditateHelp.
  ///
  /// In en, this message translates to:
  /// **'Repeat the same meal another day. After the second meal, try five minutes of seated meditation.'**
  String get expMeditateHelp;

  /// No description provided for @expSquatsHelp.
  ///
  /// In en, this message translates to:
  /// **'Repeat lunch on another day. If you already do squats comfortably, try 10 just before the second lunch.'**
  String get expSquatsHelp;

  /// No description provided for @expRepeatHint.
  ///
  /// In en, this message translates to:
  /// **'You’ve logged this meal more than once.'**
  String get expRepeatHint;

  /// No description provided for @expPlanStart.
  ///
  /// In en, this message translates to:
  /// **'Start experiment'**
  String get expPlanStart;

  /// No description provided for @expUseMeal.
  ///
  /// In en, this message translates to:
  /// **'Use a previous meal'**
  String get expUseMeal;

  /// No description provided for @expConfirmA.
  ///
  /// In en, this message translates to:
  /// **'This meal matches A.'**
  String get expConfirmA;

  /// No description provided for @expNoActivity.
  ///
  /// In en, this message translates to:
  /// **'I did not do this activity with that meal.'**
  String get expNoActivity;

  /// No description provided for @expLogA.
  ///
  /// In en, this message translates to:
  /// **'Log first meal'**
  String get expLogA;

  /// No description provided for @expLogB.
  ///
  /// In en, this message translates to:
  /// **'Log second meal'**
  String get expLogB;

  /// No description provided for @expFirstHint.
  ///
  /// In en, this message translates to:
  /// **'Log the time of your first bite. Use the same meal name when repeating a meal.'**
  String get expFirstHint;

  /// No description provided for @expMealMismatch.
  ///
  /// In en, this message translates to:
  /// **'Check the meal name and portions against your plan.'**
  String get expMealMismatch;

  /// No description provided for @expNextDay.
  ///
  /// In en, this message translates to:
  /// **'Come back on another day for meal B.'**
  String get expNextDay;

  /// No description provided for @expStartActivity.
  ///
  /// In en, this message translates to:
  /// **'Start activity'**
  String get expStartActivity;

  /// No description provided for @expFinishActivity.
  ///
  /// In en, this message translates to:
  /// **'Finish and log'**
  String get expFinishActivity;

  /// No description provided for @expActive.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get expActive;

  /// No description provided for @expActivityLimit.
  ///
  /// In en, this message translates to:
  /// **'This activity is outside the planned time. Repeat B and keep the existing log entries.'**
  String get expActivityLimit;

  /// No description provided for @expNext.
  ///
  /// In en, this message translates to:
  /// **'Next step'**
  String get expNext;

  /// No description provided for @expReminder.
  ///
  /// In en, this message translates to:
  /// **'Remind me 20 minutes after the first bite'**
  String get expReminder;

  /// No description provided for @expReminderFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not set the reminder. Open Now to continue.'**
  String get expReminderFailed;

  /// No description provided for @expReminderCancelFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not cancel the reminder. Try again.'**
  String get expReminderCancelFailed;

  /// No description provided for @expStop.
  ///
  /// In en, this message translates to:
  /// **'Stop experiment'**
  String get expStop;

  /// No description provided for @expKeepLog.
  ///
  /// In en, this message translates to:
  /// **'Meals and completed activities will stay in Log.'**
  String get expKeepLog;

  /// No description provided for @expRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat this pair'**
  String get expRepeat;

  /// No description provided for @expRetryB.
  ///
  /// In en, this message translates to:
  /// **'Repeat B'**
  String get expRetryB;

  /// No description provided for @expResults.
  ///
  /// In en, this message translates to:
  /// **'Comparisons'**
  String get expResults;

  /// No description provided for @expCompare.
  ///
  /// In en, this message translates to:
  /// **'View comparison'**
  String get expCompare;

  /// No description provided for @expForget.
  ///
  /// In en, this message translates to:
  /// **'Remove comparison'**
  String get expForget;

  /// No description provided for @expChanged.
  ///
  /// In en, this message translates to:
  /// **'A linked entry is missing or has changed. Check the log before repeating the experiment.'**
  String get expChanged;

  /// No description provided for @expTiming.
  ///
  /// In en, this message translates to:
  /// **'Use the same time of day when possible. The chart compares two hours after each meal.'**
  String get expTiming;

  /// No description provided for @expPause.
  ///
  /// In en, this message translates to:
  /// **'Keep for later'**
  String get expPause;

  /// No description provided for @expMindfulness.
  ///
  /// In en, this message translates to:
  /// **'Meditation'**
  String get expMindfulness;

  /// No description provided for @expWalking.
  ///
  /// In en, this message translates to:
  /// **'Walk'**
  String get expWalking;

  /// No description provided for @expSquatting.
  ///
  /// In en, this message translates to:
  /// **'Squats'**
  String get expSquatting;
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
      <String>['de', 'en', 'es', 'fr', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
