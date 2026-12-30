// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get eraseLocal => 'Supprimer les données locales';

  @override
  String get eraseRetention =>
      'Les données restent sur cet appareil jusqu’à leur suppression.';

  @override
  String get eraseScope =>
      'Supprime définitivement tout l’historique des capteurs, les entrées du journal, les résumés IA, les clés et les réglages de cet appareil. Le capteur reste jumelé. Les apps de santé, exports, sauvegardes et autres appareils gardent leurs copies.';

  @override
  String get eraseAndroid =>
      'Android fermera l’app et réinitialisera ses autorisations.';

  @override
  String get eraseApple =>
      'La suppression aura lieu lorsque vous quitterez puis rouvrirez l’app.';

  @override
  String get eraseConsent => 'Je comprends que cette action est définitive.';

  @override
  String get eraseConfirm => 'Tout supprimer sur cet appareil';

  @override
  String get eraseFailed =>
      'Impossible de lancer la suppression. Terminez le transfert du capteur ou l’export des données de santé et réessayez.';

  @override
  String get eraseRestart =>
      'Suppression demandée. Quittez complètement OpenGlucose puis rouvrez l’app pour terminer.';

  @override
  String get eraseIncomplete =>
      'Suppression incomplète. Déverrouillez l’appareil et réessayez.';

  @override
  String get healthSleepGaps => 'Pauses';

  @override
  String get journalDuration => 'Durée';

  @override
  String get peakMore => 'Plus';

  @override
  String get peakLess => 'Moins d’options';

  @override
  String get peakMatchTime =>
      'Choisissez une heure plus proche de cette hausse.';

  @override
  String get apkCheck => 'Rechercher des mises à jour';

  @override
  String apkOffer(int mb) {
    return 'Télécharger la mise à jour depuis GitHub ($mb Mo) ?';
  }

  @override
  String get apkAllow =>
      'Autorisez les installations depuis OpenGlucose dans les paramètres Android.';

  @override
  String get apkCurrent => 'OpenGlucose est à jour.';

  @override
  String get apkDenied =>
      'Installation désactivée pour OpenGlucose. Appuyez sur Mettre à jour pour l’autoriser.';

  @override
  String get apkCheckFailed =>
      'Impossible de rechercher des mises à jour sur GitHub.';

  @override
  String get apkFailed =>
      'Échec de la mise à jour. L’app actuelle reste inchangée.';

  @override
  String apkDownloading(int percent) {
    return 'Téléchargement · $percent %';
  }

  @override
  String get apkVerifying => 'Vérification de la mise à jour…';

  @override
  String get apkAutomatic => 'Vérifier GitHub chaque jour';

  @override
  String get apkUpdate => 'Mettre à jour';

  @override
  String get apkLater => 'Plus tard';

  @override
  String get sensorEnterSerial => 'Saisir le numéro de série';

  @override
  String get sensorSerialHint => '10 lettres ou chiffres';

  @override
  String get sensorPickLabel => 'Choisir une photo';

  @override
  String get sensorPhotoFailed =>
      'Choisissez une photo avec un seul code ou saisissez le numéro de série.';

  @override
  String get sensorKnown => 'Déjà connecté';

  @override
  String get sensorLocalPair => 'Associé à ce téléphone';

  @override
  String get sensorLocalConnection => 'Connecté à cet appareil';

  @override
  String get sensorUnavailableNow => 'Indisponible pour le moment';

  @override
  String get sensorUnknownSerial => 'Numéro de série indisponible';

  @override
  String get sensorMatchOptions =>
      'Saisissez le numéro de série complet ou utilisez une photo de l’étiquette.';

  @override
  String get sensorShowSerial => 'Afficher le numéro de série';

  @override
  String get sensorHideSerial => 'Masquer le numéro de série';

  @override
  String get experimentsTitle => 'Expériences';

  @override
  String get experimentsGuided => 'Expériences guidées';

  @override
  String get experimentsPreferenceHint =>
      'Comparez des repas ou essayez de marcher après le déjeuner. Commencez dans Tendances.';

  @override
  String get experimentsDisableHint =>
      'Désactiver cette option met en pause le guide et annule les rappels. Vos entrées restent dans le journal.';

  @override
  String get experimentsPreferenceError =>
      'Impossible d’enregistrer ce choix. Réessayez.';

  @override
  String get appTitle => 'OpenGlucose';

  @override
  String get settings => 'Réglages';

  @override
  String get cancel => 'Annuler';

  @override
  String get save => 'Enregistrer';

  @override
  String get saveSettings => 'Enregistrer les réglages';

  @override
  String get close => 'Fermer';

  @override
  String get back => 'Retour';

  @override
  String get done => 'Terminé';

  @override
  String get continueLabel => 'Continuer';

  @override
  String get skip => 'Passer';

  @override
  String get connect => 'Connecter';

  @override
  String get disconnect => 'Déconnecter';

  @override
  String get disconnectSummary =>
      'Arrêter les mesures en direct et conserver le jumelage Bluetooth.';

  @override
  String get disconnectSensorQuestion => 'Déconnecter ce capteur ?';

  @override
  String get disconnectSensorDescription =>
      'OpenGlucose cessera de recevoir les mesures et ne se reconnectera pas automatiquement. Le jumelage Bluetooth et les mesures enregistrées resteront sur cet appareil.';

  @override
  String get sensorMoveGuide => 'Changer d’appareil';

  @override
  String get sensorMoveBusy =>
      'Vérification en cours. Gardez le capteur à proximité.';

  @override
  String get moveSensorSummary =>
      'Supprimez le jumelage et déconnectez le capteur pour le configurer sur un autre appareil.';

  @override
  String get moveDeviceUnsupported =>
      'OpenGlucose ne peut pas supprimer le jumelage sur cet appareil. La déconnexion conserve le jumelage du capteur.';

  @override
  String get sensorSessionChanged =>
      'La connexion a changé. Vérifiez le capteur actuel et réessayez.';

  @override
  String get moveHistoryLocal =>
      'Les mesures enregistrées restent sur cet appareil. Le nouvel appareil synchronise les mesures encore stockées sur le capteur.';

  @override
  String get removeAllSensorPairings => 'Supprimer tous les jumelages';

  @override
  String get unpairAppleCleanup =>
      'Si le capteur apparaît encore comme jumelé dans les réglages Bluetooth de cet appareil, sélectionnez « Oublier cet appareil ».';

  @override
  String get unpairAppleDescription =>
      'Le capteur supprimera uniquement le jumelage avec cet appareil et se déconnectera. La session du capteur continuera. Gardez le capteur à proximité. En cas d’erreur, ne réessayez pas.';

  @override
  String get unpairAccepted => 'Capteur déconnecté';

  @override
  String get unpairCleanupLater => 'Plus tard';

  @override
  String get moveDestination =>
      'Sur le nouvel appareil, ouvrez OpenGlucose et sélectionnez « Trouver mon capteur ».';

  @override
  String get moveMatchSensor =>
      'Vérifiez que le capteur correspond à l’étiquette de l’emballage, puis sélectionnez « Connecter ».';

  @override
  String get tryAgain => 'Réessayer';

  @override
  String get scanAgain => 'Relancer la recherche';

  @override
  String get findMySensor => 'Trouver mon capteur';

  @override
  String get scanning => 'Recherche en cours…';

  @override
  String get signalWeak => 'Signal Bluetooth faible';

  @override
  String get signalFair => 'Signal Bluetooth moyen';

  @override
  String get signalGood => 'Bon signal Bluetooth';

  @override
  String get signalStrong => 'Signal Bluetooth fort';

  @override
  String get signalUnknown => 'Signal Bluetooth indisponible';

  @override
  String get scanReadyHint =>
      'Gardez votre capteur à proximité et activez le Bluetooth.';

  @override
  String get scanMatchHint =>
      'Vérifiez les quatre derniers caractères sur le capteur ou son emballage.';

  @override
  String get scanOtherDevices => 'Autres appareils';

  @override
  String get nearbySensors => 'Capteurs à proximité';

  @override
  String sensorsFound(int count) {
    return 'Capteurs détectés : $count';
  }

  @override
  String get noSensorsFound =>
      'Aucun capteur détecté pour le moment. Rapprochez-vous du capteur et réessayez.';

  @override
  String get exploreSampleData => 'Explorer les données d’exemple';

  @override
  String get sampleDataNotSensor =>
      'Données d’exemple — ne proviennent pas d’un capteur';

  @override
  String get sensor => 'Capteur';

  @override
  String get sensors => 'Capteurs';

  @override
  String get currentSensor => 'Capteur actuel';

  @override
  String get connectSensor => 'Connecter un capteur';

  @override
  String get sensorCompatibility => 'Compatibilité des capteurs';

  @override
  String get sensorRevisionUnsupported =>
      'OpenGlucose n’a pas pu vérifier cette version du capteur. Consultez la rubrique Compatibilité des capteurs avant de vous reconnecter.';

  @override
  String get sensorGuideSearch => 'Rechercher une marque ou un modèle';

  @override
  String get sensorGuideEmpty =>
      'Aucun résultat. Essayez le nom de la marque sur la boîte.';

  @override
  String get sensorGuideLive => 'Mesures et historique';

  @override
  String get sensorGuideLiveDetails =>
      'Connectez un seul capteur à la fois. Les anciennes sessions restent dans les archives des capteurs.';

  @override
  String get sensorGuideCheck => 'Vérification Bluetooth uniquement';

  @override
  String get sensorGuideCheckDetails =>
      'Avec votre accord, l’app vérifie les services Bluetooth puis se déconnecte. Elle ne lit ni les mesures de glucose ni l’historique.';

  @override
  String get sensorGuideDiscovery => 'Détection uniquement';

  @override
  String get sensorGuideDiscoveryDetails =>
      'La recherche peut indiquer la famille du capteur. L’app ne peut pas identifier la génération, se connecter ou lire les mesures de glucose.';

  @override
  String get sensorGuidePlatforms => 'Configuration requise';

  @override
  String get sensorGuideRequirements =>
      'Android 8 ou plus, iOS ou iPadOS 14 ou plus, ou un Mac avec puce Apple. Nous recommandons macOS 13 ou plus récent. La compatibilité avec macOS 11 et 12 reste à vérifier.';

  @override
  String get sensorGuideVariants =>
      'La compatibilité varie selon le modèle, la région et le micrologiciel. La détection d’un capteur ne garantit pas sa compatibilité.';

  @override
  String get sensorGuideSample =>
      'Cette démo utilise des données fictives et ne peut pas se connecter à un capteur réel.';

  @override
  String get sensorArchive => 'Archives des capteurs';

  @override
  String get glucoseAndDisplay => 'Glucose et affichage';

  @override
  String get appleHealth => 'Santé d’Apple';

  @override
  String get privacyAndData => 'Confidentialité et données';

  @override
  String get privacyPolicy => 'Politique de confidentialité';

  @override
  String get contactSupport => 'Contacter l’assistance';

  @override
  String get supportPrivacyHint =>
      'Signalez les problèmes sur GitHub. Les signalements sont publics. Omettez les données de santé et les détails de l’appareil.';

  @override
  String get aboutOpenGlucose => 'À propos d’OpenGlucose';

  @override
  String get advanced => 'Réglages avancés';

  @override
  String get language => 'Langue';

  @override
  String get appLanguage => 'Langue de l’app';

  @override
  String get languageSystem => 'Utiliser la langue de l’appareil';

  @override
  String get languageSystemDescription =>
      'L’app utilise la première langue de l’appareil qu’elle prend en charge. Par défaut, elle utilise l’anglais.';

  @override
  String get languageSpanish => 'Espagnol';

  @override
  String get languageGerman => 'Allemand';

  @override
  String get languageFrench => 'Français';

  @override
  String get languageEnglish => 'Anglais';

  @override
  String get languageSimplifiedChinese => 'Chinois simplifié';

  @override
  String get languageSimplifiedChineseNative => '简体中文';

  @override
  String languageCurrent(String language) {
    return 'Langue actuelle : $language';
  }

  @override
  String get languageChangeDescription =>
      'Choisissez la langue de l’interface d’OpenGlucose. Ce réglage ne modifie pas les données de votre capteur.';

  @override
  String get sensorStatusSubtitle =>
      'État, durée de vie, identification et connexion';

  @override
  String get noSensorActive => 'Aucun capteur actif';

  @override
  String get sensorArchiveSubtitle => 'Sessions précédentes et exportations';

  @override
  String get displaySubtitle =>
      'Unités, plage de référence et style du graphique';

  @override
  String get appleHealthSubtitle =>
      'Sommeil, alimentation, entraînements et export des mesures de glucose';

  @override
  String get privacySubtitle => 'Stockage local et durée de conservation';

  @override
  String get aboutSubtitle => 'Version, objectifs et projet open source';

  @override
  String get advancedSubtitle => 'Diagnostics et outils de développement';

  @override
  String get history => 'Historique';

  @override
  String get noPostWarmupHistory =>
      'Aucune mesure depuis la fin du préchauffage.';

  @override
  String get syncingSensorHistory =>
      'Synchronisation de l’historique du capteur…';

  @override
  String get patterns => 'Tendances récurrentes';

  @override
  String get weeklyRecap => 'Bilan hebdomadaire';

  @override
  String get viewWeeklyRecap => 'Voir le bilan hebdomadaire';

  @override
  String latestReadingAt(String time) {
    return 'Dernière mesure à $time';
  }

  @override
  String get connectionDiagnostics => 'Diagnostic de connexion';

  @override
  String get diagnosticScan => 'Recherche de capteur';

  @override
  String get diagnosticConnect => 'Connexion Bluetooth';

  @override
  String get diagnosticPair => 'Jumelage';

  @override
  String get diagnosticServices => 'Vérification des services Bluetooth';

  @override
  String get diagnosticUpdates => 'Configuration des données en direct';

  @override
  String get diagnosticVerify => 'Identification du capteur';

  @override
  String get diagnosticSetup => 'Configuration du capteur';

  @override
  String get diagnosticHistory => 'Synchronisation de l’historique';

  @override
  String get diagnosticPairIncomplete => 'Jumelage incomplet';

  @override
  String get diagnosticTimeout => 'Délai dépassé';

  @override
  String get diagnosticInUse => 'Capteur peut-être déjà utilisé';

  @override
  String get diagnosticIncomplete => 'Échec de cette étape';

  @override
  String get diagnosticWorking => 'En cours';

  @override
  String get diagnosticAllow =>
      'Autorisez OpenGlucose à utiliser le Bluetooth dans les réglages système. Sur Android, vérifiez aussi les autorisations pour les appareils à proximité ou la position.';

  @override
  String get diagnosticEnable =>
      'Vérifiez que le Bluetooth est activé dans les réglages système. Gardez le capteur à proximité et réessayez.';

  @override
  String get diagnosticPairHelp =>
      'Gardez le capteur à proximité. Vérifiez si un autre appareil est connecté. N’acceptez une demande de jumelage que pour votre propre capteur.';

  @override
  String get diagnosticWait =>
      'Gardez OpenGlucose ouvert et restez près du capteur jusqu’à la fin de cette étape.';

  @override
  String get diagnosticRetry =>
      'Rapprochez le capteur et vérifiez si un autre appareil est connecté. Si le problème persiste, copiez le résumé pour l’assistance. Ne réinitialisez pas un capteur actif.';

  @override
  String get diagnosticPreview => 'Résumé pour l’assistance';

  @override
  String get diagnosticPrivacy =>
      'Seul le texte ci-dessus est copié, sans mesures ni identifiants d’appareil. Rien n’est envoyé automatiquement.';

  @override
  String get diagnosticCopy => 'Copier le résumé';

  @override
  String get diagnosticCopied => 'Résumé copié';

  @override
  String get diagnosticCopyFailed =>
      'Impossible de copier le résumé. Vérifiez l’accès au presse-papiers et réessayez.';

  @override
  String get supportCodeCopied => 'Code d’assistance copié';

  @override
  String get copySupportCode => 'Copier le code d’assistance';

  @override
  String get chooseAnotherSensor => 'Choisir un autre capteur';

  @override
  String get reviewMove => 'Vérifier le déjumelage';

  @override
  String get moveNeedsSupport => 'Assistance requise pour le déjumelage';

  @override
  String get moveSensorToAnotherPhone => 'Déjumeler le capteur';

  @override
  String get sensorDetails => 'Détails du capteur';

  @override
  String get sensorAmbiguous =>
      'Impossible d’identifier ce capteur avec certitude. Éloignez-vous des autres capteurs et relancez la recherche.';

  @override
  String get sensorScanExpired =>
      'Ces résultats ont expiré. Relancez la recherche.';

  @override
  String get serial => 'Nº de série';

  @override
  String get model => 'Modèle';

  @override
  String get firmware => 'Micrologiciel';

  @override
  String get sensorSoftware => 'Logiciel';

  @override
  String get sensorHardware => 'Matériel';

  @override
  String get sensorRegion => 'Région du capteur';

  @override
  String get sensorStart => 'Démarrage du capteur';

  @override
  String readingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'mesures',
      one: 'mesure',
    );
    return '$count $_temp0';
  }

  @override
  String get showGlucoseInLiveNotification =>
      'Afficher le glucose dans la notification en direct';

  @override
  String get showGlucoseInLiveNotificationDescription =>
      'Autorise l’affichage des valeurs de glucose, des tendances et des heures de mise à jour dans la notification en direct d’Android ou l’activité en direct d’iOS. Toute personne qui voit votre écran verrouillé peut consulter ces données de santé.';

  @override
  String get showSampleDashboard => 'Ouvrir le tableau de bord d’exemple';

  @override
  String get sampleDashboard => 'Tableau de bord d’exemple';

  @override
  String get openSampleWeeklyRecap => 'Ouvrir le bilan hebdomadaire d’exemple';

  @override
  String get welcomeTitle => 'Bienvenue dans OpenGlucose';

  @override
  String get welcomeBody =>
      'Suivez votre taux de glucose avec une app open source qui privilégie le stockage local. Elle est conçue pour le bien-être, le sport et l’expérimentation personnelle. Ce n’est pas un dispositif médical.';

  @override
  String get storedLocallyTitle => 'Stockage local par défaut';

  @override
  String get storedLocallyBody =>
      'L’historique est enregistré sur cet appareil. Vous choisissez d’exporter des données ou d’activer les intégrations et les fonctions d’IA.';

  @override
  String get openSourceTitle => 'Open source et personnalisable';

  @override
  String get openSourceBody =>
      'Sous licence MIT. Examinez le code, enrichissez-le et adaptez-le à vos besoins.';

  @override
  String get wellnessDisclaimer =>
      'OpenGlucose est destiné au bien-être. Vérifiez les valeurs avec l’app du fabricant et consultez un médecin avant toute décision médicale. Ne l’utilisez jamais pour le dosage, les soins ou les urgences.';

  @override
  String get howItWorksTitle => 'Fonctionnement';

  @override
  String get howItWorksBody =>
      'Connectez un capteur compatible via Bluetooth. OpenGlucose affiche chaque mesure dès sa réception.';

  @override
  String get applySensorTitle => 'Poser le capteur';

  @override
  String get applySensorBody =>
      'Suivez les instructions fournies avec votre capteur.';

  @override
  String get warmupTitle => 'Préchauffage du capteur';

  @override
  String get warmupBody =>
      'Certains capteurs nécessitent un temps de préchauffage avant la première mesure.';

  @override
  String get readingEveryMinuteTitle => 'Mesures en direct';

  @override
  String get readingEveryMinuteBody =>
      'Votre capteur détermine la fréquence des mesures.';

  @override
  String get targetRangeTitle => 'Définir votre plage de référence';

  @override
  String get targetRangeBody =>
      'Le graphique et l’onglet Tendances utilisent cette plage. Vous pouvez la modifier à tout moment dans les réglages.';

  @override
  String get targetRangeHint =>
      'La plage d’affichage par défaut est de 70 à 120 mg/dL (3,9 à 6,7 mmol/L).';

  @override
  String get readyTitle => 'Tout est prêt';

  @override
  String get readyBody =>
      'Gardez votre capteur à proximité. Dans les résultats Bluetooth, choisissez « Connecter » à côté d’un capteur compatible.';

  @override
  String get turnOnBluetoothTitle => 'Activer le Bluetooth';

  @override
  String get turnOnBluetoothBody =>
      'Gardez votre téléphone près du capteur pendant le jumelage.';

  @override
  String get watchItComeAliveTitle => 'Suivre les mesures en direct';

  @override
  String get watchItComeAliveBody =>
      'Le graphique se met à jour à chaque nouvelle mesure.';

  @override
  String get connectMySensor => 'Connecter mon capteur';

  @override
  String get lifeRemainingUnavailable => 'Durée de vie restante indisponible';

  @override
  String get sensorExpired => 'Capteur expiré';

  @override
  String hoursLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'heures restantes',
      one: 'heure restante',
    );
    return '$count $_temp0';
  }

  @override
  String daysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'jours restants',
      one: 'jour restant',
    );
    return '$count $_temp0';
  }

  @override
  String get minutesShort => 'min';

  @override
  String get waitingForFirstReading => 'En attente de la première mesure';

  @override
  String get warmingUp => 'Préchauffage en cours';

  @override
  String get warmupComplete => 'Préchauffage terminé';

  @override
  String get warmup => 'Préchauffage';

  @override
  String get waiting => 'En attente';

  @override
  String get notSyncedYet => 'Pas encore synchronisé';

  @override
  String get syncedJustNow => 'Synchronisation à l’instant';

  @override
  String syncedMinutesAgo(int count) {
    return 'Synchronisé il y a $count min';
  }

  @override
  String syncedHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'heures',
      one: 'heure',
    );
    return 'Synchronisé il y a $count $_temp0';
  }

  @override
  String syncedDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'jours',
      one: 'jour',
    );
    return 'Synchronisé il y a $count $_temp0';
  }

  @override
  String get stageError => 'Erreur';

  @override
  String get stageDisconnected => 'Déconnecté';

  @override
  String get stageReconnecting => 'Reconnexion';

  @override
  String get stageSettingUp => 'Configuration';

  @override
  String get stageConnected => 'Connecté';

  @override
  String get stageConnecting => 'Connexion';

  @override
  String get stageLive => 'En direct';

  @override
  String get attentionNeeded => 'Attention requise';

  @override
  String updatedAt(String time) {
    return 'Mise à jour à $time';
  }

  @override
  String get openAppToViewGlucose =>
      'Ouvrez l’app pour voir votre taux de glucose';

  @override
  String get sensorFirstDayHint => 'Premier jour · les valeurs peuvent varier';

  @override
  String get sensorWarmingUp => 'Préchauffage du capteur en cours';

  @override
  String get waitingForSensor => 'En attente du capteur';

  @override
  String get waitingForGlucoseUpdate =>
      'En attente d’une nouvelle mesure de glucose';

  @override
  String get unverifiedSensorReading =>
      'Dernière mesure non vérifiée. Nouvel essai automatique.';

  @override
  String get sensorReportedFault => 'Le capteur signale un défaut';

  @override
  String get stale => 'Données anciennes';

  @override
  String get glucoseUnavailable => 'Taux de glucose indisponible';

  @override
  String get warmupWaitingUnit => 'en attente de la première mesure';

  @override
  String get scanFailed =>
      'La recherche de capteurs a échoué. Vérifiez le Bluetooth et réessayez.';

  @override
  String get sensorConnectionFailed =>
      'Connexion au capteur impossible. Vérifiez le Bluetooth, gardez le téléphone près du capteur et réessayez.';

  @override
  String get sensorRefreshFailed =>
      'Actualisation des données du capteur impossible. Gardez le téléphone près du capteur et réessayez.';

  @override
  String get sensorSyncFailed =>
      'Synchronisation des données du capteur impossible. Gardez le téléphone près du capteur et réessayez.';

  @override
  String get sensorHistoryRefreshFailed =>
      'Mise à jour de l’historique du capteur impossible. Gardez le téléphone près du capteur et réessayez.';

  @override
  String get sensorDetailsFailed =>
      'Impossible de charger les détails du capteur. Réessayez.';

  @override
  String get sensorMoveCheckFailed =>
      'Impossible de vérifier si le capteur peut être déjumelé. Vérifiez les réglages Bluetooth avant de réessayer.';

  @override
  String get sensorMoveStopped =>
      'Le déjumelage s’est arrêté. Ne réessayez pas. Vérifiez l’état du capteur dans les réglages.';

  @override
  String get sessionCleanupFailed =>
      'Le capteur est déconnecté, mais l’app n’a pas pu terminer le nettoyage local. Vérifiez les réglages avant de réessayer.';

  @override
  String get localHistoryFailed =>
      'Impossible de mettre à jour l’historique local du capteur. Réessayez.';

  @override
  String get clearSelectionFailed =>
      'Impossible de retirer le capteur sélectionné en toute sécurité. Réessayez.';

  @override
  String get clearSensorMoveFailed =>
      'Impossible d’effacer l’état du déjumelage. Vérifiez les réglages avant de continuer.';

  @override
  String get lockPrivacyFailed =>
      'Impossible de modifier les réglages de confidentialité de l’écran verrouillé. Les valeurs sensibles restent masquées.';

  @override
  String get lockDisplayFailed =>
      'Impossible de mettre à jour l’affichage de l’écran verrouillé. Les valeurs sensibles restent masquées.';

  @override
  String get saveSelectionFailed =>
      'Impossible d’enregistrer ce capteur sur le téléphone. Gardez l’app ouverte et réessayez.';

  @override
  String get saveSensorHistoryFailed =>
      'Impossible d’enregistrer les dernières données du capteur sur ce téléphone. L’app réessaiera.';

  @override
  String get clearLockStateFailed =>
      'Impossible d’effacer l’état privé de l’écran verrouillé. Réessayez dans les réglages.';

  @override
  String get appActionFailed =>
      'L’app n’a pas pu effectuer cette action. Réessayez.';

  @override
  String get moveAndroidOnly =>
      'OpenGlucose ne peut pas déjumeler de capteur sur cet appareil.';

  @override
  String get moveConnectFirst =>
      'Connectez-vous au capteur avant de le déjumeler.';

  @override
  String get moveUnauthenticated =>
      'La connexion au capteur n’est pas authentifiée.';

  @override
  String get moveNoLocalBond =>
      'Le jumelage actif du capteur ne correspond pas à cet appareil.';

  @override
  String get moveBondUnconfirmed =>
      'Android n’a pas pu confirmer le jumelage du capteur.';

  @override
  String get moveUnsupported =>
      'Ce capteur ne permet pas de supprimer le jumelage dans OpenGlucose.';

  @override
  String get moveCodeRequired =>
      'Ce capteur exige un code d’autorisation dont l’app ne dispose pas.';

  @override
  String get moveFeatureChanged =>
      'Les options de déjumelage du capteur ont changé. Rouvrez les réglages et vérifiez-les.';

  @override
  String get moveSaveFailed =>
      'L’app n’a pas pu enregistrer l’état du déjumelage. Ne réessayez pas.';

  @override
  String get moveRejected => 'Le capteur a refusé la demande de déjumelage.';

  @override
  String get moveDisconnectUnconfirmed =>
      'Le capteur a accepté la demande, mais la déconnexion n’a pas été confirmée. Ne réessayez pas.';

  @override
  String get moveOldBondRemains =>
      'Le capteur a accepté la demande, mais Android conserve l’ancien jumelage. Oubliez le capteur dans les réglages Bluetooth d’Android. Ne réessayez pas.';

  @override
  String get interruptedMoveUnknown =>
      'La réponse du capteur est inconnue. Ne vous reconnectez pas, n’oubliez pas le capteur dans les réglages Bluetooth, ne vous déconnectez pas et ne réessayez pas. Contactez l’assistance.';

  @override
  String get interruptedMoveAccepted =>
      'Le capteur a accepté la demande de déjumelage. Ne réessayez pas. Vérifiez les réglages Bluetooth et terminez le déjumelage dans OpenGlucose.';

  @override
  String get interruptedMoveReview =>
      'Vérifiez l’état du jumelage dans les réglages Bluetooth. Ne réessayez pas.';

  @override
  String timeframeMinutesShort(int minutes) {
    return '$minutes min';
  }

  @override
  String get bluetoothPermissionRequired =>
      'OpenGlucose a besoin d’accéder au Bluetooth. Dans les réglages du téléphone, autorisez l’app à utiliser le Bluetooth et à accéder aux appareils à proximité si elle le demande. Sur certains téléphones, la recherche nécessite aussi d’autoriser et d’activer la localisation. Réessayez ensuite.';

  @override
  String get bluetoothOff =>
      'Le Bluetooth est désactivé. Activez-le dans les réglages rapides ou les paramètres du téléphone, puis relancez la recherche.';

  @override
  String get bluetoothUnavailable =>
      'Le Bluetooth est actuellement indisponible sur ce téléphone. Redémarrez le Bluetooth ou le téléphone, puis réessayez.';

  @override
  String get pairingRejected =>
      'Le téléphone n’a pas terminé le jumelage. Gardez-le à proximité et acceptez la demande de jumelage. Si ce capteur est déjà jumelé ou connecté à un autre téléphone, interrompez cette connexion avant de réessayer. Ne réinitialisez pas un capteur actif.';

  @override
  String get pairingTimedOut =>
      'Le délai de jumelage est écoulé. Gardez le téléphone à proximité et acceptez la demande de jumelage du système. Si un autre téléphone utilise ce capteur, interrompez cette connexion avant de réessayer.';

  @override
  String get sensorPossiblyInUse =>
      'Le capteur est devenu indisponible pendant la configuration. Il est peut-être hors de portée, ou déjà jumelé ou connecté à un autre téléphone. Gardez-le à proximité et interrompez l’autre connexion, le cas échéant, avant de réessayer. Ne réinitialisez pas un capteur actif.';

  @override
  String get sensorDisconnected =>
      'Le capteur s’est déconnecté. Rapprochez cet appareil du capteur pour le mettre à portée Bluetooth.';

  @override
  String get bluetoothSetupTimedOut =>
      'Le délai de configuration du Bluetooth est écoulé. Rapprochez cet appareil du capteur pour le mettre à portée Bluetooth.';

  @override
  String get bluetoothSetupFailed =>
      'Impossible de terminer la configuration du Bluetooth. Redémarrez le Bluetooth et réessayez.';

  @override
  String get appPurpose =>
      'OpenGlucose est un logiciel de bien-être à titre informatif. Ce n’est pas un dispositif médical. Ne l’utilisez pas pour établir un diagnostic, déterminer une dose de médicament ou d’insuline, prendre une décision thérapeutique ou assurer une surveillance en cas d’urgence.';

  @override
  String get unit => 'Unité';

  @override
  String get chartStyle => 'Style du graphique';

  @override
  String get chartLineHint =>
      'Les lignes relient les mesures dans l’onglet Maintenant et les archives, et les médianes dans Tendances.';

  @override
  String get chartDotsHint =>
      'Les points indiquent les mesures dans l’onglet Maintenant et les archives, et les médianes dans Tendances. Choisissez une période plus courte pour voir plus de détails.';

  @override
  String get chartCandlesHint =>
      'Dans l’onglet Maintenant et les archives, les bougies creuses indiquent une hausse et les bougies pleines une baisse. Les mèches indiquent le minimum et le maximum. L’onglet Tendances affiche les médianes et la dispersion.';

  @override
  String get targetLow => 'Limite basse (mg/dL)';

  @override
  String get targetHigh => 'Limite haute (mg/dL)';

  @override
  String get targetRangeInvalid =>
      'Saisissez deux limites positives. La limite haute doit dépasser la limite basse.';

  @override
  String get line => 'Ligne';

  @override
  String get dots => 'Points';

  @override
  String get candles => 'Bougies';

  @override
  String get preferencesSection => 'Préférences';

  @override
  String get dataAndIntegrationsSection => 'Données et intégrations';

  @override
  String get appSection => 'App';

  @override
  String archivedSensorsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'anciens capteurs',
      one: 'ancien capteur',
    );
    return '$count $_temp0';
  }

  @override
  String get aiAndModels => 'IA et modèles';

  @override
  String get noActiveSensor => 'Aucun capteur actif';

  @override
  String get previousDataStaysOnThisPhone =>
      'Vos données précédentes restent sur ce téléphone.';

  @override
  String get inactiveSensorExpired =>
      'Votre dernier capteur a expiré. Vos mesures précédentes sont toujours disponibles. Connectez un nouveau capteur pour reprendre le suivi en direct.';

  @override
  String get inactiveSensorReplaced =>
      'Votre ancien capteur a été remplacé. Ses mesures sont toujours disponibles. Connectez votre nouveau capteur pour reprendre le suivi en direct.';

  @override
  String get inactiveSensorDisconnected =>
      'Aucun capteur n’est actif. Vos mesures précédentes sont toujours disponibles. Connectez un capteur pour reprendre le suivi en direct.';

  @override
  String get inactiveSensorWelcome =>
      'Suivez votre glucose à votre façon. Connectez votre capteur pour voir vos mesures et tendances en direct.';

  @override
  String get bluetoothOffTitle => 'Bluetooth désactivé';

  @override
  String get bluetoothPermissionTitle => 'Accès au Bluetooth requis';

  @override
  String get bluetoothUnavailableTitle => 'Bluetooth indisponible';

  @override
  String get scanSensorsFailedTitle => 'Impossible de rechercher des capteurs';

  @override
  String get scanSensorHelp =>
      'Vérifiez le Bluetooth, gardez le capteur à proximité et réessayez.';

  @override
  String get scanSensorHelpShort =>
      'Vérifiez le Bluetooth et relancez la recherche.';

  @override
  String get yourGlucoseHistory => 'Historique de vos mesures de glucose';

  @override
  String get firstReading => 'Première mesure';

  @override
  String get latestReading => 'Dernière mesure';

  @override
  String get storedSessions => 'Sessions enregistrées';

  @override
  String get historySessionSeparation =>
      'Dans les archives, chaque capteur a son propre graphique. Les mesures de sessions différentes ne sont jamais reliées par une même ligne.';

  @override
  String get demoDataWarning => 'DÉMONSTRATION — VALEURS DE GLUCOSE FICTIVES';

  @override
  String lastAt(String time) {
    return 'dernière à $time';
  }

  @override
  String get failedToStart =>
      'Impossible de démarrer OpenGlucose. Veuillez réessayer.';

  @override
  String get sensorHistoryRecovery =>
      'OpenGlucose s’est arrêté pour protéger l’historique enregistré de vos capteurs. Gardez l’app installée et n’effacez pas ses données. Réessayez. Si ce message réapparaît, contactez l’assistance sans communiquer vos mesures.';

  @override
  String counter(int count) {
    return 'Compteur : $count';
  }

  @override
  String get demoTransport => 'Transport de démonstration';

  @override
  String get reviewInterruptedSensorMove => 'Terminer le déjumelage';

  @override
  String get interruptedSensorMoveReview =>
      'Dans les réglages Bluetooth, attendez que le capteur soit déconnecté. S’il est encore jumelé, oubliez-le dans ces réglages. Continuez uniquement après la suppression du jumelage. OpenGlucose effacera l’avertissement sans contacter le capteur.';

  @override
  String get interruptedSelectedSensorMoveReview =>
      'Dans les réglages Bluetooth, attendez que le capteur soit déconnecté. S’il est encore jumelé, oubliez-le dans ces réglages. Continuez uniquement après la suppression du jumelage. OpenGlucose archivera cette session et effacera l’avertissement sans contacter le capteur.';

  @override
  String get checkedBluetooth => 'J’ai vérifié le Bluetooth';

  @override
  String get interruptedSensorMoveCouldNotClear =>
      'Impossible de terminer le déjumelage dans OpenGlucose.';

  @override
  String get sensorNoLongerActive => 'Ce capteur n’est plus actif';

  @override
  String get inactiveSensorSettingsDescription =>
      'Revenez aux réglages pour consulter les archives des capteurs ou connecter un autre capteur.';

  @override
  String get backToSettings => 'Retour aux réglages';

  @override
  String get sensorArchiveEmpty =>
      'Vos anciens capteurs apparaîtront ici après leur expiration ou leur remplacement.';

  @override
  String get previousSensor => 'Capteur précédent';

  @override
  String archiveSessionSummary(String reason, String readings, String date) {
    return '$reason · $readings$date';
  }

  @override
  String archiveHistoryOnly(String reason) {
    return '$reason · historique uniquement, hors connexion';
  }

  @override
  String get readings => 'Mesures';

  @override
  String get started => 'Début';

  @override
  String get ended => 'Fin';

  @override
  String get recapThisSensor => 'Bilan de ce capteur';

  @override
  String get exportData => 'Exporter les données';

  @override
  String get exportRawReadings => 'Exporter les mesures brutes';

  @override
  String get exportCurrentSensorData => 'Mesures du capteur actuel';

  @override
  String get currentSensorExportPreview =>
      'Valeurs d’origine, sans ajustement d’affichage ni lissage.';

  @override
  String get exportArchivedSensorData => 'Mesures archivées';

  @override
  String storedGlucoseReadings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'mesures de glucose',
      one: 'mesure de glucose',
    );
    return '$count $_temp0';
  }

  @override
  String hiddenWarmupDisclosure(int count) {
    return '$count pendant le préchauffage';
  }

  @override
  String get dateRangeUnavailable => 'Période indisponible';

  @override
  String get includedInFile => 'Détails du fichier';

  @override
  String get exportIncludesGlucose =>
      '• Valeurs de glucose en mg/dL et en mmol/L';

  @override
  String get exportIncludesTiming =>
      '• Heure de la mesure, source et minute du capteur';

  @override
  String get exportIncludesQuality =>
      '• Données brutes de qualité et statut provisoire';

  @override
  String get exportIncludesArchive =>
      '• Motif d’archivage et horaires de la session';

  @override
  String get exportIncludesSession =>
      '• Début de la session et heure de la dernière mesure';

  @override
  String get exportIncludeActivities => 'Inclure les activités dans le CSV';

  @override
  String get reviewRecentRises => 'Examiner les hausses récentes';

  @override
  String get exportPersonalActivities =>
      'Inclure les activités de Santé d’Apple et du Journal dans mon CSV';

  @override
  String get exportPersonalCsvDetails =>
      'Heures, types et données nutritionnelles uniquement. Pour une copie locale, choisissez « Sur mon iPhone » ou « Sur mon iPad » dans Fichiers.';

  @override
  String get exportSaveCsvToFiles => 'Enregistrer le CSV dans Fichiers';

  @override
  String get exportSavingCsv => 'Enregistrement du CSV…';

  @override
  String get exportActivityDetails =>
      'Horaires, types et apports nutritionnels du Journal et des apps de santé. Sans noms ni texte des notes.';

  @override
  String get exportActivitiesChanged =>
      'Les activités ont changé. Vérifiez à nouveau l’export.';

  @override
  String get exportExcludesIdentity =>
      'Sans identifiant du capteur ni de l’appareil';

  @override
  String shareFormat(String format) {
    return 'Partager au format $format';
  }

  @override
  String get archivedSensorExportPreparing => 'Préparation de l’export…';

  @override
  String get archivedSensorExportSharing => 'Partage de l’export…';

  @override
  String get archivedSensorExportFinishing => 'Finalisation de l’export…';

  @override
  String get sensorExportFailed => 'Échec de l’export.';

  @override
  String get archiveReasonExpired => 'Expiré';

  @override
  String get archiveReasonReplaced => 'Remplacé';

  @override
  String get archiveReasonDisconnected => 'Déconnecté';

  @override
  String get storedInMacAppContainer =>
      'Stockage dans le conteneur de l’app sur ce Mac';

  @override
  String get storedOnDevice => 'Stockage sur cet appareil';

  @override
  String get localDataMacDescription =>
      'L’app enregistre l’identité du capteur et l’historique des mesures de glucose sur ce Mac. L’exclusion des sauvegardes n’a pas été vérifiée pour cette préversion. Vérifiez les réglages de sauvegarde de ce Mac.';

  @override
  String get localDataDeviceDescription =>
      'L’app enregistre l’identité du capteur et l’historique des mesures de glucose sur cet appareil et exclut ces données des sauvegardes.';

  @override
  String get noOpenGlucoseCloud => 'Aucun stockage en ligne par OpenGlucose';

  @override
  String get noOpenGlucoseCloudDescription =>
      'Vous contrôlez les intégrations et les exports de fichiers. Les activités sont incluses uniquement si vous cochez cette option pour chaque CSV.';

  @override
  String appVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutAppDescription =>
      'Une app de bien-être open source qui privilégie le stockage local pour consulter vos propres mesures de glucose. OpenGlucose n’est pas un dispositif médical et ne fournit ni diagnostic ni conseil thérapeutique.';

  @override
  String get referenceRange => 'Plage de référence';

  @override
  String get referenceLow => 'Limite basse';

  @override
  String get referenceHigh => 'Limite haute';

  @override
  String get referenceReset => 'Valeurs par défaut';

  @override
  String get displaySaveError =>
      'Impossible d’enregistrer les réglages d’affichage. Réessayez.';

  @override
  String get sampleDisplayNote =>
      'Les modifications des unités, de la plage et du style du graphique ne s’appliquent qu’à cet exemple.';

  @override
  String get displaySettings => 'Réglages d’affichage';

  @override
  String get targetLowMgdl => 'Limite basse (mg/dL)';

  @override
  String get targetHighMgdl => 'Limite haute (mg/dL)';

  @override
  String get reviewSelectedInterruptedMove => 'Vérifier le déjumelage';

  @override
  String get removeAllSensorPhoneBonds =>
      'Supprimer tous les jumelages du capteur ?';

  @override
  String get moveSensorToAnotherPhoneQuestion => 'Déjumeler le capteur ?';

  @override
  String get removeAllSensorPhoneBondsDescription =>
      'Ce capteur ne permet pas de supprimer un seul jumelage Bluetooth LE. Il supprimera tous ses jumelages, avec cet appareil et tous les autres, puis se déconnectera. La session du capteur continuera. Gardez le capteur à proximité. En cas d’erreur, ne réessayez pas.';

  @override
  String get moveSensorToAnotherPhoneDescription =>
      'Le capteur se déconnectera et le jumelage sera supprimé du capteur et de cet appareil Android. La session du capteur continuera. Gardez le capteur à proximité. En cas d’erreur, ne réessayez pas.';

  @override
  String get moveSensor => 'Déjumeler le capteur';

  @override
  String get sensorReadyToPairAnotherPhone =>
      'Prêt à jumeler sur le nouvel appareil';

  @override
  String get sensorCannotMoveSafely =>
      'OpenGlucose ne peut pas déjumeler ce capteur en toute sécurité.';

  @override
  String get sensorTransferStopped =>
      'Le déjumelage s’est arrêté. Ne réessayez pas.';

  @override
  String get developer => 'Développement';

  @override
  String get mockScenario => 'Scénario de simulation';

  @override
  String get simulatedSensorState => 'État simulé du capteur';

  @override
  String get engineeringControls => 'Réglages techniques';

  @override
  String get engineeringControlsDescription =>
      'Corrections avancées pour le diagnostic et la résolution des problèmes de données du capteur.';

  @override
  String get calibrationScale => 'Facteur d’étalonnage';

  @override
  String get calibrationOffset => 'Décalage d’étalonnage';

  @override
  String get cropFirstSamples => 'Exclure les N premiers échantillons';

  @override
  String get engineeringValuesInvalid =>
      'Saisissez des valeurs de correction technique valides.';

  @override
  String get engineeringSettingsSaved => 'Réglages techniques enregistrés.';

  @override
  String get saveEngineeringSettings => 'Enregistrer les réglages techniques';

  @override
  String get clearActiveSensorCache => 'Vider le cache du capteur actif';

  @override
  String get clearActiveSensorCacheDescription =>
      'Seul le cache local du capteur actif est effacé. Les archives des capteurs sont conservées et les mesures disponibles peuvent être téléchargées à nouveau depuis le capteur.';

  @override
  String get metadata => 'Métadonnées';

  @override
  String get diagnostics => 'Diagnostics';

  @override
  String get noDiagnosticsLoaded => 'Aucun diagnostic chargé pour le moment.';

  @override
  String get calibrations => 'Étalonnages';

  @override
  String get noCalibrationEntries => 'Aucune donnée d’étalonnage chargée.';

  @override
  String get logs => 'Journaux';

  @override
  String get noLogs => 'Aucun journal pour le moment.';

  @override
  String get clearActiveSensorCacheQuestion =>
      'Vider le cache du capteur actif ?';

  @override
  String get clearActiveSensorCacheReview =>
      'Seul l’historique du capteur actif mis en cache sur cet appareil sera effacé. Les capteurs archivés seront conservés et les mesures disponibles pourront être téléchargées à nouveau.';

  @override
  String get clearCache => 'Vider le cache';

  @override
  String get activeSensorCacheCleared => 'Cache du capteur actif vidé.';

  @override
  String get noActiveSensorCacheCleared =>
      'Aucun cache de capteur actif n’a été vidé.';

  @override
  String timeframeHoursShort(int hours) {
    return '$hours h';
  }

  @override
  String timeframeDaysShort(int days) {
    return '$days j';
  }

  @override
  String get timeframeAll => 'Tout';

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
      'Observations destinées à l’expérimentation personnelle, sans valeur médicale.';

  @override
  String get timeInRange => 'Temps dans la plage';

  @override
  String get trendsReadingsInRange => 'Mesures dans la plage';

  @override
  String get belowAbove => 'En dessous / au-dessus';

  @override
  String get belowAboveRange => 'Sous la plage / au-dessus';

  @override
  String get average => 'Moyenne';

  @override
  String get variabilityCv => 'Variabilité (CV)';

  @override
  String get estimatedGmi => 'GMI estimé';

  @override
  String get spikes => 'Pics';

  @override
  String get unavailable => 'Indisponible';

  @override
  String timeInRangeExplanation(String low, String high) {
    return 'Proportion des mesures comprises entre $low et $high.';
  }

  @override
  String get belowAboveExplanation =>
      'Fréquence des mesures sous la limite basse ou au-dessus de la limite haute.';

  @override
  String get averageExplanation =>
      'Moyenne de toutes les mesures sur cette période.';

  @override
  String variabilityExplanation(String standardDeviation) {
    return 'Dispersion des mesures autour de la moyenne (écart-type : $standardDeviation). Une valeur plus faible indique des mesures plus stables.';
  }

  @override
  String get estimatedGmiExplanation =>
      'Indicateur approximatif calculé à partir du taux de glucose moyen sur 14 jours. Ce n’est pas un résultat de laboratoire.';

  @override
  String spikesExplanation(String high) {
    return 'Nombre de fois où les mesures ont franchi le seuil de $high à la hausse.';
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
      other: '$readingCount mesures',
      one: '$readingCount mesure',
      zero: 'Aucune mesure',
    );
    String _temp1 = intl.Intl.pluralLogic(
      activeDays,
      locale: localeName,
      other: '$activeDays jours',
      one: '$activeDays jour',
      zero: '0 jour',
    );
    String _temp2 = intl.Intl.pluralLogic(
      minimumActiveDays,
      locale: localeName,
      other: '$minimumActiveDays jours',
      one: '$minimumActiveDays jour',
    );
    return 'Pas encore assez de mesures sur cette période ($timeframe). $_temp0 sur $_temp1. Les tendances récurrentes s’affichent à partir de $minimumReadings mesures réparties sur au moins $_temp2.';
  }

  @override
  String get samplePreviewTitle => 'Découvrir OpenGlucose';

  @override
  String get samplePreviewDescription =>
      'Cet aperçu privé est généré en mémoire. Il ne permet ni connexion, ni export, ni notification. Ses données ne peuvent pas se mélanger à vos mesures de glucose réelles.';

  @override
  String get glucoseHistory => 'Historique du glucose';

  @override
  String get sampleBadge => 'EXEMPLE';

  @override
  String get sampleWeeklyRecap => 'Bilan hebdomadaire d’exemple';

  @override
  String get sensorLifecycle => 'Cycle de vie du capteur';

  @override
  String get sensorLifecycleUnknownBody =>
      'L’heure de démarrage du capteur ou la durée de port prévue est indisponible.';

  @override
  String get active => 'Actif';

  @override
  String get expiringSoon => 'Expire bientôt';

  @override
  String get expired => 'Expiré';

  @override
  String get lifeUsed => 'utilisés';

  @override
  String warmupTimeLeft(int minutes) {
    return 'Encore $minutes min';
  }

  @override
  String get sensorAge => 'Âge du capteur';

  @override
  String get timeRemaining => 'Temps restant';

  @override
  String get totalLife => 'Durée de vie totale';

  @override
  String sensorTotalLife(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'jours',
      one: 'jour',
    );
    return '$days $_temp0';
  }

  @override
  String get lastSync => 'Dernière synchronisation';

  @override
  String get notYet => 'Pas encore';

  @override
  String get justNow => 'À l’instant';

  @override
  String minutesAgo(int count) {
    return 'Il y a $count min';
  }

  @override
  String hoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'heures',
      one: 'heure',
    );
    return 'Il y a $count $_temp0';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'jours',
      one: 'jour',
    );
    return 'Il y a $count $_temp0';
  }

  @override
  String get sensorWarmupLifecycleBanner =>
      'Gardez votre appareil à proximité du capteur pendant le préchauffage.';

  @override
  String sensorExpiringSoonBanner(String remaining) {
    return 'Ce capteur expire dans $remaining. Préparez un capteur de rechange pour ne manquer aucune mesure.';
  }

  @override
  String get sensorExpiredDetails =>
      'La session de ce capteur est terminée. Vos mesures précédentes sont enregistrées dans l’historique.';

  @override
  String get lastReadingPreservedBelow =>
      'La dernière mesure reste visible ci-dessous.';

  @override
  String lastReadingAndHistoryPreserved(String time) {
    return 'Dernière mesure : $time. Votre historique est conservé.';
  }

  @override
  String get nextSteps => 'Étapes suivantes';

  @override
  String get replaceExpiredSensorStep => 'Retirez et jetez le capteur expiré.';

  @override
  String get applyReplacementSensorStep =>
      'Suivez les instructions de votre capteur de rechange.';

  @override
  String get startNewSensorSessionStep =>
      'Appuyez ci-dessous pour démarrer une nouvelle session.';

  @override
  String get replaceSensor => 'Remplacer le capteur';

  @override
  String get weeklyRecapDescription =>
      'Tendances et observations des 7 derniers jours à des fins d’expérimentation personnelle. Ceci ne constitue pas un avis médical.';

  @override
  String get weeklyOverviewTitle => 'La semaine en un coup d’œil';

  @override
  String weeklyOverviewSubtitle(int activeDays, int readingCount) {
    String _temp0 = intl.Intl.pluralLogic(
      readingCount,
      locale: localeName,
      other: '$readingCount mesures',
      one: '$readingCount mesure',
    );
    return 'Jours avec mesures : $activeDays sur 7 · $_temp0.';
  }

  @override
  String get belowAboveRangeExplanation =>
      'Proportion des mesures sous la limite basse et au-dessus de la limite haute.';

  @override
  String get weeklyAverageExplanation =>
      'Moyenne de toutes les mesures de la semaine.';

  @override
  String get lowestHighest => 'Minimum / maximum';

  @override
  String get observedRangeExplanation =>
      'Plage observée au cours de ces sept jours.';

  @override
  String get variabilityExplanationNoSd =>
      'Dispersion des mesures autour de la moyenne. Une valeur plus faible indique des mesures plus stables.';

  @override
  String get dataCoverage => 'Couverture des données';

  @override
  String get dataCoverageDescription =>
      'Quantité de données utilisées pour établir ce bilan.';

  @override
  String get timestampedReadingsExplanation =>
      'Mesures horodatées au cours de ces sept jours.';

  @override
  String get daysRepresented => 'Jours couverts';

  @override
  String get daysRepresentedExplanation =>
      'Jours calendaires avec au moins une mesure.';

  @override
  String get observedSpan => 'Durée observée';

  @override
  String get observedSpanExplanation =>
      'Temps écoulé entre la première et la dernière mesure retenues.';

  @override
  String durationDays(String value) {
    return '$value jours';
  }

  @override
  String durationHours(int value) {
    String _temp0 = intl.Intl.pluralLogic(
      value,
      locale: localeName,
      other: 'heures',
      one: 'heure',
    );
    return '$value $_temp0';
  }

  @override
  String daysOfSeven(int activeDays) {
    return '$activeDays sur 7';
  }

  @override
  String get versusLastWeek => 'Par rapport à la semaine dernière';

  @override
  String get weekOverWeekChange => 'Évolution d’une semaine à l’autre.';

  @override
  String previousWeekComparisonDescription(int readingCount, int activeDays) {
    String _temp0 = intl.Intl.pluralLogic(
      readingCount,
      locale: localeName,
      other: '$readingCount mesures',
      one: '$readingCount mesure',
      zero: 'zéro mesure',
    );
    String _temp1 = intl.Intl.pluralLogic(
      activeDays,
      locale: localeName,
      other: '$activeDays jours',
      one: '$activeDays jour',
      zero: '0 jour',
    );
    return 'La semaine précédente compte $_temp0 sur $_temp1. Les comparaisons ne s’affichent que si les données sont suffisantes pour les deux semaines.';
  }

  @override
  String get versusLastWeekDescription =>
      'Comparaison de cette semaine avec les sept jours précédents.';

  @override
  String get noPriorWeek => 'aucune semaine précédente';

  @override
  String get aboutTheSame => 'peu de changement';

  @override
  String percentagePoints(String value) {
    return '$value pts';
  }

  @override
  String get daysByTimeInRange => 'Jours classés par temps dans la plage';

  @override
  String get daysByTimeInRangeDescription =>
      'Classement selon le temps passé dans la plage.';

  @override
  String get mostInRange => 'Le plus de temps';

  @override
  String get leastInRange => 'Le moins de temps';

  @override
  String weekdayRangeSummary(String day, int percent, String average) {
    return '$day · $percent % dans la plage · moy. $average';
  }

  @override
  String get topSpikes => 'Pics les plus importants';

  @override
  String get topSpikesDescription => 'Plus fortes hausses de la semaine.';

  @override
  String noSpikesThisWeek(String high) {
    return 'Aucune mesure n’a dépassé $high cette semaine.';
  }

  @override
  String spikeRiseExplanation(String amount, String baseline) {
    return 'Hausse de $amount par rapport à la valeur initiale de $baseline.';
  }

  @override
  String get weeklyDailyAveragesTitle => 'Moyennes quotidiennes de la semaine';

  @override
  String get weeklyDailyAveragesDescription =>
      'Moyenne des mesures de chaque jour de cette période de sept jours.';

  @override
  String get notEnoughReadingsYet => 'Pas encore assez de mesures';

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
      other: '$readingCount mesures',
      one: '$readingCount mesure',
      zero: 'zéro mesure',
    );
    String _temp1 = intl.Intl.pluralLogic(
      activeDays,
      locale: localeName,
      other: '$activeDays jours',
      one: '$activeDays jour',
      zero: '0 jour',
    );
    String _temp2 = intl.Intl.pluralLogic(
      minimumActiveDays,
      locale: localeName,
      other: '$minimumActiveDays jours',
      one: '$minimumActiveDays jour',
    );
    return 'Cette période de sept jours compte actuellement $_temp0 sur $_temp1. Il faut au moins $minimumReadings mesures réparties sur $_temp2 pour afficher les tendances récurrentes. Cela évite de présenter un historique trop limité comme une tendance fiable.';
  }

  @override
  String get weeklyRecapDisclaimer =>
      'Ces observations concernent le bien-être et l’expérimentation personnelle. OpenGlucose n’est pas un dispositif médical. Ce bilan ne constitue ni un diagnostic ni un avis médical. Consultez un professionnel qualifié pour toute décision concernant votre santé.';

  @override
  String get aiInsights => 'Analyses par IA';

  @override
  String get aiWellnessPrivacyNotice =>
      'L’IA en ligne est désactivée par défaut. Le test de connexion n’envoie aucune donnée de santé. Les statistiques ne sont transmises que si vous confirmez l’envoi du résumé. Pour le bien-être uniquement.';

  @override
  String get customCloudProvider => 'Fournisseur d’IA en ligne personnalisé';

  @override
  String get advancedSendsAggregatesOffDevice =>
      'Option avancée · envoi de données agrégées hors de l’appareil';

  @override
  String get enableCloudAi => 'Activer l’IA en ligne';

  @override
  String get cloudAiDisabledByDefault =>
      'Désactivée par défaut. Nécessite votre propre clé API.';

  @override
  String get apiBaseUrl => 'URL de base compatible avec OpenAI';

  @override
  String get aiModel => 'Modèle';

  @override
  String get authScheme => 'Méthode d’authentification';

  @override
  String get authSchemeBearer => 'Bearer (compatible OpenAI)';

  @override
  String get authSchemeXApiKey => 'x-api-key';

  @override
  String get apiKeyStoredSecurely => 'Clé API (stockage sécurisé)';

  @override
  String get aiSessionKey => 'Clé API pour cette session';

  @override
  String get aiSessionKeyHint =>
      'Cette version ne peut pas enregistrer les clés dans le trousseau. Saisissez une clé à chaque lancement de l’app.';

  @override
  String get aiSessionKeyActive =>
      'Clé en mémoire. Laissez le champ vide pour la conserver pour ce fournisseur.';

  @override
  String get aiSessionWarning =>
      'Le trousseau est indisponible. OpenGlucose conserve la clé en mémoire jusqu’à ce que vous la supprimiez ou quittiez l’app. Si vous fermez la fenêtre, l’app continue de fonctionner.';

  @override
  String get aiSessionConfirm => 'Utiliser cette clé pour cette session ?';

  @override
  String get aiSessionAccept => 'Utiliser pour cette session';

  @override
  String get aiSessionLocal =>
      'L’enregistrement du fournisseur n’envoie aucune donnée.';

  @override
  String get aiSessionSaved =>
      'Fournisseur enregistré. La clé reste disponible jusqu’à ce que vous quittiez l’app.';

  @override
  String get aiSessionPrivacy =>
      'L’IA en ligne est facultative. Les statistiques ne sont transmises que si vous confirmez l’envoi du résumé. Les mesures individuelles et les notes restent sur ce Mac. Pour le bien-être uniquement.';

  @override
  String get aiSendTitle => 'Envoyer un résumé des dernières 24 heures ?';

  @override
  String get aiSendDetails =>
      'Ce fournisseur reçoit votre clé API pour l’authentification, des statistiques sur votre glucose, le nombre d’événements et la quantité totale de glucides enregistrée. Sa politique de conservation des données s’applique. OpenGlucose enregistre le résultat sur cet appareil.';

  @override
  String get aiSummaryTitle => 'Bilan du glucose sur 24 heures';

  @override
  String get aiSummaryAverage => 'Taux de glucose moyen';

  @override
  String get aiSummaryRange => 'Du minimum au maximum';

  @override
  String get aiSummarySpread => 'Écart-type';

  @override
  String get aiSummaryDisclaimer =>
      'Le fournisseur a sélectionné ces statistiques. OpenGlucose a calculé les valeurs sur cet appareil. À des fins de bien-être uniquement.';

  @override
  String get aiSendAction => 'Envoyer le résumé';

  @override
  String get aiProviderChanged =>
      'Saisissez une nouvelle clé pour le nouveau fournisseur ou la nouvelle méthode d’authentification.';

  @override
  String get aiInvalidProvider =>
      'Saisissez un modèle et une URL HTTPS sans identifiants, paramètres de requête ni fragment. Saisissez votre clé uniquement dans le champ Clé API.';

  @override
  String get aiSaveFailed =>
      'Impossible d’enregistrer les réglages du fournisseur. Réessayez.';

  @override
  String get aiStorageFailed =>
      'Stockage sécurisé indisponible. Déverrouillez votre appareil, puis réessayez.';

  @override
  String get aiMissingCoverage =>
      'Le résumé nécessite au moins 24 mesures couvrant 12 heures au cours des dernières 24 heures. Aucune donnée n’a été envoyée.';

  @override
  String get aiNeedsKey =>
      'Saisissez une clé API pour activer l’IA en ligne pour cette session.';

  @override
  String get apiKeySavedMask => '•••••••• (enregistrée)';

  @override
  String get pasteApiKey => 'Collez votre clé';

  @override
  String get apiKeySavedHint =>
      'Une clé est enregistrée. Laissez ce champ vide pour la conserver.';

  @override
  String get apiKeyPlainTextHint => 'Jamais enregistrée en clair.';

  @override
  String get saveProvider => 'Enregistrer le fournisseur';

  @override
  String get removeKey => 'Supprimer la clé';

  @override
  String get aiGenerateSummary => 'Générer un résumé';

  @override
  String get aiTestConnection => 'Tester la connexion';

  @override
  String get aiTestTitle =>
      'Enregistrer le fournisseur et tester la connexion ?';

  @override
  String get aiTestDetails =>
      'Le fournisseur reçoit votre clé API, le nom du modèle et une demande de répondre « OK ». Aucune donnée de santé n’est envoyée.';

  @override
  String get aiTestAccept => 'Enregistrer et tester';

  @override
  String get aiTesting => 'Test en cours…';

  @override
  String get aiTestPassed => 'Connexion vérifiée.';

  @override
  String get aiTestFailed =>
      'Impossible de vérifier la connexion. Vérifiez les réglages du fournisseur.';

  @override
  String get providerSettingsSaved => 'Enregistré.';

  @override
  String get apiKeyRemoved => 'Clé API supprimée.';

  @override
  String get savingProviderSettings =>
      'Enregistrement des réglages du fournisseur…';

  @override
  String get enableCloudAiBeforeTesting =>
      'Activez l’IA en ligne avant le test.';

  @override
  String get addApiKeyBeforeTesting => 'Saisissez d’abord une clé API.';

  @override
  String get generatingAiInsight => 'Génération en cours…';

  @override
  String get aiDisabledOrNoKey =>
      'L’IA est désactivée ou aucune clé n’est définie.';

  @override
  String generatedAndSaved(String title) {
    return 'Analyse générée et enregistrée : « $title ».';
  }

  @override
  String get couldNotGenerateAiInsight =>
      'Impossible de générer l’analyse par IA.';

  @override
  String get integrations => 'Intégrations';

  @override
  String get integrationsIntro =>
      'Choisissez les données à afficher sur votre graphique et celles à partager avec Santé d’Apple.';

  @override
  String get healthChartTitle => 'Afficher sur le graphique';

  @override
  String get healthChartAppleIntro =>
      'Consultez les dernières 24 heures dans Santé d’Apple. Ouvrez un groupe pour choisir les données une par une.';

  @override
  String get healthChartAllowAll => 'Tout autoriser';

  @override
  String get healthChartTurnOffAll => 'Tout désactiver';

  @override
  String get healthChartPeriods => 'Sommeil et exercices';

  @override
  String get healthChartFoodDrinks => 'Aliments et boissons';

  @override
  String get healthConnect => 'Santé Connect';

  @override
  String get healthConnectSubtitle =>
      'Sommeil, alimentation, entraînements et plus';

  @override
  String get healthConnectIntro =>
      'Affichez votre activité sur le graphique ou partagez vos mesures de glucose avec Santé Connect.';

  @override
  String get healthActivities => 'Activités';

  @override
  String get samsungHealthTitle => 'Samsung Health et Galaxy Watch';

  @override
  String get samsungHealthSetup =>
      'Dans Samsung Health → Paramètres → Santé Connect, autorisez Samsung Health à écrire les données de sommeil et d’exercice. Activez ici « Sommeil » et « Entraînements » pour les voir sur le graphique de l’onglet « Maintenant ».';

  @override
  String get samsungHealthSync =>
      'Balayez vers le bas dans Samsung Health pour synchroniser votre montre, puis actualisez le graphique ici.';

  @override
  String get healthConnectExportTitle => 'Exporter vers Santé Connect';

  @override
  String get healthConnectExportDescription =>
      'Appuyez sur « Synchroniser maintenant » pour partager les mesures de glucose confirmées du capteur et leur horodatage. Samsung Health peut les lire si vous l’autorisez dans Santé Connect.';

  @override
  String get healthConnectEnableFirst =>
      'Activez l’export vers Santé Connect avant de synchroniser.';

  @override
  String get healthConnectGlucoseDenied =>
      'Autorisez l’écriture des mesures de glucose dans Santé Connect, puis réessayez.';

  @override
  String get healthConnectGlucoseFailed =>
      'Impossible de synchroniser les mesures de glucose. Vérifiez Santé Connect et réessayez.';

  @override
  String get wearGlucoseTitle => 'Glucose sur Wear OS';

  @override
  String get wearGlucoseSetup =>
      'Installez OpenGlucose et ajoutez sa complication au cadran. Toutes les montres associées à proximité avec cette complication peuvent afficher chaque mesure de glucose pendant 10 minutes au maximum, même verrouillées ou déconnectées. Les services Google Play peuvent transmettre les mesures via les serveurs de Google.';

  @override
  String get wearGlucoseDisableFailed =>
      'Le partage est arrêté. Il peut reprendre après un redémarrage. Réessayez de le désactiver.';

  @override
  String get wearGlucoseRetryDisable => 'Réessayer de désactiver';

  @override
  String get wearGlucoseUnavailable =>
      'Montre inaccessible. Vérifiez l’app sur la montre et la connexion.';

  @override
  String get wearGlucoseWaiting => 'En attente d’une mesure récente.';

  @override
  String get wearGlucoseFailed =>
      'Impossible d’enregistrer le réglage de votre montre.';

  @override
  String get wearGlucoseSent => 'Envoyé à la montre';

  @override
  String get wearGlucoseRetry => 'Renvoyer';

  @override
  String get healthConnectPermissions =>
      'Désactivez une catégorie pour la retirer du graphique. Android peut regrouper certaines autorisations. Gérez les accès dans Santé Connect.';

  @override
  String get healthConnectOpen => 'Ouvrir Santé Connect';

  @override
  String get healthConnectUnavailable =>
      'Santé Connect est indisponible. Vérifiez si une mise à jour existe ou installez l’app sur un appareil compatible.';

  @override
  String get healthConnectDenied =>
      'Autorisez l’accès dans Santé Connect, puis réessayez.';

  @override
  String get healthConnectReadOnly =>
      'Lecture seule. Gérez cette entrée dans Santé Connect.';

  @override
  String get healthConnectSleepDetail =>
      'Les phases de sommeil espacées de 30 minutes ou moins forment une seule session. Les pauses sont exclues du total. Sans données sur les phases, toute la durée enregistrée est comptée.';

  @override
  String get healthChartDemo =>
      'Les données de santé sont indisponibles avec des mesures de glucose simulées.';

  @override
  String get healthChartRecords => 'Voir les entrées';

  @override
  String get healthChartFood => 'Alimentation et calories';

  @override
  String get healthChartFoodDetail =>
      'Noms des aliments si disponibles, calories, glucides, protéines, lipides, sucres et fibres.';

  @override
  String get healthChartWater => 'Eau';

  @override
  String get healthChartCaffeine => 'Caféine';

  @override
  String get healthChartActiveEnergy => 'Calories actives';

  @override
  String get healthChartBasalEnergy => 'Calories au repos';

  @override
  String get healthChartBasalEstimate =>
      'Santé Connect peut estimer les calories au repos à partir de votre métabolisme de base.';

  @override
  String get healthChartSteps => 'Pas';

  @override
  String get healthChartDistance => 'Distance';

  @override
  String get healthChartWalkingRunning => 'Distance de marche et de course';

  @override
  String get healthChartExerciseTime => 'Minutes d’exercice';

  @override
  String get healthChartFlights => 'Étages montés';

  @override
  String get healthChartHeartRate => 'Fréquence cardiaque';

  @override
  String get healthChartRestingHeartRate => 'Fréquence cardiaque au repos';

  @override
  String get healthChartHrv => 'Variabilité de la fréquence cardiaque';

  @override
  String get healthChartRespiratoryRate => 'Fréquence respiratoire';

  @override
  String get healthChartOxygen => 'Oxygène sanguin';

  @override
  String get healthChartWeight => 'Poids';

  @override
  String get healthChartBodyFat => 'Masse grasse';

  @override
  String get healthChartMindful => 'Pleine conscience';

  @override
  String get healthChartCalories => 'Calories consommées';

  @override
  String get healthChartCarbs => 'Glucides';

  @override
  String get healthChartProtein => 'Protéines';

  @override
  String get healthChartFat => 'Lipides';

  @override
  String get healthChartSugar => 'Sucres';

  @override
  String get healthChartFiber => 'Fibres';

  @override
  String get healthChartDrinks => 'Eau et caféine';

  @override
  String get healthChartActivity => 'Mouvement et énergie';

  @override
  String get healthChartBody => 'Corps et pleine conscience';

  @override
  String get healthChartHourlyTotal => 'Total sur cette période.';

  @override
  String get healthChartHourlyAverage => 'Moyenne sur cette période.';

  @override
  String get healthChartBreathsUnit => 'resp./min';

  @override
  String get healthChartStepUnit => 'pas';

  @override
  String get healthChartFlightUnit => 'étages';

  @override
  String get healthChartMinuteUnit => 'min';

  @override
  String get healthChartBeatUnit => 'bpm';

  @override
  String get healthGlucoseExport => 'Export des mesures de glucose';

  @override
  String get healthChartIntro =>
      'Les données des dernières 24 heures sont actualisées à l’ouverture de l’app, puis toutes les 5 minutes tant qu’elle est active. Elles n’apparaissent pas dans le journal.';

  @override
  String get healthChartSleep => 'Sommeil';

  @override
  String get healthChartWorkout => 'Entraînements';

  @override
  String get healthChartRefreshing => 'Actualisation…';

  @override
  String get healthChartAuthorizing => 'En attente d’autorisation…';

  @override
  String get healthChartAuthorizationTimeout =>
      'Le délai de la demande d’autorisation est écoulé. Vérifiez les autorisations d’accès aux données de santé et réessayez.';

  @override
  String get healthChartRefresh => 'Actualiser le graphique';

  @override
  String get healthChartEmpty =>
      'Aucune donnée accessible sur les dernières 24 heures. Vérifiez vos réglages de partage.';

  @override
  String get healthChartUnavailable =>
      'Santé d’Apple est indisponible sur cet appareil.';

  @override
  String get healthChartFailed =>
      'Échec de l’actualisation. Déverrouillez votre téléphone et réessayez.';

  @override
  String get healthChartSaveFailed =>
      'Impossible d’enregistrer ce choix. Vérifiez les autorisations du système avant de rouvrir l’app.';

  @override
  String get healthChartEventsHidden =>
      'Dans Réglages → Apparence, activez « Afficher les événements sur le graphique » pour voir ces périodes.';

  @override
  String get healthChartReadOnly =>
      'Lecture seule. Gérez cette entrée dans Santé d’Apple.';

  @override
  String get healthChartSleepDetail =>
      'Les phases de sommeil espacées de 30 minutes ou moins forment une seule session. Les pauses et les périodes « Au lit » sont exclues du temps de sommeil.';

  @override
  String get healthChartWorkoutDetail =>
      'Les entraînements aux horaires identiques ne s’affichent qu’une fois. Les autres s’affichent séparément.';

  @override
  String get healthChartPermissions =>
      'Les coches indiquent vos choix pour le graphique. Gérez l’accès en lecture dans l’app Santé.';

  @override
  String get chartMissingReading => 'Aucune mesure à cette heure';

  @override
  String get appleHealthExportDescription =>
      'Activez l’export et appuyez sur « Synchroniser maintenant » pour envoyer à Santé d’Apple les mesures de glucose confirmées du capteur et leur horodatage. Les ajustements d’affichage ne s’appliquent pas. Une nouvelle tentative après une interruption peut créer des doublons.';

  @override
  String get appleHealthOnlyOnIos =>
      'Santé d’Apple est disponible uniquement sur iOS.';

  @override
  String get appleHealthDisabledWithSimulatedData =>
      'L’export vers Santé d’Apple est désactivé lorsque vous utilisez des données de capteur simulées ou fictives.';

  @override
  String get exportToAppleHealth => 'Exporter vers Santé d’Apple';

  @override
  String get neverSynced => 'Jamais synchronisé';

  @override
  String lastSyncedAt(String time) {
    return 'Dernière synchronisation : $time';
  }

  @override
  String get syncNow => 'Synchroniser maintenant';

  @override
  String get appleHealthExportUnavailableInThisMode =>
      'L’export vers Santé d’Apple est indisponible dans ce mode.';

  @override
  String get appleHealthAccessNotGranted =>
      'L’accès à Santé d’Apple n’a pas été autorisé.';

  @override
  String get turnOnAppleHealthBeforeSyncing =>
      'Activez l’export vers Santé d’Apple avant de synchroniser.';

  @override
  String appleHealthSyncedReadings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'mesures synchronisées',
      one: 'mesure synchronisée',
    );
    return '$count $_temp0.';
  }

  @override
  String appleHealthSyncPartial(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'mesures synchronisées',
      one: 'mesure synchronisée',
    );
    return '$count $_temp0, puis export interrompu.';
  }

  @override
  String appleHealthSyncPartialWithReason(int count, String reason) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'mesures synchronisées',
      one: 'mesure synchronisée',
    );
    return '$count $_temp0, puis export interrompu : $reason';
  }

  @override
  String get appleHealthAlreadyUpToDate => 'Déjà à jour.';

  @override
  String get appleHealthExportFailed => 'Échec de l’export.';

  @override
  String get appleHealthSampleRejected =>
      'HealthKit a refusé une mesure de glucose.';

  @override
  String get appleHealthCouldNotSaveSample =>
      'Santé d’Apple n’a pas pu enregistrer une mesure de glucose.';

  @override
  String get appleHealthExportCouldNotComplete =>
      'Impossible de terminer l’export vers Santé d’Apple.';

  @override
  String get appleHealthWritesDisabled =>
      'L’écriture dans Santé d’Apple est désactivée dans ce mode.';

  @override
  String get macosWelcomeTitle => 'OpenGlucose pour Mac';

  @override
  String get macosWelcomeBody =>
      'Explorez les tendances du glucose à partir de mesures d’exemple. Le tableau de bord d’exemple fonctionne sans capteur. La compatibilité dépend du Mac et du micrologiciel du capteur.';

  @override
  String get macosWelcomeContinue => 'Accéder à OpenGlucose';

  @override
  String get macosMenuBarAdjusted => 'Ajusté';

  @override
  String get macosWelcomeSaveFailed =>
      'Impossible d’enregistrer votre choix. Veuillez réessayer.';

  @override
  String get macosPreviewLimitations => 'Limites de macOS';

  @override
  String get macosTransportPreview => 'Bluetooth sur Mac';

  @override
  String get macosTransportPreviewDescription =>
      'La synchronisation a été testée avec un seul Mac et un seul capteur. Les autres configurations restent à vérifier. « Déjumeler le capteur » est une fonction expérimentale. OpenGlucose ne peut pas supprimer le jumelage Bluetooth du système sur le Mac.';

  @override
  String get messageWarmupTitle => 'Préchauffage en cours';

  @override
  String get messageWarmupBody =>
      'Les mesures s’afficheront à la fin du préchauffage du capteur.';

  @override
  String get messageTapReadingTitle => 'Astuce';

  @override
  String get messageTapReadingBody =>
      'Touchez un point du graphique pour voir la mesure et l’heure exactes.';

  @override
  String get scenarioWarmup => 'Préchauffage';

  @override
  String get scenarioActiveNormal => 'Actif — normal';

  @override
  String get scenarioActiveHigh => 'Actif — valeur haute (alerte)';

  @override
  String get scenarioActiveLow => 'Actif — valeur basse (alerte)';

  @override
  String get scenarioRapidRise => 'Hausse rapide';

  @override
  String get scenarioRapidFall => 'Baisse rapide';

  @override
  String get scenarioExpiringSoon => 'Expire bientôt';

  @override
  String get scenarioExpired => 'Expiré';

  @override
  String get scenarioSignalLoss => 'Perte du signal';

  @override
  String get scenarioDisconnected => 'Déconnecté';

  @override
  String get scenarioMultiSensorHistory => 'Historique de plusieurs capteurs';

  @override
  String get scenarioError => 'Erreur';

  @override
  String get scenarioWarmupDescription =>
      'Préchauffage en cours (environ 1 h). Aucune mesure pour le moment.';

  @override
  String get scenarioActiveNormalDescription =>
      'Taux de glucose dans la plage, avec de légères variations.';

  @override
  String get scenarioActiveHighDescription =>
      'Taux de glucose élevé en continu, ce qui déclenche une alerte haute.';

  @override
  String get scenarioActiveLowDescription =>
      'Taux de glucose bas en continu, ce qui déclenche une alerte basse.';

  @override
  String get scenarioRapidRiseDescription =>
      'Hausse rapide du taux de glucose (tendance à la hausse).';

  @override
  String get scenarioRapidFallDescription =>
      'Baisse rapide du taux de glucose (tendance à la baisse).';

  @override
  String get scenarioExpiringSoonDescription =>
      'Il reste quelques heures à ce capteur prévu pour 15 jours.';

  @override
  String get scenarioExpiredDescription => 'Capteur expiré, fin de session.';

  @override
  String get scenarioSignalLossDescription =>
      'Capteur connecté mais signal perdu. Les mesures ne sont plus à jour.';

  @override
  String get scenarioDisconnectedDescription =>
      'Capteur déconnecté, dernières données connues disponibles.';

  @override
  String get scenarioMultiSensorHistoryDescription =>
      'Capteur actuel avec reprise de l’historique du capteur précédent.';

  @override
  String get scenarioErrorDescription =>
      'Erreur bloquante sans données utilisables.';

  @override
  String get glanceNow => 'Maintenant';

  @override
  String get glanceTrends => 'Tendances';

  @override
  String get glanceLog => 'Journal';

  @override
  String get glanceInRange => 'Dans la plage';

  @override
  String get glanceHigh => 'Au-dessus de la plage';

  @override
  String get glanceLow => 'Sous la plage';

  @override
  String get glanceDelayed => 'Mesure en retard';

  @override
  String get glanceUnknownTime => 'Heure indisponible';

  @override
  String get glanceFuture => 'Vérifier l’heure de la mesure';

  @override
  String get glanceHistory => 'Historique';

  @override
  String get glanceDesign => 'Apparence';

  @override
  String get glanceDesignCaption => 'Thème, texte et graphique';

  @override
  String get glanceMode => 'Thème';

  @override
  String get glanceLight => 'Clair';

  @override
  String get glanceDark => 'Sombre';

  @override
  String get glanceSystem => 'Système';

  @override
  String get glanceText => 'Taille du texte';

  @override
  String get glanceStandard => 'Standard';

  @override
  String get glanceLarge => 'Grand';

  @override
  String get glanceLarger => 'Très grand';

  @override
  String get glanceDefaultWindow => 'Période par défaut';

  @override
  String get glanceRangeBand => 'Ombrer la plage de référence';

  @override
  String get glanceRangeColors => 'Couleurs selon le taux de glucose';

  @override
  String get glanceEventColors => 'Couleurs des événements';

  @override
  String get glanceEvents => 'Afficher les événements sur le graphique';

  @override
  String get glanceSaveError =>
      'Impossible d’enregistrer les modifications de l’apparence.';

  @override
  String get glanceAdjusted => 'Ajusté';

  @override
  String get glanceDemo => 'Démo';

  @override
  String get glanceReturn => 'Dernière mesure';

  @override
  String get glanceSteady => 'Stable';

  @override
  String get glanceRising => 'En hausse';

  @override
  String get glanceFalling => 'En baisse';

  @override
  String get glanceSample => 'Données d’exemple';

  @override
  String get glanceReset => 'Réinitialiser l’apparence';

  @override
  String get glanceSyncing => 'Synchronisation';

  @override
  String get chartNoReadings => 'Aucune mesure sur cette période';

  @override
  String get chartMorePeriods => 'Autres périodes';

  @override
  String get chartProvisional => 'Provisoire';

  @override
  String chartEventGroup(int count) {
    return '$count événements';
  }

  @override
  String get peakAtSelection => 'Au moment du pic';

  @override
  String get peakIntervalEndHint =>
      'Pour le sommeil et l’exercice, il s’agit de l’heure de fin.';

  @override
  String get peakUnlabeledRise => 'Hausse sans étiquette';

  @override
  String peakRise(String change, String duration) {
    return '$change en $duration';
  }

  @override
  String peakTimeBefore(String duration) {
    return '$duration avant le pic';
  }

  @override
  String get fastingTitle => 'Jeûne';

  @override
  String get fastingEatingWindow => 'Fenêtre de repas';

  @override
  String fastingElapsed(String duration) {
    return 'Jeûne : $duration';
  }

  @override
  String fastingAbout(String duration) {
    return 'Jeûne : environ $duration';
  }

  @override
  String fastingUpTo(String duration) {
    return 'Jeûne : jusqu’à $duration';
  }

  @override
  String fastingOpens(String time) {
    return 'Manger à partir de $time';
  }

  @override
  String fastingCloses(String time) {
    return 'Manger jusqu’à $time';
  }

  @override
  String get fastingUnknown => 'Notez votre dernier repas';

  @override
  String get fastingLow => 'Sous votre plage';

  @override
  String get fastingLowDetail => 'Minuteur de jeûne masqué';

  @override
  String fastingGoal(String duration) {
    return 'Objectif $duration';
  }

  @override
  String fastingSince(String time) {
    return 'Dernier repas $time';
  }

  @override
  String get fastingGuess => 'Estimé d’après une hausse du glucose';

  @override
  String get fastingReview => 'Pas un repas ? Vérifier la hausse';

  @override
  String get fastingGap =>
      'Certaines mesures manquent. Vous avez peut-être mangé plus récemment.';

  @override
  String get fastingStarts => 'Commence à';

  @override
  String get fastingPossibleMeal => 'Repas possible';

  @override
  String fastingDetect(String limit) {
    return 'Même sous $limit, une hausse nette peut modifier la durée estimée du jeûne. Touchez « ? » pour indiquer si vous avez mangé. Notez les repas sans hausse.';
  }

  @override
  String get fastingSafety =>
      'Le jeûne peut provoquer une baisse du glucose. Parlez-en d’abord à votre médecin si vous prenez un traitement contre le diabète, êtes enceinte ou avez eu un trouble alimentaire.';

  @override
  String get fastingOff => 'Désactivé';

  @override
  String peakAsk(String value) {
    return 'Hausse à $value. Ajouter ce qui s’est passé';
  }

  @override
  String get peakEarlier => '5 minutes plus tôt';

  @override
  String get peakLater => '5 minutes plus tard';

  @override
  String get peakNotFood => 'Je n’ai pas mangé';

  @override
  String get peakNotFoodNote => 'Hausse sans repas';

  @override
  String get peakUndo => 'Annuler';

  @override
  String peakEventAt(String time) {
    return 'Heure de l’événement : $time';
  }

  @override
  String get peakTitle => 'Pic';

  @override
  String peakPosition(int index, int count) {
    return 'Pic $index sur $count';
  }

  @override
  String get peakPrevious => 'Pic précédent';

  @override
  String get peakNext => 'Pic suivant';

  @override
  String get peakEventSaved => 'Événement enregistré dans le journal.';

  @override
  String peakChange(String change, String start, String time) {
    return '$change par rapport à la mesure initiale de $start ($time)';
  }

  @override
  String get journalAddEvent => 'Ajouter un événement';

  @override
  String get mealName => 'Nom du repas';

  @override
  String get mealCarbs => 'Glucides';

  @override
  String get mealCalories => 'Calories';

  @override
  String get mealFieldsOptional => 'Tous les champs sont facultatifs.';

  @override
  String get mealInvalidAmount => 'Saisissez un nombre positif ou nul.';

  @override
  String get mealAddFavorite => 'Ajouter aux repas favoris';

  @override
  String get mealRemoveFavorite => 'Retirer des repas favoris';

  @override
  String get mealFavorite => 'Repas favori';

  @override
  String get journalMeal => 'Repas';

  @override
  String get mealGlucoseTitle => 'Glucose avant et après ce repas';

  @override
  String get mealGlucoseBaseline => '30 min avant · moyenne';

  @override
  String get mealGlucosePeak => '2 h après · maximum';

  @override
  String get mealGlucoseChange => 'Écart par rapport à la moyenne';

  @override
  String get mealGlucoseWaiting => 'Revenez deux heures après ce repas.';

  @override
  String get mealGlucoseInsufficient =>
      'Il manque des mesures confirmées autour de ce repas ou les données présentent une interruption.';

  @override
  String get mealGlucoseCaveat =>
      'La chronologie seule ne permet pas de déterminer la cause d’une variation.';

  @override
  String get mealGlucoseAtPeak => 'Heure du pic';

  @override
  String get mealGlucoseOverlap =>
      'Un autre repas a été enregistré sur cette période.';

  @override
  String get journalExercise => 'Exercice';

  @override
  String get journalSleep => 'Sommeil';

  @override
  String get journalCoffee => 'Café';

  @override
  String get journalMood => 'Humeur';

  @override
  String get journalNote => 'Note';

  @override
  String get journalEvent => 'Événement';

  @override
  String get journalEvents => 'Événements';

  @override
  String get chartWindowEvents => 'Voir les événements de cette période';

  @override
  String get journalDelete => 'Supprimer';

  @override
  String get journalDeleteQuestion => 'Supprimer cet événement ?';

  @override
  String get journalLoadError => 'Impossible d’ouvrir votre journal.';

  @override
  String get journalSaveError =>
      'Impossible d’enregistrer l’événement. Réessayez.';

  @override
  String get journalDeleteError =>
      'Impossible de supprimer l’événement. Réessayez.';

  @override
  String get journalEmpty => 'Aucun événement pour le moment';

  @override
  String get journalStart => 'Début';

  @override
  String get journalEnd => 'Fin';

  @override
  String get journalTime => 'Heure';

  @override
  String get journalInvalidRange => 'La fin doit se situer après le début.';

  @override
  String get journalFuture => 'Choisissez une heure déjà passée.';

  @override
  String get copyPreviousMeal => 'Copier un repas précédent';

  @override
  String get previousMeals => 'Repas précédents';

  @override
  String get mealFavorites => 'Favoris';

  @override
  String get recentMeals => 'Repas récents';

  @override
  String get searchMeals => 'Rechercher un repas';

  @override
  String get noMatchingMeals => 'Aucun repas correspondant';

  @override
  String get noMealsToCopy => 'Aucun repas à copier';

  @override
  String get journalToday => 'Aujourd’hui';

  @override
  String get journalFilter => 'Filtrer par type d’événement';

  @override
  String get journalAllEvents => 'Tous les événements';

  @override
  String get journalSample => 'Exemple uniquement · Modifications temporaires';

  @override
  String get journalMoodPrompt => 'Comment vous sentez-vous ?';

  @override
  String get journalNotePrompt => 'Écrire une note';

  @override
  String get journalInvalidTime =>
      'Cette heure locale n’existe pas. Choisissez une autre heure.';

  @override
  String get trendsProfile => 'Profil quotidien';

  @override
  String get trendsDetails => 'Détails';

  @override
  String get trendsDailyDescription =>
      'Médianes par demi-heure, en heure locale. Les zones ombrées représentent les 50 % et les 90 % centraux des valeurs quotidiennes. Les interruptions indiquent des données manquantes.';

  @override
  String get trendsDayDescription =>
      'Taux de glucose médian par demi-heure sur les dernières 24 heures. Les interruptions indiquent des données manquantes.';

  @override
  String get trendsDayCandlesDescription =>
      'Chaque demi-heure indique la mesure médiane. Les boîtes représentent les 50 % centraux des mesures et les moustaches les 90 % centraux. Les interruptions indiquent des données manquantes.';

  @override
  String get trendsDailyCandlesDescription =>
      'Chaque demi-heure indique la médiane des médianes quotidiennes. Les boîtes représentent les 50 % centraux des médianes quotidiennes et les moustaches les 90 % centraux. Les interruptions indiquent des données manquantes.';

  @override
  String get trendsAdjusted => 'Ajustement d’affichage appliqué';

  @override
  String trendsRangeSummary(int below, int inside, int above) {
    return '$below % en dessous · $inside % dans la plage · $above % au-dessus';
  }

  @override
  String get trendsEmpty =>
      'Il faut plus de données historiques pour cette période.';

  @override
  String get betaLabel => 'Bêta';

  @override
  String betaPossibleSensor(String family) {
    return 'Capteur $family possible';
  }

  @override
  String get betaServicesOnly =>
      'Test Bluetooth uniquement. Ni mesures de glucose ni historique.';

  @override
  String get betaDiscoveryOnly =>
      'Détection uniquement. L’app ne peut pas se connecter à ce capteur.';

  @override
  String get betaCheckConnection => 'Vérifier la connexion';

  @override
  String betaCheckTitle(String family) {
    return 'Vérifier la connexion à $family ?';
  }

  @override
  String get betaCheckWarning =>
      'Cette fonction bêta peut présenter des erreurs et interrompre la connexion d’un autre récepteur. Vérifiez uniquement votre propre capteur.';

  @override
  String get betaCheckScope =>
      'OpenGlucose se connecte brièvement, vérifie les services Bluetooth, puis se déconnecte. L’app ne lit ni les mesures de glucose ni l’historique. N’utilisez pas ce test pour prendre des décisions médicales.';

  @override
  String get betaChecking => 'Vérification en cours…';

  @override
  String get betaCheckMatched =>
      'Les services Bluetooth attendus ont été détectés. Cela ne confirme pas le modèle et ne permet pas de lire les mesures de glucose.';

  @override
  String get betaCheckMismatch =>
      'Les services Bluetooth ne correspondent pas. Il peut s’agir d’un autre modèle.';

  @override
  String get betaCheckFailed =>
      'La vérification a échoué. Vérifiez le Bluetooth et gardez le capteur à proximité.';

  @override
  String get betaCheckUnavailable =>
      'Cet appareil ne peut plus être vérifié. Relancez la recherche.';

  @override
  String get trendsCoverageHint =>
      'Les tendances s’affichent dès que tous les seuils sont atteints.';

  @override
  String get trendsCoverageSpan => 'De la première à la dernière mesure';

  @override
  String trendsGapSummary(int count, String threshold, String longest) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'intervalles',
      one: 'intervalle',
    );
    return '$count $_temp0 ≥ $threshold · maximum $longest';
  }

  @override
  String trendsGapDescription(int count, String threshold, String longest) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'intervalles',
      one: 'intervalle',
    );
    return '$count $_temp0 d’au moins $threshold entre les mesures. Le plus long a duré $longest.';
  }

  @override
  String trendsCoverageValue(String current, String minimum) {
    return 'Valeur actuelle : $current. Minimum : $minimum.';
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
      'Plusieurs appareils correspondent. Éloignez-vous des autres capteurs et relancez la recherche.';

  @override
  String get sensorQrScan => 'Scanner le code de l’emballage';

  @override
  String get sensorQrHint =>
      'Placez un seul code de l’emballage du capteur au centre de l’image.';

  @override
  String get sensorQrUnsupported =>
      'Ce code ne contient pas de numéro de série utilisable par OpenGlucose. Comparez plutôt les quatre derniers caractères de l’étiquette.';

  @override
  String get sensorQrDenied =>
      'L’accès à la caméra est désactivé. Autorisez-le dans les réglages du système ou comparez l’étiquette vous-même.';

  @override
  String get sensorQrFailed =>
      'Le code n’a pas pu être scanné. Réessayez ou comparez l’étiquette vous-même.';

  @override
  String get sensorQrMissing => 'Capteur introuvable';

  @override
  String get sensorQrMatched => 'Capteur trouvé';

  @override
  String get sensorQrNoMatch =>
      'Aucun capteur à proximité ne correspond à ce numéro de série. Rapprochez-le et réessayez.';

  @override
  String get sensorQrConfirm =>
      'Le numéro de série correspond. Se connecter à ce capteur ?';

  @override
  String get libreNfcAction => 'Vérifier un capteur Libre';

  @override
  String get libreNfcHold =>
      'Placez le haut du téléphone contre le capteur et ne bougez plus.';

  @override
  String get libreNfcFound =>
      'C’est un capteur FreeStyle Libre 2 (Gen1). OpenGlucose ne peut pas encore lire sa glycémie.';

  @override
  String get libreNfcOff =>
      'Le NFC est désactivé. Activez-le dans les réglages du système et réessayez.';

  @override
  String get libreNfcUnsupported =>
      'Ce capteur ou ce téléphone ne prend pas en charge la vérification.';

  @override
  String get libreNfcFailed =>
      'Le capteur n’a pas pu être lu. Gardez le téléphone immobile et réessayez.';

  @override
  String get libreNfcScope =>
      'Cette vérification bêta lit uniquement le modèle du capteur. Elle ne démarre pas le capteur, ne modifie pas sa connexion et ne lit pas le glucose.';

  @override
  String get betaModelScope =>
      'Si le capteur communique son modèle et la version de son micrologiciel, la vérification les affiche.';

  @override
  String betaModelReported(String model) {
    return 'Le capteur indique $model. Cela n’active pas les mesures de glucose.';
  }

  @override
  String get signalCleanupTitle => 'Nettoyage du signal';

  @override
  String get signalCleanupOff => 'Désactivé';

  @override
  String get signalCleanupSpikes => 'Retirer les pics';

  @override
  String get signalCleanupSmooth => 'Lisser';

  @override
  String get signalCleanupOffHint => 'Affiche chaque mesure sans nettoyage.';

  @override
  String get signalCleanupSpikesHint =>
      'Relie la courbe par-dessus les mesures isolées qui s’écartent de leurs voisines. Les valeurs sous votre plage de référence ne sont jamais modifiées.';

  @override
  String get signalCleanupSmoothHint =>
      'Retire les pics isolés et réduit le bruit de la courbe. Les valeurs sous votre plage de référence ne sont jamais modifiées.';

  @override
  String get signalCleanupCandles =>
      'Les chandeliers affichent toujours les mesures d’origine.';

  @override
  String get signalCleanupActive =>
      'Courbe nettoyée. Les mesures restent inchangées.';

  @override
  String get trialUnavailable =>
      'Un repas manque ou son heure est incorrecte. Vérifiez le journal.';

  @override
  String get trialSeparateDays =>
      'Choisissez des repas de jours différents dont les périodes de mesure ne se chevauchent pas.';

  @override
  String get trialMixedSources =>
      'Les mesures proviennent de sources différentes. Choisissez des repas avec la même source.';

  @override
  String get trialChartTitle =>
      'Écart par rapport à la moyenne des 30 minutes avant le repas';

  @override
  String get trialFirstBite => 'Première bouchée';

  @override
  String get trialPeakChange => 'Écart maximal dans les deux premières heures';

  @override
  String get trialDifference => 'Différence entre les écarts maximaux (B − A)';

  @override
  String get trialRepeats => 'Paires comparables';

  @override
  String get trialAverageDifference => 'Différence moyenne (B − A)';

  @override
  String get trialSmallerCount => 'Paires avec un écart plus faible pour B';

  @override
  String get trialNoCause =>
      'D’autres différences entre les jours peuvent influencer les mesures. Répétez les deux repas pour voir si la tendance se confirme.';

  @override
  String get sleepReviewEmpty =>
      'Enregistrez votre sommeil au moins deux jours sur les 14 derniers. Chaque période doit durer au moins trois heures avec des mesures confirmées sans interruption de plus de 15 minutes. Chaque nuit doit aussi inclure 10 minutes de mesures espacées de cinq minutes au maximum.';

  @override
  String get sleepReviewRepeated =>
      'Mesures sous votre plage pendant plusieurs nuits';

  @override
  String get sleepReviewNoPattern =>
      'Aucune baisse répétée dans les périodes de sommeil disponibles';

  @override
  String get sleepReviewCount => 'Nuits avec baisse / nuits comparées';

  @override
  String get sleepReviewRule =>
      'Une baisse signifie que les mesures sont restées sous votre limite basse de référence pendant au moins 10 minutes de sommeil enregistré.';

  @override
  String get sleepReviewCaution =>
      'Une pression sur le capteur pendant le sommeil peut affecter les mesures. Une baisse seule ne permet pas de connaître la cause.';

  @override
  String get sleepReviewChart => 'Temps depuis le début du sommeil';

  @override
  String get sleepReviewMinimum => 'Mesure la plus basse';

  @override
  String get experimentReminderBody => 'Votre prochaine étape est prête.';

  @override
  String get expWalk => 'Marche après le déjeuner';

  @override
  String get expOrder => 'Même assiette, ordre différent';

  @override
  String get expBreakfast => 'Deux petits déjeuners';

  @override
  String get expMeditate => 'Cinq minutes au calme';

  @override
  String get expSquats => 'Squats avant le déjeuner';

  @override
  String get expMorning => 'Bilan du matin';

  @override
  String get expSuggested => 'Suggestion pour vous';

  @override
  String get expMore => 'Autres idées';

  @override
  String get expSeePlan => 'Voir le programme';

  @override
  String get expUsual => 'Routine habituelle';

  @override
  String get expTogether => 'Aliments mélangés';

  @override
  String get expLast => 'Glucides en dernier';

  @override
  String get expBreakfastA => 'Petit déjeuner habituel';

  @override
  String get expBreakfastB => 'Autre petit déjeuner';

  @override
  String get expQuiet => '5 minutes de méditation';

  @override
  String get expReps => '10 squats';

  @override
  String get expStroll => '10 minutes de marche';

  @override
  String get expWalkHelp =>
      'Reprenez le même déjeuner un autre jour. Si cela vous convient, marchez 10 minutes après le second déjeuner.';

  @override
  String get expOrderHelp =>
      'Gardez les mêmes portions. Un jour, mangez les aliments ensemble. Un autre jour, commencez par les légumes et les protéines, puis mangez les féculents.';

  @override
  String get expBreakfastHelp =>
      'Comparez deux petits déjeuners habituels à des jours différents. Gardez des horaires et des habitudes similaires.';

  @override
  String get expMeditateHelp =>
      'Reprenez le même repas un autre jour. Après le second repas, essayez cinq minutes de méditation assise.';

  @override
  String get expSquatsHelp =>
      'Reprenez le même déjeuner un autre jour. Si vous faites déjà des squats sans difficulté, essayez-en 10 juste avant le second déjeuner.';

  @override
  String get expRepeatHint => 'Vous avez enregistré ce repas plusieurs fois.';

  @override
  String get expPlanStart => 'Démarrer l’expérience';

  @override
  String get expUseMeal => 'Utiliser un repas précédent';

  @override
  String get expConfirmA => 'Ce repas correspond à A.';

  @override
  String get expNoActivity =>
      'Je n’ai pas fait cette activité lors de ce repas.';

  @override
  String get expLogA => 'Enregistrer le premier repas';

  @override
  String get expLogB => 'Enregistrer le second repas';

  @override
  String get expFirstHint =>
      'Notez l’heure de la première bouchée. Gardez le même nom pour un repas répété.';

  @override
  String get expMealMismatch =>
      'Vérifiez le nom et les portions du repas par rapport au programme.';

  @override
  String get expNextDay => 'Revenez un autre jour pour le repas B.';

  @override
  String get expStartActivity => 'Démarrer l’activité';

  @override
  String get expFinishActivity => 'Terminer et enregistrer';

  @override
  String get expActive => 'En cours';

  @override
  String get expActivityLimit =>
      'Cette activité est hors du créneau prévu. Répétez B en conservant les entrées existantes.';

  @override
  String get expNext => 'Étape suivante';

  @override
  String get expReminder => 'Me rappeler 20 minutes après la première bouchée';

  @override
  String get expReminderFailed =>
      'Rappel impossible. Ouvrez Maintenant pour continuer.';

  @override
  String get expReminderCancelFailed =>
      'Impossible d’annuler le rappel. Réessayez.';

  @override
  String get expStop => 'Arrêter l’expérience';

  @override
  String get expKeepLog =>
      'Les repas et les activités terminées resteront dans le journal.';

  @override
  String get expRepeat => 'Répéter cette paire';

  @override
  String get expRetryB => 'Répéter B';

  @override
  String get expResults => 'Comparaisons';

  @override
  String get expCompare => 'Voir la comparaison';

  @override
  String get expForget => 'Supprimer la comparaison';

  @override
  String get expChanged =>
      'Une entrée associée manque ou a changé. Vérifiez le journal avant de recommencer.';

  @override
  String get expTiming =>
      'Si possible, mangez à la même heure. Le graphique compare les deux heures après chaque repas.';

  @override
  String get expPause => 'Garder pour plus tard';

  @override
  String get expMindfulness => 'Méditation';

  @override
  String get expWalking => 'Marche';

  @override
  String get expSquatting => 'Squats';
}
