// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get eraseLocal => 'Delete local data';

  @override
  String get eraseRetention => 'Data stays on this device until you remove it.';

  @override
  String get eraseScope =>
      'Permanently delete all sensor history, Log entries, AI summaries, keys and settings on this device. The sensor stays paired. Copies in health apps, exports, backups and other devices remain.';

  @override
  String get eraseAndroid =>
      'Android will close the app and reset its permissions.';

  @override
  String get eraseApple => 'Deletion runs when you quit and reopen the app.';

  @override
  String get eraseConsent => 'I understand this cannot be undone.';

  @override
  String get eraseConfirm => 'Delete all local data';

  @override
  String get eraseFailed =>
      'Couldn’t start deletion. Finish any sensor transfer or health export and try again.';

  @override
  String get eraseRestart =>
      'Deletion requested. Fully quit OpenGlucose and reopen it to finish.';

  @override
  String get eraseIncomplete =>
      'Deletion is incomplete. Unlock this device and try again.';

  @override
  String get healthSleepGaps => 'Gaps';

  @override
  String get journalDuration => 'Duration';

  @override
  String get peakMore => 'More';

  @override
  String get peakLess => 'Fewer options';

  @override
  String get peakMatchTime => 'Choose a time closer to this rise.';

  @override
  String get apkCheck => 'Check for updates';

  @override
  String apkOffer(int mb) {
    return 'Download the update from GitHub ($mb MB)?';
  }

  @override
  String get apkAllow =>
      'Allow installs from OpenGlucose in Android settings to continue.';

  @override
  String get apkCurrent => 'OpenGlucose is up to date.';

  @override
  String get apkDenied =>
      'Installation is off for OpenGlucose. Tap Update to allow it.';

  @override
  String get apkCheckFailed => 'Couldn’t check GitHub for updates.';

  @override
  String get apkFailed =>
      'Couldn’t complete the update. Your current app is unchanged.';

  @override
  String apkDownloading(int percent) {
    return 'Downloading · $percent%';
  }

  @override
  String get apkVerifying => 'Verifying update…';

  @override
  String get apkAutomatic => 'Check GitHub daily';

  @override
  String get apkUpdate => 'Update';

  @override
  String get apkLater => 'Later';

  @override
  String get sensorEnterSerial => 'Enter serial number';

  @override
  String get sensorSerialHint => '10 letters or digits';

  @override
  String get sensorPickLabel => 'Choose photo';

  @override
  String get sensorPhotoFailed =>
      'Choose a photo with one package code or enter the serial number.';

  @override
  String get sensorKnown => 'Previously connected';

  @override
  String get sensorLocalPair => 'Paired with this phone';

  @override
  String get sensorLocalConnection => 'Connected to this device';

  @override
  String get sensorUnavailableNow => 'Unavailable right now';

  @override
  String get sensorUnknownSerial => 'Serial number unavailable';

  @override
  String get sensorMatchOptions =>
      'Enter the full serial number or use a label photo.';

  @override
  String get sensorShowSerial => 'Show serial number';

  @override
  String get sensorHideSerial => 'Hide serial number';

  @override
  String get experimentsTitle => 'Experiments';

  @override
  String get experimentsGuided => 'Guided experiments';

  @override
  String get experimentsPreferenceHint =>
      'Compare meals or try a walk after lunch. Start in Trends.';

  @override
  String get experimentsDisableHint =>
      'Turning this off pauses guidance and cancels reminders. Your log entries stay in place.';

  @override
  String get experimentsPreferenceError =>
      'Could not save this choice. Try again.';

  @override
  String get appTitle => 'OpenGlucose';

  @override
  String get settings => 'Settings';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get saveSettings => 'Save settings';

  @override
  String get close => 'Close';

  @override
  String get back => 'Back';

  @override
  String get done => 'Done';

  @override
  String get continueLabel => 'Continue';

  @override
  String get skip => 'Skip';

  @override
  String get connect => 'Connect';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get disconnectSummary =>
      'Stop live readings and keep the Bluetooth pairing.';

  @override
  String get disconnectSensorQuestion => 'Disconnect this sensor?';

  @override
  String get disconnectSensorDescription =>
      'OpenGlucose will stop receiving readings and won’t reconnect automatically. Your Bluetooth pairing and saved readings stay on this device.';

  @override
  String get sensorMoveGuide => 'Switching devices';

  @override
  String get sensorMoveBusy => 'Checking the sensor. Keep it nearby.';

  @override
  String get moveSensorSummary =>
      'Unpair and disconnect so you can set up the sensor on another device.';

  @override
  String get moveDeviceUnsupported =>
      'OpenGlucose can’t remove the pairing on this device. Disconnect leaves the sensor paired.';

  @override
  String get sensorSessionChanged =>
      'The connection changed. Review the current sensor and try again.';

  @override
  String get moveHistoryLocal =>
      'Saved readings stay on this device. Your new device syncs the readings still stored on the sensor.';

  @override
  String get removeAllSensorPairings => 'Remove all pairings';

  @override
  String get unpairAppleCleanup =>
      'If the sensor is still listed as paired in this device’s Bluetooth settings, choose “Forget This Device”.';

  @override
  String get unpairAppleDescription =>
      'The sensor will remove only this device’s pairing and disconnect. The sensor session continues. Keep the sensor nearby. Do not retry if an error appears.';

  @override
  String get unpairAccepted => 'Sensor disconnected';

  @override
  String get unpairCleanupLater => 'Later';

  @override
  String get moveDestination =>
      'On the new device, open OpenGlucose and select “Find my sensor”.';

  @override
  String get moveMatchSensor =>
      'Match the sensor to its package label, then select “Connect”.';

  @override
  String get tryAgain => 'Try again';

  @override
  String get scanAgain => 'Scan again';

  @override
  String get findMySensor => 'Find my sensor';

  @override
  String get scanning => 'Scanning…';

  @override
  String get signalWeak => 'Weak Bluetooth signal';

  @override
  String get signalFair => 'Fair Bluetooth signal';

  @override
  String get signalGood => 'Good Bluetooth signal';

  @override
  String get signalStrong => 'Strong Bluetooth signal';

  @override
  String get signalUnknown => 'Bluetooth signal unavailable';

  @override
  String get scanReadyHint => 'Keep your sensor nearby and turn on Bluetooth.';

  @override
  String get scanMatchHint =>
      'Check the last four characters against the label on your sensor or its packaging.';

  @override
  String get scanOtherDevices => 'Other devices';

  @override
  String get nearbySensors => 'Nearby sensors';

  @override
  String sensorsFound(int count) {
    return '$count found';
  }

  @override
  String get noSensorsFound =>
      'No sensors found yet. Move closer to your sensor and try again.';

  @override
  String get exploreSampleData => 'Explore sample data';

  @override
  String get sampleDataNotSensor => 'Sample data — not from a sensor';

  @override
  String get sensor => 'Sensor';

  @override
  String get sensors => 'Sensors';

  @override
  String get currentSensor => 'Current sensor';

  @override
  String get connectSensor => 'Connect a sensor';

  @override
  String get sensorCompatibility => 'Sensor compatibility';

  @override
  String get sensorRevisionUnsupported =>
      'OpenGlucose could not verify this sensor version. Check Sensor compatibility before connecting again.';

  @override
  String get sensorGuideSearch => 'Search by brand or model';

  @override
  String get sensorGuideEmpty =>
      'No match in this guide. Try the brand name on the box.';

  @override
  String get sensorGuideLive => 'Readings and history';

  @override
  String get sensorGuideLiveDetails =>
      'Connect one sensor at a time. Past sessions stay in the sensor archive.';

  @override
  String get sensorGuideCheck => 'Bluetooth check only';

  @override
  String get sensorGuideCheckDetails =>
      'With your permission, the app checks Bluetooth services and disconnects. No glucose readings or history.';

  @override
  String get sensorGuideDiscovery => 'Discovery only';

  @override
  String get sensorGuideDiscoveryDetails =>
      'A scan can suggest the sensor family. It cannot identify the generation, connect or read glucose.';

  @override
  String get sensorGuidePlatforms => 'Device requirements';

  @override
  String get sensorGuideRequirements =>
      'Android 8+, iOS or iPadOS 14+, or a Mac with Apple silicon. We recommend macOS 13 or later. Compatibility with macOS 11 and 12 is unverified.';

  @override
  String get sensorGuideVariants =>
      'Support varies by model, region and firmware. Finding a sensor in a scan does not confirm compatibility.';

  @override
  String get sensorGuideSample =>
      'This demo uses sample data and cannot connect to a physical sensor.';

  @override
  String get sensorArchive => 'Sensor archive';

  @override
  String get glucoseAndDisplay => 'Glucose & display';

  @override
  String get appleHealth => 'Apple Health';

  @override
  String get privacyAndData => 'Privacy & data';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get contactSupport => 'Contact support';

  @override
  String get supportPrivacyHint =>
      'Report problems on GitHub. Issues are public. Leave out health data and device details.';

  @override
  String get aboutOpenGlucose => 'About OpenGlucose';

  @override
  String get advanced => 'Advanced';

  @override
  String get language => 'Language';

  @override
  String get appLanguage => 'App language';

  @override
  String get languageSystem => 'Follow device language';

  @override
  String get languageSystemDescription =>
      'Uses the first supported device language. Defaults to English.';

  @override
  String get languageSpanish => 'Spanish';

  @override
  String get languageGerman => 'German';

  @override
  String get languageFrench => 'French';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageSimplifiedChinese => 'Simplified Chinese';

  @override
  String get languageSimplifiedChineseNative => '简体中文';

  @override
  String languageCurrent(String language) {
    return 'Current: $language';
  }

  @override
  String get languageChangeDescription =>
      'Choose the language used throughout OpenGlucose. This does not change your sensor data.';

  @override
  String get sensorStatusSubtitle => 'Status, life, identity, and connection';

  @override
  String get noSensorActive => 'No sensor is active';

  @override
  String get sensorArchiveSubtitle => 'Previous sensor sessions and exports';

  @override
  String get displaySubtitle => 'Units, reference range and chart style';

  @override
  String get appleHealthSubtitle => 'Sleep, food, workouts and glucose export';

  @override
  String get privacySubtitle => 'Local storage and retention';

  @override
  String get aboutSubtitle => 'Version, purpose, and open-source project';

  @override
  String get advancedSubtitle => 'Diagnostics and developer tools';

  @override
  String get history => 'History';

  @override
  String get noPostWarmupHistory => 'No readings after warmup yet.';

  @override
  String get syncingSensorHistory => 'Syncing sensor history…';

  @override
  String get patterns => 'Patterns';

  @override
  String get weeklyRecap => 'Weekly recap';

  @override
  String get viewWeeklyRecap => 'View weekly recap';

  @override
  String latestReadingAt(String time) {
    return 'Latest reading at $time';
  }

  @override
  String get connectionDiagnostics => 'Connection diagnostics';

  @override
  String get diagnosticScan => 'Sensor search';

  @override
  String get diagnosticConnect => 'Bluetooth connection';

  @override
  String get diagnosticPair => 'Pairing';

  @override
  String get diagnosticServices => 'Bluetooth service check';

  @override
  String get diagnosticUpdates => 'Live update setup';

  @override
  String get diagnosticVerify => 'Sensor identification';

  @override
  String get diagnosticSetup => 'Sensor setup';

  @override
  String get diagnosticHistory => 'History sync';

  @override
  String get diagnosticPairIncomplete => 'Pairing incomplete';

  @override
  String get diagnosticTimeout => 'Timed out';

  @override
  String get diagnosticInUse => 'Sensor may be in use';

  @override
  String get diagnosticIncomplete => 'Couldn’t finish this step';

  @override
  String get diagnosticWorking => 'In progress';

  @override
  String get diagnosticAllow =>
      'Allow OpenGlucose to use Bluetooth in system settings. On Android, check Nearby devices or Location permissions too.';

  @override
  String get diagnosticEnable =>
      'Check that Bluetooth is on in system settings. Keep the sensor nearby and try again.';

  @override
  String get diagnosticPairHelp =>
      'Keep the sensor nearby. Check whether another device is connected. Accept a pairing request only for your own sensor.';

  @override
  String get diagnosticWait =>
      'Keep OpenGlucose open and stay near the sensor until this step finishes.';

  @override
  String get diagnosticRetry =>
      'Bring the sensor closer and check for another connected device. If the problem continues, copy the summary for support. Do not reset an active sensor.';

  @override
  String get diagnosticPreview => 'Support summary';

  @override
  String get diagnosticPrivacy =>
      'Only the text above goes to your clipboard. It excludes readings and device IDs. Nothing is sent automatically.';

  @override
  String get diagnosticCopy => 'Copy summary';

  @override
  String get diagnosticCopied => 'Summary copied';

  @override
  String get diagnosticCopyFailed =>
      'Couldn’t copy the summary. Check clipboard access and try again.';

  @override
  String get supportCodeCopied => 'Support code copied';

  @override
  String get copySupportCode => 'Copy support code';

  @override
  String get chooseAnotherSensor => 'Choose another sensor';

  @override
  String get reviewMove => 'Review unpairing';

  @override
  String get moveNeedsSupport => 'Unpairing needs support';

  @override
  String get moveSensorToAnotherPhone => 'Unpair sensor';

  @override
  String get sensorDetails => 'Sensor details';

  @override
  String get sensorAmbiguous =>
      'We can’t identify this sensor uniquely. Move away from other sensors and scan again.';

  @override
  String get sensorScanExpired => 'These results are out of date. Scan again.';

  @override
  String get serial => 'Serial';

  @override
  String get model => 'Model';

  @override
  String get firmware => 'Firmware';

  @override
  String get sensorSoftware => 'Software';

  @override
  String get sensorHardware => 'Hardware';

  @override
  String get sensorRegion => 'Sensor region';

  @override
  String get sensorStart => 'Sensor start';

  @override
  String readingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'readings',
      one: 'reading',
    );
    return '$count $_temp0';
  }

  @override
  String get showGlucoseInLiveNotification =>
      'Show glucose in live notification';

  @override
  String get showGlucoseInLiveNotificationDescription =>
      'Allows glucose values, trends, and update times to appear in the Android live notification or iOS Live Activity. Anyone who can view your lock screen may see this health data.';

  @override
  String get showSampleDashboard => 'Open sample dashboard';

  @override
  String get sampleDashboard => 'Sample dashboard';

  @override
  String get openSampleWeeklyRecap => 'Open sample weekly recap';

  @override
  String get welcomeTitle => 'Welcome to OpenGlucose';

  @override
  String get welcomeBody =>
      'An open-source, local-first way to watch your glucose. Built for wellness, sport and self-experimentation — not as a medical device.';

  @override
  String get storedLocallyTitle => 'Stored locally by default';

  @override
  String get storedLocallyBody =>
      'History is stored on this device. You choose whether to export data or enable integrations and AI features.';

  @override
  String get openSourceTitle => 'Open source & hackable';

  @override
  String get openSourceBody =>
      'MIT-licensed. Inspect it, extend it, make it yours.';

  @override
  String get wellnessDisclaimer =>
      'OpenGlucose is for wellness only. Check readings with the manufacturer’s app and consult a doctor before making medical decisions. Never use this app for dosing, treatment or emergencies.';

  @override
  String get howItWorksTitle => 'How it works';

  @override
  String get howItWorksBody =>
      'Connect a supported sensor over Bluetooth. OpenGlucose shows each reading as it arrives.';

  @override
  String get applySensorTitle => 'Apply the sensor';

  @override
  String get applySensorBody =>
      'Follow the instructions that came with your sensor.';

  @override
  String get warmupTitle => 'Sensor warmup';

  @override
  String get warmupBody =>
      'Some sensors need time to warm up before the first reading.';

  @override
  String get readingEveryMinuteTitle => 'Live readings';

  @override
  String get readingEveryMinuteBody =>
      'Your sensor determines how often readings arrive.';

  @override
  String get targetRangeTitle => 'Set your reference range';

  @override
  String get targetRangeBody =>
      'The chart and Trends use this range. You can change it any time in Settings.';

  @override
  String get targetRangeHint =>
      'The default display range is 70–120 mg/dL (3.9–6.7 mmol/L).';

  @override
  String get readyTitle => 'You\'re all set';

  @override
  String get readyBody =>
      'Keep your sensor nearby. Choose Connect next to a supported sensor in the Bluetooth results.';

  @override
  String get turnOnBluetoothTitle => 'Turn on Bluetooth';

  @override
  String get turnOnBluetoothBody =>
      'Keep your phone close to the sensor while it pairs.';

  @override
  String get watchItComeAliveTitle => 'Watch it come alive';

  @override
  String get watchItComeAliveBody => 'The chart updates as readings arrive.';

  @override
  String get connectMySensor => 'Connect my sensor';

  @override
  String get lifeRemainingUnavailable => 'Life remaining unavailable';

  @override
  String get sensorExpired => 'Sensor expired';

  @override
  String hoursLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'hours',
      one: 'hour',
    );
    return '$count $_temp0 left';
  }

  @override
  String daysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'days',
      one: 'day',
    );
    return '$count $_temp0 left';
  }

  @override
  String get minutesShort => 'min';

  @override
  String get waitingForFirstReading => 'Waiting for the first reading';

  @override
  String get warmingUp => 'Warming up';

  @override
  String get warmupComplete => 'Warmup complete';

  @override
  String get warmup => 'Warmup';

  @override
  String get waiting => 'Waiting';

  @override
  String get notSyncedYet => 'Not synced yet';

  @override
  String get syncedJustNow => 'Synced just now';

  @override
  String syncedMinutesAgo(int count) {
    return 'Synced $count min ago';
  }

  @override
  String syncedHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'hours',
      one: 'hour',
    );
    return 'Synced $count $_temp0 ago';
  }

  @override
  String syncedDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'days',
      one: 'day',
    );
    return 'Synced $count $_temp0 ago';
  }

  @override
  String get stageError => 'Error';

  @override
  String get stageDisconnected => 'Disconnected';

  @override
  String get stageReconnecting => 'Reconnecting';

  @override
  String get stageSettingUp => 'Setting up';

  @override
  String get stageConnected => 'Connected';

  @override
  String get stageConnecting => 'Connecting';

  @override
  String get stageLive => 'Live';

  @override
  String get attentionNeeded => 'Attention needed';

  @override
  String updatedAt(String time) {
    return 'Updated $time';
  }

  @override
  String get openAppToViewGlucose => 'Open the app to view your glucose';

  @override
  String get sensorFirstDayHint => 'First day · readings may vary';

  @override
  String get sensorWarmingUp => 'Sensor warming up';

  @override
  String get waitingForSensor => 'Waiting for sensor';

  @override
  String get waitingForGlucoseUpdate => 'Waiting for glucose update';

  @override
  String get unverifiedSensorReading =>
      'Can’t verify the latest reading. Retrying automatically.';

  @override
  String get sensorReportedFault => 'Sensor reports a fault';

  @override
  String get stale => 'Stale';

  @override
  String get glucoseUnavailable => 'Glucose unavailable';

  @override
  String get warmupWaitingUnit => 'waiting for first reading';

  @override
  String get scanFailed =>
      'Sensor scan could not be completed. Check Bluetooth and try again.';

  @override
  String get sensorConnectionFailed =>
      'The sensor could not be connected. Check Bluetooth, keep the phone close, and try again.';

  @override
  String get sensorRefreshFailed =>
      'Could not refresh sensor data. Keep the phone close and try again.';

  @override
  String get sensorSyncFailed =>
      'Could not update sensor data. Keep the phone close and try again.';

  @override
  String get sensorHistoryRefreshFailed =>
      'Could not update sensor history. Keep the phone close and try again.';

  @override
  String get sensorDetailsFailed => 'Could not load sensor details. Try again.';

  @override
  String get sensorMoveCheckFailed =>
      'Could not check if the sensor can be unpaired. Check Bluetooth settings before trying again.';

  @override
  String get sensorMoveStopped =>
      'Unpairing stopped. Do not retry. Check the sensor status in Settings.';

  @override
  String get sessionCleanupFailed =>
      'The sensor disconnected, but the app could not finish local cleanup. Review Settings before trying again.';

  @override
  String get localHistoryFailed =>
      'Could not update local sensor history. Try again.';

  @override
  String get clearSelectionFailed =>
      'The selected sensor could not be cleared safely. Try again.';

  @override
  String get clearSensorMoveFailed =>
      'Could not clear the unpairing status. Check Settings before you continue.';

  @override
  String get lockPrivacyFailed =>
      'Could not update lock-screen privacy. Sensitive values remain hidden.';

  @override
  String get lockDisplayFailed =>
      'Could not update the lock-screen display. Sensitive values remain hidden.';

  @override
  String get saveSelectionFailed =>
      'Could not save this sensor on the phone. Keep the app open and try again.';

  @override
  String get saveSensorHistoryFailed =>
      'Could not save the latest sensor data on this phone. It will be retried.';

  @override
  String get clearLockStateFailed =>
      'Could not clear the private lock-screen state. Try again from Settings.';

  @override
  String get appActionFailed =>
      'The app could not complete this action. Try again.';

  @override
  String get moveAndroidOnly =>
      'OpenGlucose can’t unpair a sensor on this device.';

  @override
  String get moveConnectFirst => 'Connect to the sensor before unpairing it.';

  @override
  String get moveUnauthenticated =>
      'The sensor connection is not authenticated.';

  @override
  String get moveNoLocalBond =>
      'This device does not have the active sensor pairing.';

  @override
  String get moveBondUnconfirmed =>
      'Android could not confirm the sensor bond.';

  @override
  String get moveUnsupported =>
      'This sensor does not offer a supported way to unpair in OpenGlucose.';

  @override
  String get moveCodeRequired =>
      'This sensor requires an authorization code that the app does not have.';

  @override
  String get moveFeatureChanged =>
      'The sensor’s unpairing options changed. Reopen Settings and check them again.';

  @override
  String get moveSaveFailed =>
      'The app could not save the unpairing status. Do not retry.';

  @override
  String get moveRejected => 'The sensor did not accept the unpairing request.';

  @override
  String get moveDisconnectUnconfirmed =>
      'The sensor accepted the request, but disconnection was not confirmed. Do not retry.';

  @override
  String get moveOldBondRemains =>
      'The sensor accepted the request, but Android still has the old bond. Forget the sensor in Android Bluetooth settings. Do not retry.';

  @override
  String get interruptedMoveUnknown =>
      'The sensor’s response is unknown. Do not reconnect, forget the sensor, disconnect or retry. Contact support for help.';

  @override
  String get interruptedMoveAccepted =>
      'The sensor accepted the unpairing request. Do not retry. Check Bluetooth settings and finish unpairing in OpenGlucose.';

  @override
  String get interruptedMoveReview =>
      'Check the unpairing status in Bluetooth settings. Do not retry.';

  @override
  String timeframeMinutesShort(int minutes) {
    return '${minutes}m';
  }

  @override
  String get bluetoothPermissionRequired =>
      'OpenGlucose needs Bluetooth access. In your phone settings, allow Bluetooth and any nearby-device permissions requested by the app. Some phones also require Location to be allowed and turned on for scanning. Then try again.';

  @override
  String get bluetoothOff =>
      'Bluetooth is off. Turn it on in your phone\'s quick settings or Settings, then try scanning again.';

  @override
  String get bluetoothUnavailable =>
      'Bluetooth is not available on this phone right now. Restart Bluetooth or the phone, then try again.';

  @override
  String get pairingRejected =>
      'The phone did not complete pairing. Keep it close and accept the pairing prompt. If this sensor is already bonded or connected to another phone, stop that connection before trying again. Do not reset an active sensor.';

  @override
  String get pairingTimedOut =>
      'Pairing timed out. Keep the phone close and accept the system pairing prompt. If another phone is using this sensor, stop that connection before trying again.';

  @override
  String get sensorPossiblyInUse =>
      'The sensor became unavailable during setup. It may be out of range or already bonded or connected to another phone. Keep it close and stop the other connection, if applicable, before trying again. Do not reset an active sensor.';

  @override
  String get sensorDisconnected =>
      'The sensor disconnected. Bring this device within Bluetooth range.';

  @override
  String get bluetoothSetupTimedOut =>
      'Bluetooth setup timed out. Bring this device within Bluetooth range.';

  @override
  String get bluetoothSetupFailed =>
      'Bluetooth setup could not be completed. Restart Bluetooth and try again.';

  @override
  String get appPurpose =>
      'OpenGlucose is wellness/reference software, not a medical device. Do not use it for diagnosis, medication or insulin dosing, treatment decisions, or emergency monitoring.';

  @override
  String get unit => 'Unit';

  @override
  String get chartStyle => 'Chart style';

  @override
  String get chartLineHint =>
      'Lines connect readings in Now and the archive, and medians in Trends.';

  @override
  String get chartDotsHint =>
      'Dots show readings in Now and the archive, and medians in Trends. Choose a shorter time range to see more detail.';

  @override
  String get chartCandlesHint =>
      'In Now and the archive, hollow candles show a rise and solid ones a fall. Wicks show the low and high. Trends shows medians and spread.';

  @override
  String get targetLow => 'Target low (mg/dL)';

  @override
  String get targetHigh => 'Target high (mg/dL)';

  @override
  String get targetRangeInvalid =>
      'Enter two positive limits. The upper limit must be higher than the lower limit.';

  @override
  String get line => 'Line';

  @override
  String get dots => 'Dots';

  @override
  String get candles => 'Candles';

  @override
  String get preferencesSection => 'Preferences';

  @override
  String get dataAndIntegrationsSection => 'Data & integrations';

  @override
  String get appSection => 'App';

  @override
  String archivedSensorsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'sensors',
      one: 'sensor',
    );
    return '$count previous $_temp0';
  }

  @override
  String get aiAndModels => 'AI & models';

  @override
  String get noActiveSensor => 'No active sensor';

  @override
  String get previousDataStaysOnThisPhone =>
      'Your previous data stays on this phone.';

  @override
  String get inactiveSensorExpired =>
      'Your last sensor expired. Your previous readings are still here—connect a new sensor to resume live glucose.';

  @override
  String get inactiveSensorReplaced =>
      'Your previous sensor was replaced. Its readings are still here—connect your new sensor to resume live glucose.';

  @override
  String get inactiveSensorDisconnected =>
      'No sensor is active. Your previous readings are still here—connect a sensor to resume live glucose.';

  @override
  String get inactiveSensorWelcome =>
      'Your glucose, on your terms. Connect your sensor to see live readings and trends.';

  @override
  String get bluetoothOffTitle => 'Bluetooth is off';

  @override
  String get bluetoothPermissionTitle => 'Bluetooth access needed';

  @override
  String get bluetoothUnavailableTitle => 'Bluetooth is unavailable';

  @override
  String get scanSensorsFailedTitle => 'Could not scan for sensors';

  @override
  String get scanSensorHelp =>
      'Check Bluetooth, keep the sensor nearby, and try again.';

  @override
  String get scanSensorHelpShort => 'Check Bluetooth and try scanning again.';

  @override
  String get yourGlucoseHistory => 'Your glucose history';

  @override
  String get firstReading => 'First reading';

  @override
  String get latestReading => 'Latest reading';

  @override
  String get storedSessions => 'Stored sessions';

  @override
  String get historySessionSeparation =>
      'Each sensor keeps its own chart in Sensor archive, so separate sessions are never joined into one line.';

  @override
  String get demoDataWarning => 'DEMO DATA — NOT REAL GLUCOSE';

  @override
  String lastAt(String time) {
    return 'last $time';
  }

  @override
  String get failedToStart => 'OpenGlucose could not start. Please try again.';

  @override
  String get sensorHistoryRecovery =>
      'OpenGlucose stopped to protect your saved sensor history. Keep the app installed and do not clear its data. Try again. If this message returns, contact support without sharing your readings.';

  @override
  String counter(int count) {
    return 'Counter $count';
  }

  @override
  String get demoTransport => 'Demo transport';

  @override
  String get reviewInterruptedSensorMove => 'Finish unpairing';

  @override
  String get interruptedSensorMoveReview =>
      'In Bluetooth settings, wait until the sensor is disconnected. If it’s still paired, forget it there. Continue only when it’s no longer paired. OpenGlucose will clear the warning without contacting the sensor.';

  @override
  String get interruptedSelectedSensorMoveReview =>
      'In Bluetooth settings, wait until the sensor is disconnected. If it’s still paired, forget it there. Continue only when it’s no longer paired. OpenGlucose will archive this session and clear the warning without contacting the sensor.';

  @override
  String get checkedBluetooth => 'I checked Bluetooth';

  @override
  String get interruptedSensorMoveCouldNotClear =>
      'Could not finish unpairing in OpenGlucose.';

  @override
  String get sensorNoLongerActive => 'This sensor is no longer active';

  @override
  String get inactiveSensorSettingsDescription =>
      'Return to Settings to review Sensor archive or connect another sensor.';

  @override
  String get backToSettings => 'Back to Settings';

  @override
  String get sensorArchiveEmpty =>
      'Previous sensors will appear here after they expire or are replaced.';

  @override
  String get previousSensor => 'Previous sensor';

  @override
  String archiveSessionSummary(String reason, String readings, String date) {
    return '$reason · $readings$date';
  }

  @override
  String archiveHistoryOnly(String reason) {
    return '$reason · history only, not connected';
  }

  @override
  String get readings => 'Readings';

  @override
  String get started => 'Started';

  @override
  String get ended => 'Ended';

  @override
  String get recapThisSensor => 'Recap this sensor';

  @override
  String get exportData => 'Export data';

  @override
  String get exportRawReadings => 'Export raw readings';

  @override
  String get exportCurrentSensorData => 'Current sensor readings';

  @override
  String get currentSensorExportPreview =>
      'Original values, without display adjustments or smoothing.';

  @override
  String get exportArchivedSensorData => 'Archived readings';

  @override
  String storedGlucoseReadings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'readings',
      one: 'reading',
    );
    return '$count glucose $_temp0';
  }

  @override
  String hiddenWarmupDisclosure(int count) {
    return '$count from warmup';
  }

  @override
  String get dateRangeUnavailable => 'Date range unavailable';

  @override
  String get includedInFile => 'File details';

  @override
  String get exportIncludesGlucose => '• Glucose values in mg/dL and mmol/L';

  @override
  String get exportIncludesTiming =>
      '• Reading times, source, and sensor minute';

  @override
  String get exportIncludesQuality =>
      '• Raw quality fields and provisional state';

  @override
  String get exportIncludesArchive => '• Archive reason and session timing';

  @override
  String get exportIncludesSession => '• Session start and last reading time';

  @override
  String get exportIncludeActivities => 'Include activities in CSV';

  @override
  String get reviewRecentRises => 'Review recent rises';

  @override
  String get exportPersonalActivities =>
      'Include Apple Health and Log activities in my CSV';

  @override
  String get exportPersonalCsvDetails =>
      'Times, types and nutrition only. For a local copy, choose “On My iPhone” or “On My iPad” in Files.';

  @override
  String get exportSaveCsvToFiles => 'Save CSV to Files';

  @override
  String get exportSavingCsv => 'Saving CSV…';

  @override
  String get exportActivityDetails =>
      'Times, types and nutrition from Log and health apps. No names or note text.';

  @override
  String get exportActivitiesChanged =>
      'Activities changed. Review the export again.';

  @override
  String get exportExcludesIdentity => 'No sensor or device IDs';

  @override
  String shareFormat(String format) {
    return 'Share $format';
  }

  @override
  String get archivedSensorExportPreparing => 'Preparing export…';

  @override
  String get archivedSensorExportSharing => 'Sharing export…';

  @override
  String get archivedSensorExportFinishing => 'Finishing export…';

  @override
  String get sensorExportFailed => 'Export failed.';

  @override
  String get archiveReasonExpired => 'Expired';

  @override
  String get archiveReasonReplaced => 'Replaced';

  @override
  String get archiveReasonDisconnected => 'Disconnected';

  @override
  String get storedInMacAppContainer => 'Stored in this Mac app container';

  @override
  String get storedOnDevice => 'Stored on this device';

  @override
  String get localDataMacDescription =>
      'The app stores sensor identity and glucose history on this Mac. Backup exclusion is not verified for this preview. Check this Mac’s backup settings.';

  @override
  String get localDataDeviceDescription =>
      'The app stores sensor identity and glucose history locally and excludes these records from device backups.';

  @override
  String get noOpenGlucoseCloud => 'No OpenGlucose cloud';

  @override
  String get noOpenGlucoseCloudDescription =>
      'You control integrations and file exports. Each CSV includes activities only if you select that option.';

  @override
  String appVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutAppDescription =>
      'A local-first, open-source wellness app for viewing your own glucose data. OpenGlucose is not a medical device and does not provide diagnosis or treatment advice.';

  @override
  String get referenceRange => 'Reference range';

  @override
  String get referenceLow => 'Lower limit';

  @override
  String get referenceHigh => 'Upper limit';

  @override
  String get referenceReset => 'Use default';

  @override
  String get displaySaveError => 'Could not save display settings. Try again.';

  @override
  String get sampleDisplayNote =>
      'Changes to units, range and chart style apply only to this sample.';

  @override
  String get displaySettings => 'Display settings';

  @override
  String get targetLowMgdl => 'Target low (mg/dL)';

  @override
  String get targetHighMgdl => 'Target high (mg/dL)';

  @override
  String get reviewSelectedInterruptedMove => 'Review unpairing';

  @override
  String get removeAllSensorPhoneBonds => 'Remove all sensor pairings?';

  @override
  String get moveSensorToAnotherPhoneQuestion => 'Unpair sensor?';

  @override
  String get removeAllSensorPhoneBondsDescription =>
      'This sensor can only remove all Bluetooth LE pairings at once. It will unpair from this device and all other paired devices, then disconnect. The sensor session continues. Keep the sensor nearby. Do not retry if an error appears.';

  @override
  String get moveSensorToAnotherPhoneDescription =>
      'This disconnects the sensor and removes the pairing from the sensor and this Android device. The sensor session continues. Keep the sensor nearby. Do not retry if an error appears.';

  @override
  String get moveSensor => 'Unpair sensor';

  @override
  String get sensorReadyToPairAnotherPhone =>
      'Ready to pair on your new device';

  @override
  String get sensorCannotMoveSafely =>
      'OpenGlucose can’t safely unpair this sensor.';

  @override
  String get sensorTransferStopped => 'Unpairing stopped. Do not retry.';

  @override
  String get developer => 'Developer';

  @override
  String get mockScenario => 'Mock scenario';

  @override
  String get simulatedSensorState => 'Simulated sensor state';

  @override
  String get engineeringControls => 'Engineering controls';

  @override
  String get engineeringControlsDescription =>
      'Advanced corrections for diagnostics and sensor-data troubleshooting.';

  @override
  String get calibrationScale => 'Calibration scale';

  @override
  String get calibrationOffset => 'Calibration offset';

  @override
  String get cropFirstSamples => 'Crop first N samples';

  @override
  String get engineeringValuesInvalid =>
      'Enter valid engineering correction values.';

  @override
  String get engineeringSettingsSaved => 'Engineering settings saved.';

  @override
  String get saveEngineeringSettings => 'Save engineering settings';

  @override
  String get clearActiveSensorCache => 'Clear active sensor cache';

  @override
  String get clearActiveSensorCacheDescription =>
      'Clears only the active sensor’s local cache. Sensor archive is not deleted, and available readings may download again from the sensor.';

  @override
  String get metadata => 'Metadata';

  @override
  String get diagnostics => 'Diagnostics';

  @override
  String get noDiagnosticsLoaded => 'No diagnostics loaded yet.';

  @override
  String get calibrations => 'Calibrations';

  @override
  String get noCalibrationEntries => 'No calibration entries loaded.';

  @override
  String get logs => 'Logs';

  @override
  String get noLogs => 'No logs yet.';

  @override
  String get clearActiveSensorCacheQuestion => 'Clear active sensor cache?';

  @override
  String get clearActiveSensorCacheReview =>
      'This removes only the locally cached history for the active sensor. Archived sensors are kept, and available readings may download again.';

  @override
  String get clearCache => 'Clear cache';

  @override
  String get activeSensorCacheCleared => 'Active sensor cache cleared.';

  @override
  String get noActiveSensorCacheCleared =>
      'No active sensor cache was cleared.';

  @override
  String timeframeHoursShort(int hours) {
    return '${hours}h';
  }

  @override
  String timeframeDaysShort(int days) {
    return '${days}d';
  }

  @override
  String get timeframeAll => 'All';

  @override
  String chartMinute(int minute) {
    return 'Minute $minute';
  }

  @override
  String chartAxisMinute(int minute) {
    return 'm$minute';
  }

  @override
  String get patternsDescription =>
      'Observations for self-experimentation, not medical metrics.';

  @override
  String get timeInRange => 'Time in range';

  @override
  String get trendsReadingsInRange => 'Readings in range';

  @override
  String get belowAbove => 'Below / above';

  @override
  String get belowAboveRange => 'Below / above range';

  @override
  String get average => 'Average';

  @override
  String get variabilityCv => 'Variability (CV)';

  @override
  String get estimatedGmi => 'Estimated GMI';

  @override
  String get spikes => 'Spikes';

  @override
  String get unavailable => 'Unavailable';

  @override
  String timeInRangeExplanation(String low, String high) {
    return 'Share of readings between $low and $high.';
  }

  @override
  String get belowAboveExplanation =>
      'How often readings were below the low mark or above the high mark.';

  @override
  String get averageExplanation => 'Mean of all readings in this time window.';

  @override
  String variabilityExplanation(String standardDeviation) {
    return 'How spread out readings are around the average (SD $standardDeviation). Lower looks steadier.';
  }

  @override
  String get estimatedGmiExplanation =>
      'A rough indicator derived from the 14-day average glucose. Not a lab result.';

  @override
  String spikesExplanation(String high) {
    return 'Times readings rose past $high.';
  }

  @override
  String patternsInsufficientCoverage(
    String timeframe,
    int readingCount,
    int activeDays,
    int minimumReadings,
    int minimumActiveDays,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      readingCount,
      locale: localeName,
      other: '$readingCount readings',
      one: '$readingCount reading',
      zero: 'No readings',
    );
    String _temp1 = intl.Intl.pluralLogic(
      activeDays,
      locale: localeName,
      other: '$activeDays days',
      one: '$activeDays day',
      zero: '0 days',
    );
    String _temp2 = intl.Intl.pluralLogic(
      minimumActiveDays,
      locale: localeName,
      other: '$minimumActiveDays days',
      one: '$minimumActiveDays day',
    );
    return 'Not enough readings in this $timeframe window yet. $_temp0 across $_temp1; patterns appear after at least $minimumReadings readings across $_temp2.';
  }

  @override
  String get samplePreviewTitle => 'See how OpenGlucose works';

  @override
  String get samplePreviewDescription =>
      'This private preview is generated in memory. It cannot connect, export, notify, or be mixed with your real glucose history.';

  @override
  String get glucoseHistory => 'Glucose history';

  @override
  String get sampleBadge => 'SAMPLE';

  @override
  String get sampleWeeklyRecap => 'Sample weekly recap';

  @override
  String get sensorLifecycle => 'Sensor lifecycle';

  @override
  String get sensorLifecycleUnknownBody =>
      'The sensor start time or expected wear time is unavailable.';

  @override
  String get active => 'Active';

  @override
  String get expiringSoon => 'Expiring soon';

  @override
  String get expired => 'Expired';

  @override
  String get lifeUsed => 'used';

  @override
  String warmupTimeLeft(int minutes) {
    return '$minutes min left';
  }

  @override
  String get sensorAge => 'Sensor age';

  @override
  String get timeRemaining => 'Time remaining';

  @override
  String get totalLife => 'Total life';

  @override
  String sensorTotalLife(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'days',
      one: 'day',
    );
    return '$days $_temp0';
  }

  @override
  String get lastSync => 'Last sync';

  @override
  String get notYet => 'Not yet';

  @override
  String get justNow => 'Just now';

  @override
  String minutesAgo(int count) {
    return '$count min ago';
  }

  @override
  String hoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'hours',
      one: 'hour',
    );
    return '$count $_temp0 ago';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'days',
      one: 'day',
    );
    return '$count $_temp0 ago';
  }

  @override
  String get sensorWarmupLifecycleBanner =>
      'Keep your device close to the sensor during warmup.';

  @override
  String sensorExpiringSoonBanner(String remaining) {
    return 'This sensor expires in $remaining. Have a replacement ready so you do not miss readings.';
  }

  @override
  String get sensorExpiredDetails =>
      'This sensor session has ended. Your previous readings are saved in history.';

  @override
  String get lastReadingPreservedBelow => 'Last reading is preserved below.';

  @override
  String lastReadingAndHistoryPreserved(String time) {
    return 'Last reading $time. Your history is preserved.';
  }

  @override
  String get nextSteps => 'Next steps';

  @override
  String get replaceExpiredSensorStep =>
      'Remove and dispose of the expired sensor.';

  @override
  String get applyReplacementSensorStep =>
      'Follow the instructions for your replacement sensor.';

  @override
  String get startNewSensorSessionStep =>
      'Tap below to start a new sensor session.';

  @override
  String get replaceSensor => 'Replace sensor';

  @override
  String get weeklyRecapDescription =>
      'Patterns and observations from your last 7 days — for self-experimentation, not medical advice.';

  @override
  String get weeklyOverviewTitle => 'This week at a glance';

  @override
  String weeklyOverviewSubtitle(int activeDays, int readingCount) {
    String _temp0 = intl.Intl.pluralLogic(
      readingCount,
      locale: localeName,
      other: '$readingCount readings',
      one: '$readingCount reading',
    );
    return '$activeDays of 7 days with readings · $_temp0.';
  }

  @override
  String get belowAboveRangeExplanation =>
      'Share of readings below your low mark and above your high mark.';

  @override
  String get weeklyAverageExplanation => 'Mean of every reading this week.';

  @override
  String get lowestHighest => 'Lowest / highest';

  @override
  String get observedRangeExplanation =>
      'Observed range inside this seven-day window.';

  @override
  String get variabilityExplanationNoSd =>
      'How spread out readings are around the average. Lower looks steadier.';

  @override
  String get dataCoverage => 'Data coverage';

  @override
  String get dataCoverageDescription =>
      'How much information this recap is based on.';

  @override
  String get timestampedReadingsExplanation =>
      'Timestamped readings inside this seven-day window.';

  @override
  String get daysRepresented => 'Days represented';

  @override
  String get daysRepresentedExplanation =>
      'Calendar days containing at least one reading.';

  @override
  String get observedSpan => 'Observed span';

  @override
  String get observedSpanExplanation =>
      'Time between the first and last included reading.';

  @override
  String durationDays(String value) {
    return '$value days';
  }

  @override
  String durationHours(int value) {
    String _temp0 = intl.Intl.pluralLogic(
      value,
      locale: localeName,
      other: 'hours',
      one: 'hour',
    );
    return '$value $_temp0';
  }

  @override
  String daysOfSeven(int activeDays) {
    return '$activeDays of 7';
  }

  @override
  String get versusLastWeek => 'Versus last week';

  @override
  String get weekOverWeekChange => 'Week-over-week change.';

  @override
  String previousWeekComparisonDescription(int readingCount, int activeDays) {
    String _temp0 = intl.Intl.pluralLogic(
      readingCount,
      locale: localeName,
      other: '$readingCount readings',
      one: '$readingCount reading',
      zero: 'no readings',
    );
    String _temp1 = intl.Intl.pluralLogic(
      activeDays,
      locale: localeName,
      other: '$activeDays days',
      one: '$activeDays day',
      zero: '0 days',
    );
    return 'The previous week has $_temp0 across $_temp1. Comparisons appear only when both weeks have enough coverage.';
  }

  @override
  String get versusLastWeekDescription =>
      'How this week compares with the seven days before.';

  @override
  String get noPriorWeek => 'no prior week';

  @override
  String get aboutTheSame => 'about the same';

  @override
  String percentagePoints(String value) {
    return '$value pts';
  }

  @override
  String get daysByTimeInRange => 'Days by time in range';

  @override
  String get daysByTimeInRangeDescription => 'Ranked by time spent in range.';

  @override
  String get mostInRange => 'Most in range';

  @override
  String get leastInRange => 'Least in range';

  @override
  String weekdayRangeSummary(String day, int percent, String average) {
    return '$day · $percent% in range · avg $average';
  }

  @override
  String get topSpikes => 'Top spikes';

  @override
  String get topSpikesDescription => 'Biggest upward swings this week.';

  @override
  String noSpikesThisWeek(String high) {
    return 'No readings rose past $high this week.';
  }

  @override
  String spikeRiseExplanation(String amount, String baseline) {
    return 'Rose $amount from $baseline.';
  }

  @override
  String get weeklyDailyAveragesTitle => 'This week\'s daily averages';

  @override
  String get weeklyDailyAveragesDescription =>
      'Average reading for each day in this seven-day window.';

  @override
  String get notEnoughReadingsYet => 'Not enough readings yet';

  @override
  String weeklyInsufficientCoverage(
    int readingCount,
    int activeDays,
    int minimumReadings,
    int minimumActiveDays,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      readingCount,
      locale: localeName,
      other: '$readingCount readings',
      one: '$readingCount reading',
      zero: 'no readings',
    );
    String _temp1 = intl.Intl.pluralLogic(
      activeDays,
      locale: localeName,
      other: '$activeDays days',
      one: '$activeDays day',
      zero: '0 days',
    );
    String _temp2 = intl.Intl.pluralLogic(
      minimumActiveDays,
      locale: localeName,
      other: '$minimumActiveDays days',
      one: '$minimumActiveDays day',
    );
    return 'This seven-day window currently has $_temp0 across $_temp1. Patterns appear after at least $minimumReadings readings across $_temp2, so sparse history is not presented as a reliable trend.';
  }

  @override
  String get weeklyRecapDisclaimer =>
      'These are wellness observations for self-experimentation. OpenGlucose is not a medical device, and this recap is not a diagnosis or medical advice. Consult a qualified professional for health decisions.';

  @override
  String get aiInsights => 'AI insights';

  @override
  String get aiWellnessPrivacyNotice =>
      'Cloud AI is off by default. A connection test sends no health data. Only an approved summary shares statistics. For wellness only.';

  @override
  String get customCloudProvider => 'Custom cloud provider';

  @override
  String get advancedSendsAggregatesOffDevice =>
      'Advanced · sends aggregates off-device';

  @override
  String get enableCloudAi => 'Enable cloud AI';

  @override
  String get cloudAiDisabledByDefault =>
      'Off by default. Requires your own API key.';

  @override
  String get apiBaseUrl => 'OpenAI-compatible base URL';

  @override
  String get aiModel => 'Model';

  @override
  String get authScheme => 'Auth scheme';

  @override
  String get authSchemeBearer => 'Bearer (OpenAI-compatible)';

  @override
  String get authSchemeXApiKey => 'x-api-key';

  @override
  String get apiKeyStoredSecurely => 'API key (stored securely)';

  @override
  String get aiSessionKey => 'API key for this session';

  @override
  String get aiSessionKeyHint =>
      'This build can’t save keys in Keychain. Enter a key each time you launch the app.';

  @override
  String get aiSessionKeyActive =>
      'Key in memory. Leave blank to keep it for this provider.';

  @override
  String get aiSessionWarning =>
      'Keychain is unavailable. OpenGlucose keeps the key in memory until you remove it or quit the app. Closing the window keeps the app running.';

  @override
  String get aiSessionConfirm => 'Use this key for this session?';

  @override
  String get aiSessionAccept => 'Use for this session';

  @override
  String get aiSessionLocal => 'Saving the provider sends nothing.';

  @override
  String get aiSessionSaved =>
      'Provider saved. The key is available until you quit.';

  @override
  String get aiSessionPrivacy =>
      'Cloud AI is optional. Only an approved summary shares statistics. Individual readings and note text stay on this Mac. For wellness only.';

  @override
  String get aiSendTitle => 'Send a 24-hour summary?';

  @override
  String get aiSendDetails =>
      'This provider receives your API key for authentication, glucose statistics, event counts and total logged carbohydrates. Its retention policy applies. OpenGlucose saves the result on this device.';

  @override
  String get aiSummaryTitle => '24-hour glucose summary';

  @override
  String get aiSummaryAverage => 'Average glucose';

  @override
  String get aiSummaryRange => 'Lowest to highest';

  @override
  String get aiSummarySpread => 'Standard deviation';

  @override
  String get aiSummaryDisclaimer =>
      'The provider selected these statistics. OpenGlucose calculated the values on this device. For wellness only.';

  @override
  String get aiSendAction => 'Send summary';

  @override
  String get aiProviderChanged =>
      'Enter a new key for the changed provider or authentication method.';

  @override
  String get aiInvalidProvider =>
      'Enter a model and an HTTPS URL without credentials, a query or a fragment. Keep your key in the API key field only.';

  @override
  String get aiSaveFailed => 'Couldn’t save the provider settings. Try again.';

  @override
  String get aiStorageFailed =>
      'Secure storage is unavailable. Try again after unlocking your device.';

  @override
  String get aiMissingCoverage =>
      'A summary needs at least 24 readings spanning 12 hours in the past day. Nothing was sent.';

  @override
  String get aiNeedsKey =>
      'Enter an API key to enable cloud AI for this session.';

  @override
  String get apiKeySavedMask => '•••••••• (saved)';

  @override
  String get pasteApiKey => 'Paste your key';

  @override
  String get apiKeySavedHint => 'A key is saved. Leave blank to keep it.';

  @override
  String get apiKeyPlainTextHint => 'Never stored in plain text.';

  @override
  String get saveProvider => 'Save provider';

  @override
  String get removeKey => 'Remove key';

  @override
  String get aiGenerateSummary => 'Generate summary';

  @override
  String get aiTestConnection => 'Test connection';

  @override
  String get aiTestTitle => 'Save provider and test connection?';

  @override
  String get aiTestDetails =>
      'The provider receives your API key, model name and a request to reply “OK”. No health data is sent.';

  @override
  String get aiTestAccept => 'Save and test';

  @override
  String get aiTesting => 'Testing connection…';

  @override
  String get aiTestPassed => 'Connection verified.';

  @override
  String get aiTestFailed =>
      'Couldn’t verify the connection. Check the provider settings.';

  @override
  String get providerSettingsSaved => 'Saved.';

  @override
  String get apiKeyRemoved => 'API key removed.';

  @override
  String get savingProviderSettings => 'Saving provider settings…';

  @override
  String get enableCloudAiBeforeTesting => 'Enable cloud AI before testing.';

  @override
  String get addApiKeyBeforeTesting => 'Enter an API key first.';

  @override
  String get generatingAiInsight => 'Generating…';

  @override
  String get aiDisabledOrNoKey => 'AI is disabled or no key set.';

  @override
  String generatedAndSaved(String title) {
    return 'Generated & saved: \"$title\".';
  }

  @override
  String get couldNotGenerateAiInsight => 'Could not generate the AI insight.';

  @override
  String get integrations => 'Integrations';

  @override
  String get integrationsIntro =>
      'Choose what to show on your chart and what to share with Apple Health.';

  @override
  String get healthChartTitle => 'Show on chart';

  @override
  String get healthChartAppleIntro =>
      'Read the last 24 hours from Apple Health. Expand a group to choose individual items.';

  @override
  String get healthChartAllowAll => 'Allow all';

  @override
  String get healthChartTurnOffAll => 'Turn off all';

  @override
  String get healthChartPeriods => 'Sleep & workouts';

  @override
  String get healthChartFoodDrinks => 'Food & drinks';

  @override
  String get healthConnect => 'Health Connect';

  @override
  String get healthConnectSubtitle => 'Sleep, food, workouts and more';

  @override
  String get healthConnectIntro =>
      'Show activity on your chart or share glucose with Health Connect.';

  @override
  String get healthActivities => 'Activities';

  @override
  String get samsungHealthTitle => 'Samsung Health & Galaxy Watch';

  @override
  String get samsungHealthSetup =>
      'In Samsung Health → Settings → Health Connect, allow Samsung Health to write sleep and exercise data. Turn on Sleep and Workouts here to see them on the Now chart.';

  @override
  String get samsungHealthSync =>
      'Pull down in Samsung Health to sync your watch, then refresh the chart here.';

  @override
  String get healthConnectExportTitle => 'Export to Health Connect';

  @override
  String get healthConnectExportDescription =>
      'Tap Sync now to share confirmed sensor glucose readings and times. Samsung Health can read them if you allow it in Health Connect.';

  @override
  String get healthConnectEnableFirst =>
      'Turn on Health Connect export before syncing.';

  @override
  String get healthConnectGlucoseDenied =>
      'Allow glucose writes in Health Connect, then try again.';

  @override
  String get healthConnectGlucoseFailed =>
      'Could not sync glucose. Check Health Connect and try again.';

  @override
  String get wearGlucoseTitle => 'Glucose on Wear OS';

  @override
  String get wearGlucoseSetup =>
      'Install OpenGlucose and add its complication to your watch face. All nearby paired watches with this complication can show each glucose reading for up to 10 minutes, even when locked or disconnected. Google Play services may relay readings through Google’s servers.';

  @override
  String get wearGlucoseDisableFailed =>
      'Sharing stopped. It may resume after restart. Retry turning it off.';

  @override
  String get wearGlucoseRetryDisable => 'Retry turning off';

  @override
  String get wearGlucoseUnavailable =>
      'Couldn’t reach your watch. Check the watch app and connection.';

  @override
  String get wearGlucoseWaiting => 'Waiting for a recent reading.';

  @override
  String get wearGlucoseFailed => 'Could not save your watch preference.';

  @override
  String get wearGlucoseSent => 'Sent to watch';

  @override
  String get wearGlucoseRetry => 'Send again';

  @override
  String get healthConnectPermissions =>
      'Turn a category off to remove it from the chart. Android may group related permissions. Manage access in Health Connect.';

  @override
  String get healthConnectOpen => 'Open Health Connect';

  @override
  String get healthConnectUnavailable =>
      'Health Connect is unavailable. Check for an update or install it on a supported device.';

  @override
  String get healthConnectDenied =>
      'Allow access in Health Connect, then try again.';

  @override
  String get healthConnectReadOnly =>
      'Read only. Manage this record in Health Connect.';

  @override
  String get healthConnectSleepDetail =>
      'Sleep stages up to 30 minutes apart form one session. Breaks don’t count toward sleep. Without stage data, the full recorded time counts.';

  @override
  String get healthChartDemo =>
      'Health data is unavailable with simulated glucose.';

  @override
  String get healthChartRecords => 'View records';

  @override
  String get healthChartFood => 'Food & calories';

  @override
  String get healthChartFoodDetail =>
      'Food names when available, calories, carbs, protein, fat, sugar and fiber.';

  @override
  String get healthChartWater => 'Water';

  @override
  String get healthChartCaffeine => 'Caffeine';

  @override
  String get healthChartActiveEnergy => 'Active calories';

  @override
  String get healthChartBasalEnergy => 'Resting calories';

  @override
  String get healthChartBasalEstimate =>
      'Health Connect may estimate resting calories from your basal metabolic rate.';

  @override
  String get healthChartSteps => 'Steps';

  @override
  String get healthChartDistance => 'Distance';

  @override
  String get healthChartWalkingRunning => 'Walking & running distance';

  @override
  String get healthChartExerciseTime => 'Exercise minutes';

  @override
  String get healthChartFlights => 'Flights climbed';

  @override
  String get healthChartHeartRate => 'Heart rate';

  @override
  String get healthChartRestingHeartRate => 'Resting heart rate';

  @override
  String get healthChartHrv => 'Heart rate variability';

  @override
  String get healthChartRespiratoryRate => 'Breathing rate';

  @override
  String get healthChartOxygen => 'Blood oxygen';

  @override
  String get healthChartWeight => 'Weight';

  @override
  String get healthChartBodyFat => 'Body fat';

  @override
  String get healthChartMindful => 'Mindfulness';

  @override
  String get healthChartCalories => 'Calories eaten';

  @override
  String get healthChartCarbs => 'Carbohydrates';

  @override
  String get healthChartProtein => 'Protein';

  @override
  String get healthChartFat => 'Fat';

  @override
  String get healthChartSugar => 'Sugar';

  @override
  String get healthChartFiber => 'Fiber';

  @override
  String get healthChartDrinks => 'Water & caffeine';

  @override
  String get healthChartActivity => 'Movement & energy';

  @override
  String get healthChartBody => 'Body & mindfulness';

  @override
  String get healthChartHourlyTotal => 'Total for this time period.';

  @override
  String get healthChartHourlyAverage => 'Average for this time period.';

  @override
  String get healthChartBreathsUnit => 'breaths/min';

  @override
  String get healthChartStepUnit => 'steps';

  @override
  String get healthChartFlightUnit => 'flights';

  @override
  String get healthChartMinuteUnit => 'min';

  @override
  String get healthChartBeatUnit => 'bpm';

  @override
  String get healthGlucoseExport => 'Glucose export';

  @override
  String get healthChartIntro =>
      'The last 24 hours refresh when you open the app and every 5 minutes while active. These records stay out of Log.';

  @override
  String get healthChartSleep => 'Sleep';

  @override
  String get healthChartWorkout => 'Workouts';

  @override
  String get healthChartRefreshing => 'Refreshing…';

  @override
  String get healthChartAuthorizing => 'Waiting for permission…';

  @override
  String get healthChartAuthorizationTimeout =>
      'The permission request timed out. Check your health permissions and try again.';

  @override
  String get healthChartRefresh => 'Refresh chart';

  @override
  String get healthChartEmpty =>
      'No accessible data in the last 24 hours. Check your sharing settings.';

  @override
  String get healthChartUnavailable =>
      'Apple Health is unavailable on this device.';

  @override
  String get healthChartFailed =>
      'Could not refresh. Unlock your phone and try again.';

  @override
  String get healthChartSaveFailed =>
      'Could not save this choice. Check system permissions before reopening the app.';

  @override
  String get healthChartEventsHidden =>
      'In Settings → Design, turn on Show events on chart to see these periods.';

  @override
  String get healthChartReadOnly =>
      'Read only. Manage this record in Apple Health.';

  @override
  String get healthChartSleepDetail =>
      'Sleep stages up to 30 minutes apart form one session. Breaks and time marked as in bed don’t count toward sleep.';

  @override
  String get healthChartWorkoutDetail =>
      'Matching workout times appear once. Other workouts are shown separately.';

  @override
  String get healthChartPermissions =>
      'Checkmarks show your chart choices. Manage read access in the Health app.';

  @override
  String get chartMissingReading => 'No reading at this time';

  @override
  String get appleHealthExportDescription =>
      'Turn on export and tap Sync now to send confirmed sensor glucose and timestamps to Apple Health. Display adjustments do not apply. A retry after an interruption may create duplicates.';

  @override
  String get appleHealthOnlyOnIos => 'Apple Health is only available on iOS.';

  @override
  String get appleHealthDisabledWithSimulatedData =>
      'Apple Health export is disabled while using simulated or mock sensor data.';

  @override
  String get exportToAppleHealth => 'Export to Apple Health';

  @override
  String get neverSynced => 'Never synced';

  @override
  String lastSyncedAt(String time) {
    return 'Last synced $time';
  }

  @override
  String get syncNow => 'Sync now';

  @override
  String get appleHealthExportUnavailableInThisMode =>
      'Apple Health export is unavailable in this mode.';

  @override
  String get appleHealthAccessNotGranted =>
      'Apple Health access was not granted.';

  @override
  String get turnOnAppleHealthBeforeSyncing =>
      'Turn on Apple Health export before syncing.';

  @override
  String appleHealthSyncedReadings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'readings',
      one: 'reading',
    );
    return 'Synced $count $_temp0.';
  }

  @override
  String appleHealthSyncPartial(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'readings',
      one: 'reading',
    );
    return 'Synced $count $_temp0, then export stopped.';
  }

  @override
  String appleHealthSyncPartialWithReason(int count, String reason) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'readings',
      one: 'reading',
    );
    return 'Synced $count $_temp0, then export stopped: $reason';
  }

  @override
  String get appleHealthAlreadyUpToDate => 'Already up to date.';

  @override
  String get appleHealthExportFailed => 'Export failed.';

  @override
  String get appleHealthSampleRejected =>
      'HealthKit rejected a glucose sample.';

  @override
  String get appleHealthCouldNotSaveSample =>
      'Apple Health could not save a glucose sample.';

  @override
  String get appleHealthExportCouldNotComplete =>
      'Apple Health export could not be completed.';

  @override
  String get appleHealthWritesDisabled =>
      'Apple Health writes are disabled for this mode.';

  @override
  String get macosWelcomeTitle => 'OpenGlucose for Mac';

  @override
  String get macosWelcomeBody =>
      'Explore glucose trends with sample readings. The sample dashboard works without a sensor. Sensor compatibility depends on the Mac and sensor firmware.';

  @override
  String get macosWelcomeContinue => 'Continue to OpenGlucose';

  @override
  String get macosMenuBarAdjusted => 'Adjusted';

  @override
  String get macosWelcomeSaveFailed =>
      'Couldn’t save your choice. Please try again.';

  @override
  String get macosPreviewLimitations => 'macOS limitations';

  @override
  String get macosTransportPreview => 'Bluetooth on Mac';

  @override
  String get macosTransportPreviewDescription =>
      'Sync was tested with one Mac and one sensor. Other setups are unverified. “Unpair sensor” is experimental. OpenGlucose cannot remove a system Bluetooth bond on your Mac.';

  @override
  String get messageWarmupTitle => 'Warming up';

  @override
  String get messageWarmupBody =>
      'Readings will appear after the sensor finishes warming up.';

  @override
  String get messageTapReadingTitle => 'Tip';

  @override
  String get messageTapReadingBody =>
      'Tap a point on the chart to see the exact reading and time.';

  @override
  String get scenarioWarmup => 'Warmup';

  @override
  String get scenarioActiveNormal => 'Active — normal';

  @override
  String get scenarioActiveHigh => 'Active — high (alert)';

  @override
  String get scenarioActiveLow => 'Active — low (alert)';

  @override
  String get scenarioRapidRise => 'Rapid rise';

  @override
  String get scenarioRapidFall => 'Rapid fall';

  @override
  String get scenarioExpiringSoon => 'Expiring soon';

  @override
  String get scenarioExpired => 'Expired';

  @override
  String get scenarioSignalLoss => 'Signal loss';

  @override
  String get scenarioDisconnected => 'Disconnected';

  @override
  String get scenarioMultiSensorHistory => 'Multi-sensor history';

  @override
  String get scenarioError => 'Error';

  @override
  String get scenarioWarmupDescription =>
      'Inside the ~1h warmup window — no readings yet.';

  @override
  String get scenarioActiveNormalDescription =>
      'Healthy in-range glucose, gently waving.';

  @override
  String get scenarioActiveHighDescription =>
      'Sustained high glucose — triggers a high alert.';

  @override
  String get scenarioActiveLowDescription =>
      'Sustained low glucose — triggers a low alert.';

  @override
  String get scenarioRapidRiseDescription =>
      'Glucose climbing fast (rising trend).';

  @override
  String get scenarioRapidFallDescription =>
      'Glucose dropping fast (falling trend).';

  @override
  String get scenarioExpiringSoonDescription =>
      'A few hours left on the 15-day sensor.';

  @override
  String get scenarioExpiredDescription =>
      'Sensor expired — offboarding state.';

  @override
  String get scenarioSignalLossDescription =>
      'Connected but signal lost — readings are stale.';

  @override
  String get scenarioDisconnectedDescription =>
      'Disconnected with last-known data.';

  @override
  String get scenarioMultiSensorHistoryDescription =>
      'Current sensor with carried-over previous-sensor history.';

  @override
  String get scenarioErrorDescription => 'Hard error with no usable data.';

  @override
  String get glanceNow => 'Now';

  @override
  String get glanceTrends => 'Trends';

  @override
  String get glanceLog => 'Log';

  @override
  String get glanceInRange => 'In range';

  @override
  String get glanceHigh => 'Above range';

  @override
  String get glanceLow => 'Below range';

  @override
  String get glanceDelayed => 'Reading delayed';

  @override
  String get glanceUnknownTime => 'Time unavailable';

  @override
  String get glanceFuture => 'Check reading time';

  @override
  String get glanceHistory => 'History';

  @override
  String get glanceDesign => 'Design';

  @override
  String get glanceDesignCaption => 'Appearance, text and chart';

  @override
  String get glanceMode => 'Appearance';

  @override
  String get glanceLight => 'Light';

  @override
  String get glanceDark => 'Dark';

  @override
  String get glanceSystem => 'System';

  @override
  String get glanceText => 'Text size';

  @override
  String get glanceStandard => 'Standard';

  @override
  String get glanceLarge => 'Large';

  @override
  String get glanceLarger => 'Larger';

  @override
  String get glanceDefaultWindow => 'Default time range';

  @override
  String get glanceRangeBand => 'Shade reference range';

  @override
  String get glanceRangeColors => 'Glucose status colors';

  @override
  String get glanceEventColors => 'Event colors';

  @override
  String get glanceEvents => 'Show events on chart';

  @override
  String get glanceSaveError => 'Could not save design changes.';

  @override
  String get glanceAdjusted => 'Adjusted';

  @override
  String get glanceDemo => 'Demo';

  @override
  String get glanceReturn => 'Back to latest';

  @override
  String get glanceSteady => 'Steady';

  @override
  String get glanceRising => 'Rising';

  @override
  String get glanceFalling => 'Falling';

  @override
  String get glanceSample => 'Sample data';

  @override
  String get glanceReset => 'Reset design';

  @override
  String get glanceSyncing => 'Syncing';

  @override
  String get chartNoReadings => 'No readings in this period';

  @override
  String get chartMorePeriods => 'More time ranges';

  @override
  String get chartProvisional => 'Provisional';

  @override
  String chartEventGroup(int count) {
    return '$count events';
  }

  @override
  String get peakAtSelection => 'At peak';

  @override
  String get peakIntervalEndHint =>
      'For sleep and exercise, this is the end time.';

  @override
  String get peakUnlabeledRise => 'Unlabeled rise';

  @override
  String peakRise(String change, String duration) {
    return '$change in $duration';
  }

  @override
  String peakTimeBefore(String duration) {
    return '$duration before peak';
  }

  @override
  String get fastingTitle => 'Fasting';

  @override
  String get fastingEatingWindow => 'Eating window';

  @override
  String fastingElapsed(String duration) {
    return 'Fasting $duration';
  }

  @override
  String fastingAbout(String duration) {
    return 'Fasting about $duration';
  }

  @override
  String fastingUpTo(String duration) {
    return 'Fasting up to $duration';
  }

  @override
  String fastingOpens(String time) {
    return 'Eat from $time';
  }

  @override
  String fastingCloses(String time) {
    return 'Eat until $time';
  }

  @override
  String get fastingUnknown => 'Log your last meal';

  @override
  String get fastingLow => 'Below your range';

  @override
  String get fastingLowDetail => 'Fasting timer hidden';

  @override
  String fastingGoal(String duration) {
    return 'Goal $duration';
  }

  @override
  String fastingSince(String time) {
    return 'Last food $time';
  }

  @override
  String get fastingGuess => 'Estimated from a glucose rise';

  @override
  String get fastingReview => 'Not food? Review the rise';

  @override
  String get fastingGap =>
      'Some readings are missing, so you may have eaten more recently.';

  @override
  String get fastingStarts => 'Opens at';

  @override
  String get fastingPossibleMeal => 'Possible meal';

  @override
  String fastingDetect(String limit) {
    return 'A clear rise can change the fasting estimate even below $limit. Tap ? to confirm or rule out a meal. Log meals that cause no rise.';
  }

  @override
  String get fastingSafety =>
      'Fasting can cause low glucose. Talk to your clinician first if you take diabetes medicine, are pregnant or have had an eating disorder.';

  @override
  String get fastingOff => 'Off';

  @override
  String peakAsk(String value) {
    return 'Rise to $value. Add what happened';
  }

  @override
  String get peakEarlier => '5 minutes earlier';

  @override
  String get peakLater => '5 minutes later';

  @override
  String get peakNotFood => 'I didn’t eat';

  @override
  String get peakNotFoodNote => 'Rise without food';

  @override
  String get peakUndo => 'Undo';

  @override
  String peakEventAt(String time) {
    return 'Event time $time';
  }

  @override
  String get peakTitle => 'Peak';

  @override
  String peakPosition(int index, int count) {
    return 'Peak $index of $count';
  }

  @override
  String get peakPrevious => 'Previous peak';

  @override
  String get peakNext => 'Next peak';

  @override
  String get peakEventSaved => 'Event saved to Log.';

  @override
  String peakChange(String change, String start, String time) {
    return '$change from $start at $time';
  }

  @override
  String get journalAddEvent => 'Add event';

  @override
  String get mealName => 'Meal name';

  @override
  String get mealCarbs => 'Carbs';

  @override
  String get mealCalories => 'Calories';

  @override
  String get mealFieldsOptional => 'All fields are optional.';

  @override
  String get mealInvalidAmount => 'Enter a number of 0 or more.';

  @override
  String get mealAddFavorite => 'Add to favorite meals';

  @override
  String get mealRemoveFavorite => 'Remove from favorite meals';

  @override
  String get mealFavorite => 'Favorite meal';

  @override
  String get journalMeal => 'Meal';

  @override
  String get mealGlucoseTitle => 'Glucose around this meal';

  @override
  String get mealGlucoseBaseline => '30 min before · average';

  @override
  String get mealGlucosePeak => '2 hours after · highest';

  @override
  String get mealGlucoseChange => 'Change from average';

  @override
  String get mealGlucoseWaiting => 'Check again two hours after this meal.';

  @override
  String get mealGlucoseInsufficient =>
      'There aren’t enough confirmed readings around this meal, or there is a gap in the data.';

  @override
  String get mealGlucoseCaveat =>
      'Timing alone cannot show what caused a change.';

  @override
  String get mealGlucoseAtPeak => 'Peak time';

  @override
  String get mealGlucoseOverlap => 'Another meal was logged in this window.';

  @override
  String get journalExercise => 'Exercise';

  @override
  String get journalSleep => 'Sleep';

  @override
  String get journalCoffee => 'Coffee';

  @override
  String get journalMood => 'Mood';

  @override
  String get journalNote => 'Note';

  @override
  String get journalEvent => 'Event';

  @override
  String get journalEvents => 'Events';

  @override
  String get chartWindowEvents => 'View events in this period';

  @override
  String get journalDelete => 'Delete';

  @override
  String get journalDeleteQuestion => 'Delete this event?';

  @override
  String get journalLoadError => 'Unable to open your log.';

  @override
  String get journalSaveError => 'Could not save the event. Try again.';

  @override
  String get journalDeleteError => 'Could not delete the event. Try again.';

  @override
  String get journalEmpty => 'No events yet';

  @override
  String get journalStart => 'Start';

  @override
  String get journalEnd => 'End';

  @override
  String get journalTime => 'Time';

  @override
  String get journalInvalidRange => 'End must be after start.';

  @override
  String get journalFuture => 'Choose a time that has already passed.';

  @override
  String get copyPreviousMeal => 'Copy previous meal';

  @override
  String get previousMeals => 'Previous meals';

  @override
  String get mealFavorites => 'Favorites';

  @override
  String get recentMeals => 'Recent meals';

  @override
  String get searchMeals => 'Search meals';

  @override
  String get noMatchingMeals => 'No matching meals';

  @override
  String get noMealsToCopy => 'No meals to copy';

  @override
  String get journalToday => 'Today';

  @override
  String get journalFilter => 'Filter by event type';

  @override
  String get journalAllEvents => 'All events';

  @override
  String get journalSample => 'Sample only · Changes are temporary';

  @override
  String get journalMoodPrompt => 'How do you feel?';

  @override
  String get journalNotePrompt => 'Write a note';

  @override
  String get journalInvalidTime =>
      'That local time does not exist. Choose another time.';

  @override
  String get trendsProfile => 'Daily profile';

  @override
  String get trendsDetails => 'Details';

  @override
  String get trendsDailyDescription =>
      'Half-hour medians by local time. Shading shows the middle 50% and 90% of daily values. Gaps mark missing data.';

  @override
  String get trendsDayDescription =>
      'Median glucose for each half hour in the last 24 hours. Gaps mark missing data.';

  @override
  String get trendsDayCandlesDescription =>
      'Each half hour shows the median reading. Boxes show the middle 50% of readings and whiskers show the middle 90%. Gaps mark missing data.';

  @override
  String get trendsDailyCandlesDescription =>
      'Each half hour shows the median of the daily medians. Boxes show the middle 50% of daily medians and whiskers show the middle 90%. Gaps mark missing data.';

  @override
  String get trendsAdjusted => 'Display adjustment applied';

  @override
  String trendsRangeSummary(int below, int inside, int above) {
    return '$below% below · $inside% in range · $above% above';
  }

  @override
  String get trendsEmpty => 'More history is needed for this window.';

  @override
  String get betaLabel => 'Beta';

  @override
  String betaPossibleSensor(String family) {
    return 'Possible $family sensor';
  }

  @override
  String get betaServicesOnly =>
      'Bluetooth check only. No glucose readings or history.';

  @override
  String get betaDiscoveryOnly =>
      'Discovery only. This app can’t connect to this sensor.';

  @override
  String get betaCheckConnection => 'Check connection';

  @override
  String betaCheckTitle(String family) {
    return 'Check the connection to $family?';
  }

  @override
  String get betaCheckWarning =>
      'This beta feature may have bugs and could interrupt another receiver’s connection. Only check your own sensor.';

  @override
  String get betaCheckScope =>
      'OpenGlucose briefly connects, checks Bluetooth services, then disconnects. It does not read glucose or history. Do not use this check for medical decisions.';

  @override
  String get betaChecking => 'Checking connection…';

  @override
  String get betaCheckMatched =>
      'Expected Bluetooth services found. This does not confirm the model or enable glucose readings.';

  @override
  String get betaCheckMismatch =>
      'The Bluetooth services did not match. This device may be a different model.';

  @override
  String get betaCheckFailed =>
      'The check could not finish. Check Bluetooth and keep the sensor nearby.';

  @override
  String get betaCheckUnavailable =>
      'This device is no longer available for a check. Scan again.';

  @override
  String get trendsCoverageHint =>
      'Trends appear when all requirements are met.';

  @override
  String get trendsCoverageSpan => 'First to last reading';

  @override
  String trendsGapSummary(int count, String threshold, String longest) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'gaps',
      one: 'gap',
    );
    return '$count $_temp0 ≥ $threshold · longest $longest';
  }

  @override
  String trendsGapDescription(int count, String threshold, String longest) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'gaps',
      one: 'gap',
    );
    return '$count $_temp0 of at least $threshold between readings. Longest gap $longest.';
  }

  @override
  String trendsCoverageValue(String current, String minimum) {
    return 'Recorded $current. Minimum $minimum.';
  }

  @override
  String trendsCoverageMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'minutes',
      one: 'minute',
    );
    return '$minutes $_temp0';
  }

  @override
  String get betaMultipleNearby =>
      'Several devices match. Move away from other sensors and scan again.';

  @override
  String get sensorQrScan => 'Scan package code';

  @override
  String get sensorQrHint =>
      'Center one code from your sensor package in the camera view.';

  @override
  String get sensorQrUnsupported =>
      'This code does not contain a serial number that OpenGlucose can use. Compare the last four characters on the label instead.';

  @override
  String get sensorQrDenied =>
      'Camera access is off. Allow it in system settings, or compare the label yourself.';

  @override
  String get sensorQrFailed =>
      'The code could not be scanned. Try again, or compare the label yourself.';

  @override
  String get sensorQrMissing => 'Sensor not found';

  @override
  String get sensorQrMatched => 'Sensor found';

  @override
  String get sensorQrNoMatch =>
      'No nearby sensor matches this serial number. Keep it close and try again.';

  @override
  String get sensorQrConfirm =>
      'The serial number matches. Connect to this sensor?';

  @override
  String get libreNfcAction => 'Check Libre sensor';

  @override
  String get libreNfcHold =>
      'Hold the top of your phone against the sensor and keep it still.';

  @override
  String get libreNfcFound =>
      'This is a FreeStyle Libre 2 sensor (Gen1). OpenGlucose cannot read glucose from it yet.';

  @override
  String get libreNfcOff =>
      'NFC is off. Turn it on in system settings and try again.';

  @override
  String get libreNfcUnsupported =>
      'This sensor or phone does not support the check.';

  @override
  String get libreNfcFailed =>
      'The sensor could not be read. Hold the phone still and try again.';

  @override
  String get libreNfcScope =>
      'This beta check reads only the sensor model. It does not start the sensor, change its connection or read glucose.';

  @override
  String get betaModelScope =>
      'If the sensor shares its model name and firmware version, the check shows them.';

  @override
  String betaModelReported(String model) {
    return 'The sensor reports $model. This does not enable glucose readings.';
  }

  @override
  String get signalCleanupTitle => 'Signal cleanup';

  @override
  String get signalCleanupOff => 'Off';

  @override
  String get signalCleanupSpikes => 'Remove spikes';

  @override
  String get signalCleanupSmooth => 'Smooth';

  @override
  String get signalCleanupOffHint => 'Shows every reading without cleanup.';

  @override
  String get signalCleanupSpikesHint =>
      'Bridges single readings that jump away from both neighbors. Values below your reference range are never changed.';

  @override
  String get signalCleanupSmoothHint =>
      'Removes single spikes and reduces noise in the line. Values below your reference range are never changed.';

  @override
  String get signalCleanupCandles =>
      'Candles always show the original readings.';

  @override
  String get signalCleanupActive => 'Cleaned line. Readings are unchanged.';

  @override
  String get trialUnavailable =>
      'A meal is missing or has an invalid time. Check the entries in Log.';

  @override
  String get trialSeparateDays =>
      'Use meals from separate days with no overlap between their reading windows.';

  @override
  String get trialMixedSources =>
      'These meals use different reading sources. Choose meals from the same source.';

  @override
  String get trialChartTitle => 'Change from the 30-minute pre-meal average';

  @override
  String get trialFirstBite => 'First bite';

  @override
  String get trialPeakChange => 'Peak change in the first two hours';

  @override
  String get trialDifference => 'Difference in peak change (B − A)';

  @override
  String get trialRepeats => 'Comparable pairs';

  @override
  String get trialAverageDifference => 'Average difference (B − A)';

  @override
  String get trialSmallerCount => 'Pairs with a smaller change for B';

  @override
  String get trialNoCause =>
      'Other differences between days can affect the readings. Repeat both meals to see if the pattern holds.';

  @override
  String get sleepReviewEmpty =>
      'Log sleep on at least two days in the last 14 days. Each entry needs at least three hours of sleep and confirmed readings with no gaps over 15 minutes. Each night also needs 10 minutes of readings no more than five minutes apart.';

  @override
  String get sleepReviewRepeated =>
      'Readings below your range on multiple nights';

  @override
  String get sleepReviewNoPattern =>
      'No repeated dips in the available sleep entries';

  @override
  String get sleepReviewCount => 'Nights with a dip / nights compared';

  @override
  String get sleepReviewRule =>
      'A dip means readings stayed below your lower reference limit for at least 10 minutes during logged sleep.';

  @override
  String get sleepReviewCaution =>
      'Pressure on a sensor during sleep can affect readings. A dip alone cannot explain what happened.';

  @override
  String get sleepReviewChart => 'Time since sleep started';

  @override
  String get sleepReviewMinimum => 'Lowest reading';

  @override
  String get experimentReminderBody => 'Your next step is ready.';

  @override
  String get expWalk => 'Walk after lunch';

  @override
  String get expOrder => 'Same plate, different order';

  @override
  String get expBreakfast => 'Two breakfasts';

  @override
  String get expMeditate => 'A quiet five minutes';

  @override
  String get expSquats => 'Squats before lunch';

  @override
  String get expMorning => 'Morning review';

  @override
  String get expSuggested => 'Suggested for you';

  @override
  String get expMore => 'More to try';

  @override
  String get expSeePlan => 'See the plan';

  @override
  String get expUsual => 'Usual routine';

  @override
  String get expTogether => 'Mixed bites';

  @override
  String get expLast => 'Carbs last';

  @override
  String get expBreakfastA => 'Usual breakfast';

  @override
  String get expBreakfastB => 'Another breakfast';

  @override
  String get expQuiet => '5 minutes of meditation';

  @override
  String get expReps => '10 squats';

  @override
  String get expStroll => '10-minute walk';

  @override
  String get expWalkHelp =>
      'Repeat lunch on another day. If it suits you, take a 10-minute walk after the second lunch.';

  @override
  String get expOrderHelp =>
      'Keep the portions the same. Eat the foods together one day. On another day, start with vegetables and protein, then eat the starchy food.';

  @override
  String get expBreakfastHelp =>
      'Compare two familiar breakfasts on different days. Keep the time and your other routines similar.';

  @override
  String get expMeditateHelp =>
      'Repeat the same meal another day. After the second meal, try five minutes of seated meditation.';

  @override
  String get expSquatsHelp =>
      'Repeat lunch on another day. If you already do squats comfortably, try 10 just before the second lunch.';

  @override
  String get expRepeatHint => 'You’ve logged this meal more than once.';

  @override
  String get expPlanStart => 'Start experiment';

  @override
  String get expUseMeal => 'Use a previous meal';

  @override
  String get expConfirmA => 'This meal matches A.';

  @override
  String get expNoActivity => 'I did not do this activity with that meal.';

  @override
  String get expLogA => 'Log first meal';

  @override
  String get expLogB => 'Log second meal';

  @override
  String get expFirstHint =>
      'Log the time of your first bite. Use the same meal name when repeating a meal.';

  @override
  String get expMealMismatch =>
      'Check the meal name and portions against your plan.';

  @override
  String get expNextDay => 'Come back on another day for meal B.';

  @override
  String get expStartActivity => 'Start activity';

  @override
  String get expFinishActivity => 'Finish and log';

  @override
  String get expActive => 'In progress';

  @override
  String get expActivityLimit =>
      'This activity is outside the planned time. Repeat B and keep the existing log entries.';

  @override
  String get expNext => 'Next step';

  @override
  String get expReminder => 'Remind me 20 minutes after the first bite';

  @override
  String get expReminderFailed =>
      'Could not set the reminder. Open Now to continue.';

  @override
  String get expReminderCancelFailed =>
      'Could not cancel the reminder. Try again.';

  @override
  String get expStop => 'Stop experiment';

  @override
  String get expKeepLog => 'Meals and completed activities will stay in Log.';

  @override
  String get expRepeat => 'Repeat this pair';

  @override
  String get expRetryB => 'Repeat B';

  @override
  String get expResults => 'Comparisons';

  @override
  String get expCompare => 'View comparison';

  @override
  String get expForget => 'Remove comparison';

  @override
  String get expChanged =>
      'A linked entry is missing or has changed. Check the log before repeating the experiment.';

  @override
  String get expTiming =>
      'Use the same time of day when possible. The chart compares two hours after each meal.';

  @override
  String get expPause => 'Keep for later';

  @override
  String get expMindfulness => 'Meditation';

  @override
  String get expWalking => 'Walk';

  @override
  String get expSquatting => 'Squats';
}
