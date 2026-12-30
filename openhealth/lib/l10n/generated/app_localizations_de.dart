// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get eraseLocal => 'Lokale Daten löschen';

  @override
  String get eraseRetention =>
      'Daten bleiben auf diesem Gerät, bis du sie löschst.';

  @override
  String get eraseScope =>
      'Alle Sensorverläufe, Protokolleinträge, KI-Zusammenfassungen, Schlüssel und Einstellungen auf diesem Gerät dauerhaft löschen. Der Sensor bleibt gekoppelt. Kopien in Gesundheits-Apps, Exporten, Backups und auf anderen Geräten bleiben erhalten.';

  @override
  String get eraseAndroid =>
      'Android schließt die App und setzt die Berechtigungen zurück.';

  @override
  String get eraseApple =>
      'Das Löschen erfolgt, wenn du die App beendest und erneut öffnest.';

  @override
  String get eraseConsent => 'Ich weiß, dass dies endgültig ist.';

  @override
  String get eraseConfirm => 'Alle lokalen Daten löschen';

  @override
  String get eraseFailed =>
      'Löschen nicht gestartet. Schließe die Sensorübertragung oder den Gesundheitsdatenexport ab und versuche es erneut.';

  @override
  String get eraseRestart =>
      'Löschen angefordert. Beende OpenGlucose vollständig und öffne die App erneut, um den Vorgang abzuschließen.';

  @override
  String get eraseIncomplete =>
      'Löschen unvollständig. Entsperre das Gerät und versuche es erneut.';

  @override
  String get healthSleepGaps => 'Pausen';

  @override
  String get journalDuration => 'Dauer';

  @override
  String get peakMore => 'Mehr';

  @override
  String get peakLess => 'Weniger Optionen';

  @override
  String get peakMatchTime => 'Wähle einen Zeitpunkt näher an diesem Anstieg.';

  @override
  String get apkCheck => 'Nach Updates suchen';

  @override
  String apkOffer(int mb) {
    return 'Update von GitHub herunterladen ($mb MB)?';
  }

  @override
  String get apkAllow =>
      'Erlaube Installationen durch OpenGlucose in den Android-Einstellungen.';

  @override
  String get apkCurrent => 'OpenGlucose ist aktuell.';

  @override
  String get apkDenied =>
      'Installationen durch OpenGlucose sind deaktiviert. Tippe zum Erlauben auf „Aktualisieren“.';

  @override
  String get apkCheckFailed =>
      'Updates auf GitHub konnten nicht geprüft werden.';

  @override
  String get apkFailed =>
      'Update fehlgeschlagen. Deine App bleibt unverändert.';

  @override
  String apkDownloading(int percent) {
    return 'Download · $percent %';
  }

  @override
  String get apkVerifying => 'Update wird geprüft…';

  @override
  String get apkAutomatic => 'GitHub täglich prüfen';

  @override
  String get apkUpdate => 'Aktualisieren';

  @override
  String get apkLater => 'Später';

  @override
  String get sensorEnterSerial => 'Seriennummer eingeben';

  @override
  String get sensorSerialHint => '10 Buchstaben oder Ziffern';

  @override
  String get sensorPickLabel => 'Foto auswählen';

  @override
  String get sensorPhotoFailed =>
      'Wähle ein Foto mit einem Packungscode oder gib die Seriennummer ein.';

  @override
  String get sensorKnown => 'Früher verbunden';

  @override
  String get sensorLocalPair => 'Mit diesem Smartphone gekoppelt';

  @override
  String get sensorLocalConnection => 'Mit diesem Gerät verbunden';

  @override
  String get sensorUnavailableNow => 'Derzeit nicht verfügbar';

  @override
  String get sensorUnknownSerial => 'Seriennummer nicht verfügbar';

  @override
  String get sensorMatchOptions =>
      'Gib die vollständige Seriennummer ein oder verwende ein Foto des Etiketts.';

  @override
  String get sensorShowSerial => 'Seriennummer anzeigen';

  @override
  String get sensorHideSerial => 'Seriennummer ausblenden';

  @override
  String get experimentsTitle => 'Experimente';

  @override
  String get experimentsGuided => 'Geführte Experimente';

  @override
  String get experimentsPreferenceHint =>
      'Vergleiche Mahlzeiten oder geh nach dem Mittagessen spazieren. Starte unter „Trends“.';

  @override
  String get experimentsDisableHint =>
      'Wenn du diese Option ausschaltest, pausiert die Anleitung und Erinnerungen entfallen. Deine Einträge bleiben erhalten.';

  @override
  String get experimentsPreferenceError =>
      'Die Auswahl konnte nicht gespeichert werden. Versuche es erneut.';

  @override
  String get appTitle => 'OpenGlucose';

  @override
  String get settings => 'Einstellungen';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get save => 'Speichern';

  @override
  String get saveSettings => 'Einstellungen speichern';

  @override
  String get close => 'Schließen';

  @override
  String get back => 'Zurück';

  @override
  String get done => 'Fertig';

  @override
  String get continueLabel => 'Weiter';

  @override
  String get skip => 'Überspringen';

  @override
  String get connect => 'Verbinden';

  @override
  String get disconnect => 'Verbindung trennen';

  @override
  String get disconnectSummary =>
      'Live-Werte stoppen und Bluetooth-Kopplung behalten.';

  @override
  String get disconnectSensorQuestion => 'Verbindung zum Sensor trennen?';

  @override
  String get disconnectSensorDescription =>
      'OpenGlucose empfängt keine Messwerte mehr und verbindet sich nicht automatisch neu. Die Bluetooth-Kopplung und gespeicherte Messwerte bleiben auf diesem Gerät erhalten.';

  @override
  String get sensorMoveGuide => 'Gerät wechseln';

  @override
  String get sensorMoveBusy => 'Sensor wird geprüft. Halte ihn in der Nähe.';

  @override
  String get moveSensorSummary =>
      'Entkopple den Sensor und trenne die Verbindung, um ihn auf einem anderen Gerät einzurichten.';

  @override
  String get moveDeviceUnsupported =>
      'OpenGlucose kann die Kopplung auf diesem Gerät nicht aufheben. Beim Trennen der Verbindung bleibt der Sensor gekoppelt.';

  @override
  String get sensorSessionChanged =>
      'Die Verbindung hat sich geändert. Prüfe den aktuellen Sensor und versuche es erneut.';

  @override
  String get moveHistoryLocal =>
      'Gespeicherte Messwerte bleiben auf diesem Gerät. Das neue Gerät synchronisiert die Messwerte, die noch auf dem Sensor gespeichert sind.';

  @override
  String get removeAllSensorPairings => 'Alle Kopplungen aufheben';

  @override
  String get unpairAppleCleanup =>
      'Falls der Sensor in den Bluetooth-Einstellungen dieses Geräts noch als gekoppelt erscheint, wähle „Dieses Gerät ignorieren“.';

  @override
  String get unpairAppleDescription =>
      'Der Sensor hebt nur die Kopplung mit diesem Gerät auf und trennt die Verbindung. Die Sensorsitzung läuft weiter. Halte den Sensor in der Nähe. Versuche es bei einem Fehler nicht erneut.';

  @override
  String get unpairAccepted => 'Verbindung zum Sensor getrennt';

  @override
  String get unpairCleanupLater => 'Später';

  @override
  String get moveDestination =>
      'Öffne OpenGlucose auf dem neuen Gerät und wähle „Meinen Sensor suchen“.';

  @override
  String get moveMatchSensor =>
      'Vergleiche den Sensor mit dem Etikett auf der Verpackung und wähle „Verbinden“.';

  @override
  String get tryAgain => 'Erneut versuchen';

  @override
  String get scanAgain => 'Erneut suchen';

  @override
  String get findMySensor => 'Meinen Sensor suchen';

  @override
  String get scanning => 'Suche läuft…';

  @override
  String get signalWeak => 'Schwaches Bluetooth-Signal';

  @override
  String get signalFair => 'Mäßiges Bluetooth-Signal';

  @override
  String get signalGood => 'Gutes Bluetooth-Signal';

  @override
  String get signalStrong => 'Starkes Bluetooth-Signal';

  @override
  String get signalUnknown => 'Bluetooth-Signal nicht verfügbar';

  @override
  String get scanReadyHint =>
      'Halte den Sensor in der Nähe und schalte Bluetooth ein.';

  @override
  String get scanMatchHint =>
      'Vergleiche die letzten vier Zeichen mit dem Etikett auf dem Sensor oder der Verpackung.';

  @override
  String get scanOtherDevices => 'Weitere Geräte';

  @override
  String get nearbySensors => 'Sensoren in der Nähe';

  @override
  String sensorsFound(int count) {
    return '$count gefunden';
  }

  @override
  String get noSensorsFound =>
      'Noch keine Sensoren gefunden. Geh näher an deinen Sensor und versuche es erneut.';

  @override
  String get exploreSampleData => 'Beispieldaten ansehen';

  @override
  String get sampleDataNotSensor => 'Beispieldaten – keine Sensordaten';

  @override
  String get sensor => 'Sensor';

  @override
  String get sensors => 'Sensoren';

  @override
  String get currentSensor => 'Aktueller Sensor';

  @override
  String get connectSensor => 'Sensor verbinden';

  @override
  String get sensorCompatibility => 'Sensorkompatibilität';

  @override
  String get sensorRevisionUnsupported =>
      'OpenGlucose konnte diese Sensorversion nicht prüfen. Prüfe vor dem erneuten Verbinden die Sensorkompatibilität.';

  @override
  String get sensorGuideSearch => 'Marke oder Modell suchen';

  @override
  String get sensorGuideEmpty =>
      'Kein Treffer. Versuche es mit dem Markennamen auf der Verpackung.';

  @override
  String get sensorGuideLive => 'Messwerte und Verlauf';

  @override
  String get sensorGuideLiveDetails =>
      'Du kannst jeweils einen Sensor verbinden. Frühere Sitzungen bleiben im Sensorarchiv.';

  @override
  String get sensorGuideCheck => 'Nur Bluetooth-Prüfung';

  @override
  String get sensorGuideCheckDetails =>
      'Mit deiner Zustimmung prüft die App die Bluetooth-Dienste und trennt die Verbindung. Es werden keine Glukosewerte oder Verlaufsdaten abgerufen.';

  @override
  String get sensorGuideDiscovery => 'Nur Erkennung';

  @override
  String get sensorGuideDiscoveryDetails =>
      'Der Scan kann auf die Sensorfamilie hinweisen. Die App kann weder die Generation bestimmen noch eine Verbindung herstellen oder Glukosewerte lesen.';

  @override
  String get sensorGuidePlatforms => 'Geräteanforderungen';

  @override
  String get sensorGuideRequirements =>
      'Android ab 8, iOS oder iPadOS ab 14 oder ein Mac mit Apple-Chip. Wir empfehlen macOS 13 oder neuer. Die Kompatibilität mit macOS 11 und 12 ist ungeprüft.';

  @override
  String get sensorGuideVariants =>
      'Die Unterstützung hängt von Modell, Region und Firmware ab. Ein Treffer beim Scan bestätigt die Kompatibilität nicht.';

  @override
  String get sensorGuideSample =>
      'Diese Demo nutzt Beispieldaten und kann keine Verbindung zu einem echten Sensor herstellen.';

  @override
  String get sensorArchive => 'Sensorarchiv';

  @override
  String get glucoseAndDisplay => 'Glukose & Anzeige';

  @override
  String get appleHealth => 'Apple Health';

  @override
  String get privacyAndData => 'Datenschutz & Daten';

  @override
  String get privacyPolicy => 'Datenschutzerklärung';

  @override
  String get contactSupport => 'Support kontaktieren';

  @override
  String get supportPrivacyHint =>
      'Melde Probleme auf GitHub. Beiträge sind öffentlich. Lass Gesundheitsdaten und Gerätedetails weg.';

  @override
  String get aboutOpenGlucose => 'Über OpenGlucose';

  @override
  String get advanced => 'Erweitert';

  @override
  String get language => 'Sprache';

  @override
  String get appLanguage => 'App-Sprache';

  @override
  String get languageSystem => 'Gerätesprache verwenden';

  @override
  String get languageSystemDescription =>
      'Verwendet die erste unterstützte Sprache deines Geräts. Die Standardsprache ist Englisch.';

  @override
  String get languageSpanish => 'Spanisch';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageFrench => 'Französisch';

  @override
  String get languageEnglish => 'Englisch';

  @override
  String get languageSimplifiedChinese => 'Chinesisch (vereinfacht)';

  @override
  String get languageSimplifiedChineseNative => '简体中文';

  @override
  String languageCurrent(String language) {
    return 'Aktuell: $language';
  }

  @override
  String get languageChangeDescription =>
      'Wähle die Sprache für OpenGlucose. Deine Sensordaten bleiben unverändert.';

  @override
  String get sensorStatusSubtitle => 'Status, Laufzeit, Kennung und Verbindung';

  @override
  String get noSensorActive => 'Kein Sensor aktiv';

  @override
  String get sensorArchiveSubtitle => 'Frühere Sensorsitzungen und Exporte';

  @override
  String get displaySubtitle => 'Einheiten, Referenzbereich und Diagrammstil';

  @override
  String get appleHealthSubtitle =>
      'Schlaf, Ernährung, Training und Glukoseexport';

  @override
  String get privacySubtitle => 'Lokale Speicherung und Aufbewahrungsdauer';

  @override
  String get aboutSubtitle => 'Version, Zweck und Open-Source-Projekt';

  @override
  String get advancedSubtitle => 'Diagnose und Entwicklertools';

  @override
  String get history => 'Verlauf';

  @override
  String get noPostWarmupHistory =>
      'Noch keine Messwerte nach der Aufwärmphase.';

  @override
  String get syncingSensorHistory => 'Sensorverlauf wird synchronisiert…';

  @override
  String get patterns => 'Muster';

  @override
  String get weeklyRecap => 'Wochenrückblick';

  @override
  String get viewWeeklyRecap => 'Wochenrückblick ansehen';

  @override
  String latestReadingAt(String time) {
    return 'Letzter Messwert um $time';
  }

  @override
  String get connectionDiagnostics => 'Verbindungsdiagnose';

  @override
  String get diagnosticScan => 'Sensorsuche';

  @override
  String get diagnosticConnect => 'Bluetooth-Verbindung';

  @override
  String get diagnosticPair => 'Kopplung';

  @override
  String get diagnosticServices => 'Prüfung der Bluetooth-Dienste';

  @override
  String get diagnosticUpdates => 'Einrichtung der Live-Daten';

  @override
  String get diagnosticVerify => 'Sensorerkennung';

  @override
  String get diagnosticSetup => 'Sensoreinrichtung';

  @override
  String get diagnosticHistory => 'Verlaufssynchronisierung';

  @override
  String get diagnosticPairIncomplete => 'Kopplung unvollständig';

  @override
  String get diagnosticTimeout => 'Zeitüberschreitung';

  @override
  String get diagnosticInUse => 'Sensor eventuell in Gebrauch';

  @override
  String get diagnosticIncomplete => 'Schritt nicht abgeschlossen';

  @override
  String get diagnosticWorking => 'Läuft';

  @override
  String get diagnosticAllow =>
      'Erlaube OpenGlucose in den Systemeinstellungen den Bluetooth-Zugriff. Prüfe unter Android auch die Berechtigungen für Geräte in der Nähe oder den Standort.';

  @override
  String get diagnosticEnable =>
      'Prüfe in den Systemeinstellungen, ob Bluetooth aktiviert ist. Bleibe in der Nähe des Sensors und versuche es erneut.';

  @override
  String get diagnosticPairHelp =>
      'Bleibe in der Nähe des Sensors. Prüfe, ob ein anderes Gerät verbunden ist. Bestätige nur Kopplungsanfragen für deinen eigenen Sensor.';

  @override
  String get diagnosticWait =>
      'Lass OpenGlucose geöffnet und bleibe in der Nähe des Sensors, bis dieser Schritt abgeschlossen ist.';

  @override
  String get diagnosticRetry =>
      'Verringere den Abstand zum Sensor und prüfe, ob ein anderes Gerät verbunden ist. Kopiere die Zusammenfassung für den Support, falls das Problem bestehen bleibt. Setze einen aktiven Sensor nicht zurück.';

  @override
  String get diagnosticPreview => 'Zusammenfassung für den Support';

  @override
  String get diagnosticPrivacy =>
      'Nur der Text darüber wird kopiert. Er enthält weder Messwerte noch Geräte-IDs. Nichts wird automatisch gesendet.';

  @override
  String get diagnosticCopy => 'Zusammenfassung kopieren';

  @override
  String get diagnosticCopied => 'Zusammenfassung kopiert';

  @override
  String get diagnosticCopyFailed =>
      'Kopieren fehlgeschlagen. Prüfe den Zugriff auf die Zwischenablage und versuche es erneut.';

  @override
  String get supportCodeCopied => 'Supportcode kopiert';

  @override
  String get copySupportCode => 'Supportcode kopieren';

  @override
  String get chooseAnotherSensor => 'Anderen Sensor auswählen';

  @override
  String get reviewMove => 'Entkopplung prüfen';

  @override
  String get moveNeedsSupport => 'Hilfe beim Entkoppeln nötig';

  @override
  String get moveSensorToAnotherPhone => 'Sensor entkoppeln';

  @override
  String get sensorDetails => 'Sensordetails';

  @override
  String get sensorAmbiguous =>
      'Dieser Sensor ist nicht eindeutig erkennbar. Entferne dich von anderen Sensoren und suche erneut.';

  @override
  String get sensorScanExpired => 'Die Ergebnisse sind veraltet. Suche erneut.';

  @override
  String get serial => 'Seriennummer';

  @override
  String get model => 'Modell';

  @override
  String get firmware => 'Firmware';

  @override
  String get sensorSoftware => 'Software';

  @override
  String get sensorHardware => 'Hardware';

  @override
  String get sensorRegion => 'Sensorregion';

  @override
  String get sensorStart => 'Sensorstart';

  @override
  String readingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Messwerte',
      one: 'Messwert',
    );
    return '$count $_temp0';
  }

  @override
  String get showGlucoseInLiveNotification =>
      'Glukose in Live-Mitteilung anzeigen';

  @override
  String get showGlucoseInLiveNotificationDescription =>
      'Zeigt Glukosewerte, Trends und Aktualisierungszeiten in der Live-Benachrichtigung unter Android oder in der Live-Aktivität unter iOS an. Wer deinen Sperrbildschirm sehen kann, kann auch diese Gesundheitsdaten sehen.';

  @override
  String get showSampleDashboard => 'Beispielübersicht öffnen';

  @override
  String get sampleDashboard => 'Beispielübersicht';

  @override
  String get openSampleWeeklyRecap => 'Beispiel für den Wochenrückblick öffnen';

  @override
  String get welcomeTitle => 'Willkommen bei OpenGlucose';

  @override
  String get welcomeBody =>
      'Mit dieser Open-Source-App kannst du deine Glukosewerte lokal verfolgen. Sie ist für Wohlbefinden, Sport und Selbstversuche gedacht und kein Medizinprodukt.';

  @override
  String get storedLocallyTitle => 'Standardmäßig lokal gespeichert';

  @override
  String get storedLocallyBody =>
      'Dein Verlauf wird auf diesem Gerät gespeichert. Du entscheidest, ob du Daten exportierst oder Integrationen und KI-Funktionen aktivierst.';

  @override
  String get openSourceTitle => 'Quelloffen & anpassbar';

  @override
  String get openSourceBody =>
      'Unter der MIT-Lizenz. Sieh dir den Code an, erweitere ihn und passe ihn an deine Bedürfnisse an.';

  @override
  String get wellnessDisclaimer =>
      'OpenGlucose dient nur dem Wohlbefinden. Prüfe Werte in der Hersteller-App und hol vor medizinischen Entscheidungen ärztlichen Rat ein. Nutze die App nie für Dosierungen, Behandlungen oder Notfälle.';

  @override
  String get howItWorksTitle => 'So funktioniert’s';

  @override
  String get howItWorksBody =>
      'Verbinde einen unterstützten Sensor über Bluetooth. OpenGlucose zeigt jeden Messwert an, sobald er eintrifft.';

  @override
  String get applySensorTitle => 'Sensor anbringen';

  @override
  String get applySensorBody =>
      'Befolge die mitgelieferte Anleitung für deinen Sensor.';

  @override
  String get warmupTitle => 'Aufwärmphase des Sensors';

  @override
  String get warmupBody =>
      'Einige Sensoren brauchen vor der ersten Messung eine Aufwärmphase.';

  @override
  String get readingEveryMinuteTitle => 'Live-Messwerte';

  @override
  String get readingEveryMinuteBody =>
      'Dein Sensor bestimmt, wie oft Messwerte eintreffen.';

  @override
  String get targetRangeTitle => 'Referenzbereich festlegen';

  @override
  String get targetRangeBody =>
      'Das Diagramm und die Trends verwenden diesen Bereich. Du kannst ihn jederzeit in den Einstellungen ändern.';

  @override
  String get targetRangeHint =>
      'Der Standardbereich für die Anzeige ist 70–120 mg/dL (3,9–6,7 mmol/L).';

  @override
  String get readyTitle => 'Alles bereit';

  @override
  String get readyBody =>
      'Halte deinen Sensor in der Nähe. Wähle in den Bluetooth-Ergebnissen neben einem unterstützten Sensor „Verbinden“.';

  @override
  String get turnOnBluetoothTitle => 'Bluetooth einschalten';

  @override
  String get turnOnBluetoothBody =>
      'Halte dein Smartphone beim Koppeln nahe an den Sensor.';

  @override
  String get watchItComeAliveTitle => 'Messwerte live verfolgen';

  @override
  String get watchItComeAliveBody =>
      'Das Diagramm wird mit jedem neuen Messwert aktualisiert.';

  @override
  String get connectMySensor => 'Meinen Sensor verbinden';

  @override
  String get lifeRemainingUnavailable => 'Restlaufzeit nicht verfügbar';

  @override
  String get sensorExpired => 'Sensor abgelaufen';

  @override
  String hoursLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Stunden',
      one: 'Stunde',
    );
    return 'Noch $count $_temp0';
  }

  @override
  String daysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tage',
      one: 'Tag',
    );
    return 'Noch $count $_temp0';
  }

  @override
  String get minutesShort => 'Min.';

  @override
  String get waitingForFirstReading => 'Warten auf den ersten Messwert';

  @override
  String get warmingUp => 'Aufwärmphase läuft';

  @override
  String get warmupComplete => 'Aufwärmphase abgeschlossen';

  @override
  String get warmup => 'Aufwärmphase';

  @override
  String get waiting => 'Warten';

  @override
  String get notSyncedYet => 'Noch nicht synchronisiert';

  @override
  String get syncedJustNow => 'Gerade synchronisiert';

  @override
  String syncedMinutesAgo(int count) {
    return 'Vor $count Min. synchronisiert';
  }

  @override
  String syncedHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Stunden',
      one: 'Stunde',
    );
    return 'Vor $count $_temp0 synchronisiert';
  }

  @override
  String syncedDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tagen',
      one: 'Tag',
    );
    return 'Vor $count $_temp0 synchronisiert';
  }

  @override
  String get stageError => 'Fehler';

  @override
  String get stageDisconnected => 'Getrennt';

  @override
  String get stageReconnecting => 'Erneuter Verbindungsaufbau';

  @override
  String get stageSettingUp => 'Einrichtung läuft';

  @override
  String get stageConnected => 'Verbunden';

  @override
  String get stageConnecting => 'Verbindungsaufbau';

  @override
  String get stageLive => 'Live';

  @override
  String get attentionNeeded => 'Aktion erforderlich';

  @override
  String updatedAt(String time) {
    return 'Aktualisiert um $time';
  }

  @override
  String get openAppToViewGlucose =>
      'Öffne die App, um deine Glukosewerte zu sehen';

  @override
  String get sensorFirstDayHint => 'Erster Tag · Werte können schwanken';

  @override
  String get sensorWarmingUp => 'Sensor in der Aufwärmphase';

  @override
  String get waitingForSensor => 'Warten auf Sensor';

  @override
  String get waitingForGlucoseUpdate => 'Warten auf neuen Glukosewert';

  @override
  String get unverifiedSensorReading =>
      'Letzter Messwert nicht bestätigt. Neuer Versuch läuft automatisch.';

  @override
  String get sensorReportedFault => 'Sensor meldet einen Fehler';

  @override
  String get stale => 'Veraltet';

  @override
  String get glucoseUnavailable => 'Glukosewert nicht verfügbar';

  @override
  String get warmupWaitingUnit => 'Warten auf den ersten Messwert';

  @override
  String get scanFailed =>
      'Die Sensorsuche konnte nicht abgeschlossen werden. Prüfe Bluetooth und versuche es erneut.';

  @override
  String get sensorConnectionFailed =>
      'Verbindung zum Sensor fehlgeschlagen. Prüfe Bluetooth, halte das Smartphone nah an den Sensor und versuche es erneut.';

  @override
  String get sensorRefreshFailed =>
      'Sensordaten konnten nicht aktualisiert werden. Halte das Smartphone nah an den Sensor und versuche es erneut.';

  @override
  String get sensorSyncFailed =>
      'Sensordaten konnten nicht synchronisiert werden. Halte das Smartphone nah an den Sensor und versuche es erneut.';

  @override
  String get sensorHistoryRefreshFailed =>
      'Sensorverlauf konnte nicht aktualisiert werden. Halte das Smartphone nah an den Sensor und versuche es erneut.';

  @override
  String get sensorDetailsFailed =>
      'Sensordetails konnten nicht geladen werden. Versuche es erneut.';

  @override
  String get sensorMoveCheckFailed =>
      'Die App konnte nicht prüfen, ob sich der Sensor entkoppeln lässt. Prüfe die Bluetooth-Einstellungen, bevor du es erneut versuchst.';

  @override
  String get sensorMoveStopped =>
      'Entkopplung gestoppt. Versuche es nicht erneut. Prüfe den Sensorstatus in den Einstellungen.';

  @override
  String get sessionCleanupFailed =>
      'Die Verbindung zum Sensor wurde getrennt. Die App konnte die lokale Bereinigung nicht abschließen. Prüfe die Einstellungen, bevor du es erneut versuchst.';

  @override
  String get localHistoryFailed =>
      'Der lokale Sensorverlauf konnte nicht aktualisiert werden. Versuche es erneut.';

  @override
  String get clearSelectionFailed =>
      'Der ausgewählte Sensor konnte nicht sicher entfernt werden. Versuche es erneut.';

  @override
  String get clearSensorMoveFailed =>
      'Der Entkopplungsstatus konnte nicht gelöscht werden. Prüfe die Einstellungen, bevor du fortfährst.';

  @override
  String get lockPrivacyFailed =>
      'Die Datenschutzeinstellungen für den Sperrbildschirm konnten nicht aktualisiert werden. Vertrauliche Werte bleiben verborgen.';

  @override
  String get lockDisplayFailed =>
      'Die Anzeige auf dem Sperrbildschirm konnte nicht aktualisiert werden. Vertrauliche Werte bleiben verborgen.';

  @override
  String get saveSelectionFailed =>
      'Der Sensor konnte nicht auf diesem Smartphone gespeichert werden. Lass die App geöffnet und versuche es erneut.';

  @override
  String get saveSensorHistoryFailed =>
      'Die neuesten Sensordaten konnten nicht auf diesem Smartphone gespeichert werden. Die App versucht es erneut.';

  @override
  String get clearLockStateFailed =>
      'Der private Status des Sperrbildschirms konnte nicht gelöscht werden. Versuche es in den Einstellungen erneut.';

  @override
  String get appActionFailed =>
      'Die App konnte diese Aktion nicht abschließen. Versuche es erneut.';

  @override
  String get moveAndroidOnly =>
      'OpenGlucose kann auf diesem Gerät keine Sensoren entkoppeln.';

  @override
  String get moveConnectFirst =>
      'Verbinde dich mit dem Sensor, bevor du ihn entkoppelst.';

  @override
  String get moveUnauthenticated =>
      'Die Verbindung zum Sensor ist nicht authentifiziert.';

  @override
  String get moveNoLocalBond =>
      'Der Sensor ist nicht mit diesem Gerät gekoppelt.';

  @override
  String get moveBondUnconfirmed =>
      'Android konnte die Kopplung mit dem Sensor nicht bestätigen.';

  @override
  String get moveUnsupported =>
      'OpenGlucose kann diesen Sensor nicht entkoppeln.';

  @override
  String get moveCodeRequired =>
      'Dieser Sensor benötigt einen Autorisierungscode, den die App nicht hat.';

  @override
  String get moveFeatureChanged =>
      'Die Optionen zum Entkoppeln haben sich geändert. Öffne die Einstellungen erneut und prüfe die Optionen.';

  @override
  String get moveSaveFailed =>
      'Die App konnte den Entkopplungsstatus nicht speichern. Versuche es nicht erneut.';

  @override
  String get moveRejected =>
      'Der Sensor hat die Anfrage zum Entkoppeln abgelehnt.';

  @override
  String get moveDisconnectUnconfirmed =>
      'Der Sensor hat die Anfrage angenommen, aber die Trennung wurde nicht bestätigt. Versuche es nicht erneut.';

  @override
  String get moveOldBondRemains =>
      'Der Sensor hat die Anfrage angenommen, aber die alte Kopplung besteht in Android noch. Entferne den Sensor in den Bluetooth-Einstellungen von Android. Versuche es nicht erneut.';

  @override
  String get interruptedMoveUnknown =>
      'Die Antwort des Sensors ist unbekannt. Stelle die Verbindung nicht erneut her, entferne die Kopplung nicht und trenne die Verbindung nicht. Versuche es nicht erneut. Wende dich an den Support.';

  @override
  String get interruptedMoveAccepted =>
      'Der Sensor hat die Anfrage zum Entkoppeln angenommen. Versuche es nicht erneut. Prüfe die Bluetooth-Einstellungen und schließe die Entkopplung in OpenGlucose ab.';

  @override
  String get interruptedMoveReview =>
      'Prüfe den Kopplungsstatus in den Bluetooth-Einstellungen. Versuche es nicht erneut.';

  @override
  String timeframeMinutesShort(int minutes) {
    return '$minutes Min.';
  }

  @override
  String get bluetoothPermissionRequired =>
      'OpenGlucose braucht Zugriff auf Bluetooth. Erlaube in den Einstellungen deines Smartphones den Zugriff auf Bluetooth und alle von der App angeforderten Zugriffe auf Geräte in der Nähe. Auf manchen Smartphones musst du für die Suche auch den Standortzugriff erlauben und die Ortungsdienste einschalten. Versuche es dann erneut.';

  @override
  String get bluetoothOff =>
      'Bluetooth ist ausgeschaltet. Schalte Bluetooth in den Schnelleinstellungen oder den Einstellungen deines Smartphones ein und starte die Suche erneut.';

  @override
  String get bluetoothUnavailable =>
      'Bluetooth ist auf diesem Smartphone derzeit nicht verfügbar. Starte Bluetooth oder das Smartphone neu und versuche es erneut.';

  @override
  String get pairingRejected =>
      'Dein Smartphone hat die Kopplung nicht abgeschlossen. Halte es nahe an den Sensor und bestätige die Kopplungsanfrage. Falls der Sensor bereits mit einem anderen Smartphone gekoppelt oder verbunden ist, trenne diese Verbindung und versuche es erneut. Setze einen aktiven Sensor niemals zurück.';

  @override
  String get pairingTimedOut =>
      'Zeitüberschreitung beim Koppeln. Halte dein Smartphone nahe an den Sensor und bestätige die Kopplungsanfrage des Systems. Falls ein anderes Smartphone diesen Sensor verwendet, trenne diese Verbindung und versuche es erneut.';

  @override
  String get sensorPossiblyInUse =>
      'Der Sensor war während der Einrichtung nicht mehr erreichbar. Er ist möglicherweise außer Reichweite oder bereits mit einem anderen Smartphone gekoppelt oder verbunden. Halte ihn in der Nähe und trenne gegebenenfalls die andere Verbindung, bevor du es erneut versuchst. Setze einen aktiven Sensor niemals zurück.';

  @override
  String get sensorDisconnected =>
      'Die Verbindung zum Sensor wurde getrennt. Bringe dieses Gerät in Bluetooth-Reichweite.';

  @override
  String get bluetoothSetupTimedOut =>
      'Zeitüberschreitung bei der Bluetooth-Einrichtung. Bringe dieses Gerät in Bluetooth-Reichweite.';

  @override
  String get bluetoothSetupFailed =>
      'Die Bluetooth-Einrichtung konnte nicht abgeschlossen werden. Starte Bluetooth neu und versuche es erneut.';

  @override
  String get appPurpose =>
      'OpenGlucose dient dem Wohlbefinden und der Orientierung. Die App ist kein Medizinprodukt. Verwende sie nicht für Diagnosen, zur Dosierung von Medikamenten oder Insulin, für Behandlungsentscheidungen oder zur Überwachung in Notfällen.';

  @override
  String get unit => 'Einheit';

  @override
  String get chartStyle => 'Diagrammstil';

  @override
  String get chartLineHint =>
      'Linien verbinden die Messwerte unter „Jetzt“ und im Archiv sowie die Medianwerte unter „Trends“.';

  @override
  String get chartDotsHint =>
      'Punkte zeigen die Messwerte unter „Jetzt“ und im Archiv sowie die Medianwerte unter „Trends“. Wähle für mehr Details einen kürzeren Zeitraum.';

  @override
  String get chartCandlesHint =>
      'Unter „Jetzt“ und im Archiv zeigen hohle Kerzen einen Anstieg und gefüllte Kerzen einen Abfall. Die Dochte zeigen den Tiefst- und Höchstwert. Unter „Trends“ siehst du Medianwerte und Streuung.';

  @override
  String get targetLow => 'Untere Grenze (mg/dL)';

  @override
  String get targetHigh => 'Obere Grenze (mg/dL)';

  @override
  String get targetRangeInvalid =>
      'Gib zwei positive Grenzwerte ein. Die obere Grenze muss höher sein als die untere.';

  @override
  String get line => 'Linie';

  @override
  String get dots => 'Punkte';

  @override
  String get candles => 'Kerzen';

  @override
  String get preferencesSection => 'Darstellung';

  @override
  String get dataAndIntegrationsSection => 'Daten & Integrationen';

  @override
  String get appSection => 'App';

  @override
  String archivedSensorsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'frühere Sensoren',
      one: 'früherer Sensor',
    );
    return '$count $_temp0';
  }

  @override
  String get aiAndModels => 'KI & Modelle';

  @override
  String get noActiveSensor => 'Kein aktiver Sensor';

  @override
  String get previousDataStaysOnThisPhone =>
      'Deine bisherigen Daten bleiben auf diesem Smartphone.';

  @override
  String get inactiveSensorExpired =>
      'Dein letzter Sensor ist abgelaufen. Deine bisherigen Messwerte bleiben erhalten. Verbinde einen neuen Sensor, um wieder Live-Werte zu sehen.';

  @override
  String get inactiveSensorReplaced =>
      'Dein vorheriger Sensor wurde ersetzt. Seine Messwerte bleiben erhalten. Verbinde deinen neuen Sensor, um wieder Live-Werte zu sehen.';

  @override
  String get inactiveSensorDisconnected =>
      'Kein Sensor aktiv. Deine bisherigen Messwerte bleiben erhalten. Verbinde einen Sensor, um wieder Live-Werte zu sehen.';

  @override
  String get inactiveSensorWelcome =>
      'Deine Glukosewerte im Blick. Verbinde deinen Sensor, um Live-Messwerte und Trends zu sehen.';

  @override
  String get bluetoothOffTitle => 'Bluetooth ist ausgeschaltet';

  @override
  String get bluetoothPermissionTitle => 'Bluetooth-Zugriff erforderlich';

  @override
  String get bluetoothUnavailableTitle => 'Bluetooth ist nicht verfügbar';

  @override
  String get scanSensorsFailedTitle => 'Sensorsuche fehlgeschlagen';

  @override
  String get scanSensorHelp =>
      'Prüfe Bluetooth, halte den Sensor in der Nähe und versuche es erneut.';

  @override
  String get scanSensorHelpShort =>
      'Prüfe Bluetooth und starte die Suche erneut.';

  @override
  String get yourGlucoseHistory => 'Dein Glukoseverlauf';

  @override
  String get firstReading => 'Erster Messwert';

  @override
  String get latestReading => 'Letzter Messwert';

  @override
  String get storedSessions => 'Gespeicherte Sitzungen';

  @override
  String get historySessionSeparation =>
      'Jeder Sensor hat im Sensorarchiv ein eigenes Diagramm. So verbindet keine Linie die Werte verschiedener Sitzungen.';

  @override
  String get demoDataWarning => 'DEMODATEN – KEINE ECHTEN GLUKOSEWERTE';

  @override
  String lastAt(String time) {
    return 'zuletzt $time';
  }

  @override
  String get failedToStart =>
      'OpenGlucose konnte nicht gestartet werden. Versuche es erneut.';

  @override
  String get sensorHistoryRecovery =>
      'OpenGlucose wurde zum Schutz deines gespeicherten Sensorverlaufs angehalten. Lass die App installiert und lösche keine App-Daten. Versuche es erneut. Falls diese Meldung wieder erscheint, wende dich an den Support, ohne deine Messwerte weiterzugeben.';

  @override
  String counter(int count) {
    return 'Zähler $count';
  }

  @override
  String get demoTransport => 'Demo-Übertragung';

  @override
  String get reviewInterruptedSensorMove => 'Entkopplung abschließen';

  @override
  String get interruptedSensorMoveReview =>
      'Warte in den Bluetooth-Einstellungen, bis die Verbindung zum Sensor getrennt ist. Falls er noch gekoppelt ist, entferne die Kopplung dort. Fahre erst fort, wenn er nicht mehr gekoppelt ist. OpenGlucose entfernt dann die Warnung, ohne den Sensor zu kontaktieren.';

  @override
  String get interruptedSelectedSensorMoveReview =>
      'Warte in den Bluetooth-Einstellungen, bis die Verbindung zum Sensor getrennt ist. Falls er noch gekoppelt ist, entferne die Kopplung dort. Fahre erst fort, wenn er nicht mehr gekoppelt ist. OpenGlucose archiviert dann diese Sitzung und entfernt die Warnung, ohne den Sensor zu kontaktieren.';

  @override
  String get checkedBluetooth => 'Ich habe Bluetooth geprüft';

  @override
  String get interruptedSensorMoveCouldNotClear =>
      'Die Entkopplung konnte in OpenGlucose nicht abgeschlossen werden.';

  @override
  String get sensorNoLongerActive => 'Dieser Sensor ist nicht mehr aktiv';

  @override
  String get inactiveSensorSettingsDescription =>
      'Kehre zu den Einstellungen zurück, um das Sensorarchiv anzusehen oder einen anderen Sensor zu verbinden.';

  @override
  String get backToSettings => 'Zurück zu den Einstellungen';

  @override
  String get sensorArchiveEmpty =>
      'Frühere Sensoren erscheinen hier, sobald sie abgelaufen sind oder ersetzt wurden.';

  @override
  String get previousSensor => 'Vorheriger Sensor';

  @override
  String archiveSessionSummary(String reason, String readings, String date) {
    return '$reason · $readings$date';
  }

  @override
  String archiveHistoryOnly(String reason) {
    return '$reason · nur Verlauf, nicht verbunden';
  }

  @override
  String get readings => 'Messwerte';

  @override
  String get started => 'Beginn';

  @override
  String get ended => 'Ende';

  @override
  String get recapThisSensor => 'Rückblick für diesen Sensor';

  @override
  String get exportData => 'Daten exportieren';

  @override
  String get exportRawReadings => 'Rohwerte exportieren';

  @override
  String get exportCurrentSensorData => 'Messwerte des aktuellen Sensors';

  @override
  String get currentSensorExportPreview =>
      'Originalwerte ohne Anzeigeanpassungen oder Glättung.';

  @override
  String get exportArchivedSensorData => 'Archivierte Messwerte';

  @override
  String storedGlucoseReadings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Glukosewerte',
      one: 'Glukosewert',
    );
    return '$count $_temp0';
  }

  @override
  String hiddenWarmupDisclosure(int count) {
    return '$count aus der Aufwärmphase';
  }

  @override
  String get dateRangeUnavailable => 'Zeitraum nicht verfügbar';

  @override
  String get includedInFile => 'Dateidetails';

  @override
  String get exportIncludesGlucose => '• Glukosewerte in mg/dL und mmol/L';

  @override
  String get exportIncludesTiming =>
      '• Messzeitpunkte, Quelle und Sensorminute';

  @override
  String get exportIncludesQuality =>
      '• Rohdaten zur Qualität und Kennzeichnung vorläufiger Werte';

  @override
  String get exportIncludesArchive => '• Archivierungsgrund und Sitzungszeiten';

  @override
  String get exportIncludesSession =>
      '• Sitzungsbeginn und Zeitpunkt der letzten Messung';

  @override
  String get exportIncludeActivities => 'Aktivitäten in CSV aufnehmen';

  @override
  String get reviewRecentRises => 'Letzte Anstiege ansehen';

  @override
  String get exportPersonalActivities =>
      'Aktivitäten aus Apple Health und dem Tagebuch in meine CSV aufnehmen';

  @override
  String get exportPersonalCsvDetails =>
      'Nur Zeiten, Arten und Nährwerte. Wähle in „Dateien“ für eine lokale Kopie „Auf meinem iPhone“ oder „Auf meinem iPad“.';

  @override
  String get exportSaveCsvToFiles => 'CSV in „Dateien“ sichern';

  @override
  String get exportSavingCsv => 'CSV wird gesichert…';

  @override
  String get exportActivityDetails =>
      'Zeiten, Arten und Nährwerte aus Tagebuch und Gesundheits-Apps. Ohne Namen und Notiztexte.';

  @override
  String get exportActivitiesChanged =>
      'Die Aktivitäten haben sich geändert. Prüfe den Export erneut.';

  @override
  String get exportExcludesIdentity => 'Keine Sensor- oder Geräte-IDs';

  @override
  String shareFormat(String format) {
    return '$format teilen';
  }

  @override
  String get archivedSensorExportPreparing => 'Export wird vorbereitet…';

  @override
  String get archivedSensorExportSharing => 'Export wird geteilt…';

  @override
  String get archivedSensorExportFinishing => 'Export wird abgeschlossen…';

  @override
  String get sensorExportFailed => 'Export fehlgeschlagen.';

  @override
  String get archiveReasonExpired => 'Abgelaufen';

  @override
  String get archiveReasonReplaced => 'Ersetzt';

  @override
  String get archiveReasonDisconnected => 'Verbindung getrennt';

  @override
  String get storedInMacAppContainer =>
      'Im App-Container auf diesem Mac gespeichert';

  @override
  String get storedOnDevice => 'Auf diesem Gerät gespeichert';

  @override
  String get localDataMacDescription =>
      'Die App speichert Sensorkennung und Glukoseverlauf auf diesem Mac. Für diese Vorschau wurde der Ausschluss von Backups nicht geprüft. Prüfe die Backup-Einstellungen dieses Mac.';

  @override
  String get localDataDeviceDescription =>
      'Die App speichert Sensorkennung und Glukoseverlauf lokal und schließt diese Daten von Gerätebackups aus.';

  @override
  String get noOpenGlucoseCloud => 'Keine OpenGlucose-Cloud';

  @override
  String get noOpenGlucoseCloudDescription =>
      'Du bestimmst über Integrationen und Dateiexporte. Nur wenn du die Option für eine CSV-Datei auswählst, enthält sie Aktivitäten.';

  @override
  String appVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutAppDescription =>
      'Eine quelloffene Wellness-App, mit der du deine Glukosedaten lokal ansehen kannst. OpenGlucose ist kein Medizinprodukt und gibt keine Empfehlungen zu Diagnosen oder Behandlungen.';

  @override
  String get referenceRange => 'Referenzbereich';

  @override
  String get referenceLow => 'Untere Grenze';

  @override
  String get referenceHigh => 'Obere Grenze';

  @override
  String get referenceReset => 'Standard verwenden';

  @override
  String get displaySaveError =>
      'Die Anzeigeeinstellungen konnten nicht gespeichert werden. Versuche es erneut.';

  @override
  String get sampleDisplayNote =>
      'Änderungen an Einheiten, Bereich und Diagrammstil gelten nur für dieses Beispiel.';

  @override
  String get displaySettings => 'Anzeigeeinstellungen';

  @override
  String get targetLowMgdl => 'Untere Grenze (mg/dL)';

  @override
  String get targetHighMgdl => 'Obere Grenze (mg/dL)';

  @override
  String get reviewSelectedInterruptedMove => 'Entkopplung prüfen';

  @override
  String get removeAllSensorPhoneBonds =>
      'Alle Kopplungen des Sensors aufheben?';

  @override
  String get moveSensorToAnotherPhoneQuestion => 'Sensor entkoppeln?';

  @override
  String get removeAllSensorPhoneBondsDescription =>
      'Dieser Sensor kann nur alle Bluetooth-LE-Kopplungen auf einmal aufheben. Er entkoppelt sich von diesem und allen anderen gekoppelten Geräten und trennt dann die Verbindung. Die Sensorsitzung läuft weiter. Halte den Sensor in der Nähe. Versuche es bei einem Fehler nicht erneut.';

  @override
  String get moveSensorToAnotherPhoneDescription =>
      'Die Kopplung wird auf dem Sensor und diesem Android-Gerät aufgehoben und die Verbindung getrennt. Die Sensorsitzung läuft weiter. Halte den Sensor in der Nähe. Versuche es bei einem Fehler nicht erneut.';

  @override
  String get moveSensor => 'Sensor entkoppeln';

  @override
  String get sensorReadyToPairAnotherPhone =>
      'Bereit für die Kopplung mit dem neuen Gerät';

  @override
  String get sensorCannotMoveSafely =>
      'OpenGlucose kann diesen Sensor nicht sicher entkoppeln.';

  @override
  String get sensorTransferStopped =>
      'Entkopplung gestoppt. Versuche es nicht erneut.';

  @override
  String get developer => 'Entwicklung';

  @override
  String get mockScenario => 'Testszenario';

  @override
  String get simulatedSensorState => 'Simulierter Sensorstatus';

  @override
  String get engineeringControls => 'Technische Einstellungen';

  @override
  String get engineeringControlsDescription =>
      'Erweiterte Korrekturen zur Diagnose und Fehlerbehebung bei Sensordaten.';

  @override
  String get calibrationScale => 'Kalibrierfaktor';

  @override
  String get calibrationOffset => 'Kalibrierversatz';

  @override
  String get cropFirstSamples => 'Erste N Messwerte ausblenden';

  @override
  String get engineeringValuesInvalid =>
      'Gib gültige technische Korrekturwerte ein.';

  @override
  String get engineeringSettingsSaved =>
      'Technische Einstellungen gespeichert.';

  @override
  String get saveEngineeringSettings => 'Technische Einstellungen speichern';

  @override
  String get clearActiveSensorCache => 'Cache des aktiven Sensors leeren';

  @override
  String get clearActiveSensorCacheDescription =>
      'Leert nur den lokalen Cache des aktiven Sensors. Das Sensorarchiv bleibt erhalten. Verfügbare Messwerte können erneut vom Sensor geladen werden.';

  @override
  String get metadata => 'Metadaten';

  @override
  String get diagnostics => 'Diagnose';

  @override
  String get noDiagnosticsLoaded => 'Noch keine Diagnosedaten geladen.';

  @override
  String get calibrations => 'Kalibrierungen';

  @override
  String get noCalibrationEntries => 'Keine Kalibrierungseinträge geladen.';

  @override
  String get logs => 'Protokolle';

  @override
  String get noLogs => 'Noch keine Protokolle.';

  @override
  String get clearActiveSensorCacheQuestion =>
      'Cache des aktiven Sensors leeren?';

  @override
  String get clearActiveSensorCacheReview =>
      'Nur der lokal zwischengespeicherte Verlauf des aktiven Sensors wird gelöscht. Archivierte Sensoren bleiben erhalten. Verfügbare Messwerte können erneut geladen werden.';

  @override
  String get clearCache => 'Cache leeren';

  @override
  String get activeSensorCacheCleared => 'Cache des aktiven Sensors geleert.';

  @override
  String get noActiveSensorCacheCleared =>
      'Es wurde kein Cache eines aktiven Sensors geleert.';

  @override
  String timeframeHoursShort(int hours) {
    return '$hours h';
  }

  @override
  String timeframeDaysShort(int days) {
    return '$days T.';
  }

  @override
  String get timeframeAll => 'Alle';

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
      'Beobachtungen für Selbstversuche, keine medizinischen Kennzahlen.';

  @override
  String get timeInRange => 'Zeit im Bereich';

  @override
  String get trendsReadingsInRange => 'Messwerte im Bereich';

  @override
  String get belowAbove => 'Darunter / darüber';

  @override
  String get belowAboveRange => 'Unter / über dem Bereich';

  @override
  String get average => 'Durchschnitt';

  @override
  String get variabilityCv => 'Variabilität (CV)';

  @override
  String get estimatedGmi => 'Geschätzter GMI';

  @override
  String get spikes => 'Spitzen';

  @override
  String get unavailable => 'Nicht verfügbar';

  @override
  String timeInRangeExplanation(String low, String high) {
    return 'Anteil der Messwerte zwischen $low und $high.';
  }

  @override
  String get belowAboveExplanation =>
      'Wie oft Messwerte unter der unteren oder über der oberen Grenze lagen.';

  @override
  String get averageExplanation =>
      'Mittelwert aller Messwerte in diesem Zeitraum.';

  @override
  String variabilityExplanation(String standardDeviation) {
    return 'Streuung der Messwerte um den Durchschnitt (Standardabweichung $standardDeviation). Ein niedrigerer Wert weist auf einen gleichmäßigeren Verlauf hin.';
  }

  @override
  String get estimatedGmiExplanation =>
      'Ein grober Indikator auf Basis des durchschnittlichen Glukosewerts der letzten 14 Tage. Kein Laborwert.';

  @override
  String spikesExplanation(String high) {
    return 'Wie oft die Messwerte über $high gestiegen sind.';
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
      other: '$readingCount Messwerte',
      one: '$readingCount Messwert',
      zero: 'keine Messwerte',
    );
    String _temp1 = intl.Intl.pluralLogic(
      activeDays,
      locale: localeName,
      other: '$activeDays Tagen',
      one: '$activeDays Tag',
      zero: '0 Tagen',
    );
    String _temp2 = intl.Intl.pluralLogic(
      minimumActiveDays,
      locale: localeName,
      other: '$minimumActiveDays Tagen',
      one: '$minimumActiveDays Tag',
    );
    return 'Für diesen Zeitraum ($timeframe) liegen noch zu wenige Messwerte vor. Bisher: $_temp0 an $_temp1. Muster erscheinen ab mindestens $minimumReadings Messwerten an $_temp2.';
  }

  @override
  String get samplePreviewTitle => 'So funktioniert OpenGlucose';

  @override
  String get samplePreviewDescription =>
      'Diese private Vorschau wird im Arbeitsspeicher erstellt. Sie kann keine Verbindungen herstellen, Daten exportieren oder Mitteilungen senden. Sie bleibt von deinem echten Glukoseverlauf getrennt.';

  @override
  String get glucoseHistory => 'Glukoseverlauf';

  @override
  String get sampleBadge => 'BEISPIEL';

  @override
  String get sampleWeeklyRecap => 'Beispiel für den Wochenrückblick';

  @override
  String get sensorLifecycle => 'Sensorlaufzeit';

  @override
  String get sensorLifecycleUnknownBody =>
      'Die Startzeit oder die voraussichtliche Tragedauer des Sensors ist nicht verfügbar.';

  @override
  String get active => 'Aktiv';

  @override
  String get expiringSoon => 'Läuft bald ab';

  @override
  String get expired => 'Abgelaufen';

  @override
  String get lifeUsed => 'verbraucht';

  @override
  String warmupTimeLeft(int minutes) {
    return 'Noch $minutes Min.';
  }

  @override
  String get sensorAge => 'Sensoralter';

  @override
  String get timeRemaining => 'Restlaufzeit';

  @override
  String get totalLife => 'Gesamtlaufzeit';

  @override
  String sensorTotalLife(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Tage',
      one: 'Tag',
    );
    return '$days $_temp0';
  }

  @override
  String get lastSync => 'Letzte Synchronisierung';

  @override
  String get notYet => 'Noch nicht';

  @override
  String get justNow => 'Gerade eben';

  @override
  String minutesAgo(int count) {
    return 'Vor $count Min.';
  }

  @override
  String hoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Stunden',
      one: 'Stunde',
    );
    return 'Vor $count $_temp0';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tagen',
      one: 'Tag',
    );
    return 'Vor $count $_temp0';
  }

  @override
  String get sensorWarmupLifecycleBanner =>
      'Halte dein Gerät während der Aufwärmphase nahe am Sensor.';

  @override
  String sensorExpiringSoonBanner(String remaining) {
    return 'Dieser Sensor läuft in $remaining ab. Halte einen Ersatzsensor bereit, damit dir keine Messwerte entgehen.';
  }

  @override
  String get sensorExpiredDetails =>
      'Diese Sensorsitzung ist beendet. Deine bisherigen Messwerte sind im Verlauf gespeichert.';

  @override
  String get lastReadingPreservedBelow =>
      'Der letzte Messwert bleibt unten sichtbar.';

  @override
  String lastReadingAndHistoryPreserved(String time) {
    return 'Letzter Messwert: $time. Dein Verlauf bleibt erhalten.';
  }

  @override
  String get nextSteps => 'Nächste Schritte';

  @override
  String get replaceExpiredSensorStep =>
      'Entferne und entsorge den abgelaufenen Sensor.';

  @override
  String get applyReplacementSensorStep =>
      'Befolge die Anleitung für deinen Ersatzsensor.';

  @override
  String get startNewSensorSessionStep =>
      'Tippe unten, um eine neue Sensorsitzung zu starten.';

  @override
  String get replaceSensor => 'Sensor ersetzen';

  @override
  String get weeklyRecapDescription =>
      'Muster und Beobachtungen der letzten 7 Tage für deine Selbstversuche. Keine medizinische Beratung.';

  @override
  String get weeklyOverviewTitle => 'Diese Woche im Überblick';

  @override
  String weeklyOverviewSubtitle(int activeDays, int readingCount) {
    String _temp0 = intl.Intl.pluralLogic(
      readingCount,
      locale: localeName,
      other: '$readingCount Messwerte',
      one: '$readingCount Messwert',
    );
    return 'An $activeDays von 7 Tagen liegen Messwerte vor · $_temp0.';
  }

  @override
  String get belowAboveRangeExplanation =>
      'Anteil der Messwerte unter der unteren und über der oberen Grenze.';

  @override
  String get weeklyAverageExplanation =>
      'Mittelwert aller Messwerte dieser Woche.';

  @override
  String get lowestHighest => 'Tiefst- / Höchstwert';

  @override
  String get observedRangeExplanation =>
      'Beobachteter Wertebereich in diesen sieben Tagen.';

  @override
  String get variabilityExplanationNoSd =>
      'Streuung der Messwerte um den Durchschnitt. Ein niedrigerer Wert weist auf einen gleichmäßigeren Verlauf hin.';

  @override
  String get dataCoverage => 'Datenabdeckung';

  @override
  String get dataCoverageDescription =>
      'Auf wie vielen Daten dieser Rückblick beruht.';

  @override
  String get timestampedReadingsExplanation =>
      'Messwerte mit Zeitstempel in diesen sieben Tagen.';

  @override
  String get daysRepresented => 'Tage mit Messwerten';

  @override
  String get daysRepresentedExplanation =>
      'Kalendertage mit mindestens einem Messwert.';

  @override
  String get observedSpan => 'Beobachtungszeitraum';

  @override
  String get observedSpanExplanation =>
      'Zeit zwischen dem ersten und dem letzten berücksichtigten Messwert.';

  @override
  String durationDays(String value) {
    return '$value Tage';
  }

  @override
  String durationHours(int value) {
    String _temp0 = intl.Intl.pluralLogic(
      value,
      locale: localeName,
      other: 'Stunden',
      one: 'Stunde',
    );
    return '$value $_temp0';
  }

  @override
  String daysOfSeven(int activeDays) {
    return '$activeDays von 7';
  }

  @override
  String get versusLastWeek => 'Vergleich zur Vorwoche';

  @override
  String get weekOverWeekChange => 'Änderung gegenüber der Vorwoche.';

  @override
  String previousWeekComparisonDescription(int readingCount, int activeDays) {
    String _temp0 = intl.Intl.pluralLogic(
      readingCount,
      locale: localeName,
      other: '$readingCount Messwerte',
      one: '$readingCount Messwert',
      zero: 'keine Messwerte',
    );
    String _temp1 = intl.Intl.pluralLogic(
      activeDays,
      locale: localeName,
      other: '$activeDays Tagen',
      one: '$activeDays Tag',
      zero: '0 Tagen',
    );
    return 'Vorwoche: $_temp0 an $_temp1. Vergleiche erscheinen nur, wenn für beide Wochen genügend Daten vorliegen.';
  }

  @override
  String get versusLastWeekDescription =>
      'Diese Woche im Vergleich zu den sieben Tagen davor.';

  @override
  String get noPriorWeek => 'keine Vorwoche';

  @override
  String get aboutTheSame => 'etwa gleich';

  @override
  String percentagePoints(String value) {
    return '$value Pkt.';
  }

  @override
  String get daysByTimeInRange => 'Tage nach Zeit im Bereich';

  @override
  String get daysByTimeInRangeDescription =>
      'Sortiert nach der Zeit im Referenzbereich.';

  @override
  String get mostInRange => 'Am längsten im Bereich';

  @override
  String get leastInRange => 'Am kürzesten im Bereich';

  @override
  String weekdayRangeSummary(String day, int percent, String average) {
    return '$day · $percent % im Bereich · Ø $average';
  }

  @override
  String get topSpikes => 'Größte Spitzen';

  @override
  String get topSpikesDescription => 'Die stärksten Anstiege dieser Woche.';

  @override
  String noSpikesThisWeek(String high) {
    return 'Diese Woche stieg kein Messwert über $high.';
  }

  @override
  String spikeRiseExplanation(String amount, String baseline) {
    return 'Anstieg um $amount von einem Ausgangswert von $baseline.';
  }

  @override
  String get weeklyDailyAveragesTitle => 'Tagesdurchschnitte dieser Woche';

  @override
  String get weeklyDailyAveragesDescription =>
      'Durchschnittlicher Messwert für jeden dieser sieben Tage.';

  @override
  String get notEnoughReadingsYet => 'Noch zu wenige Messwerte';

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
      other: '$readingCount Messwerte',
      one: '$readingCount Messwert',
      zero: 'keine Messwerte',
    );
    String _temp1 = intl.Intl.pluralLogic(
      activeDays,
      locale: localeName,
      other: '$activeDays Tagen',
      one: '$activeDays Tag',
      zero: '0 Tagen',
    );
    String _temp2 = intl.Intl.pluralLogic(
      minimumActiveDays,
      locale: localeName,
      other: '$minimumActiveDays Tagen',
      one: '$minimumActiveDays Tag',
    );
    return 'Daten dieser sieben Tage: $_temp0 an $_temp1. Muster erscheinen erst ab mindestens $minimumReadings Messwerten an $_temp2. So werden lückenhafte Daten nicht als verlässlicher Trend dargestellt.';
  }

  @override
  String get weeklyRecapDisclaimer =>
      'Diese Beobachtungen dienen dem Wohlbefinden und der Selbstbeobachtung. OpenGlucose ist kein Medizinprodukt. Dieser Rückblick ist weder eine Diagnose noch eine medizinische Beratung. Wende dich bei gesundheitlichen Entscheidungen an medizinisches Fachpersonal.';

  @override
  String get aiInsights => 'KI-Auswertungen';

  @override
  String get aiWellnessPrivacyNotice =>
      'Cloud-KI ist standardmäßig aus. Der Verbindungstest sendet keine Gesundheitsdaten. Statistiken werden nur für bestätigte Zusammenfassungen gesendet. Nur für das Wohlbefinden.';

  @override
  String get customCloudProvider => 'Eigener Cloud-Anbieter';

  @override
  String get advancedSendsAggregatesOffDevice =>
      'Erweitert · sendet zusammengefasste Daten an einen externen Anbieter';

  @override
  String get enableCloudAi => 'Cloud-KI aktivieren';

  @override
  String get cloudAiDisabledByDefault =>
      'Standardmäßig deaktiviert. Du brauchst einen eigenen API-Schlüssel.';

  @override
  String get apiBaseUrl => 'OpenAI-kompatible Basis-URL';

  @override
  String get aiModel => 'Modell';

  @override
  String get authScheme => 'Authentifizierung';

  @override
  String get authSchemeBearer => 'Bearer (OpenAI-kompatibel)';

  @override
  String get authSchemeXApiKey => 'x-api-key';

  @override
  String get apiKeyStoredSecurely => 'API-Schlüssel (sicher gespeichert)';

  @override
  String get aiSessionKey => 'API-Schlüssel für diese Sitzung';

  @override
  String get aiSessionKeyHint =>
      'Diese Version kann keine Schlüssel im Schlüsselbund speichern. Gib bei jedem App-Start einen Schlüssel ein.';

  @override
  String get aiSessionKeyActive =>
      'Schlüssel im Arbeitsspeicher. Lass das Feld leer, um ihn für diesen Anbieter zu behalten.';

  @override
  String get aiSessionWarning =>
      'Der Schlüsselbund ist nicht verfügbar. OpenGlucose behält den Schlüssel im Arbeitsspeicher, bis du ihn entfernst oder die App beendest. Wenn du das Fenster schließt, läuft die App weiter.';

  @override
  String get aiSessionConfirm =>
      'Diesen Schlüssel für diese Sitzung verwenden?';

  @override
  String get aiSessionAccept => 'Für diese Sitzung verwenden';

  @override
  String get aiSessionLocal =>
      'Beim Speichern des Anbieters werden keine Daten gesendet.';

  @override
  String get aiSessionSaved =>
      'Anbieter gespeichert. Der Schlüssel ist verfügbar, bis du die App beendest.';

  @override
  String get aiSessionPrivacy =>
      'Die Cloud-KI ist optional. Statistiken werden nur für bestätigte Zusammenfassungen gesendet. Einzelwerte und Notizen bleiben auf diesem Mac. Nur für das Wohlbefinden.';

  @override
  String get aiSendTitle => '24-Stunden-Zusammenfassung senden?';

  @override
  String get aiSendDetails =>
      'Dieser Anbieter erhält deinen API-Schlüssel zur Authentifizierung, Glukosestatistiken, die Anzahl der Ereignisse und die Gesamtmenge der erfassten Kohlenhydrate. Es gelten seine Aufbewahrungsrichtlinien. OpenGlucose speichert das Ergebnis auf diesem Gerät.';

  @override
  String get aiSummaryTitle => 'Glukoseübersicht für 24 Stunden';

  @override
  String get aiSummaryAverage => 'Durchschnittlicher Glukosewert';

  @override
  String get aiSummaryRange => 'Tiefst- bis Höchstwert';

  @override
  String get aiSummarySpread => 'Standardabweichung';

  @override
  String get aiSummaryDisclaimer =>
      'Der Anbieter hat diese Statistiken ausgewählt. OpenGlucose hat die Werte auf diesem Gerät berechnet. Nur für dein Wohlbefinden.';

  @override
  String get aiSendAction => 'Zusammenfassung senden';

  @override
  String get aiProviderChanged =>
      'Gib für den geänderten Anbieter oder die geänderte Authentifizierungsmethode einen neuen Schlüssel ein.';

  @override
  String get aiInvalidProvider =>
      'Gib ein Modell und eine HTTPS-URL ohne Anmeldedaten, Abfrageparameter oder Fragment ein. Trage deinen Schlüssel nur im Feld für den API-Schlüssel ein.';

  @override
  String get aiSaveFailed =>
      'Die Anbietereinstellungen konnten nicht gespeichert werden. Versuche es erneut.';

  @override
  String get aiStorageFailed =>
      'Der sichere Speicher ist nicht verfügbar. Entsperre dein Gerät und versuche es erneut.';

  @override
  String get aiMissingCoverage =>
      'Eine Zusammenfassung erfordert mindestens 24 Messwerte aus dem letzten Tag, die mindestens 12 Stunden abdecken. Es wurde nichts gesendet.';

  @override
  String get aiNeedsKey =>
      'Gib einen API-Schlüssel ein, um die Cloud-KI für diese Sitzung zu aktivieren.';

  @override
  String get apiKeySavedMask => '•••••••• (gespeichert)';

  @override
  String get pasteApiKey => 'Schlüssel einfügen';

  @override
  String get apiKeySavedHint =>
      'Ein Schlüssel ist gespeichert. Lass das Feld leer, um ihn zu behalten.';

  @override
  String get apiKeyPlainTextHint => 'Wird nie im Klartext gespeichert.';

  @override
  String get saveProvider => 'Anbieter speichern';

  @override
  String get removeKey => 'Schlüssel entfernen';

  @override
  String get aiGenerateSummary => 'Zusammenfassung erstellen';

  @override
  String get aiTestConnection => 'Verbindung testen';

  @override
  String get aiTestTitle => 'Anbieter speichern und Verbindung testen?';

  @override
  String get aiTestDetails =>
      'Der Anbieter erhält deinen API-Schlüssel, den Modellnamen und eine Anfrage mit der Bitte, „OK“ zu antworten. Es werden keine Gesundheitsdaten gesendet.';

  @override
  String get aiTestAccept => 'Speichern und testen';

  @override
  String get aiTesting => 'Verbindung wird getestet…';

  @override
  String get aiTestPassed => 'Verbindung bestätigt.';

  @override
  String get aiTestFailed =>
      'Verbindung konnte nicht bestätigt werden. Prüfe die Anbietereinstellungen.';

  @override
  String get providerSettingsSaved => 'Gespeichert.';

  @override
  String get apiKeyRemoved => 'API-Schlüssel entfernt.';

  @override
  String get savingProviderSettings =>
      'Anbietereinstellungen werden gespeichert…';

  @override
  String get enableCloudAiBeforeTesting =>
      'Aktiviere vor dem Test die Cloud-KI.';

  @override
  String get addApiKeyBeforeTesting => 'Gib zuerst einen API-Schlüssel ein.';

  @override
  String get generatingAiInsight => 'Wird erstellt…';

  @override
  String get aiDisabledOrNoKey =>
      'Die KI ist deaktiviert oder es ist kein Schlüssel hinterlegt.';

  @override
  String generatedAndSaved(String title) {
    return 'Erstellt und gespeichert: „$title“.';
  }

  @override
  String get couldNotGenerateAiInsight =>
      'Die KI-Auswertung konnte nicht erstellt werden.';

  @override
  String get integrations => 'Integrationen';

  @override
  String get integrationsIntro =>
      'Wähle aus, was im Diagramm erscheinen und was mit Apple Health geteilt werden soll.';

  @override
  String get healthChartTitle => 'Im Diagramm anzeigen';

  @override
  String get healthChartAppleIntro =>
      'Lies die letzten 24 Stunden aus Apple Health. Öffne eine Gruppe, um einzelne Daten auszuwählen.';

  @override
  String get healthChartAllowAll => 'Alle erlauben';

  @override
  String get healthChartTurnOffAll => 'Alle ausschalten';

  @override
  String get healthChartPeriods => 'Schlaf & Training';

  @override
  String get healthChartFoodDrinks => 'Essen & Trinken';

  @override
  String get healthConnect => 'Health Connect';

  @override
  String get healthConnectSubtitle => 'Schlaf, Ernährung, Training und mehr';

  @override
  String get healthConnectIntro =>
      'Zeige Aktivitäten im Diagramm an oder teile Glukosewerte mit Health Connect.';

  @override
  String get healthActivities => 'Aktivitäten';

  @override
  String get samsungHealthTitle => 'Samsung Health & Galaxy Watch';

  @override
  String get samsungHealthSetup =>
      'Erlaube unter Samsung Health → Einstellungen → Health Connect, dass Samsung Health Schlaf- und Trainingsdaten schreibt. Aktiviere hier „Schlaf“ und „Trainings“, um sie im Diagramm unter „Jetzt“ zu sehen.';

  @override
  String get samsungHealthSync =>
      'Wische in Samsung Health nach unten, um deine Uhr zu synchronisieren. Aktualisiere dann hier das Diagramm.';

  @override
  String get healthConnectExportTitle => 'Nach Health Connect exportieren';

  @override
  String get healthConnectExportDescription =>
      'Tippe auf „Jetzt synchronisieren“, um bestätigte Glukosewerte des Sensors mit Zeitstempel zu teilen. Samsung Health kann sie mit deiner Erlaubnis in Health Connect lesen.';

  @override
  String get healthConnectEnableFirst =>
      'Aktiviere vor der Synchronisierung den Export nach Health Connect.';

  @override
  String get healthConnectGlucoseDenied =>
      'Erlaube in Health Connect das Schreiben von Glukosewerten und versuche es erneut.';

  @override
  String get healthConnectGlucoseFailed =>
      'Glukosewerte konnten nicht synchronisiert werden. Prüfe Health Connect und versuche es erneut.';

  @override
  String get wearGlucoseTitle => 'Glukose auf Wear OS';

  @override
  String get wearGlucoseSetup =>
      'Installiere OpenGlucose und füge die Komplikation zum Zifferblatt hinzu. Alle gekoppelten Uhren in der Nähe mit dieser Komplikation können jeden Glukosewert bis zu 10 Minuten lang anzeigen, auch bei gesperrter Uhr oder getrennter Verbindung. Google Play-Dienste können die Werte über Google-Server übertragen.';

  @override
  String get wearGlucoseDisableFailed =>
      'Die Freigabe ist gestoppt. Nach einem Neustart kann sie wieder aktiv sein. Versuche erneut, sie auszuschalten.';

  @override
  String get wearGlucoseRetryDisable => 'Erneut ausschalten';

  @override
  String get wearGlucoseUnavailable =>
      'Uhr nicht erreichbar. Prüfe die App auf der Uhr und die Verbindung.';

  @override
  String get wearGlucoseWaiting => 'Warte auf einen aktuellen Messwert.';

  @override
  String get wearGlucoseFailed =>
      'Die Einstellung für deine Uhr konnte nicht gespeichert werden.';

  @override
  String get wearGlucoseSent => 'An die Uhr gesendet';

  @override
  String get wearGlucoseRetry => 'Erneut senden';

  @override
  String get healthConnectPermissions =>
      'Deaktiviere eine Kategorie, um sie aus dem Diagramm zu entfernen. Android kann ähnliche Berechtigungen zusammenfassen. Verwalte den Zugriff in Health Connect.';

  @override
  String get healthConnectOpen => 'Health Connect öffnen';

  @override
  String get healthConnectUnavailable =>
      'Health Connect ist nicht verfügbar. Prüfe, ob es ein Update gibt, oder installiere Health Connect auf einem unterstützten Gerät.';

  @override
  String get healthConnectDenied =>
      'Erlaube den Zugriff in Health Connect und versuche es erneut.';

  @override
  String get healthConnectReadOnly =>
      'Nur Lesezugriff. Verwalte diesen Eintrag in Health Connect.';

  @override
  String get healthConnectSleepDetail =>
      'Schlafphasen mit bis zu 30 Minuten Abstand werden zusammengefasst. Pausen zählen nicht zur Schlafdauer. Ohne Phasendaten zählt die gesamte aufgezeichnete Zeit.';

  @override
  String get healthChartDemo =>
      'Bei simulierten Glukosewerten sind keine Gesundheitsdaten verfügbar.';

  @override
  String get healthChartRecords => 'Einträge ansehen';

  @override
  String get healthChartFood => 'Ernährung & Kalorien';

  @override
  String get healthChartFoodDetail =>
      'Lebensmittelbezeichnungen, sofern verfügbar, sowie Kalorien, Kohlenhydrate, Eiweiß, Fett, Zucker und Ballaststoffe.';

  @override
  String get healthChartWater => 'Wasser';

  @override
  String get healthChartCaffeine => 'Koffein';

  @override
  String get healthChartActiveEnergy => 'Aktivitätskalorien';

  @override
  String get healthChartBasalEnergy => 'Ruhekalorien';

  @override
  String get healthChartBasalEstimate =>
      'Health Connect kann deine Ruhekalorien anhand deines Grundumsatzes schätzen.';

  @override
  String get healthChartSteps => 'Schritte';

  @override
  String get healthChartDistance => 'Distanz';

  @override
  String get healthChartWalkingRunning => 'Geh- und Laufstrecke';

  @override
  String get healthChartExerciseTime => 'Trainingsminuten';

  @override
  String get healthChartFlights => 'Gestiegene Stockwerke';

  @override
  String get healthChartHeartRate => 'Herzfrequenz';

  @override
  String get healthChartRestingHeartRate => 'Ruheherzfrequenz';

  @override
  String get healthChartHrv => 'Herzfrequenzvariabilität';

  @override
  String get healthChartRespiratoryRate => 'Atemfrequenz';

  @override
  String get healthChartOxygen => 'Blutsauerstoff';

  @override
  String get healthChartWeight => 'Gewicht';

  @override
  String get healthChartBodyFat => 'Körperfett';

  @override
  String get healthChartMindful => 'Achtsamkeit';

  @override
  String get healthChartCalories => 'Aufgenommene Kalorien';

  @override
  String get healthChartCarbs => 'Kohlenhydrate';

  @override
  String get healthChartProtein => 'Eiweiß';

  @override
  String get healthChartFat => 'Fett';

  @override
  String get healthChartSugar => 'Zucker';

  @override
  String get healthChartFiber => 'Ballaststoffe';

  @override
  String get healthChartDrinks => 'Wasser & Koffein';

  @override
  String get healthChartActivity => 'Bewegung & Energie';

  @override
  String get healthChartBody => 'Körper & Achtsamkeit';

  @override
  String get healthChartHourlyTotal => 'Summe für diesen Zeitraum.';

  @override
  String get healthChartHourlyAverage => 'Durchschnitt für diesen Zeitraum.';

  @override
  String get healthChartBreathsUnit => 'Atemzüge/Min.';

  @override
  String get healthChartStepUnit => 'Schritte';

  @override
  String get healthChartFlightUnit => 'Stockwerke';

  @override
  String get healthChartMinuteUnit => 'Min.';

  @override
  String get healthChartBeatUnit => 'bpm';

  @override
  String get healthGlucoseExport => 'Glukoseexport';

  @override
  String get healthChartIntro =>
      'Die letzten 24 Stunden werden beim Öffnen der App und bei aktiver App alle 5 Minuten aktualisiert. Diese Einträge erscheinen nicht im Tagebuch.';

  @override
  String get healthChartSleep => 'Schlaf';

  @override
  String get healthChartWorkout => 'Trainings';

  @override
  String get healthChartRefreshing => 'Aktualisierung läuft…';

  @override
  String get healthChartAuthorizing => 'Warten auf Berechtigung…';

  @override
  String get healthChartAuthorizationTimeout =>
      'Zeitüberschreitung bei der Berechtigungsanfrage. Prüfe die Berechtigungen für Gesundheitsdaten und versuche es erneut.';

  @override
  String get healthChartRefresh => 'Diagramm aktualisieren';

  @override
  String get healthChartEmpty =>
      'Keine zugänglichen Daten für die letzten 24 Stunden. Prüfe deine Freigabeeinstellungen.';

  @override
  String get healthChartUnavailable =>
      'Apple Health ist auf diesem Gerät nicht verfügbar.';

  @override
  String get healthChartFailed =>
      'Aktualisierung fehlgeschlagen. Entsperre dein Smartphone und versuche es erneut.';

  @override
  String get healthChartSaveFailed =>
      'Die Auswahl konnte nicht gespeichert werden. Prüfe die Systemberechtigungen, bevor du die App erneut öffnest.';

  @override
  String get healthChartEventsHidden =>
      'Aktiviere unter „Einstellungen“ → „Design“ die Option „Ereignisse im Diagramm anzeigen“, um diese Zeiträume zu sehen.';

  @override
  String get healthChartReadOnly =>
      'Nur Lesezugriff. Verwalte diesen Eintrag in Apple Health.';

  @override
  String get healthChartSleepDetail =>
      'Schlafphasen mit bis zu 30 Minuten Abstand werden zusammengefasst. Pausen und Einträge der Kategorie „Im Bett“ zählen nicht zur Schlafdauer.';

  @override
  String get healthChartWorkoutDetail =>
      'Trainings mit gleichen Zeiten erscheinen nur einmal. Andere Trainings werden getrennt angezeigt.';

  @override
  String get healthChartPermissions =>
      'Häkchen zeigen deine Auswahl für das Diagramm. Verwalte den Lesezugriff in der Health-App.';

  @override
  String get chartMissingReading => 'Kein Messwert zu diesem Zeitpunkt';

  @override
  String get appleHealthExportDescription =>
      'Aktiviere den Export und tippe auf „Jetzt synchronisieren“, um bestätigte Glukosewerte des Sensors mit Zeitstempel an Apple Health zu senden. Anzeigeanpassungen gelten dabei nicht. Bei einem erneuten Versuch nach einer Unterbrechung können Duplikate entstehen.';

  @override
  String get appleHealthOnlyOnIos =>
      'Apple Health ist nur unter iOS verfügbar.';

  @override
  String get appleHealthDisabledWithSimulatedData =>
      'Der Export an Apple Health ist bei simulierten Sensordaten oder Testdaten deaktiviert.';

  @override
  String get exportToAppleHealth => 'Nach Apple Health exportieren';

  @override
  String get neverSynced => 'Noch nie synchronisiert';

  @override
  String lastSyncedAt(String time) {
    return 'Zuletzt synchronisiert: $time';
  }

  @override
  String get syncNow => 'Jetzt synchronisieren';

  @override
  String get appleHealthExportUnavailableInThisMode =>
      'Der Export an Apple Health ist in diesem Modus nicht verfügbar.';

  @override
  String get appleHealthAccessNotGranted =>
      'Der Zugriff auf Apple Health wurde nicht gewährt.';

  @override
  String get turnOnAppleHealthBeforeSyncing =>
      'Aktiviere vor der Synchronisierung den Export an Apple Health.';

  @override
  String appleHealthSyncedReadings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Messwerte',
      one: 'Messwert',
    );
    return '$count $_temp0 synchronisiert.';
  }

  @override
  String appleHealthSyncPartial(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Messwerte',
      one: 'Messwert',
    );
    return '$count $_temp0 synchronisiert. Danach wurde der Export angehalten.';
  }

  @override
  String appleHealthSyncPartialWithReason(int count, String reason) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Messwerte',
      one: 'Messwert',
    );
    return '$count $_temp0 synchronisiert. Danach wurde der Export angehalten: $reason';
  }

  @override
  String get appleHealthAlreadyUpToDate => 'Bereits aktuell.';

  @override
  String get appleHealthExportFailed => 'Export fehlgeschlagen.';

  @override
  String get appleHealthSampleRejected =>
      'HealthKit hat einen Glukosewert abgelehnt.';

  @override
  String get appleHealthCouldNotSaveSample =>
      'Apple Health konnte einen Glukosewert nicht speichern.';

  @override
  String get appleHealthExportCouldNotComplete =>
      'Der Export an Apple Health konnte nicht abgeschlossen werden.';

  @override
  String get appleHealthWritesDisabled =>
      'Der Schreibzugriff auf Apple Health ist in diesem Modus deaktiviert.';

  @override
  String get macosWelcomeTitle => 'OpenGlucose für Mac';

  @override
  String get macosWelcomeBody =>
      'Erkunde Glukosetrends mit Beispieldaten. Die Beispielübersicht funktioniert ohne Sensor. Die Sensorkompatibilität hängt vom Mac und der Sensorfirmware ab.';

  @override
  String get macosWelcomeContinue => 'Weiter zu OpenGlucose';

  @override
  String get macosMenuBarAdjusted => 'Angepasst';

  @override
  String get macosWelcomeSaveFailed =>
      'Die Auswahl konnte nicht gespeichert werden. Versuche es erneut.';

  @override
  String get macosPreviewLimitations => 'Einschränkungen unter macOS';

  @override
  String get macosTransportPreview => 'Bluetooth auf dem Mac';

  @override
  String get macosTransportPreviewDescription =>
      'Die Synchronisierung wurde mit einem Mac und einem Sensor getestet. Andere Konfigurationen sind ungeprüft. „Sensor entkoppeln“ ist eine experimentelle Funktion. OpenGlucose kann die Bluetooth-Kopplung auf dem Mac nicht selbst löschen.';

  @override
  String get messageWarmupTitle => 'Aufwärmphase läuft';

  @override
  String get messageWarmupBody =>
      'Messwerte erscheinen, sobald die Aufwärmphase des Sensors abgeschlossen ist.';

  @override
  String get messageTapReadingTitle => 'Tipp';

  @override
  String get messageTapReadingBody =>
      'Tippe auf einen Punkt im Diagramm, um den genauen Messwert und die Uhrzeit zu sehen.';

  @override
  String get scenarioWarmup => 'Aufwärmphase';

  @override
  String get scenarioActiveNormal => 'Aktiv – normal';

  @override
  String get scenarioActiveHigh => 'Aktiv – hoch (Warnung)';

  @override
  String get scenarioActiveLow => 'Aktiv – niedrig (Warnung)';

  @override
  String get scenarioRapidRise => 'Schneller Anstieg';

  @override
  String get scenarioRapidFall => 'Schneller Abfall';

  @override
  String get scenarioExpiringSoon => 'Läuft bald ab';

  @override
  String get scenarioExpired => 'Abgelaufen';

  @override
  String get scenarioSignalLoss => 'Signalverlust';

  @override
  String get scenarioDisconnected => 'Getrennt';

  @override
  String get scenarioMultiSensorHistory => 'Verlauf mehrerer Sensoren';

  @override
  String get scenarioError => 'Fehler';

  @override
  String get scenarioWarmupDescription =>
      'Der Sensor befindet sich in der etwa einstündigen Aufwärmphase. Noch keine Messwerte.';

  @override
  String get scenarioActiveNormalDescription =>
      'Leicht schwankende Glukosewerte im Referenzbereich.';

  @override
  String get scenarioActiveHighDescription =>
      'Anhaltend hohe Glukosewerte lösen eine Warnung vor hohen Werten aus.';

  @override
  String get scenarioActiveLowDescription =>
      'Anhaltend niedrige Glukosewerte lösen eine Warnung vor niedrigen Werten aus.';

  @override
  String get scenarioRapidRiseDescription =>
      'Glukose steigt schnell an (steigender Trend).';

  @override
  String get scenarioRapidFallDescription =>
      'Glukose fällt schnell ab (fallender Trend).';

  @override
  String get scenarioExpiringSoonDescription =>
      'Der 15-Tage-Sensor läuft nur noch wenige Stunden.';

  @override
  String get scenarioExpiredDescription =>
      'Sensor abgelaufen. Die Sitzung wird beendet.';

  @override
  String get scenarioSignalLossDescription =>
      'Trotz bestehender Verbindung ist das Signal verloren gegangen. Die Messwerte sind veraltet.';

  @override
  String get scenarioDisconnectedDescription =>
      'Verbindung getrennt. Die letzten bekannten Daten sind verfügbar.';

  @override
  String get scenarioMultiSensorHistoryDescription =>
      'Aktueller Sensor mit übernommenem Verlauf des vorherigen Sensors.';

  @override
  String get scenarioErrorDescription => 'Schwerer Fehler ohne nutzbare Daten.';

  @override
  String get glanceNow => 'Jetzt';

  @override
  String get glanceTrends => 'Trends';

  @override
  String get glanceLog => 'Tagebuch';

  @override
  String get glanceInRange => 'Im Bereich';

  @override
  String get glanceHigh => 'Über dem Bereich';

  @override
  String get glanceLow => 'Unter dem Bereich';

  @override
  String get glanceDelayed => 'Messwert verzögert';

  @override
  String get glanceUnknownTime => 'Uhrzeit nicht verfügbar';

  @override
  String get glanceFuture => 'Messzeit prüfen';

  @override
  String get glanceHistory => 'Verlauf';

  @override
  String get glanceDesign => 'Design';

  @override
  String get glanceDesignCaption => 'Darstellung, Text und Diagramm';

  @override
  String get glanceMode => 'Darstellung';

  @override
  String get glanceLight => 'Hell';

  @override
  String get glanceDark => 'Dunkel';

  @override
  String get glanceSystem => 'System';

  @override
  String get glanceText => 'Textgröße';

  @override
  String get glanceStandard => 'Standard';

  @override
  String get glanceLarge => 'Groß';

  @override
  String get glanceLarger => 'Größer';

  @override
  String get glanceDefaultWindow => 'Standardzeitraum';

  @override
  String get glanceRangeBand => 'Referenzbereich schattieren';

  @override
  String get glanceRangeColors => 'Farben für den Glukosestatus';

  @override
  String get glanceEventColors => 'Ereignisfarben';

  @override
  String get glanceEvents => 'Ereignisse im Diagramm anzeigen';

  @override
  String get glanceSaveError =>
      'Designänderungen konnten nicht gespeichert werden.';

  @override
  String get glanceAdjusted => 'Angepasst';

  @override
  String get glanceDemo => 'Demo';

  @override
  String get glanceReturn => 'Zum neuesten Wert';

  @override
  String get glanceSteady => 'Stabil';

  @override
  String get glanceRising => 'Steigend';

  @override
  String get glanceFalling => 'Fallend';

  @override
  String get glanceSample => 'Beispieldaten';

  @override
  String get glanceReset => 'Design zurücksetzen';

  @override
  String get glanceSyncing => 'Synchronisierung';

  @override
  String get chartNoReadings => 'Keine Messwerte in diesem Zeitraum';

  @override
  String get chartMorePeriods => 'Weitere Zeiträume';

  @override
  String get chartProvisional => 'Vorläufig';

  @override
  String chartEventGroup(int count) {
    return '$count Ereignisse';
  }

  @override
  String get peakAtSelection => 'Bei der Spitze';

  @override
  String get peakIntervalEndHint =>
      'Bei Schlaf und Bewegung ist dies die Endzeit.';

  @override
  String get peakUnlabeledRise => 'Anstieg ohne Zuordnung';

  @override
  String peakRise(String change, String duration) {
    return '$change in $duration';
  }

  @override
  String peakTimeBefore(String duration) {
    return '$duration vor der Spitze';
  }

  @override
  String get fastingTitle => 'Fasten';

  @override
  String get fastingEatingWindow => 'Essensfenster';

  @override
  String fastingElapsed(String duration) {
    return 'Fasten seit $duration';
  }

  @override
  String fastingAbout(String duration) {
    return 'Fasten seit etwa $duration';
  }

  @override
  String fastingUpTo(String duration) {
    return 'Fasten seit höchstens $duration';
  }

  @override
  String fastingOpens(String time) {
    return 'Essen ab $time';
  }

  @override
  String fastingCloses(String time) {
    return 'Essen bis $time';
  }

  @override
  String get fastingUnknown => 'Letzte Mahlzeit eintragen';

  @override
  String get fastingLow => 'Unter deinem Bereich';

  @override
  String get fastingLowDetail => 'Fasten-Timer ausgeblendet';

  @override
  String fastingGoal(String duration) {
    return 'Ziel $duration';
  }

  @override
  String fastingSince(String time) {
    return 'Zuletzt gegessen $time';
  }

  @override
  String get fastingGuess => 'Aus einem Glukoseanstieg geschätzt';

  @override
  String get fastingReview => 'Kein Essen? Anstieg prüfen';

  @override
  String get fastingGap =>
      'Einige Messwerte fehlen. Vielleicht hast du später noch gegessen.';

  @override
  String get fastingStarts => 'Beginnt um';

  @override
  String get fastingPossibleMeal => 'Mögliche Mahlzeit';

  @override
  String fastingDetect(String limit) {
    return 'Auch unter $limit kann ein deutlicher Anstieg die geschätzte Fastendauer ändern. Tippe auf „?“, um eine Mahlzeit zu bestätigen oder auszuschließen. Trage Mahlzeiten ohne Anstieg selbst ein.';
  }

  @override
  String get fastingSafety =>
      'Fasten kann zu niedrigen Glukosewerten führen. Sprich vorher ärztlich darüber, wenn du Diabetesmedikamente nimmst, schwanger bist oder eine Essstörung hattest.';

  @override
  String get fastingOff => 'Aus';

  @override
  String peakAsk(String value) {
    return 'Anstieg auf $value. Eintragen, was war';
  }

  @override
  String get peakEarlier => '5 Minuten früher';

  @override
  String get peakLater => '5 Minuten später';

  @override
  String get peakNotFood => 'Ich habe nichts gegessen';

  @override
  String get peakNotFoodNote => 'Anstieg ohne Essen';

  @override
  String get peakUndo => 'Rückgängig';

  @override
  String peakEventAt(String time) {
    return 'Zeitpunkt $time';
  }

  @override
  String get peakTitle => 'Spitze';

  @override
  String peakPosition(int index, int count) {
    return 'Spitze $index von $count';
  }

  @override
  String get peakPrevious => 'Vorherige Spitze';

  @override
  String get peakNext => 'Nächste Spitze';

  @override
  String get peakEventSaved => 'Ereignis im Tagebuch gespeichert.';

  @override
  String peakChange(String change, String start, String time) {
    return '$change gegenüber dem Ausgangswert von $start ($time)';
  }

  @override
  String get journalAddEvent => 'Ereignis hinzufügen';

  @override
  String get mealName => 'Name der Mahlzeit';

  @override
  String get mealCarbs => 'Kohlenhydrate';

  @override
  String get mealCalories => 'Kalorien';

  @override
  String get mealFieldsOptional => 'Alle Angaben sind optional.';

  @override
  String get mealInvalidAmount => 'Gib eine Zahl ab 0 ein.';

  @override
  String get mealAddFavorite => 'Zu den Favoriten hinzufügen';

  @override
  String get mealRemoveFavorite => 'Aus den Favoriten entfernen';

  @override
  String get mealFavorite => 'Lieblingsmahlzeit';

  @override
  String get journalMeal => 'Mahlzeit';

  @override
  String get mealGlucoseTitle => 'Glukose rund um diese Mahlzeit';

  @override
  String get mealGlucoseBaseline => '30 Min. davor · Durchschnitt';

  @override
  String get mealGlucosePeak => '2 Stunden danach · Höchstwert';

  @override
  String get mealGlucoseChange => 'Änderung gegenüber dem Durchschnitt';

  @override
  String get mealGlucoseWaiting =>
      'Sieh zwei Stunden nach dieser Mahlzeit noch einmal nach.';

  @override
  String get mealGlucoseInsufficient =>
      'Rund um diese Mahlzeit liegen zu wenige bestätigte Messwerte vor oder es gibt eine Datenlücke.';

  @override
  String get mealGlucoseCaveat =>
      'Der Zeitpunkt allein lässt keinen Rückschluss auf die Ursache einer Veränderung zu.';

  @override
  String get mealGlucoseAtPeak => 'Zeitpunkt des Höchstwerts';

  @override
  String get mealGlucoseOverlap =>
      'In diesem Zeitraum wurde eine weitere Mahlzeit erfasst.';

  @override
  String get journalExercise => 'Bewegung';

  @override
  String get journalSleep => 'Schlaf';

  @override
  String get journalCoffee => 'Kaffee';

  @override
  String get journalMood => 'Stimmung';

  @override
  String get journalNote => 'Notiz';

  @override
  String get journalEvent => 'Ereignis';

  @override
  String get journalEvents => 'Ereignisse';

  @override
  String get chartWindowEvents => 'Ereignisse in diesem Zeitraum ansehen';

  @override
  String get journalDelete => 'Löschen';

  @override
  String get journalDeleteQuestion => 'Dieses Ereignis löschen?';

  @override
  String get journalLoadError => 'Dein Tagebuch konnte nicht geöffnet werden.';

  @override
  String get journalSaveError =>
      'Das Ereignis konnte nicht gespeichert werden. Versuche es erneut.';

  @override
  String get journalDeleteError =>
      'Das Ereignis konnte nicht gelöscht werden. Versuche es erneut.';

  @override
  String get journalEmpty => 'Noch keine Ereignisse';

  @override
  String get journalStart => 'Beginn';

  @override
  String get journalEnd => 'Ende';

  @override
  String get journalTime => 'Uhrzeit';

  @override
  String get journalInvalidRange => 'Das Ende muss nach dem Beginn liegen.';

  @override
  String get journalFuture => 'Wähle einen Zeitpunkt in der Vergangenheit.';

  @override
  String get copyPreviousMeal => 'Frühere Mahlzeit kopieren';

  @override
  String get previousMeals => 'Frühere Mahlzeiten';

  @override
  String get mealFavorites => 'Favoriten';

  @override
  String get recentMeals => 'Letzte Mahlzeiten';

  @override
  String get searchMeals => 'Mahlzeiten suchen';

  @override
  String get noMatchingMeals => 'Keine passenden Mahlzeiten';

  @override
  String get noMealsToCopy => 'Keine Mahlzeiten zum Kopieren';

  @override
  String get journalToday => 'Heute';

  @override
  String get journalFilter => 'Nach Ereignistyp filtern';

  @override
  String get journalAllEvents => 'Alle Ereignisse';

  @override
  String get journalSample =>
      'Nur ein Beispiel · Änderungen sind vorübergehend';

  @override
  String get journalMoodPrompt => 'Wie fühlst du dich?';

  @override
  String get journalNotePrompt => 'Notiz schreiben';

  @override
  String get journalInvalidTime =>
      'Diese Ortszeit existiert nicht. Wähle eine andere Uhrzeit.';

  @override
  String get trendsProfile => 'Tagesprofil';

  @override
  String get trendsDetails => 'Details';

  @override
  String get trendsDailyDescription =>
      'Halbstündliche Medianwerte nach Ortszeit. Die Schattierung zeigt die mittleren 50 % und 90 % der Tageswerte. Lücken kennzeichnen fehlende Daten.';

  @override
  String get trendsDayDescription =>
      'Median der Glukosewerte für jede halbe Stunde der letzten 24 Stunden. Lücken kennzeichnen fehlende Daten.';

  @override
  String get trendsDayCandlesDescription =>
      'Jede halbe Stunde zeigt den Median der Messwerte. Die Rechtecke zeigen die mittleren 50 % und die Antennen die mittleren 90 % der Messwerte. Lücken kennzeichnen fehlende Daten.';

  @override
  String get trendsDailyCandlesDescription =>
      'Jede halbe Stunde zeigt den Median der täglichen Medianwerte. Die Rechtecke zeigen die mittleren 50 % und die Antennen die mittleren 90 % der täglichen Medianwerte. Lücken kennzeichnen fehlende Daten.';

  @override
  String get trendsAdjusted => 'Anzeigeanpassung angewendet';

  @override
  String trendsRangeSummary(int below, int inside, int above) {
    return '$below % darunter · $inside % im Bereich · $above % darüber';
  }

  @override
  String get trendsEmpty =>
      'Für diesen Zeitraum sind mehr Verlaufsdaten erforderlich.';

  @override
  String get betaLabel => 'Beta';

  @override
  String betaPossibleSensor(String family) {
    return 'Möglicher Sensor von $family';
  }

  @override
  String get betaServicesOnly =>
      'Nur Bluetooth-Test. Keine Glukosewerte oder Verlaufsdaten.';

  @override
  String get betaDiscoveryOnly =>
      'Nur Erkennung. Die App kann sich nicht mit diesem Sensor verbinden.';

  @override
  String get betaCheckConnection => 'Verbindung prüfen';

  @override
  String betaCheckTitle(String family) {
    return 'Verbindung mit $family prüfen?';
  }

  @override
  String get betaCheckWarning =>
      'Diese Betafunktion kann Fehler enthalten und die Verbindung zu einem anderen Empfänger unterbrechen. Prüfe nur deinen eigenen Sensor.';

  @override
  String get betaCheckScope =>
      'OpenGlucose stellt kurz eine Verbindung her, prüft die Bluetooth-Dienste und trennt die Verbindung wieder. Glukosewerte und Verlauf werden nicht ausgelesen. Verwende die Prüfung nicht für medizinische Entscheidungen.';

  @override
  String get betaChecking => 'Verbindung wird geprüft…';

  @override
  String get betaCheckMatched =>
      'Die erwarteten Bluetooth-Dienste wurden gefunden. Das bestätigt weder das Modell noch ermöglicht es das Auslesen von Glukosewerten.';

  @override
  String get betaCheckMismatch =>
      'Die Bluetooth-Dienste stimmen nicht überein. Es könnte sich um ein anderes Modell handeln.';

  @override
  String get betaCheckFailed =>
      'Prüfung nicht abgeschlossen. Prüfe Bluetooth und halte den Sensor in der Nähe.';

  @override
  String get betaCheckUnavailable =>
      'Dieses Gerät kann nicht mehr geprüft werden. Suche erneut.';

  @override
  String get trendsCoverageHint =>
      'Trends erscheinen, sobald alle Mindestwerte erreicht sind.';

  @override
  String get trendsCoverageSpan => 'Erster bis letzter Messwert';

  @override
  String trendsGapSummary(int count, String threshold, String longest) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Lücken',
      one: 'Lücke',
    );
    return '$count $_temp0 ≥ $threshold · längste $longest';
  }

  @override
  String trendsGapDescription(int count, String threshold, String longest) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Lücken',
      one: 'Lücke',
    );
    return '$count $_temp0 von mindestens $threshold zwischen Messwerten. Längste Lücke $longest.';
  }

  @override
  String trendsCoverageValue(String current, String minimum) {
    return 'Erfasst: $current. Mindestens erforderlich: $minimum.';
  }

  @override
  String trendsCoverageMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Minuten',
      one: 'Minute',
    );
    return '$minutes $_temp0';
  }

  @override
  String get betaMultipleNearby =>
      'Mehrere Geräte passen. Entferne dich von anderen Sensoren und suche erneut.';

  @override
  String get sensorQrScan => 'Packungscode scannen';

  @override
  String get sensorQrHint =>
      'Halte einen Code auf deiner Sensorpackung in die Mitte des Kamerabilds.';

  @override
  String get sensorQrUnsupported =>
      'Dieser Code enthält keine Seriennummer, die OpenGlucose verwenden kann. Vergleiche stattdessen die letzten vier Zeichen auf dem Etikett.';

  @override
  String get sensorQrDenied =>
      'Der Kamerazugriff ist aus. Erlaube ihn in den Systemeinstellungen oder vergleiche das Etikett selbst.';

  @override
  String get sensorQrFailed =>
      'Der Code konnte nicht gescannt werden. Versuche es erneut oder vergleiche das Etikett selbst.';

  @override
  String get sensorQrMissing => 'Sensor nicht gefunden';

  @override
  String get sensorQrMatched => 'Sensor gefunden';

  @override
  String get sensorQrNoMatch =>
      'Kein Sensor in der Nähe hat diese Seriennummer. Halte ihn näher und versuche es erneut.';

  @override
  String get sensorQrConfirm =>
      'Die Seriennummer stimmt überein. Mit diesem Sensor verbinden?';

  @override
  String get libreNfcAction => 'Libre-Sensor prüfen';

  @override
  String get libreNfcHold =>
      'Halte die Oberseite deines Telefons ruhig an den Sensor.';

  @override
  String get libreNfcFound =>
      'Das ist ein FreeStyle Libre 2 Sensor (Gen1). OpenGlucose kann seine Glukosewerte noch nicht lesen.';

  @override
  String get libreNfcOff =>
      'NFC ist aus. Schalte es in den Systemeinstellungen ein und versuche es erneut.';

  @override
  String get libreNfcUnsupported =>
      'Dieser Sensor oder dieses Telefon unterstützt die Prüfung nicht.';

  @override
  String get libreNfcFailed =>
      'Der Sensor konnte nicht gelesen werden. Halte das Telefon ruhig und versuche es erneut.';

  @override
  String get libreNfcScope =>
      'Diese Beta-Prüfung liest nur das Sensormodell. Sie startet den Sensor nicht, ändert seine Verbindung nicht und liest keine Glukosewerte.';

  @override
  String get betaModelScope =>
      'Wenn der Sensor Modellnamen und Firmware-Version mitteilt, zeigt die Prüfung sie an.';

  @override
  String betaModelReported(String model) {
    return 'Der Sensor meldet $model. Das aktiviert keine Glukosewerte.';
  }

  @override
  String get signalCleanupTitle => 'Signalbereinigung';

  @override
  String get signalCleanupOff => 'Aus';

  @override
  String get signalCleanupSpikes => 'Ausreißer entfernen';

  @override
  String get signalCleanupSmooth => 'Glätten';

  @override
  String get signalCleanupOffHint => 'Zeigt jeden Messwert ohne Bereinigung.';

  @override
  String get signalCleanupSpikesHint =>
      'Überbrückt einzelne Messwerte, die von beiden Nachbarwerten abweichen. Werte unter deinem Referenzbereich werden nie verändert.';

  @override
  String get signalCleanupSmoothHint =>
      'Entfernt einzelne Ausreißer und verringert das Rauschen der Linie. Werte unter deinem Referenzbereich werden nie verändert.';

  @override
  String get signalCleanupCandles =>
      'Kerzen zeigen immer die ursprünglichen Messwerte.';

  @override
  String get signalCleanupActive =>
      'Bereinigte Linie. Messwerte sind unverändert.';

  @override
  String get trialUnavailable =>
      'Eine Mahlzeit fehlt oder die Zeit ist ungültig. Prüfe die Einträge im Protokoll.';

  @override
  String get trialSeparateDays =>
      'Wähle Mahlzeiten an verschiedenen Tagen ohne überlappende Messzeiträume.';

  @override
  String get trialMixedSources =>
      'Die Messwerte stammen aus verschiedenen Quellen. Wähle Mahlzeiten mit derselben Quelle.';

  @override
  String get trialChartTitle =>
      'Änderung gegenüber dem Mittelwert der 30 Minuten vor dem Essen';

  @override
  String get trialFirstBite => 'Erster Bissen';

  @override
  String get trialPeakChange => 'Maximale Änderung in den ersten zwei Stunden';

  @override
  String get trialDifference => 'Differenz der maximalen Änderungen (B − A)';

  @override
  String get trialRepeats => 'Vergleichbare Paare';

  @override
  String get trialAverageDifference => 'Mittlere Differenz (B − A)';

  @override
  String get trialSmallerCount => 'Paare mit kleinerer Änderung bei B';

  @override
  String get trialNoCause =>
      'Andere Unterschiede zwischen den Tagen können die Werte beeinflussen. Wiederhole beide Mahlzeiten, um das Muster zu prüfen.';

  @override
  String get sleepReviewEmpty =>
      'Erfasse mindestens zwei Schlafphasen an verschiedenen Tagen der letzten 14 Tage. Jede braucht mindestens drei Stunden Schlaf und bestätigte Werte ohne Lücken über 15 Minuten. Pro Nacht müssen die Werte außerdem mindestens 10 Minuten lang höchstens fünf Minuten auseinanderliegen.';

  @override
  String get sleepReviewRepeated =>
      'Werte unter deinem Bereich in mehreren Nächten';

  @override
  String get sleepReviewNoPattern =>
      'Keine wiederholten Abfälle in den erfassten Schlafphasen';

  @override
  String get sleepReviewCount => 'Nächte mit Abfall / verglichene Nächte';

  @override
  String get sleepReviewRule =>
      'Ein Abfall bedeutet, dass die Werte im erfassten Schlaf mindestens 10 Minuten unter deiner unteren Referenzgrenze lagen.';

  @override
  String get sleepReviewCaution =>
      'Druck auf den Sensor im Schlaf kann Messwerte beeinflussen. Ein Abfall allein erklärt die Ursache nicht.';

  @override
  String get sleepReviewChart => 'Zeit seit Schlafbeginn';

  @override
  String get sleepReviewMinimum => 'Niedrigster Wert';

  @override
  String get experimentReminderBody => 'Dein nächster Schritt ist bereit.';

  @override
  String get expWalk => 'Spaziergang nach dem Mittagessen';

  @override
  String get expOrder => 'Gleicher Teller, andere Reihenfolge';

  @override
  String get expBreakfast => 'Zwei Frühstücke';

  @override
  String get expMeditate => 'Fünf Minuten Ruhe';

  @override
  String get expSquats => 'Kniebeugen vor dem Mittagessen';

  @override
  String get expMorning => 'Morgenrückblick';

  @override
  String get expSuggested => 'Für dich empfohlen';

  @override
  String get expMore => 'Weitere Ideen';

  @override
  String get expSeePlan => 'Plan ansehen';

  @override
  String get expUsual => 'Gewohnter Ablauf';

  @override
  String get expTogether => 'Alles zusammen';

  @override
  String get expLast => 'Kohlenhydrate zuletzt';

  @override
  String get expBreakfastA => 'Gewohntes Frühstück';

  @override
  String get expBreakfastB => 'Anderes Frühstück';

  @override
  String get expQuiet => '5 Minuten Meditation';

  @override
  String get expReps => '10 Kniebeugen';

  @override
  String get expStroll => '10 Minuten gehen';

  @override
  String get expWalkHelp =>
      'Wiederhole das Mittagessen an einem anderen Tag. Wenn es für dich passt, gehe danach 10 Minuten spazieren.';

  @override
  String get expOrderHelp =>
      'Nimm die gleichen Portionen. Iss an einem Tag alles zusammen. Beginne an einem anderen Tag mit Gemüse und Eiweiß und iss stärkehaltige Lebensmittel zuletzt.';

  @override
  String get expBreakfastHelp =>
      'Vergleiche zwei vertraute Frühstücke an verschiedenen Tagen. Halte Uhrzeit und sonstige Gewohnheiten ähnlich.';

  @override
  String get expMeditateHelp =>
      'Wiederhole die Mahlzeit an einem anderen Tag. Meditiere nach der zweiten Mahlzeit fünf Minuten im Sitzen.';

  @override
  String get expSquatsHelp =>
      'Wiederhole das Mittagessen an einem anderen Tag. Wenn dir Kniebeugen leichtfallen, probiere direkt davor 10 Stück.';

  @override
  String get expRepeatHint => 'Du hast diese Mahlzeit mehrmals erfasst.';

  @override
  String get expPlanStart => 'Experiment starten';

  @override
  String get expUseMeal => 'Frühere Mahlzeit verwenden';

  @override
  String get expConfirmA => 'Diese Mahlzeit entspricht A.';

  @override
  String get expNoActivity =>
      'Ich habe diese Aktivität bei dieser Mahlzeit nicht gemacht.';

  @override
  String get expLogA => 'Erste Mahlzeit erfassen';

  @override
  String get expLogB => 'Zweite Mahlzeit erfassen';

  @override
  String get expFirstHint =>
      'Erfasse den Zeitpunkt des ersten Bissens. Verwende bei Wiederholungen denselben Namen.';

  @override
  String get expMealMismatch => 'Prüfe den Namen und die Portionen im Plan.';

  @override
  String get expNextDay => 'Komm an einem anderen Tag für Mahlzeit B zurück.';

  @override
  String get expStartActivity => 'Aktivität starten';

  @override
  String get expFinishActivity => 'Beenden und speichern';

  @override
  String get expActive => 'Läuft';

  @override
  String get expActivityLimit =>
      'Die Aktivität liegt außerhalb der geplanten Zeit. Wiederhole B. Deine Einträge bleiben erhalten.';

  @override
  String get expNext => 'Nächster Schritt';

  @override
  String get expReminder => '20 Minuten nach dem ersten Bissen erinnern';

  @override
  String get expReminderFailed =>
      'Erinnerung nicht möglich. Öffne Jetzt, um fortzufahren.';

  @override
  String get expReminderCancelFailed =>
      'Erinnerung konnte nicht gelöscht werden. Versuche es erneut.';

  @override
  String get expStop => 'Experiment beenden';

  @override
  String get expKeepLog =>
      'Mahlzeiten und abgeschlossene Aktivitäten bleiben im Protokoll.';

  @override
  String get expRepeat => 'Paar wiederholen';

  @override
  String get expRetryB => 'B wiederholen';

  @override
  String get expResults => 'Vergleiche';

  @override
  String get expCompare => 'Vergleich ansehen';

  @override
  String get expForget => 'Vergleich entfernen';

  @override
  String get expChanged =>
      'Ein verknüpfter Eintrag fehlt oder wurde geändert. Prüfe das Protokoll vor der Wiederholung.';

  @override
  String get expTiming =>
      'Iss möglichst zur gleichen Tageszeit. Das Diagramm vergleicht die zwei Stunden nach jeder Mahlzeit.';

  @override
  String get expPause => 'Später fortsetzen';

  @override
  String get expMindfulness => 'Meditation';

  @override
  String get expWalking => 'Spaziergang';

  @override
  String get expSquatting => 'Kniebeugen';
}
