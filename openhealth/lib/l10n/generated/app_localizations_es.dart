// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get eraseLocal => 'Eliminar datos locales';

  @override
  String get eraseRetention =>
      'Los datos permanecen en este dispositivo hasta que los elimines.';

  @override
  String get eraseScope =>
      'Elimina todo el historial de sensores, las entradas del registro, los resúmenes de IA, las claves y los ajustes de este dispositivo. El sensor seguirá vinculado. Se conservan las copias en apps de salud, exportaciones, copias de seguridad y otros dispositivos.';

  @override
  String get eraseAndroid =>
      'Android cerrará la app y restablecerá sus permisos.';

  @override
  String get eraseApple =>
      'Los datos se eliminarán cuando cierres la app y vuelvas a abrirla.';

  @override
  String get eraseConsent => 'Entiendo que no se puede deshacer.';

  @override
  String get eraseConfirm => 'Eliminar todos los datos locales';

  @override
  String get eraseFailed =>
      'No se pudo iniciar la eliminación. Termina la transferencia del sensor o la exportación de datos de salud e inténtalo de nuevo.';

  @override
  String get eraseRestart =>
      'Eliminación solicitada. Cierra OpenGlucose por completo y vuelve a abrir la app para terminar.';

  @override
  String get eraseIncomplete =>
      'Eliminación incompleta. Desbloquea el dispositivo e inténtalo de nuevo.';

  @override
  String get healthSleepGaps => 'Pausas';

  @override
  String get journalDuration => 'Duración';

  @override
  String get peakMore => 'Más';

  @override
  String get peakLess => 'Menos opciones';

  @override
  String get peakMatchTime => 'Elige una hora más próxima a esta subida.';

  @override
  String get apkCheck => 'Buscar actualizaciones';

  @override
  String apkOffer(int mb) {
    return '¿Descargar la actualización de GitHub ($mb MB)?';
  }

  @override
  String get apkAllow =>
      'Permite las instalaciones desde OpenGlucose en los ajustes de Android.';

  @override
  String get apkCurrent => 'OpenGlucose está al día.';

  @override
  String get apkDenied =>
      'La instalación está desactivada para OpenGlucose. Pulsa Actualizar para permitirla.';

  @override
  String get apkCheckFailed =>
      'No se pudieron buscar actualizaciones en GitHub.';

  @override
  String get apkFailed =>
      'No se pudo actualizar. La app actual sigue sin cambios.';

  @override
  String apkDownloading(int percent) {
    return 'Descargando · $percent %';
  }

  @override
  String get apkVerifying => 'Verificando actualización…';

  @override
  String get apkAutomatic => 'Consultar GitHub a diario';

  @override
  String get apkUpdate => 'Actualizar';

  @override
  String get apkLater => 'Más tarde';

  @override
  String get sensorEnterSerial => 'Introducir número de serie';

  @override
  String get sensorSerialHint => '10 letras o dígitos';

  @override
  String get sensorPickLabel => 'Elegir foto';

  @override
  String get sensorPhotoFailed =>
      'Elige una foto con un solo código del envase o introduce el número de serie.';

  @override
  String get sensorKnown => 'Conectado anteriormente';

  @override
  String get sensorLocalPair => 'Vinculado con este teléfono';

  @override
  String get sensorLocalConnection => 'Conectado a este dispositivo';

  @override
  String get sensorUnavailableNow => 'No disponible ahora';

  @override
  String get sensorUnknownSerial => 'Número de serie no disponible';

  @override
  String get sensorMatchOptions =>
      'Introduce el número de serie completo o usa una foto de la etiqueta.';

  @override
  String get sensorShowSerial => 'Mostrar número de serie';

  @override
  String get sensorHideSerial => 'Ocultar número de serie';

  @override
  String get experimentsTitle => 'Experimentos';

  @override
  String get experimentsGuided => 'Experimentos guiados';

  @override
  String get experimentsPreferenceHint =>
      'Compara comidas o prueba a caminar después de comer. Empieza en Tendencias.';

  @override
  String get experimentsDisableHint =>
      'Si desactivas esta opción, se pausa la guía y se cancelan los recordatorios. Se conservan tus registros.';

  @override
  String get experimentsPreferenceError =>
      'No se pudo guardar tu elección. Vuelve a intentarlo.';

  @override
  String get appTitle => 'OpenGlucose';

  @override
  String get settings => 'Ajustes';

  @override
  String get cancel => 'Cancelar';

  @override
  String get save => 'Guardar';

  @override
  String get saveSettings => 'Guardar ajustes';

  @override
  String get close => 'Cerrar';

  @override
  String get back => 'Atrás';

  @override
  String get done => 'Listo';

  @override
  String get continueLabel => 'Continuar';

  @override
  String get skip => 'Omitir';

  @override
  String get connect => 'Conectar';

  @override
  String get disconnect => 'Desconectar';

  @override
  String get disconnectSummary =>
      'Detén las lecturas en directo y conserva el enlace Bluetooth.';

  @override
  String get disconnectSensorQuestion => '¿Desconectar este sensor?';

  @override
  String get disconnectSensorDescription =>
      'OpenGlucose dejará de recibir lecturas y no volverá a conectarse automáticamente. El enlace Bluetooth y las lecturas guardadas se conservarán en este dispositivo.';

  @override
  String get sensorMoveGuide => 'Cambiar de dispositivo';

  @override
  String get sensorMoveBusy => 'Comprobando el sensor. Mantenlo cerca.';

  @override
  String get moveSensorSummary =>
      'Desvincula y desconecta el sensor para configurarlo en otro dispositivo.';

  @override
  String get moveDeviceUnsupported =>
      'OpenGlucose no puede eliminar el enlace en este dispositivo. El sensor seguirá enlazado si lo desconectas.';

  @override
  String get sensorSessionChanged =>
      'La conexión ha cambiado. Revisa el sensor actual y vuelve a intentarlo.';

  @override
  String get moveHistoryLocal =>
      'Las lecturas guardadas se conservan en este dispositivo. El nuevo dispositivo sincroniza las lecturas que aún guarda el sensor.';

  @override
  String get removeAllSensorPairings => 'Eliminar todos los enlaces';

  @override
  String get unpairAppleCleanup =>
      'Si el sensor sigue vinculado en los ajustes de Bluetooth de este dispositivo, selecciona «Omitir dispositivo».';

  @override
  String get unpairAppleDescription =>
      'El sensor se desvinculará solo de este dispositivo y se desconectará. La sesión del sensor continuará. Mantén el sensor cerca. Si aparece un error, no vuelvas a intentarlo.';

  @override
  String get unpairAccepted => 'Sensor desconectado';

  @override
  String get unpairCleanupLater => 'Más tarde';

  @override
  String get moveDestination =>
      'En el nuevo dispositivo, abre OpenGlucose y selecciona «Buscar mi sensor».';

  @override
  String get moveMatchSensor =>
      'Comprueba que el sensor coincida con la etiqueta del envase y selecciona «Conectar».';

  @override
  String get tryAgain => 'Reintentar';

  @override
  String get scanAgain => 'Volver a buscar';

  @override
  String get findMySensor => 'Buscar mi sensor';

  @override
  String get scanning => 'Buscando…';

  @override
  String get signalWeak => 'Señal Bluetooth débil';

  @override
  String get signalFair => 'Señal Bluetooth moderada';

  @override
  String get signalGood => 'Señal Bluetooth buena';

  @override
  String get signalStrong => 'Señal Bluetooth fuerte';

  @override
  String get signalUnknown => 'Señal Bluetooth no disponible';

  @override
  String get scanReadyHint => 'Mantén el sensor cerca y activa el Bluetooth.';

  @override
  String get scanMatchHint =>
      'Compara los últimos cuatro caracteres con la etiqueta del sensor o de su envase.';

  @override
  String get scanOtherDevices => 'Otros dispositivos';

  @override
  String get nearbySensors => 'Sensores cercanos';

  @override
  String sensorsFound(int count) {
    return 'Encontrados: $count';
  }

  @override
  String get noSensorsFound =>
      'Aún no se han encontrado sensores. Acércate al sensor y vuelve a intentarlo.';

  @override
  String get exploreSampleData => 'Explorar datos de ejemplo';

  @override
  String get sampleDataNotSensor =>
      'Datos de ejemplo que no proceden de un sensor';

  @override
  String get sensor => 'Sensor';

  @override
  String get sensors => 'Sensores';

  @override
  String get currentSensor => 'Sensor actual';

  @override
  String get connectSensor => 'Conectar un sensor';

  @override
  String get sensorCompatibility => 'Compatibilidad de sensores';

  @override
  String get sensorRevisionUnsupported =>
      'OpenGlucose no ha podido verificar esta versión del sensor. Consulta Compatibilidad de sensores antes de volver a conectarte.';

  @override
  String get sensorGuideSearch => 'Buscar por marca o modelo';

  @override
  String get sensorGuideEmpty =>
      'Sin resultados. Prueba con la marca que aparece en la caja.';

  @override
  String get sensorGuideLive => 'Lecturas e historial';

  @override
  String get sensorGuideLiveDetails =>
      'Conecta un solo sensor a la vez. Las sesiones anteriores se guardan en el archivo de sensores.';

  @override
  String get sensorGuideCheck => 'Solo comprobación de Bluetooth';

  @override
  String get sensorGuideCheckDetails =>
      'Con tu permiso, la app comprueba los servicios Bluetooth y se desconecta. No obtiene lecturas de glucosa ni datos del historial.';

  @override
  String get sensorGuideDiscovery => 'Solo detección';

  @override
  String get sensorGuideDiscoveryDetails =>
      'La búsqueda puede indicar la familia del sensor. La app no puede identificar la generación, conectarse ni leer la glucosa.';

  @override
  String get sensorGuidePlatforms => 'Requisitos del dispositivo';

  @override
  String get sensorGuideRequirements =>
      'Android 8 o posterior, iOS o iPadOS 14 o posterior, o un Mac con chip de Apple. Recomendamos macOS 13 o posterior. No se ha verificado la compatibilidad con macOS 11 y 12.';

  @override
  String get sensorGuideVariants =>
      'La compatibilidad varía según el modelo, la región y el firmware. Detectar un sensor no garantiza que sea compatible.';

  @override
  String get sensorGuideSample =>
      'Esta demostración usa datos de ejemplo y no puede conectarse a un sensor real.';

  @override
  String get sensorArchive => 'Archivo de sensores';

  @override
  String get glucoseAndDisplay => 'Glucosa y visualización';

  @override
  String get appleHealth => 'Salud de Apple';

  @override
  String get privacyAndData => 'Privacidad y datos';

  @override
  String get privacyPolicy => 'Política de privacidad';

  @override
  String get contactSupport => 'Contactar con soporte';

  @override
  String get supportPrivacyHint =>
      'Informa de problemas en GitHub. Los informes son públicos. Omite los datos de salud y del dispositivo.';

  @override
  String get aboutOpenGlucose => 'Acerca de OpenGlucose';

  @override
  String get advanced => 'Opciones avanzadas';

  @override
  String get language => 'Idioma';

  @override
  String get appLanguage => 'Idioma de la aplicación';

  @override
  String get languageSystem => 'Usar el idioma del dispositivo';

  @override
  String get languageSystemDescription =>
      'Se usa el primer idioma compatible del dispositivo. El idioma predeterminado es el inglés.';

  @override
  String get languageSpanish => 'Español';

  @override
  String get languageGerman => 'Alemán';

  @override
  String get languageFrench => 'Francés';

  @override
  String get languageEnglish => 'Inglés';

  @override
  String get languageSimplifiedChinese => 'Chino simplificado';

  @override
  String get languageSimplifiedChineseNative => '简体中文';

  @override
  String languageCurrent(String language) {
    return 'Idioma actual: $language';
  }

  @override
  String get languageChangeDescription =>
      'Elige el idioma de OpenGlucose. Este ajuste no cambia los datos del sensor.';

  @override
  String get sensorStatusSubtitle =>
      'Estado, vida útil, identificación y conexión';

  @override
  String get noSensorActive => 'No hay ningún sensor activo';

  @override
  String get sensorArchiveSubtitle => 'Sesiones anteriores y exportaciones';

  @override
  String get displaySubtitle =>
      'Unidades, intervalo de referencia y estilo del gráfico';

  @override
  String get appleHealthSubtitle =>
      'Sueño, alimentación, entrenamientos y exportación de glucosa';

  @override
  String get privacySubtitle => 'Almacenamiento local y conservación de datos';

  @override
  String get aboutSubtitle => 'Versión, finalidad y proyecto de código abierto';

  @override
  String get advancedSubtitle => 'Diagnóstico y herramientas de desarrollo';

  @override
  String get history => 'Historial';

  @override
  String get noPostWarmupHistory =>
      'Aún no hay lecturas tras el calentamiento.';

  @override
  String get syncingSensorHistory => 'Sincronizando el historial del sensor…';

  @override
  String get patterns => 'Patrones';

  @override
  String get weeklyRecap => 'Resumen semanal';

  @override
  String get viewWeeklyRecap => 'Ver resumen semanal';

  @override
  String latestReadingAt(String time) {
    return 'Última lectura a las $time';
  }

  @override
  String get connectionDiagnostics => 'Diagnóstico de conexión';

  @override
  String get diagnosticScan => 'Búsqueda de sensores';

  @override
  String get diagnosticConnect => 'Conexión Bluetooth';

  @override
  String get diagnosticPair => 'Vinculación';

  @override
  String get diagnosticServices => 'Verificación de servicios Bluetooth';

  @override
  String get diagnosticUpdates => 'Configuración de datos en directo';

  @override
  String get diagnosticVerify => 'Identificación del sensor';

  @override
  String get diagnosticSetup => 'Configuración del sensor';

  @override
  String get diagnosticHistory => 'Sincronización del historial';

  @override
  String get diagnosticPairIncomplete => 'Vinculación incompleta';

  @override
  String get diagnosticTimeout => 'Tiempo de espera agotado';

  @override
  String get diagnosticInUse => 'Puede que el sensor esté en uso';

  @override
  String get diagnosticIncomplete => 'No se pudo completar este paso';

  @override
  String get diagnosticWorking => 'En curso';

  @override
  String get diagnosticAllow =>
      'Permite que OpenGlucose use Bluetooth en los ajustes del sistema. En Android, comprueba también los permisos de dispositivos cercanos o de ubicación.';

  @override
  String get diagnosticEnable =>
      'Comprueba que Bluetooth esté activado en los ajustes del sistema. Mantén el sensor cerca y vuelve a intentarlo.';

  @override
  String get diagnosticPairHelp =>
      'Mantén el sensor cerca. Comprueba si hay otro dispositivo conectado. Acepta la solicitud de vinculación solo si es para tu sensor.';

  @override
  String get diagnosticWait =>
      'Mantén OpenGlucose abierto y el sensor cerca hasta que termine este paso.';

  @override
  String get diagnosticRetry =>
      'Acerca el sensor y comprueba si hay otro dispositivo conectado. Si el problema continúa, copia el resumen para el equipo de soporte. No restablezcas un sensor activo.';

  @override
  String get diagnosticPreview => 'Resumen para soporte';

  @override
  String get diagnosticPrivacy =>
      'Solo se copia el texto de arriba, sin lecturas ni identificadores de dispositivos. No se envía nada automáticamente.';

  @override
  String get diagnosticCopy => 'Copiar resumen';

  @override
  String get diagnosticCopied => 'Resumen copiado';

  @override
  String get diagnosticCopyFailed =>
      'No se pudo copiar el resumen. Comprueba el acceso al portapapeles y vuelve a intentarlo.';

  @override
  String get supportCodeCopied => 'Código de soporte copiado';

  @override
  String get copySupportCode => 'Copiar código de soporte';

  @override
  String get chooseAnotherSensor => 'Elegir otro sensor';

  @override
  String get reviewMove => 'Revisar la desvinculación';

  @override
  String get moveNeedsSupport => 'Se necesita ayuda para desvincular';

  @override
  String get moveSensorToAnotherPhone => 'Desvincular sensor';

  @override
  String get sensorDetails => 'Detalles del sensor';

  @override
  String get sensorAmbiguous =>
      'No se puede identificar este sensor de forma inequívoca. Aléjate de otros sensores y vuelve a buscar.';

  @override
  String get sensorScanExpired =>
      'Estos resultados han caducado. Vuelve a buscar.';

  @override
  String get serial => 'N.º de serie';

  @override
  String get model => 'Modelo';

  @override
  String get firmware => 'Firmware';

  @override
  String get sensorSoftware => 'Software';

  @override
  String get sensorHardware => 'Hardware';

  @override
  String get sensorRegion => 'Región del sensor';

  @override
  String get sensorStart => 'Inicio del sensor';

  @override
  String readingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'lecturas',
      one: 'lectura',
    );
    return '$count $_temp0';
  }

  @override
  String get showGlucoseInLiveNotification =>
      'Mostrar la glucosa en la notificación en vivo';

  @override
  String get showGlucoseInLiveNotificationDescription =>
      'Permite mostrar los valores de glucosa, las tendencias y las horas de actualización en la notificación en vivo de Android o en la actividad en vivo de iOS. Cualquier persona que pueda ver la pantalla de bloqueo podrá ver estos datos de salud.';

  @override
  String get showSampleDashboard => 'Abrir panel de ejemplo';

  @override
  String get sampleDashboard => 'Panel de ejemplo';

  @override
  String get openSampleWeeklyRecap => 'Abrir resumen semanal de ejemplo';

  @override
  String get welcomeTitle => 'Te damos la bienvenida a OpenGlucose';

  @override
  String get welcomeBody =>
      'Una aplicación de código abierto que da prioridad al almacenamiento local para que sigas tu glucosa. Está pensada para el bienestar, el deporte y la experimentación personal. No es un dispositivo médico.';

  @override
  String get storedLocallyTitle => 'Almacenamiento local por defecto';

  @override
  String get storedLocallyBody =>
      'El historial se guarda en este dispositivo. Tú decides si exportas datos o activas las integraciones y las funciones de IA.';

  @override
  String get openSourceTitle => 'Código abierto y personalizable';

  @override
  String get openSourceBody =>
      'Con licencia MIT. Examina el código, amplíalo y adáptalo a tus necesidades.';

  @override
  String get wellnessDisclaimer =>
      'OpenGlucose es solo para bienestar. Verifica las lecturas con la app del fabricante y consulta a un médico antes de tomar decisiones médicas. Nunca uses esta app para dosis, tratamientos o emergencias.';

  @override
  String get howItWorksTitle => 'Cómo funciona';

  @override
  String get howItWorksBody =>
      'Conecta un sensor compatible por Bluetooth. OpenGlucose muestra cada lectura en cuanto llega.';

  @override
  String get applySensorTitle => 'Coloca el sensor';

  @override
  String get applySensorBody =>
      'Sigue las instrucciones incluidas con el sensor.';

  @override
  String get warmupTitle => 'Calentamiento del sensor';

  @override
  String get warmupBody =>
      'Algunos sensores necesitan un tiempo de calentamiento antes de la primera lectura.';

  @override
  String get readingEveryMinuteTitle => 'Lecturas en vivo';

  @override
  String get readingEveryMinuteBody =>
      'El sensor determina la frecuencia de las lecturas.';

  @override
  String get targetRangeTitle => 'Define el intervalo de referencia';

  @override
  String get targetRangeBody =>
      'El gráfico y la sección Tendencias usan este intervalo. Puedes cambiarlo en cualquier momento en Ajustes.';

  @override
  String get targetRangeHint =>
      'El intervalo de visualización predeterminado es de 70 a 120 mg/dL (de 3,9 a 6,7 mmol/L).';

  @override
  String get readyTitle => 'Todo listo';

  @override
  String get readyBody =>
      'Mantén el sensor cerca. En los resultados de Bluetooth, pulsa Conectar junto a un sensor compatible.';

  @override
  String get turnOnBluetoothTitle => 'Activa Bluetooth';

  @override
  String get turnOnBluetoothBody =>
      'Mantén el teléfono cerca del sensor durante el enlace.';

  @override
  String get watchItComeAliveTitle => 'Mira cómo se actualiza';

  @override
  String get watchItComeAliveBody =>
      'El gráfico se actualiza a medida que llegan las lecturas.';

  @override
  String get connectMySensor => 'Conectar mi sensor';

  @override
  String get lifeRemainingUnavailable => 'Vida útil restante no disponible';

  @override
  String get sensorExpired => 'Sensor caducado';

  @override
  String hoursLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'horas restantes',
      one: 'hora restante',
    );
    return '$count $_temp0';
  }

  @override
  String daysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'días restantes',
      one: 'día restante',
    );
    return '$count $_temp0';
  }

  @override
  String get minutesShort => 'min';

  @override
  String get waitingForFirstReading => 'Esperando la primera lectura';

  @override
  String get warmingUp => 'En calentamiento';

  @override
  String get warmupComplete => 'Calentamiento completo';

  @override
  String get warmup => 'Calentamiento';

  @override
  String get waiting => 'En espera';

  @override
  String get notSyncedYet => 'Aún sin sincronizar';

  @override
  String get syncedJustNow => 'Se acaba de sincronizar';

  @override
  String syncedMinutesAgo(int count) {
    return 'Sincronizado hace $count min';
  }

  @override
  String syncedHoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'horas',
      one: 'hora',
    );
    return 'Sincronizado hace $count $_temp0';
  }

  @override
  String syncedDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'días',
      one: 'día',
    );
    return 'Sincronizado hace $count $_temp0';
  }

  @override
  String get stageError => 'Error';

  @override
  String get stageDisconnected => 'Desconectado';

  @override
  String get stageReconnecting => 'Reconectando';

  @override
  String get stageSettingUp => 'Configurando';

  @override
  String get stageConnected => 'Conectado';

  @override
  String get stageConnecting => 'Conectando';

  @override
  String get stageLive => 'En vivo';

  @override
  String get attentionNeeded => 'Requiere atención';

  @override
  String updatedAt(String time) {
    return 'Actualizado a las $time';
  }

  @override
  String get openAppToViewGlucose => 'Abre la aplicación para ver tu glucosa';

  @override
  String get sensorFirstDayHint => 'Primer día · las lecturas pueden variar';

  @override
  String get sensorWarmingUp => 'Sensor en calentamiento';

  @override
  String get waitingForSensor => 'Esperando al sensor';

  @override
  String get waitingForGlucoseUpdate => 'Esperando que se actualice la glucosa';

  @override
  String get unverifiedSensorReading =>
      'No se pudo verificar la última lectura. Se reintentará automáticamente.';

  @override
  String get sensorReportedFault => 'El sensor indica un fallo';

  @override
  String get stale => 'Sin actualizar';

  @override
  String get glucoseUnavailable => 'Glucosa no disponible';

  @override
  String get warmupWaitingUnit => 'esperando la primera lectura';

  @override
  String get scanFailed =>
      'No se pudo completar la búsqueda de sensores. Comprueba el Bluetooth y vuelve a intentarlo.';

  @override
  String get sensorConnectionFailed =>
      'No se pudo conectar el sensor. Comprueba el Bluetooth, mantén el teléfono cerca del sensor y vuelve a intentarlo.';

  @override
  String get sensorRefreshFailed =>
      'No se pudieron actualizar los datos del sensor. Mantén el teléfono cerca del sensor y vuelve a intentarlo.';

  @override
  String get sensorSyncFailed =>
      'No se pudieron sincronizar los datos del sensor. Mantén el teléfono cerca del sensor y vuelve a intentarlo.';

  @override
  String get sensorHistoryRefreshFailed =>
      'No se pudo actualizar el historial del sensor. Mantén el teléfono cerca del sensor y vuelve a intentarlo.';

  @override
  String get sensorDetailsFailed =>
      'No se pudieron cargar los detalles del sensor. Vuelve a intentarlo.';

  @override
  String get sensorMoveCheckFailed =>
      'No se pudo comprobar si es posible desvincular el sensor. Revisa los ajustes de Bluetooth antes de volver a intentarlo.';

  @override
  String get sensorMoveStopped =>
      'Se detuvo la desvinculación. No vuelvas a intentarlo. Revisa el estado del sensor en Ajustes.';

  @override
  String get sessionCleanupFailed =>
      'El sensor se desconectó, pero la app no pudo completar la limpieza local. Revisa los ajustes antes de volver a intentarlo.';

  @override
  String get localHistoryFailed =>
      'No se pudo actualizar el historial local del sensor. Vuelve a intentarlo.';

  @override
  String get clearSelectionFailed =>
      'No se pudo quitar el sensor seleccionado de forma segura. Vuelve a intentarlo.';

  @override
  String get clearSensorMoveFailed =>
      'No se pudo borrar el estado de la desvinculación. Revisa los ajustes antes de continuar.';

  @override
  String get lockPrivacyFailed =>
      'No se pudo actualizar la privacidad de la pantalla de bloqueo. Los valores sensibles siguen ocultos.';

  @override
  String get lockDisplayFailed =>
      'No se pudo actualizar la pantalla de bloqueo. Los valores sensibles siguen ocultos.';

  @override
  String get saveSelectionFailed =>
      'No se pudo guardar este sensor en el teléfono. Mantén la app abierta y vuelve a intentarlo.';

  @override
  String get saveSensorHistoryFailed =>
      'No se pudieron guardar los últimos datos del sensor en este teléfono. La app volverá a intentarlo.';

  @override
  String get clearLockStateFailed =>
      'No se pudo borrar el estado privado de la pantalla de bloqueo. Vuelve a intentarlo desde Ajustes.';

  @override
  String get appActionFailed =>
      'La app no pudo completar esta acción. Vuelve a intentarlo.';

  @override
  String get moveAndroidOnly =>
      'OpenGlucose no puede desvincular sensores en este dispositivo.';

  @override
  String get moveConnectFirst => 'Conecta el sensor antes de desvincularlo.';

  @override
  String get moveUnauthenticated =>
      'La conexión con el sensor no está autenticada.';

  @override
  String get moveNoLocalBond =>
      'El enlace activo del sensor no corresponde a este dispositivo.';

  @override
  String get moveBondUnconfirmed =>
      'Android no pudo confirmar el enlace con el sensor.';

  @override
  String get moveUnsupported => 'OpenGlucose no puede desvincular este sensor.';

  @override
  String get moveCodeRequired =>
      'Este sensor requiere un código de autorización que la app no tiene.';

  @override
  String get moveFeatureChanged =>
      'Las opciones para desvincular el sensor han cambiado. Vuelve a abrir Ajustes y revísalas.';

  @override
  String get moveSaveFailed =>
      'La app no pudo guardar el estado de la desvinculación. No vuelvas a intentarlo.';

  @override
  String get moveRejected =>
      'El sensor no aceptó la solicitud de desvinculación.';

  @override
  String get moveDisconnectUnconfirmed =>
      'El sensor aceptó la solicitud, pero no se confirmó la desconexión. No vuelvas a intentarlo.';

  @override
  String get moveOldBondRemains =>
      'El sensor aceptó la solicitud, pero Android aún conserva el enlace anterior. Desvincula el sensor en los ajustes de Bluetooth de Android. No vuelvas a intentarlo.';

  @override
  String get interruptedMoveUnknown =>
      'Se desconoce la respuesta del sensor. No vuelvas a conectarlo, no lo olvides en los ajustes de Bluetooth, no lo desconectes ni vuelvas a intentarlo. Contacta con el servicio de asistencia.';

  @override
  String get interruptedMoveAccepted =>
      'El sensor aceptó la solicitud de desvinculación. No vuelvas a intentarlo. Revisa los ajustes de Bluetooth y termina la desvinculación en OpenGlucose.';

  @override
  String get interruptedMoveReview =>
      'Comprueba el estado del enlace en los ajustes de Bluetooth. No vuelvas a intentarlo.';

  @override
  String timeframeMinutesShort(int minutes) {
    return '$minutes min';
  }

  @override
  String get bluetoothPermissionRequired =>
      'OpenGlucose necesita acceso a Bluetooth. En los ajustes del teléfono, permite el acceso a Bluetooth y concede los permisos para dispositivos cercanos que solicite la aplicación. En algunos teléfonos también debes permitir el acceso a la ubicación y activarla para buscar sensores. Luego vuelve a intentarlo.';

  @override
  String get bluetoothOff =>
      'Bluetooth está desactivado. Actívalo en los ajustes rápidos o en Ajustes del teléfono y vuelve a buscar.';

  @override
  String get bluetoothUnavailable =>
      'Bluetooth no está disponible en este teléfono en este momento. Reinicia Bluetooth o el teléfono y vuelve a intentarlo.';

  @override
  String get pairingRejected =>
      'El teléfono no completó el enlace. Mantenlo cerca del sensor y acepta la solicitud de enlace. Si el sensor ya está enlazado o conectado a otro teléfono, interrumpe esa conexión antes de volver a intentarlo. No restablezcas un sensor activo.';

  @override
  String get pairingTimedOut =>
      'Se agotó el tiempo de espera para el enlace. Mantén el teléfono cerca del sensor y acepta la solicitud de enlace del sistema. Si otro teléfono está usando el sensor, interrumpe esa conexión antes de volver a intentarlo.';

  @override
  String get sensorPossiblyInUse =>
      'El sensor dejó de estar disponible durante la configuración. Puede que esté fuera de alcance o que ya esté enlazado o conectado a otro teléfono. Mantenlo cerca e interrumpe la otra conexión, si la hay, antes de volver a intentarlo. No restablezcas un sensor activo.';

  @override
  String get sensorDisconnected =>
      'El sensor se desconectó. Acerca este dispositivo al sensor hasta que esté dentro del alcance de Bluetooth.';

  @override
  String get bluetoothSetupTimedOut =>
      'Se agotó el tiempo de espera para configurar Bluetooth. Acerca este dispositivo al sensor hasta que esté dentro del alcance de Bluetooth.';

  @override
  String get bluetoothSetupFailed =>
      'No se pudo completar la configuración de Bluetooth. Reinicia Bluetooth y vuelve a intentarlo.';

  @override
  String get appPurpose =>
      'OpenGlucose es una aplicación de bienestar y consulta. No es un dispositivo médico. No la uses para hacer diagnósticos, calcular dosis de medicamentos o insulina, tomar decisiones de tratamiento ni supervisar situaciones de emergencia.';

  @override
  String get unit => 'Unidad';

  @override
  String get chartStyle => 'Estilo del gráfico';

  @override
  String get chartLineHint =>
      'Las líneas unen las lecturas en Ahora y en el archivo, y las medianas en Tendencias.';

  @override
  String get chartDotsHint =>
      'Los puntos muestran las lecturas en Ahora y en el archivo, y las medianas en Tendencias. Elige un periodo más corto para ver más detalles.';

  @override
  String get chartCandlesHint =>
      'En Ahora y en el archivo, las velas huecas indican subidas y las rellenas, bajadas. Las mechas muestran el mínimo y el máximo. Tendencias muestra las medianas y la dispersión.';

  @override
  String get targetLow => 'Límite inferior (mg/dL)';

  @override
  String get targetHigh => 'Límite superior (mg/dL)';

  @override
  String get targetRangeInvalid =>
      'Introduce dos límites positivos. El límite superior debe ser mayor que el inferior.';

  @override
  String get line => 'Línea';

  @override
  String get dots => 'Puntos';

  @override
  String get candles => 'Velas';

  @override
  String get preferencesSection => 'Preferencias';

  @override
  String get dataAndIntegrationsSection => 'Datos e integraciones';

  @override
  String get appSection => 'Aplicación';

  @override
  String archivedSensorsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'sensores anteriores',
      one: 'sensor anterior',
    );
    return '$count $_temp0';
  }

  @override
  String get aiAndModels => 'IA y modelos';

  @override
  String get noActiveSensor => 'Sin sensor activo';

  @override
  String get previousDataStaysOnThisPhone =>
      'Tus datos anteriores se conservan en este teléfono.';

  @override
  String get inactiveSensorExpired =>
      'Tu último sensor caducó. Tus lecturas anteriores siguen aquí. Conecta un sensor nuevo para volver a ver la glucosa en vivo.';

  @override
  String get inactiveSensorReplaced =>
      'Se reemplazó tu sensor anterior. Sus lecturas siguen aquí. Conecta el nuevo sensor para volver a ver la glucosa en vivo.';

  @override
  String get inactiveSensorDisconnected =>
      'No hay ningún sensor activo. Tus lecturas anteriores siguen aquí. Conecta un sensor para volver a ver la glucosa en vivo.';

  @override
  String get inactiveSensorWelcome =>
      'Sigue tu glucosa a tu manera. Conecta el sensor para ver las lecturas en vivo y las tendencias.';

  @override
  String get bluetoothOffTitle => 'Bluetooth desactivado';

  @override
  String get bluetoothPermissionTitle => 'Se necesita acceso a Bluetooth';

  @override
  String get bluetoothUnavailableTitle => 'Bluetooth no disponible';

  @override
  String get scanSensorsFailedTitle => 'No se pudieron buscar sensores';

  @override
  String get scanSensorHelp =>
      'Comprueba Bluetooth, mantén el sensor cerca y vuelve a intentarlo.';

  @override
  String get scanSensorHelpShort => 'Comprueba Bluetooth y vuelve a buscar.';

  @override
  String get yourGlucoseHistory => 'Tu historial de glucosa';

  @override
  String get firstReading => 'Primera lectura';

  @override
  String get latestReading => 'Última lectura';

  @override
  String get storedSessions => 'Sesiones guardadas';

  @override
  String get historySessionSeparation =>
      'Cada sensor tiene su propio gráfico en el archivo de sensores. Las lecturas de distintas sesiones nunca se unen en una misma línea.';

  @override
  String get demoDataWarning =>
      'DATOS DE DEMOSTRACIÓN — NO SON VALORES REALES DE GLUCOSA';

  @override
  String lastAt(String time) {
    return 'última a las $time';
  }

  @override
  String get failedToStart =>
      'OpenGlucose no pudo iniciarse. Vuelve a intentarlo.';

  @override
  String get sensorHistoryRecovery =>
      'OpenGlucose se detuvo para proteger el historial guardado del sensor. No desinstales la aplicación ni borres sus datos. Vuelve a intentarlo. Si este mensaje vuelve a aparecer, contacta con el equipo de soporte sin compartir tus lecturas.';

  @override
  String counter(int count) {
    return 'Contador $count';
  }

  @override
  String get demoTransport => 'Transporte de demostración';

  @override
  String get reviewInterruptedSensorMove => 'Completar la desvinculación';

  @override
  String get interruptedSensorMoveReview =>
      'En los ajustes de Bluetooth, espera a que el sensor se desconecte. Si sigue vinculado, elimínalo de la lista. Continúa solo cuando ya no esté vinculado. OpenGlucose quitará el aviso sin comunicarse con el sensor.';

  @override
  String get interruptedSelectedSensorMoveReview =>
      'En los ajustes de Bluetooth, espera a que el sensor se desconecte. Si sigue vinculado, elimínalo de la lista. Continúa solo cuando ya no esté vinculado. OpenGlucose archivará esta sesión y quitará el aviso sin comunicarse con el sensor.';

  @override
  String get checkedBluetooth => 'Ya comprobé Bluetooth';

  @override
  String get interruptedSensorMoveCouldNotClear =>
      'No se pudo completar la desvinculación en OpenGlucose.';

  @override
  String get sensorNoLongerActive => 'Este sensor ya no está activo';

  @override
  String get inactiveSensorSettingsDescription =>
      'Vuelve a Ajustes para consultar el archivo de sensores o conectar otro sensor.';

  @override
  String get backToSettings => 'Volver a Ajustes';

  @override
  String get sensorArchiveEmpty =>
      'Los sensores anteriores aparecerán aquí cuando caduquen o se reemplacen.';

  @override
  String get previousSensor => 'Sensor anterior';

  @override
  String archiveSessionSummary(String reason, String readings, String date) {
    return '$reason · $readings$date';
  }

  @override
  String archiveHistoryOnly(String reason) {
    return '$reason · solo historial, sin conexión';
  }

  @override
  String get readings => 'Lecturas';

  @override
  String get started => 'Inicio';

  @override
  String get ended => 'Fin';

  @override
  String get recapThisSensor => 'Ver resumen del sensor';

  @override
  String get exportData => 'Exportar datos';

  @override
  String get exportRawReadings => 'Exportar lecturas sin procesar';

  @override
  String get exportCurrentSensorData => 'Lecturas del sensor actual';

  @override
  String get currentSensorExportPreview =>
      'Valores originales, sin ajustes de visualización ni suavizado.';

  @override
  String get exportArchivedSensorData => 'Lecturas archivadas';

  @override
  String storedGlucoseReadings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'lecturas de glucosa',
      one: 'lectura de glucosa',
    );
    return '$count $_temp0';
  }

  @override
  String hiddenWarmupDisclosure(int count) {
    return '$count del calentamiento';
  }

  @override
  String get dateRangeUnavailable => 'Intervalo de fechas no disponible';

  @override
  String get includedInFile => 'Detalles del archivo';

  @override
  String get exportIncludesGlucose => '• Valores de glucosa en mg/dL y mmol/L';

  @override
  String get exportIncludesTiming =>
      '• Horas de las lecturas, origen y minuto del sensor';

  @override
  String get exportIncludesQuality =>
      '• Campos de calidad sin procesar y estado provisional';

  @override
  String get exportIncludesArchive =>
      '• Motivo del archivo y horas de inicio y fin de la sesión';

  @override
  String get exportIncludesSession =>
      '• Inicio de la sesión y hora de la última lectura';

  @override
  String get exportIncludeActivities => 'Incluir actividades en el CSV';

  @override
  String get reviewRecentRises => 'Revisar subidas recientes';

  @override
  String get exportPersonalActivities =>
      'Incluir actividades de Salud de Apple y del Registro en mi CSV';

  @override
  String get exportPersonalCsvDetails =>
      'Solo horarios, tipos y datos de nutrición. Para guardar una copia local, selecciona «En mi iPhone» o «En mi iPad» en Archivos.';

  @override
  String get exportSaveCsvToFiles => 'Guardar CSV en Archivos';

  @override
  String get exportSavingCsv => 'Guardando CSV…';

  @override
  String get exportActivityDetails =>
      'Horarios, tipos y nutrientes del Registro y las apps de salud. Sin nombres ni texto de notas.';

  @override
  String get exportActivitiesChanged =>
      'Las actividades han cambiado. Vuelve a revisar la exportación.';

  @override
  String get exportExcludesIdentity =>
      'Sin identificadores del sensor ni del dispositivo';

  @override
  String shareFormat(String format) {
    return 'Compartir $format';
  }

  @override
  String get archivedSensorExportPreparing => 'Preparando la exportación…';

  @override
  String get archivedSensorExportSharing => 'Compartiendo la exportación…';

  @override
  String get archivedSensorExportFinishing => 'Finalizando la exportación…';

  @override
  String get sensorExportFailed => 'Error al exportar.';

  @override
  String get archiveReasonExpired => 'Caducado';

  @override
  String get archiveReasonReplaced => 'Reemplazado';

  @override
  String get archiveReasonDisconnected => 'Desconectado';

  @override
  String get storedInMacAppContainer =>
      'Datos guardados en el contenedor de la aplicación en este Mac';

  @override
  String get storedOnDevice => 'Datos guardados en este dispositivo';

  @override
  String get localDataMacDescription =>
      'La app guarda la identidad del sensor y el historial de glucosa en este Mac. En esta versión preliminar no se ha verificado si se excluyen de las copias de seguridad. Revisa los ajustes de copias de seguridad del Mac.';

  @override
  String get localDataDeviceDescription =>
      'La app guarda la identidad del sensor y el historial de glucosa en el dispositivo y excluye estos datos de las copias de seguridad.';

  @override
  String get noOpenGlucoseCloud => 'OpenGlucose no usa una nube propia';

  @override
  String get noOpenGlucoseCloudDescription =>
      'Tú controlas las integraciones y la exportación de archivos. Las actividades solo se incluyen si marcas la opción en cada CSV.';

  @override
  String appVersion(String version) {
    return 'Versión $version';
  }

  @override
  String get aboutAppDescription =>
      'Una aplicación de bienestar de código abierto que da prioridad al almacenamiento local para consultar tus datos de glucosa. OpenGlucose no es un dispositivo médico ni ofrece diagnósticos o consejos de tratamiento.';

  @override
  String get referenceRange => 'Intervalo de referencia';

  @override
  String get referenceLow => 'Límite inferior';

  @override
  String get referenceHigh => 'Límite superior';

  @override
  String get referenceReset => 'Usar valores predeterminados';

  @override
  String get displaySaveError =>
      'No se pudieron guardar los ajustes de visualización. Vuelve a intentarlo.';

  @override
  String get sampleDisplayNote =>
      'Los cambios de unidades, intervalo y estilo del gráfico solo se aplican a este ejemplo.';

  @override
  String get displaySettings => 'Ajustes de visualización';

  @override
  String get targetLowMgdl => 'Límite inferior (mg/dL)';

  @override
  String get targetHighMgdl => 'Límite superior (mg/dL)';

  @override
  String get reviewSelectedInterruptedMove => 'Revisar la desvinculación';

  @override
  String get removeAllSensorPhoneBonds =>
      '¿Eliminar todos los enlaces del sensor?';

  @override
  String get moveSensorToAnotherPhoneQuestion => '¿Desvincular el sensor?';

  @override
  String get removeAllSensorPhoneBondsDescription =>
      'Este sensor solo puede eliminar todos los enlaces Bluetooth LE a la vez. Se desvinculará de este dispositivo y de todos los demás dispositivos vinculados y luego se desconectará. La sesión del sensor continuará. Mantén el sensor cerca. Si aparece un error, no vuelvas a intentarlo.';

  @override
  String get moveSensorToAnotherPhoneDescription =>
      'Se eliminará el enlace del sensor y de este dispositivo Android y se desconectará el sensor. La sesión del sensor continuará. Mantén el sensor cerca. Si aparece un error, no vuelvas a intentarlo.';

  @override
  String get moveSensor => 'Desvincular sensor';

  @override
  String get sensorReadyToPairAnotherPhone =>
      'Listo para enlazar en el nuevo dispositivo';

  @override
  String get sensorCannotMoveSafely =>
      'OpenGlucose no puede desvincular este sensor de forma segura.';

  @override
  String get sensorTransferStopped =>
      'Se detuvo la desvinculación. No vuelvas a intentarlo.';

  @override
  String get developer => 'Desarrollo';

  @override
  String get mockScenario => 'Escenario simulado';

  @override
  String get simulatedSensorState => 'Estado simulado del sensor';

  @override
  String get engineeringControls => 'Controles de ingeniería';

  @override
  String get engineeringControlsDescription =>
      'Correcciones avanzadas para el diagnóstico y la resolución de problemas con los datos del sensor.';

  @override
  String get calibrationScale => 'Escala de calibración';

  @override
  String get calibrationOffset => 'Desplazamiento de calibración';

  @override
  String get cropFirstSamples => 'Omitir las primeras N muestras';

  @override
  String get engineeringValuesInvalid =>
      'Introduce valores de corrección de ingeniería válidos.';

  @override
  String get engineeringSettingsSaved => 'Ajustes de ingeniería guardados.';

  @override
  String get saveEngineeringSettings => 'Guardar ajustes de ingeniería';

  @override
  String get clearActiveSensorCache => 'Borrar la caché del sensor activo';

  @override
  String get clearActiveSensorCacheDescription =>
      'Solo se borra la caché local del sensor activo. El archivo de sensores se conserva y las lecturas disponibles se pueden volver a descargar del sensor.';

  @override
  String get metadata => 'Metadatos';

  @override
  String get diagnostics => 'Diagnóstico';

  @override
  String get noDiagnosticsLoaded =>
      'Aún no se han cargado datos de diagnóstico.';

  @override
  String get calibrations => 'Calibraciones';

  @override
  String get noCalibrationEntries =>
      'No se han cargado registros de calibración.';

  @override
  String get logs => 'Registros';

  @override
  String get noLogs => 'Aún no hay registros.';

  @override
  String get clearActiveSensorCacheQuestion =>
      '¿Borrar la caché del sensor activo?';

  @override
  String get clearActiveSensorCacheReview =>
      'Solo se eliminará el historial del sensor activo guardado en la caché local. Los sensores archivados se conservarán y las lecturas disponibles se podrán volver a descargar.';

  @override
  String get clearCache => 'Borrar caché';

  @override
  String get activeSensorCacheCleared => 'Se borró la caché del sensor activo.';

  @override
  String get noActiveSensorCacheCleared =>
      'No se borró la caché de ningún sensor activo.';

  @override
  String timeframeHoursShort(int hours) {
    return '$hours h';
  }

  @override
  String timeframeDaysShort(int days) {
    return '$days d';
  }

  @override
  String get timeframeAll => 'Todo';

  @override
  String chartMinute(int minute) {
    return 'Minuto $minute';
  }

  @override
  String chartAxisMinute(int minute) {
    return 'm$minute';
  }

  @override
  String get patternsDescription =>
      'Observaciones para la experimentación personal. No son indicadores médicos.';

  @override
  String get timeInRange => 'Tiempo en el intervalo';

  @override
  String get trendsReadingsInRange => 'Lecturas en el intervalo';

  @override
  String get belowAbove => 'Por debajo / por encima';

  @override
  String get belowAboveRange => 'Por debajo / por encima del intervalo';

  @override
  String get average => 'Media';

  @override
  String get variabilityCv => 'Variabilidad (CV)';

  @override
  String get estimatedGmi => 'GMI estimado';

  @override
  String get spikes => 'Picos';

  @override
  String get unavailable => 'No disponible';

  @override
  String timeInRangeExplanation(String low, String high) {
    return 'Proporción de lecturas entre $low y $high.';
  }

  @override
  String get belowAboveExplanation =>
      'Frecuencia con la que las lecturas estuvieron por debajo del límite inferior o por encima del superior.';

  @override
  String get averageExplanation =>
      'Media de todas las lecturas de este periodo.';

  @override
  String variabilityExplanation(String standardDeviation) {
    return 'Dispersión de las lecturas en torno a la media (DE $standardDeviation). Un valor menor indica mayor estabilidad.';
  }

  @override
  String get estimatedGmiExplanation =>
      'Indicador aproximado basado en la glucosa media de 14 días. No es un resultado de laboratorio.';

  @override
  String spikesExplanation(String high) {
    return 'Veces que las lecturas subieron por encima de $high.';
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
      other: '$readingCount lecturas',
      one: '$readingCount lectura',
      zero: 'cero lecturas',
    );
    String _temp1 = intl.Intl.pluralLogic(
      activeDays,
      locale: localeName,
      other: '$activeDays días',
      one: '$activeDays día',
      zero: '0 días',
    );
    String _temp2 = intl.Intl.pluralLogic(
      minimumActiveDays,
      locale: localeName,
      other: '$minimumActiveDays días',
      one: '$minimumActiveDays día',
    );
    return 'Aún no hay suficientes lecturas en este periodo de $timeframe. Hay $_temp0 en $_temp1. Los patrones aparecen cuando hay al menos $minimumReadings lecturas en $_temp2.';
  }

  @override
  String get samplePreviewTitle => 'Descubre cómo funciona OpenGlucose';

  @override
  String get samplePreviewDescription =>
      'Esta vista previa privada se genera en memoria. No permite conexiones, exportaciones ni notificaciones. Sus datos no se mezclan con tu historial de glucosa real.';

  @override
  String get glucoseHistory => 'Historial de glucosa';

  @override
  String get sampleBadge => 'EJEMPLO';

  @override
  String get sampleWeeklyRecap => 'Resumen semanal de ejemplo';

  @override
  String get sensorLifecycle => 'Ciclo de vida del sensor';

  @override
  String get sensorLifecycleUnknownBody =>
      'No se conoce la hora de inicio del sensor o su duración prevista.';

  @override
  String get active => 'Activo';

  @override
  String get expiringSoon => 'Caduca pronto';

  @override
  String get expired => 'Caducado';

  @override
  String get lifeUsed => 'usado';

  @override
  String warmupTimeLeft(int minutes) {
    return '$minutes min restantes';
  }

  @override
  String get sensorAge => 'Tiempo de uso del sensor';

  @override
  String get timeRemaining => 'Tiempo restante';

  @override
  String get totalLife => 'Vida útil total';

  @override
  String sensorTotalLife(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'días',
      one: 'día',
    );
    return '$days $_temp0';
  }

  @override
  String get lastSync => 'Última sincronización';

  @override
  String get notYet => 'Aún no';

  @override
  String get justNow => 'Ahora mismo';

  @override
  String minutesAgo(int count) {
    return 'Hace $count min';
  }

  @override
  String hoursAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'horas',
      one: 'hora',
    );
    return 'Hace $count $_temp0';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'días',
      one: 'día',
    );
    return 'Hace $count $_temp0';
  }

  @override
  String get sensorWarmupLifecycleBanner =>
      'Mantén el dispositivo cerca del sensor durante el calentamiento.';

  @override
  String sensorExpiringSoonBanner(String remaining) {
    return 'Este sensor caduca en $remaining. Ten un repuesto preparado para no perder lecturas.';
  }

  @override
  String get sensorExpiredDetails =>
      'La sesión del sensor ha finalizado. Tus lecturas anteriores se guardan en el historial.';

  @override
  String get lastReadingPreservedBelow =>
      'La última lectura se conserva a continuación.';

  @override
  String lastReadingAndHistoryPreserved(String time) {
    return 'Última lectura a las $time. Se conserva tu historial.';
  }

  @override
  String get nextSteps => 'Próximos pasos';

  @override
  String get replaceExpiredSensorStep => 'Retira y desecha el sensor caducado.';

  @override
  String get applyReplacementSensorStep =>
      'Sigue las instrucciones del sensor de repuesto.';

  @override
  String get startNewSensorSessionStep =>
      'Pulsa abajo para iniciar una nueva sesión del sensor.';

  @override
  String get replaceSensor => 'Reemplazar sensor';

  @override
  String get weeklyRecapDescription =>
      'Patrones y observaciones de los últimos 7 días para la experimentación personal. No constituyen asesoramiento médico.';

  @override
  String get weeklyOverviewTitle => 'La semana de un vistazo';

  @override
  String weeklyOverviewSubtitle(int activeDays, int readingCount) {
    String _temp0 = intl.Intl.pluralLogic(
      readingCount,
      locale: localeName,
      other: '$readingCount lecturas',
      one: '$readingCount lectura',
    );
    return '$activeDays de 7 días con lecturas · $_temp0.';
  }

  @override
  String get belowAboveRangeExplanation =>
      'Proporción de lecturas por debajo del límite inferior y por encima del superior.';

  @override
  String get weeklyAverageExplanation =>
      'Media de todas las lecturas de esta semana.';

  @override
  String get lowestHighest => 'Mínimo / máximo';

  @override
  String get observedRangeExplanation =>
      'Intervalo observado en estos siete días.';

  @override
  String get variabilityExplanationNoSd =>
      'Dispersión de las lecturas en torno a la media. Un valor menor indica mayor estabilidad.';

  @override
  String get dataCoverage => 'Cobertura de datos';

  @override
  String get dataCoverageDescription =>
      'Cantidad de información en la que se basa este resumen.';

  @override
  String get timestampedReadingsExplanation =>
      'Lecturas con fecha y hora de estos siete días.';

  @override
  String get daysRepresented => 'Días con datos';

  @override
  String get daysRepresentedExplanation =>
      'Días naturales con al menos una lectura.';

  @override
  String get observedSpan => 'Periodo observado';

  @override
  String get observedSpanExplanation =>
      'Tiempo entre la primera y la última lectura incluidas.';

  @override
  String durationDays(String value) {
    return '$value días';
  }

  @override
  String durationHours(int value) {
    String _temp0 = intl.Intl.pluralLogic(
      value,
      locale: localeName,
      other: 'horas',
      one: 'hora',
    );
    return '$value $_temp0';
  }

  @override
  String daysOfSeven(int activeDays) {
    return '$activeDays de 7';
  }

  @override
  String get versusLastWeek => 'Comparación con la semana pasada';

  @override
  String get weekOverWeekChange => 'Cambio de una semana a otra.';

  @override
  String previousWeekComparisonDescription(int readingCount, int activeDays) {
    String _temp0 = intl.Intl.pluralLogic(
      readingCount,
      locale: localeName,
      other: '$readingCount lecturas',
      one: '$readingCount lectura',
      zero: 'cero lecturas',
    );
    String _temp1 = intl.Intl.pluralLogic(
      activeDays,
      locale: localeName,
      other: '$activeDays días',
      one: '$activeDays día',
      zero: '0 días',
    );
    return 'La semana anterior tiene $_temp0 en $_temp1. Solo se muestran comparaciones cuando hay suficientes datos de ambas semanas.';
  }

  @override
  String get versusLastWeekDescription =>
      'Comparación de esta semana con los siete días anteriores.';

  @override
  String get noPriorWeek => 'sin semana anterior';

  @override
  String get aboutTheSame => 'casi igual';

  @override
  String percentagePoints(String value) {
    return '$value puntos';
  }

  @override
  String get daysByTimeInRange => 'Días por tiempo en el intervalo';

  @override
  String get daysByTimeInRangeDescription =>
      'Ordenados por el tiempo que la glucosa estuvo dentro del intervalo.';

  @override
  String get mostInRange => 'Más tiempo en el intervalo';

  @override
  String get leastInRange => 'Menos tiempo en el intervalo';

  @override
  String weekdayRangeSummary(String day, int percent, String average) {
    return '$day · $percent % en el intervalo · media $average';
  }

  @override
  String get topSpikes => 'Picos principales';

  @override
  String get topSpikesDescription => 'Las mayores subidas de esta semana.';

  @override
  String noSpikesThisWeek(String high) {
    return 'Esta semana ninguna lectura superó $high.';
  }

  @override
  String spikeRiseExplanation(String amount, String baseline) {
    return 'Subió $amount desde $baseline.';
  }

  @override
  String get weeklyDailyAveragesTitle => 'Medias diarias de esta semana';

  @override
  String get weeklyDailyAveragesDescription =>
      'Lectura media de cada uno de estos siete días.';

  @override
  String get notEnoughReadingsYet => 'Aún no hay suficientes lecturas';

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
      other: '$readingCount lecturas',
      one: '$readingCount lectura',
      zero: 'cero lecturas',
    );
    String _temp1 = intl.Intl.pluralLogic(
      activeDays,
      locale: localeName,
      other: '$activeDays días',
      one: '$activeDays día',
      zero: '0 días',
    );
    String _temp2 = intl.Intl.pluralLogic(
      minimumActiveDays,
      locale: localeName,
      other: '$minimumActiveDays días',
      one: '$minimumActiveDays día',
    );
    return 'En este periodo de siete días hay $_temp0 en $_temp1. Los patrones aparecen cuando hay al menos $minimumReadings lecturas en $_temp2. Así se evita presentar un historial limitado como una tendencia fiable.';
  }

  @override
  String get weeklyRecapDisclaimer =>
      'Estas observaciones de bienestar sirven para la experimentación personal. OpenGlucose no es un dispositivo médico y este resumen no constituye un diagnóstico ni asesoramiento médico. Consulta a un profesional cualificado para tomar decisiones sobre tu salud.';

  @override
  String get aiInsights => 'Análisis con IA';

  @override
  String get aiWellnessPrivacyNotice =>
      'La IA en la nube está desactivada por defecto. La prueba de conexión no envía datos de salud. Solo se comparten estadísticas cuando confirmas el envío de un resumen. Solo para bienestar.';

  @override
  String get customCloudProvider => 'Proveedor de nube personalizado';

  @override
  String get advancedSendsAggregatesOffDevice =>
      'Avanzado · envía datos agregados fuera del dispositivo';

  @override
  String get enableCloudAi => 'Activar la IA en la nube';

  @override
  String get cloudAiDisabledByDefault =>
      'Desactivada por defecto. Requiere tu propia clave de API.';

  @override
  String get apiBaseUrl => 'URL base compatible con OpenAI';

  @override
  String get aiModel => 'Modelo';

  @override
  String get authScheme => 'Método de autenticación';

  @override
  String get authSchemeBearer => 'Bearer (compatible con OpenAI)';

  @override
  String get authSchemeXApiKey => 'x-api-key';

  @override
  String get apiKeyStoredSecurely => 'Clave de API (guardada de forma segura)';

  @override
  String get aiSessionKey => 'Clave de API para esta sesión';

  @override
  String get aiSessionKeyHint =>
      'Esta versión no puede guardar claves en el llavero. Introduce una clave cada vez que inicies la aplicación.';

  @override
  String get aiSessionKeyActive =>
      'Clave en memoria. Deja el campo vacío para conservarla para este proveedor.';

  @override
  String get aiSessionWarning =>
      'El llavero no está disponible. OpenGlucose mantendrá la clave en memoria hasta que la elimines o salgas de la aplicación. Al cerrar la ventana, la aplicación sigue en ejecución.';

  @override
  String get aiSessionConfirm => '¿Usar esta clave para esta sesión?';

  @override
  String get aiSessionAccept => 'Usar en esta sesión';

  @override
  String get aiSessionLocal => 'No se envían datos al guardar el proveedor.';

  @override
  String get aiSessionSaved =>
      'Proveedor guardado. La clave estará disponible hasta que salgas de la aplicación.';

  @override
  String get aiSessionPrivacy =>
      'La IA en la nube es opcional. Las estadísticas solo se comparten al confirmar el envío de un resumen. Las lecturas individuales y las notas se quedan en este Mac. Solo para bienestar.';

  @override
  String get aiSendTitle => '¿Enviar un resumen de 24 horas?';

  @override
  String get aiSendDetails =>
      'Este proveedor recibirá tu clave de API para autenticarte, estadísticas de glucosa, recuentos de eventos y el total de carbohidratos registrados. Se aplica su política de conservación de datos. OpenGlucose guarda el resultado en este dispositivo.';

  @override
  String get aiSummaryTitle => 'Resumen de glucosa de 24 horas';

  @override
  String get aiSummaryAverage => 'Glucosa media';

  @override
  String get aiSummaryRange => 'Del mínimo al máximo';

  @override
  String get aiSummarySpread => 'Desviación estándar';

  @override
  String get aiSummaryDisclaimer =>
      'El proveedor eligió estas estadísticas. OpenGlucose calculó los valores en este dispositivo. Solo para fines de bienestar.';

  @override
  String get aiSendAction => 'Enviar resumen';

  @override
  String get aiProviderChanged =>
      'Introduce una nueva clave para el nuevo proveedor o método de autenticación.';

  @override
  String get aiInvalidProvider =>
      'Introduce un modelo y una URL HTTPS sin credenciales, parámetros de consulta ni fragmentos. Escribe la clave únicamente en el campo de clave de API.';

  @override
  String get aiSaveFailed =>
      'No se pudieron guardar los ajustes del proveedor. Vuelve a intentarlo.';

  @override
  String get aiStorageFailed =>
      'El almacenamiento seguro no está disponible. Desbloquea el dispositivo y vuelve a intentarlo.';

  @override
  String get aiMissingCoverage =>
      'El resumen necesita al menos 24 lecturas que abarquen 12 horas del último día. No se envió nada.';

  @override
  String get aiNeedsKey =>
      'Introduce una clave de API para activar la IA en la nube durante esta sesión.';

  @override
  String get apiKeySavedMask => '•••••••• (guardada)';

  @override
  String get pasteApiKey => 'Pega tu clave';

  @override
  String get apiKeySavedHint =>
      'Ya hay una clave guardada. Deja el campo vacío para conservarla.';

  @override
  String get apiKeyPlainTextHint => 'Nunca se guarda como texto sin cifrar.';

  @override
  String get saveProvider => 'Guardar proveedor';

  @override
  String get removeKey => 'Eliminar clave';

  @override
  String get aiGenerateSummary => 'Generar resumen';

  @override
  String get aiTestConnection => 'Probar conexión';

  @override
  String get aiTestTitle => '¿Guardar el proveedor y probar la conexión?';

  @override
  String get aiTestDetails =>
      'El proveedor recibe tu clave de API, el nombre del modelo y una solicitud de responder «OK». No se envían datos de salud.';

  @override
  String get aiTestAccept => 'Guardar y probar';

  @override
  String get aiTesting => 'Probando conexión…';

  @override
  String get aiTestPassed => 'Conexión verificada.';

  @override
  String get aiTestFailed =>
      'No se pudo verificar la conexión. Revisa los ajustes del proveedor.';

  @override
  String get providerSettingsSaved => 'Guardado.';

  @override
  String get apiKeyRemoved => 'Clave de API eliminada.';

  @override
  String get savingProviderSettings => 'Guardando los ajustes del proveedor…';

  @override
  String get enableCloudAiBeforeTesting =>
      'Activa la IA en la nube antes de hacer la prueba.';

  @override
  String get addApiKeyBeforeTesting => 'Primero introduce una clave de API.';

  @override
  String get generatingAiInsight => 'Generando…';

  @override
  String get aiDisabledOrNoKey =>
      'La IA está desactivada o no se ha configurado una clave.';

  @override
  String generatedAndSaved(String title) {
    return 'Se generó y guardó «$title».';
  }

  @override
  String get couldNotGenerateAiInsight =>
      'No se pudo generar el análisis con IA.';

  @override
  String get integrations => 'Integraciones';

  @override
  String get integrationsIntro =>
      'Elige qué quieres ver en el gráfico y qué quieres compartir con Salud de Apple.';

  @override
  String get healthChartTitle => 'Mostrar en el gráfico';

  @override
  String get healthChartAppleIntro =>
      'Lee las últimas 24 horas de Salud de Apple. Abre un grupo para elegir datos por separado.';

  @override
  String get healthChartAllowAll => 'Permitir todo';

  @override
  String get healthChartTurnOffAll => 'Desactivar todo';

  @override
  String get healthChartPeriods => 'Sueño y entrenamientos';

  @override
  String get healthChartFoodDrinks => 'Comida y bebida';

  @override
  String get healthConnect => 'Health Connect';

  @override
  String get healthConnectSubtitle =>
      'Sueño, alimentación, entrenamientos y más';

  @override
  String get healthConnectIntro =>
      'Muestra tu actividad en el gráfico o comparte tus lecturas de glucosa con Health Connect.';

  @override
  String get healthActivities => 'Actividades';

  @override
  String get samsungHealthTitle => 'Samsung Health y Galaxy Watch';

  @override
  String get samsungHealthSetup =>
      'En Samsung Health → Ajustes → Health Connect, permite que Samsung Health escriba datos de sueño y ejercicio. Activa aquí Sueño y Entrenamientos para verlos en el gráfico de Ahora.';

  @override
  String get samsungHealthSync =>
      'Desliza hacia abajo en Samsung Health para sincronizar el reloj. Después, actualiza el gráfico aquí.';

  @override
  String get healthConnectExportTitle => 'Exportar a Health Connect';

  @override
  String get healthConnectExportDescription =>
      'Pulsa Sincronizar ahora para compartir las lecturas de glucosa confirmadas del sensor con su fecha y hora. Samsung Health puede leerlas si lo permites en Health Connect.';

  @override
  String get healthConnectEnableFirst =>
      'Activa la exportación a Health Connect antes de sincronizar.';

  @override
  String get healthConnectGlucoseDenied =>
      'Permite escribir datos de glucosa en Health Connect y vuelve a intentarlo.';

  @override
  String get healthConnectGlucoseFailed =>
      'No se pudieron sincronizar los datos de glucosa. Revisa Health Connect y vuelve a intentarlo.';

  @override
  String get wearGlucoseTitle => 'Glucosa en Wear OS';

  @override
  String get wearGlucoseSetup =>
      'Instala OpenGlucose y añade su complicación a la esfera. Todos los relojes vinculados cercanos con esta complicación pueden mostrar cada lectura de glucosa hasta 10 minutos, incluso si se bloquean o desconectan. Los Servicios de Google Play pueden transmitir las lecturas a través de los servidores de Google.';

  @override
  String get wearGlucoseDisableFailed =>
      'Se ha detenido el envío. Podría reanudarse al reiniciar. Intenta desactivarlo de nuevo.';

  @override
  String get wearGlucoseRetryDisable => 'Reintentar la desactivación';

  @override
  String get wearGlucoseUnavailable =>
      'No se pudo contactar con el reloj. Revisa la aplicación del reloj y la conexión.';

  @override
  String get wearGlucoseWaiting => 'Esperando una lectura reciente.';

  @override
  String get wearGlucoseFailed =>
      'No se pudo guardar la preferencia del reloj.';

  @override
  String get wearGlucoseSent => 'Enviado al reloj';

  @override
  String get wearGlucoseRetry => 'Volver a enviar';

  @override
  String get healthConnectPermissions =>
      'Desactiva una categoría para quitarla del gráfico. Android puede agrupar permisos relacionados. Gestiona el acceso en Health Connect.';

  @override
  String get healthConnectOpen => 'Abrir Health Connect';

  @override
  String get healthConnectUnavailable =>
      'Health Connect no está disponible. Comprueba si hay alguna actualización o instala la aplicación en un dispositivo compatible.';

  @override
  String get healthConnectDenied =>
      'Permite el acceso en Health Connect y vuelve a intentarlo.';

  @override
  String get healthConnectReadOnly =>
      'Solo lectura. Gestiona este registro en Health Connect.';

  @override
  String get healthConnectSleepDetail =>
      'Las fases de sueño separadas por hasta 30 minutos forman una sola sesión. Las pausas no cuentan como sueño. Si no hay datos de fases, se cuenta todo el tiempo registrado.';

  @override
  String get healthChartDemo =>
      'Los datos de salud no están disponibles con valores de glucosa simulados.';

  @override
  String get healthChartRecords => 'Ver registros';

  @override
  String get healthChartFood => 'Alimentos y calorías';

  @override
  String get healthChartFoodDetail =>
      'Nombres de los alimentos, si están disponibles, calorías, carbohidratos, proteínas, grasas, azúcar y fibra.';

  @override
  String get healthChartWater => 'Agua';

  @override
  String get healthChartCaffeine => 'Cafeína';

  @override
  String get healthChartActiveEnergy => 'Calorías activas';

  @override
  String get healthChartBasalEnergy => 'Calorías en reposo';

  @override
  String get healthChartBasalEstimate =>
      'Health Connect puede estimar las calorías en reposo a partir de tu tasa metabólica basal.';

  @override
  String get healthChartSteps => 'Pasos';

  @override
  String get healthChartDistance => 'Distancia';

  @override
  String get healthChartWalkingRunning => 'Distancia al caminar y correr';

  @override
  String get healthChartExerciseTime => 'Minutos de ejercicio';

  @override
  String get healthChartFlights => 'Pisos subidos';

  @override
  String get healthChartHeartRate => 'Frecuencia cardíaca';

  @override
  String get healthChartRestingHeartRate => 'Frecuencia cardíaca en reposo';

  @override
  String get healthChartHrv => 'Variabilidad de la frecuencia cardíaca';

  @override
  String get healthChartRespiratoryRate => 'Frecuencia respiratoria';

  @override
  String get healthChartOxygen => 'Oxígeno en sangre';

  @override
  String get healthChartWeight => 'Peso';

  @override
  String get healthChartBodyFat => 'Grasa corporal';

  @override
  String get healthChartMindful => 'Atención plena';

  @override
  String get healthChartCalories => 'Calorías consumidas';

  @override
  String get healthChartCarbs => 'Carbohidratos';

  @override
  String get healthChartProtein => 'Proteínas';

  @override
  String get healthChartFat => 'Grasas';

  @override
  String get healthChartSugar => 'Azúcar';

  @override
  String get healthChartFiber => 'Fibra';

  @override
  String get healthChartDrinks => 'Agua y cafeína';

  @override
  String get healthChartActivity => 'Movimiento y energía';

  @override
  String get healthChartBody => 'Cuerpo y atención plena';

  @override
  String get healthChartHourlyTotal => 'Total de este periodo.';

  @override
  String get healthChartHourlyAverage => 'Media de este periodo.';

  @override
  String get healthChartBreathsUnit => 'resp/min';

  @override
  String get healthChartStepUnit => 'pasos';

  @override
  String get healthChartFlightUnit => 'pisos';

  @override
  String get healthChartMinuteUnit => 'min';

  @override
  String get healthChartBeatUnit => 'lpm';

  @override
  String get healthGlucoseExport => 'Exportación de glucosa';

  @override
  String get healthChartIntro =>
      'Los datos de las últimas 24 horas se actualizan al abrir la aplicación y cada 5 minutos mientras está activa. Estos datos no se incluyen en Registro.';

  @override
  String get healthChartSleep => 'Sueño';

  @override
  String get healthChartWorkout => 'Entrenamientos';

  @override
  String get healthChartRefreshing => 'Actualizando…';

  @override
  String get healthChartAuthorizing => 'Esperando permiso…';

  @override
  String get healthChartAuthorizationTimeout =>
      'Se agotó el tiempo de espera para solicitar permiso. Revisa los permisos de salud y vuelve a intentarlo.';

  @override
  String get healthChartRefresh => 'Actualizar gráfico';

  @override
  String get healthChartEmpty =>
      'No hay datos accesibles de las últimas 24 horas. Revisa los ajustes para compartir datos.';

  @override
  String get healthChartUnavailable =>
      'Salud de Apple no está disponible en este dispositivo.';

  @override
  String get healthChartFailed =>
      'No se pudieron actualizar los datos. Desbloquea el teléfono y vuelve a intentarlo.';

  @override
  String get healthChartSaveFailed =>
      'No se pudo guardar esta opción. Revisa los permisos del sistema antes de volver a abrir la aplicación.';

  @override
  String get healthChartEventsHidden =>
      'En Ajustes → Diseño, activa Mostrar eventos en el gráfico para ver estos periodos.';

  @override
  String get healthChartReadOnly =>
      'Solo lectura. Gestiona este registro en Salud de Apple.';

  @override
  String get healthChartSleepDetail =>
      'Las fases de sueño separadas por hasta 30 minutos forman una sola sesión. Las pausas y los registros de tiempo en cama no cuentan como sueño.';

  @override
  String get healthChartWorkoutDetail =>
      'Los entrenamientos con horarios idénticos aparecen una sola vez. Los demás se muestran por separado.';

  @override
  String get healthChartPermissions =>
      'Las marcas indican qué has elegido para el gráfico. Gestiona el acceso de lectura en la app Salud.';

  @override
  String get chartMissingReading => 'No hay lecturas en este momento';

  @override
  String get appleHealthExportDescription =>
      'Activa la exportación y pulsa Sincronizar ahora para enviar a Salud de Apple los valores de glucosa confirmados del sensor con su fecha y hora. No se aplican los ajustes de visualización. Si vuelves a intentarlo después de una interrupción, podrían crearse duplicados.';

  @override
  String get appleHealthOnlyOnIos =>
      'Salud de Apple solo está disponible en iOS.';

  @override
  String get appleHealthDisabledWithSimulatedData =>
      'La exportación a Salud de Apple se desactiva cuando se usan datos simulados o de un sensor de prueba.';

  @override
  String get exportToAppleHealth => 'Exportar a Salud de Apple';

  @override
  String get neverSynced => 'Nunca se ha sincronizado';

  @override
  String lastSyncedAt(String time) {
    return 'Última sincronización: $time';
  }

  @override
  String get syncNow => 'Sincronizar ahora';

  @override
  String get appleHealthExportUnavailableInThisMode =>
      'La exportación a Salud de Apple no está disponible en este modo.';

  @override
  String get appleHealthAccessNotGranted =>
      'No se concedió acceso a Salud de Apple.';

  @override
  String get turnOnAppleHealthBeforeSyncing =>
      'Activa la exportación a Salud de Apple antes de sincronizar.';

  @override
  String appleHealthSyncedReadings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'lecturas',
      one: 'lectura',
    );
    return 'Sincronización completa: $count $_temp0.';
  }

  @override
  String appleHealthSyncPartial(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'lecturas',
      one: 'lectura',
    );
    return 'Se sincronizó un total de $count $_temp0 y se detuvo la exportación.';
  }

  @override
  String appleHealthSyncPartialWithReason(int count, String reason) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'lecturas',
      one: 'lectura',
    );
    return 'Se sincronizó un total de $count $_temp0 y se detuvo la exportación. Motivo: $reason';
  }

  @override
  String get appleHealthAlreadyUpToDate => 'Ya está al día.';

  @override
  String get appleHealthExportFailed => 'Error al exportar.';

  @override
  String get appleHealthSampleRejected =>
      'HealthKit rechazó una muestra de glucosa.';

  @override
  String get appleHealthCouldNotSaveSample =>
      'Salud de Apple no pudo guardar una muestra de glucosa.';

  @override
  String get appleHealthExportCouldNotComplete =>
      'No se pudo completar la exportación a Salud de Apple.';

  @override
  String get appleHealthWritesDisabled =>
      'En este modo no se pueden guardar datos en Salud de Apple.';

  @override
  String get macosWelcomeTitle => 'OpenGlucose para Mac';

  @override
  String get macosWelcomeBody =>
      'Explora las tendencias de glucosa con lecturas de ejemplo. El panel de ejemplo funciona sin sensor. La compatibilidad depende del Mac y del firmware del sensor.';

  @override
  String get macosWelcomeContinue => 'Continuar a OpenGlucose';

  @override
  String get macosMenuBarAdjusted => 'Ajustado';

  @override
  String get macosWelcomeSaveFailed =>
      'No se pudo guardar tu selección. Vuelve a intentarlo.';

  @override
  String get macosPreviewLimitations => 'Limitaciones de macOS';

  @override
  String get macosTransportPreview => 'Bluetooth en el Mac';

  @override
  String get macosTransportPreviewDescription =>
      'La sincronización se ha probado con un Mac y un sensor. No se han verificado otras configuraciones. «Desvincular sensor» es una función experimental. OpenGlucose no puede eliminar el enlace Bluetooth del sistema en el Mac.';

  @override
  String get messageWarmupTitle => 'En calentamiento';

  @override
  String get messageWarmupBody =>
      'Las lecturas aparecerán cuando el sensor termine de calentarse.';

  @override
  String get messageTapReadingTitle => 'Consejo';

  @override
  String get messageTapReadingBody =>
      'Pulsa un punto del gráfico para ver la lectura y la hora exactas.';

  @override
  String get scenarioWarmup => 'Calentamiento';

  @override
  String get scenarioActiveNormal => 'Activo — normal';

  @override
  String get scenarioActiveHigh => 'Activo — glucosa alta (alerta)';

  @override
  String get scenarioActiveLow => 'Activo — glucosa baja (alerta)';

  @override
  String get scenarioRapidRise => 'Subida rápida';

  @override
  String get scenarioRapidFall => 'Bajada rápida';

  @override
  String get scenarioExpiringSoon => 'Caduca pronto';

  @override
  String get scenarioExpired => 'Caducado';

  @override
  String get scenarioSignalLoss => 'Pérdida de señal';

  @override
  String get scenarioDisconnected => 'Desconectado';

  @override
  String get scenarioMultiSensorHistory => 'Historial de varios sensores';

  @override
  String get scenarioError => 'Error';

  @override
  String get scenarioWarmupDescription =>
      'En el periodo de calentamiento de aproximadamente una hora. Aún no hay lecturas.';

  @override
  String get scenarioActiveNormalDescription =>
      'Glucosa dentro del intervalo, con pequeñas oscilaciones.';

  @override
  String get scenarioActiveHighDescription =>
      'Glucosa alta sostenida. Activa una alerta de glucosa alta.';

  @override
  String get scenarioActiveLowDescription =>
      'Glucosa baja sostenida. Activa una alerta de glucosa baja.';

  @override
  String get scenarioRapidRiseDescription =>
      'La glucosa sube rápidamente (tendencia ascendente).';

  @override
  String get scenarioRapidFallDescription =>
      'La glucosa baja rápidamente (tendencia descendente).';

  @override
  String get scenarioExpiringSoonDescription =>
      'Al sensor de 15 días le quedan unas horas de uso.';

  @override
  String get scenarioExpiredDescription =>
      'Sensor caducado. Se muestra el fin de la sesión.';

  @override
  String get scenarioSignalLossDescription =>
      'Conectado, pero sin señal. Las lecturas están desactualizadas.';

  @override
  String get scenarioDisconnectedDescription =>
      'Desconectado, con los últimos datos disponibles.';

  @override
  String get scenarioMultiSensorHistoryDescription =>
      'Sensor actual con el historial conservado del sensor anterior.';

  @override
  String get scenarioErrorDescription => 'Error grave sin datos utilizables.';

  @override
  String get glanceNow => 'Ahora';

  @override
  String get glanceTrends => 'Tendencias';

  @override
  String get glanceLog => 'Registro';

  @override
  String get glanceInRange => 'En el intervalo';

  @override
  String get glanceHigh => 'Por encima del intervalo';

  @override
  String get glanceLow => 'Por debajo del intervalo';

  @override
  String get glanceDelayed => 'Lectura retrasada';

  @override
  String get glanceUnknownTime => 'Hora no disponible';

  @override
  String get glanceFuture => 'Revisa la hora de la lectura';

  @override
  String get glanceHistory => 'Historial';

  @override
  String get glanceDesign => 'Diseño';

  @override
  String get glanceDesignCaption => 'Apariencia, texto y gráfico';

  @override
  String get glanceMode => 'Apariencia';

  @override
  String get glanceLight => 'Claro';

  @override
  String get glanceDark => 'Oscuro';

  @override
  String get glanceSystem => 'Sistema';

  @override
  String get glanceText => 'Tamaño del texto';

  @override
  String get glanceStandard => 'Estándar';

  @override
  String get glanceLarge => 'Grande';

  @override
  String get glanceLarger => 'Más grande';

  @override
  String get glanceDefaultWindow => 'Periodo predeterminado';

  @override
  String get glanceRangeBand => 'Sombrear el intervalo de referencia';

  @override
  String get glanceRangeColors => 'Colores del estado de la glucosa';

  @override
  String get glanceEventColors => 'Colores de los eventos';

  @override
  String get glanceEvents => 'Mostrar eventos en el gráfico';

  @override
  String get glanceSaveError => 'No se pudieron guardar los cambios de diseño.';

  @override
  String get glanceAdjusted => 'Ajustado';

  @override
  String get glanceDemo => 'Demo';

  @override
  String get glanceReturn => 'Volver a lo más reciente';

  @override
  String get glanceSteady => 'Estable';

  @override
  String get glanceRising => 'En ascenso';

  @override
  String get glanceFalling => 'En descenso';

  @override
  String get glanceSample => 'Datos de ejemplo';

  @override
  String get glanceReset => 'Restablecer diseño';

  @override
  String get glanceSyncing => 'Sincronizando';

  @override
  String get chartNoReadings => 'No hay lecturas en este periodo';

  @override
  String get chartMorePeriods => 'Más periodos';

  @override
  String get chartProvisional => 'Provisional';

  @override
  String chartEventGroup(int count) {
    return '$count eventos';
  }

  @override
  String get peakAtSelection => 'En el pico';

  @override
  String get peakIntervalEndHint =>
      'Para el sueño y el ejercicio, esta es la hora de finalización.';

  @override
  String get peakUnlabeledRise => 'Subida sin etiquetar';

  @override
  String peakRise(String change, String duration) {
    return '$change en $duration';
  }

  @override
  String peakTimeBefore(String duration) {
    return '$duration antes del pico';
  }

  @override
  String get fastingTitle => 'Ayuno';

  @override
  String get fastingEatingWindow => 'Ventana de comidas';

  @override
  String fastingElapsed(String duration) {
    return 'Ayuno: $duration';
  }

  @override
  String fastingAbout(String duration) {
    return 'Ayuno: unas $duration';
  }

  @override
  String fastingUpTo(String duration) {
    return 'Ayuno: hasta $duration';
  }

  @override
  String fastingOpens(String time) {
    return 'Comer desde las $time';
  }

  @override
  String fastingCloses(String time) {
    return 'Comer hasta las $time';
  }

  @override
  String get fastingUnknown => 'Registra tu última comida';

  @override
  String get fastingLow => 'Por debajo de tu rango';

  @override
  String get fastingLowDetail => 'Temporizador de ayuno oculto';

  @override
  String fastingGoal(String duration) {
    return 'Meta $duration';
  }

  @override
  String fastingSince(String time) {
    return 'Última comida $time';
  }

  @override
  String get fastingGuess => 'Estimado a partir de una subida de glucosa';

  @override
  String get fastingReview => '¿No fue comida? Revisa la subida';

  @override
  String get fastingGap =>
      'Faltan algunas lecturas. Es posible que hayas comido después.';

  @override
  String get fastingStarts => 'Empieza a las';

  @override
  String get fastingPossibleMeal => 'Posible comida';

  @override
  String fastingDetect(String limit) {
    return 'Una subida clara puede cambiar la estimación del ayuno incluso por debajo de $limit. Toca «?» para confirmar o descartar una comida. Registra las comidas que no causen una subida.';
  }

  @override
  String get fastingSafety =>
      'El ayuno puede causar glucosa baja. Consulta antes a tu médico si tomas medicamentos para la diabetes, estás embarazada o has tenido un trastorno alimentario.';

  @override
  String get fastingOff => 'Desactivado';

  @override
  String peakAsk(String value) {
    return 'Subida a $value. Añade qué pasó';
  }

  @override
  String get peakEarlier => '5 minutos antes';

  @override
  String get peakLater => '5 minutos después';

  @override
  String get peakNotFood => 'No comí';

  @override
  String get peakNotFoodNote => 'Subida sin comer';

  @override
  String get peakUndo => 'Deshacer';

  @override
  String peakEventAt(String time) {
    return 'Hora del evento: $time';
  }

  @override
  String get peakTitle => 'Pico';

  @override
  String peakPosition(int index, int count) {
    return 'Pico $index de $count';
  }

  @override
  String get peakPrevious => 'Pico anterior';

  @override
  String get peakNext => 'Pico siguiente';

  @override
  String get peakEventSaved => 'Evento guardado en el registro.';

  @override
  String peakChange(String change, String start, String time) {
    return '$change respecto a la lectura inicial de $start ($time)';
  }

  @override
  String get journalAddEvent => 'Añadir evento';

  @override
  String get mealName => 'Nombre de la comida';

  @override
  String get mealCarbs => 'Carbohidratos';

  @override
  String get mealCalories => 'Calorías';

  @override
  String get mealFieldsOptional => 'Todos los campos son opcionales.';

  @override
  String get mealInvalidAmount => 'Introduce un número mayor o igual a 0.';

  @override
  String get mealAddFavorite => 'Añadir a comidas favoritas';

  @override
  String get mealRemoveFavorite => 'Quitar de comidas favoritas';

  @override
  String get mealFavorite => 'Comida favorita';

  @override
  String get journalMeal => 'Comida';

  @override
  String get mealGlucoseTitle => 'Glucosa antes y después de esta comida';

  @override
  String get mealGlucoseBaseline => '30 min antes · media';

  @override
  String get mealGlucosePeak => '2 horas después · máximo';

  @override
  String get mealGlucoseChange => 'Cambio respecto a la media';

  @override
  String get mealGlucoseWaiting =>
      'Vuelve a consultar los datos dos horas después de esta comida.';

  @override
  String get mealGlucoseInsufficient =>
      'No hay suficientes lecturas confirmadas en torno a esta comida o faltan datos en parte del periodo.';

  @override
  String get mealGlucoseCaveat =>
      'La coincidencia en el tiempo por sí sola no demuestra la causa de un cambio.';

  @override
  String get mealGlucoseAtPeak => 'Hora del pico';

  @override
  String get mealGlucoseOverlap => 'Se registró otra comida en este periodo.';

  @override
  String get journalExercise => 'Ejercicio';

  @override
  String get journalSleep => 'Sueño';

  @override
  String get journalCoffee => 'Café';

  @override
  String get journalMood => 'Estado de ánimo';

  @override
  String get journalNote => 'Nota';

  @override
  String get journalEvent => 'Evento';

  @override
  String get journalEvents => 'Eventos';

  @override
  String get chartWindowEvents => 'Ver eventos de este periodo';

  @override
  String get journalDelete => 'Eliminar';

  @override
  String get journalDeleteQuestion => '¿Eliminar este evento?';

  @override
  String get journalLoadError => 'No se pudo abrir tu registro.';

  @override
  String get journalSaveError =>
      'No se pudo guardar el evento. Vuelve a intentarlo.';

  @override
  String get journalDeleteError =>
      'No se pudo eliminar el evento. Vuelve a intentarlo.';

  @override
  String get journalEmpty => 'Aún no hay eventos';

  @override
  String get journalStart => 'Inicio';

  @override
  String get journalEnd => 'Fin';

  @override
  String get journalTime => 'Hora';

  @override
  String get journalInvalidRange => 'El fin debe ser posterior al inicio.';

  @override
  String get journalFuture => 'Elige una hora que ya haya pasado.';

  @override
  String get copyPreviousMeal => 'Copiar una comida anterior';

  @override
  String get previousMeals => 'Comidas anteriores';

  @override
  String get mealFavorites => 'Favoritos';

  @override
  String get recentMeals => 'Comidas recientes';

  @override
  String get searchMeals => 'Buscar comidas';

  @override
  String get noMatchingMeals => 'No hay comidas que coincidan';

  @override
  String get noMealsToCopy => 'No hay comidas para copiar';

  @override
  String get journalToday => 'Hoy';

  @override
  String get journalFilter => 'Filtrar por tipo de evento';

  @override
  String get journalAllEvents => 'Todos los eventos';

  @override
  String get journalSample => 'Solo un ejemplo · Los cambios son temporales';

  @override
  String get journalMoodPrompt => '¿Cómo te sientes?';

  @override
  String get journalNotePrompt => 'Escribe una nota';

  @override
  String get journalInvalidTime => 'Esa hora local no existe. Elige otra.';

  @override
  String get trendsProfile => 'Perfil diario';

  @override
  String get trendsDetails => 'Detalles';

  @override
  String get trendsDailyDescription =>
      'Medianas por intervalos de media hora según la hora local. El sombreado muestra el 50 % y el 90 % centrales de los valores diarios. Los huecos indican que faltan datos.';

  @override
  String get trendsDayDescription =>
      'Mediana de glucosa por cada media hora de las últimas 24 horas. Los huecos indican que faltan datos.';

  @override
  String get trendsDayCandlesDescription =>
      'Cada intervalo de media hora muestra la mediana de las lecturas. Las cajas muestran el 50 % central de las lecturas y los bigotes, el 90 % central. Los huecos indican que faltan datos.';

  @override
  String get trendsDailyCandlesDescription =>
      'Cada intervalo de media hora muestra la mediana de las medianas diarias. Las cajas muestran el 50 % central de las medianas diarias y los bigotes, el 90 % central. Los huecos indican que faltan datos.';

  @override
  String get trendsAdjusted => 'Ajuste de visualización aplicado';

  @override
  String trendsRangeSummary(int below, int inside, int above) {
    return '$below % por debajo · $inside % en el intervalo · $above % por encima';
  }

  @override
  String get trendsEmpty => 'Se necesita más historial para este periodo.';

  @override
  String get betaLabel => 'Beta';

  @override
  String betaPossibleSensor(String family) {
    return 'Posible sensor de $family';
  }

  @override
  String get betaServicesOnly =>
      'Solo prueba de Bluetooth. Sin lecturas de glucosa ni historial.';

  @override
  String get betaDiscoveryOnly =>
      'Solo detección. La app no puede conectarse a este sensor.';

  @override
  String get betaCheckConnection => 'Comprobar conexión';

  @override
  String betaCheckTitle(String family) {
    return '¿Comprobar la conexión con $family?';
  }

  @override
  String get betaCheckWarning =>
      'Esta función beta puede tener errores e interrumpir la conexión de otro receptor. Comprueba solo tu propio sensor.';

  @override
  String get betaCheckScope =>
      'OpenGlucose se conecta brevemente, comprueba los servicios Bluetooth y se desconecta. No lee valores de glucosa ni el historial. No uses esta comprobación para tomar decisiones médicas.';

  @override
  String get betaChecking => 'Comprobando conexión…';

  @override
  String get betaCheckMatched =>
      'Se encontraron los servicios Bluetooth previstos. Esto no confirma el modelo ni permite leer valores de glucosa.';

  @override
  String get betaCheckMismatch =>
      'Los servicios Bluetooth no coinciden. Puede que el dispositivo sea de otro modelo.';

  @override
  String get betaCheckFailed =>
      'No se pudo completar la comprobación. Revisa Bluetooth y mantén el sensor cerca.';

  @override
  String get betaCheckUnavailable =>
      'Ya no se puede comprobar este dispositivo. Vuelve a buscar.';

  @override
  String get trendsCoverageHint =>
      'Las tendencias se muestran al alcanzar todos los mínimos.';

  @override
  String get trendsCoverageSpan => 'De la primera a la última lectura';

  @override
  String trendsGapSummary(int count, String threshold, String longest) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'intervalos',
      one: 'intervalo',
    );
    return '$count $_temp0 ≥ $threshold · máximo $longest';
  }

  @override
  String trendsGapDescription(int count, String threshold, String longest) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'intervalos',
      one: 'intervalo',
    );
    return '$count $_temp0 de al menos $threshold entre lecturas. El más largo fue de $longest.';
  }

  @override
  String trendsCoverageValue(String current, String minimum) {
    return 'Valor actual: $current. Mínimo: $minimum.';
  }

  @override
  String trendsCoverageMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'minutos',
      one: 'minuto',
    );
    return '$minutes $_temp0';
  }

  @override
  String get betaMultipleNearby =>
      'Hay varios dispositivos que coinciden. Aléjate de otros sensores y repite la búsqueda.';

  @override
  String get sensorQrScan => 'Escanear código del envase';

  @override
  String get sensorQrHint =>
      'Centra en la cámara un solo código del envase del sensor.';

  @override
  String get sensorQrUnsupported =>
      'Este código no contiene un número de serie que OpenGlucose pueda usar. Compara los últimos cuatro caracteres de la etiqueta.';

  @override
  String get sensorQrDenied =>
      'El acceso a la cámara está desactivado. Permítelo en los ajustes del sistema o compara la etiqueta tú mismo.';

  @override
  String get sensorQrFailed =>
      'No se pudo escanear el código. Inténtalo de nuevo o compara la etiqueta tú mismo.';

  @override
  String get sensorQrMissing => 'Sensor no encontrado';

  @override
  String get sensorQrMatched => 'Sensor encontrado';

  @override
  String get sensorQrNoMatch =>
      'Ningún sensor cercano coincide con este número de serie. Acércalo y vuelve a intentarlo.';

  @override
  String get sensorQrConfirm =>
      'El número de serie coincide. ¿Conectar con este sensor?';

  @override
  String get libreNfcAction => 'Comprobar sensor Libre';

  @override
  String get libreNfcHold =>
      'Acerca la parte superior del teléfono al sensor y no lo muevas.';

  @override
  String get libreNfcFound =>
      'Es un sensor FreeStyle Libre 2 (Gen1). OpenGlucose todavía no puede leer su glucosa.';

  @override
  String get libreNfcOff =>
      'El NFC está desactivado. Actívalo en los ajustes del sistema e inténtalo de nuevo.';

  @override
  String get libreNfcUnsupported =>
      'Este sensor o teléfono no admite la comprobación.';

  @override
  String get libreNfcFailed =>
      'No se pudo leer el sensor. Mantén el teléfono quieto e inténtalo de nuevo.';

  @override
  String get libreNfcScope =>
      'Esta comprobación beta solo lee el modelo del sensor. No inicia el sensor, no cambia su conexión ni lee la glucosa.';

  @override
  String get betaModelScope =>
      'Si el sensor comunica el nombre del modelo y la versión de firmware, la comprobación los muestra.';

  @override
  String betaModelReported(String model) {
    return 'El sensor indica $model. Esto no activa las lecturas de glucosa.';
  }

  @override
  String get signalCleanupTitle => 'Limpieza de señal';

  @override
  String get signalCleanupOff => 'Desactivada';

  @override
  String get signalCleanupSpikes => 'Quitar picos';

  @override
  String get signalCleanupSmooth => 'Suavizar';

  @override
  String get signalCleanupOffHint => 'Muestra cada lectura sin limpieza.';

  @override
  String get signalCleanupSpikesHint =>
      'Une la línea por encima de lecturas aisladas que se alejan de sus vecinas. Los valores por debajo de tu intervalo de referencia nunca cambian.';

  @override
  String get signalCleanupSmoothHint =>
      'Quita picos aislados y reduce el ruido de la línea. Los valores por debajo de tu intervalo de referencia nunca cambian.';

  @override
  String get signalCleanupCandles =>
      'Las velas siempre muestran las lecturas originales.';

  @override
  String get signalCleanupActive => 'Línea procesada. Las lecturas no cambian.';

  @override
  String get trialUnavailable =>
      'Falta una comida o la hora no es válida. Revisa el registro.';

  @override
  String get trialSeparateDays =>
      'Usa comidas de días distintos sin solapamiento entre los periodos de lectura.';

  @override
  String get trialMixedSources =>
      'Las lecturas proceden de fuentes distintas. Elige comidas con la misma fuente.';

  @override
  String get trialChartTitle =>
      'Cambio respecto a la media de los 30 minutos previos a la comida';

  @override
  String get trialFirstBite => 'Primer bocado';

  @override
  String get trialPeakChange => 'Cambio máximo en las dos primeras horas';

  @override
  String get trialDifference => 'Diferencia entre los cambios máximos (B − A)';

  @override
  String get trialRepeats => 'Pares comparables';

  @override
  String get trialAverageDifference => 'Diferencia media (B − A)';

  @override
  String get trialSmallerCount => 'Pares con menor cambio en B';

  @override
  String get trialNoCause =>
      'Otras diferencias entre días pueden influir en las lecturas. Repite ambas comidas para ver si se mantiene el patrón.';

  @override
  String get sleepReviewEmpty =>
      'Registra el sueño en al menos dos días de los últimos 14. Cada registro necesita al menos tres horas de sueño y lecturas confirmadas sin pausas de más de 15 minutos. En cada noche también hacen falta 10 minutos de lecturas con intervalos de cinco minutos como máximo.';

  @override
  String get sleepReviewRepeated =>
      'Lecturas por debajo de tu intervalo en varias noches';

  @override
  String get sleepReviewNoPattern =>
      'Sin bajadas repetidas en los registros de sueño disponibles';

  @override
  String get sleepReviewCount => 'Noches con bajada / noches comparadas';

  @override
  String get sleepReviewRule =>
      'Una bajada indica lecturas por debajo de tu límite inferior de referencia durante al menos 10 minutos del sueño registrado.';

  @override
  String get sleepReviewCaution =>
      'La presión sobre el sensor al dormir puede afectar a las lecturas. Una bajada por sí sola no explica la causa.';

  @override
  String get sleepReviewChart => 'Tiempo desde el inicio del sueño';

  @override
  String get sleepReviewMinimum => 'Lectura mínima';

  @override
  String get experimentReminderBody => 'Tu próximo paso está listo.';

  @override
  String get expWalk => 'Paseo después de comer';

  @override
  String get expOrder => 'Mismo plato, distinto orden';

  @override
  String get expBreakfast => 'Dos desayunos';

  @override
  String get expMeditate => 'Cinco minutos de calma';

  @override
  String get expSquats => 'Sentadillas antes de comer';

  @override
  String get expMorning => 'Resumen matutino';

  @override
  String get expSuggested => 'Sugerencia para ti';

  @override
  String get expMore => 'Más ideas';

  @override
  String get expSeePlan => 'Ver plan';

  @override
  String get expUsual => 'Rutina habitual';

  @override
  String get expTogether => 'Todo junto';

  @override
  String get expLast => 'Carbohidratos al final';

  @override
  String get expBreakfastA => 'Desayuno habitual';

  @override
  String get expBreakfastB => 'Otro desayuno';

  @override
  String get expQuiet => '5 minutos de meditación';

  @override
  String get expReps => '10 sentadillas';

  @override
  String get expStroll => 'Paseo de 10 minutos';

  @override
  String get expWalkHelp =>
      'Repite la comida otro día. Si te resulta cómodo, camina 10 minutos después de la segunda comida.';

  @override
  String get expOrderHelp =>
      'Mantén las mismas porciones. Un día come todo junto. Otro día empieza con verduras y proteínas y deja los alimentos con almidón para el final.';

  @override
  String get expBreakfastHelp =>
      'Compara dos desayunos habituales en días distintos. Mantén horarios y rutinas similares.';

  @override
  String get expMeditateHelp =>
      'Repite la misma comida otro día. Después de la segunda comida, prueba a meditar cinco minutos en posición sentada.';

  @override
  String get expSquatsHelp =>
      'Repite la comida otro día. Si ya haces sentadillas con comodidad, prueba a hacer 10 justo antes de la segunda comida.';

  @override
  String get expRepeatHint => 'Has registrado esta comida varias veces.';

  @override
  String get expPlanStart => 'Iniciar experimento';

  @override
  String get expUseMeal => 'Usar una comida anterior';

  @override
  String get expConfirmA => 'Esta comida corresponde a A.';

  @override
  String get expNoActivity => 'No hice esta actividad con esa comida.';

  @override
  String get expLogA => 'Registrar primera comida';

  @override
  String get expLogB => 'Registrar segunda comida';

  @override
  String get expFirstHint =>
      'Registra la hora del primer bocado. Usa el mismo nombre cuando repitas una comida.';

  @override
  String get expMealMismatch =>
      'Comprueba el nombre y las porciones con el plan.';

  @override
  String get expNextDay => 'Vuelve otro día para la comida B.';

  @override
  String get expStartActivity => 'Iniciar actividad';

  @override
  String get expFinishActivity => 'Finalizar y guardar';

  @override
  String get expActive => 'En curso';

  @override
  String get expActivityLimit =>
      'La actividad queda fuera del horario previsto. Repite B y conserva los registros.';

  @override
  String get expNext => 'Siguiente paso';

  @override
  String get expReminder => 'Recordarme 20 minutos después del primer bocado';

  @override
  String get expReminderFailed =>
      'No se pudo programar el aviso. Abre Ahora para continuar.';

  @override
  String get expReminderCancelFailed =>
      'No se pudo cancelar el aviso. Inténtalo de nuevo.';

  @override
  String get expStop => 'Detener experimento';

  @override
  String get expKeepLog =>
      'Las comidas y actividades completadas seguirán en el registro.';

  @override
  String get expRepeat => 'Repetir este par';

  @override
  String get expRetryB => 'Repetir B';

  @override
  String get expResults => 'Comparaciones';

  @override
  String get expCompare => 'Ver comparación';

  @override
  String get expForget => 'Quitar comparación';

  @override
  String get expChanged =>
      'Falta una entrada vinculada o se ha modificado. Revisa el registro antes de repetir el experimento.';

  @override
  String get expTiming =>
      'Intenta comer a la misma hora. El gráfico compara las dos horas posteriores a cada comida.';

  @override
  String get expPause => 'Guardar para después';

  @override
  String get expMindfulness => 'Meditación';

  @override
  String get expWalking => 'Paseo';

  @override
  String get expSquatting => 'Sentadillas';
}
