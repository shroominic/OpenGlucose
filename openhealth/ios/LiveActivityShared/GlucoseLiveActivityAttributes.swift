import Foundation

/// The Flutter payload publishes the resolved application language rather than
/// relying on `Locale.current`. This keeps the Live Activity aligned with an
/// in-app language override when it differs from the device language.
enum LiveActivityLanguage: String, Codable, Hashable {
  case english = "en"
  case simplifiedChinese = "zh"
  case spanish = "es"
  case german = "de"
  case french = "fr"

  init(payloadLanguageCode: String?) {
    let normalized = payloadLanguageCode?
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .lowercased()
    self = normalized.flatMap(Self.init(rawValue:)) ?? .english
  }

  // Keep the payload and its precision intact. Localize only the visible number.
  func displayNumber(_ value: String) -> String {
    value.replacingOccurrences(of: ".", with: dateFormatterLocale.decimalSeparator ?? ".")
  }

  var dateFormatterLocale: Locale {
    switch self {
    case .english:
      return Locale(identifier: "en_US")
    case .simplifiedChinese:
      return Locale(identifier: "zh_CN")
    case .spanish:
      return Locale(identifier: "es")
    case .german:
      return Locale(identifier: "de")
    case .french:
      return Locale(identifier: "fr")
    }
  }
}

/// Native strings for the Live Activity. These strings intentionally use the
/// language supplied by Flutter, not the extension's process locale: a person
/// can choose English in an otherwise Chinese device, or the reverse.
enum LiveActivityText {
  static let brandName = "OpenGlucose"

  static func liveGlucose(for language: LiveActivityLanguage) -> String {
    switch language {
    case .english:
      return "Live glucose"
    case .simplifiedChinese:
      return "实时葡萄糖"
    case .spanish:
      return "Glucosa en directo"
    case .german:
      return "Live-Glukosewert"
    case .french:
      return "Glucose en direct"
    }
  }

  static func sensorWarmingUp(for language: LiveActivityLanguage) -> String {
    switch language {
    case .english:
      return "Sensor warming up"
    case .simplifiedChinese:
      return "传感器预热中"
    case .spanish:
      return "Sensor en calentamiento"
    case .german:
      return "Sensor in der Aufwärmphase"
    case .french:
      return "Préchauffage du capteur en cours"
    }
  }

  static func waitingForSensor(for language: LiveActivityLanguage) -> String {
    switch language {
    case .english:
      return "Waiting for sensor"
    case .simplifiedChinese:
      return "正在等待传感器"
    case .spanish:
      return "Esperando al sensor"
    case .german:
      return "Warten auf Sensor"
    case .french:
      return "En attente du capteur"
    }
  }

  static func waitingForGlucoseUpdate(for language: LiveActivityLanguage) -> String {
    switch language {
    case .english:
      return "Waiting for glucose update"
    case .simplifiedChinese:
      return "正在等待葡萄糖更新"
    case .spanish:
      return "Esperando que se actualice la glucosa"
    case .german:
      return "Warten auf neuen Glukosewert"
    case .french:
      return "En attente d’une nouvelle mesure de glucose"
    }
  }

  static func connecting(for language: LiveActivityLanguage) -> String {
    switch language {
    case .english:
      return "Connecting"
    case .simplifiedChinese:
      return "正在连接"
    case .spanish:
      return "Conectando"
    case .german:
      return "Verbindungsaufbau"
    case .french:
      return "Connexion"
    }
  }

  static func error(for language: LiveActivityLanguage) -> String {
    switch language {
    case .english:
      return "Error"
    case .simplifiedChinese:
      return "出错"
    case .spanish:
      return "Error"
    case .german:
      return "Fehler"
    case .french:
      return "Erreur"
    }
  }

  static func stale(for language: LiveActivityLanguage) -> String {
    switch language {
    case .english:
      return "Stale"
    case .simplifiedChinese:
      return "数据已过时"
    case .spanish:
      return "Sin actualizar"
    case .german:
      return "Veraltet"
    case .french:
      return "Données anciennes"
    }
  }

  static func openAppToViewGlucose(for language: LiveActivityLanguage) -> String {
    switch language {
    case .english:
      return "Open the app to view your glucose"
    case .simplifiedChinese:
      return "打开应用查看你的葡萄糖读数"
    case .spanish:
      return "Abre la aplicación para ver tu glucosa"
    case .german:
      return "Öffne die App, um deine Glukosewerte zu sehen"
    case .french:
      return "Ouvrez l’app pour voir votre taux de glucose"
    }
  }

  static func updated(_ time: String, for language: LiveActivityLanguage) -> String {
    switch language {
    case .english:
      return "Updated \(time)"
    case .simplifiedChinese:
      return "更新于 \(time)"
    case .spanish:
      return "Actualizado a las \(time)"
    case .german:
      return "Aktualisiert um \(time)"
    case .french:
      return "Mise à jour à \(time)"
    }
  }

  static func glucoseUnavailable(for language: LiveActivityLanguage) -> String {
    switch language {
    case .english:
      return "Glucose unavailable"
    case .simplifiedChinese:
      return "暂无葡萄糖读数"
    case .spanish:
      return "Glucosa no disponible"
    case .german:
      return "Glukosewert nicht verfügbar"
    case .french:
      return "Taux de glucose indisponible"
    }
  }

  static func staleGlucoseUnavailable(for language: LiveActivityLanguage) -> String {
    switch language {
    case .english:
      return "Glucose unavailable, reading stale"
    case .simplifiedChinese:
      return "暂无葡萄糖读数，数据已过时"
    case .spanish:
      return "Glucosa no disponible, lectura desactualizada"
    case .german:
      return "Glukosewert nicht verfügbar, Messwert veraltet"
    case .french:
      return "Taux de glucose indisponible, mesure trop ancienne"
    }
  }

  static func glucoseValue(
    _ number: String,
    unit: String,
    for language: LiveActivityLanguage
  ) -> String {
    let value = language.displayNumber(number)
    switch language {
    case .english:
      return "Glucose \(value) \(spokenUnit(unit, for: language))"
    case .simplifiedChinese:
      return "葡萄糖读数 \(value) \(spokenUnit(unit, for: language))"
    case .spanish:
      return "Glucosa \(value) \(spokenUnit(unit, for: language))"
    case .german:
      return "Glukosewert \(value) \(spokenUnit(unit, for: language))"
    case .french:
      return "Taux de glucose \(value) \(spokenUnit(unit, for: language))"
    }
  }

  static func warmupRemaining(
    _ minutes: Int,
    for language: LiveActivityLanguage
  ) -> String {
    switch language {
    case .english:
      return minutes == 1
        ? "Sensor warmup, 1 minute remaining"
        : "Sensor warmup, \(minutes) minutes remaining"
    case .simplifiedChinese:
      return "传感器预热中，还剩 \(minutes) 分钟"
    case .spanish:
      return minutes == 1
        ? "Sensor en calentamiento, queda 1 minuto"
        : "Sensor en calentamiento, quedan \(minutes) minutos"
    case .german:
      return minutes == 1
        ? "Sensor in der Aufwärmphase, noch 1 Minute"
        : "Sensor in der Aufwärmphase, noch \(minutes) Minuten"
    case .french:
      return minutes == 1
        ? "Préchauffage du capteur, encore 1 minute"
        : "Préchauffage du capteur, encore \(minutes) minutes"
    }
  }

  static func readingAt(_ time: String, for language: LiveActivityLanguage) -> String {
    switch language {
    case .english:
      return "reading at \(time)"
    case .simplifiedChinese:
      return "读数时间 \(time)"
    case .spanish:
      return "lectura a las \(time)"
    case .german:
      return "Messung um \(time)"
    case .french:
      return "mesure à \(time)"
    }
  }

  static func minuteUnit(for language: LiveActivityLanguage) -> String {
    switch language {
    case .english, .spanish, .french:
      return "min"
    case .german:
      return "Min."
    case .simplifiedChinese:
      return "分钟"
    }
  }

  static func compactMinuteSuffix(for language: LiveActivityLanguage) -> String {
    switch language {
    case .english, .spanish, .german, .french:
      return "m"
    case .simplifiedChinese:
      return "分"
    }
  }

  static func spokenUnit(_ unit: String, for language: LiveActivityLanguage) -> String {
    switch (language, unit) {
    case (.english, "mg/dL"):
      return "milligrams per deciliter"
    case (.english, "mmol/L"):
      return "millimoles per liter"
    case (.simplifiedChinese, "mg/dL"):
      return "毫克每分升"
    case (.simplifiedChinese, "mmol/L"):
      return "毫摩尔每升"
    case (.spanish, "mg/dL"):
      return "miligramos por decilitro"
    case (.spanish, "mmol/L"):
      return "milimoles por litro"
    case (.german, "mg/dL"):
      return "Milligramm pro Deziliter"
    case (.german, "mmol/L"):
      return "Millimol pro Liter"
    case (.french, "mg/dL"):
      return "milligrammes par décilitre"
    case (.french, "mmol/L"):
      return "millimoles par litre"
    default:
      return unit
    }
  }

  /// A semantic fallback for raw protocol stage codes. `stageLabel` is
  /// display text and may be translated, so it must never decide state.
  static func stageLabel(
    stageCode: String,
    isWarmup: Bool,
    for language: LiveActivityLanguage
  ) -> String {
    if isWarmup {
      return sensorWarmingUp(for: language)
    }
    switch stageCode {
    case "live":
      return liveGlucose(for: language)
    case "error":
      return error(for: language)
    case "progress":
      return connecting(for: language)
    default:
      return waitingForSensor(for: language)
    }
  }

  static func fallbackDetail(
    stageCode: String,
    isWarmup: Bool,
    lastReadingText: String,
    for language: LiveActivityLanguage
  ) -> String {
    if isWarmup {
      return sensorWarmingUp(for: language)
    }
    if lastReadingText != "--", !lastReadingText.isEmpty {
      return updated(lastReadingText, for: language)
    }
    switch stageCode {
    case "error":
      return error(for: language)
    case "progress":
      return connecting(for: language)
    case "live":
      return waitingForGlucoseUpdate(for: language)
    default:
      return waitingForSensor(for: language)
    }
  }
}

enum LiveActivityReadingTime {
  static func isCurrent(_ recordedAt: Date?, at now: Date) -> Bool {
    guard let recordedAt else { return false }
    return recordedAt <= now && now < recordedAt.addingTimeInterval(10 * 60)
  }
}

/// A public countdown must never reuse a numeric reading, even in a legacy activity.
enum LiveActivityWarmup {
  static func minutes(
    stageCode: String?, isWarmup: Bool, value: String?, unit: String?,
    lastReading: String?, hasTimestamp: Bool
  ) -> Int? {
    guard isWarmup, stageCode == "progress", !hasTimestamp, lastReading == "--",
          let unit, ["min", "Min.", "分钟"].contains(unit),
          let value, let minutes = Int(value), (1...180).contains(minutes),
          String(minutes) == value else { return nil }
    return minutes
  }
}

#if canImport(ActivityKit)
import ActivityKit

@available(iOS 16.1, *)
struct GlucoseLiveActivityAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    var stageCode: String
    var stageLabel: String
    var languageCode: String
    var isWarmup: Bool
    var valueText: String
    var unitText: String
    var lastReadingText: String
    var lifeText: String
    var detailText: String
    var trendSymbol: String
    var deltaText: String
    var isStale: Bool
    var recordedAt: Date?

    /// Emit only native copy. Legacy display strings can contain private details.
    func redactedPrompt(isActivityStale: Bool) -> String? {
      guard !isActivityStale, !isStale, !isWarmup, valueText == "--", unitText.isEmpty,
            lastReadingText == "--", recordedAt == nil else { return nil }
      let language = LiveActivityLanguage(payloadLanguageCode: languageCode)
      return LiveActivityText.openAppToViewGlucose(for: language)
    }

    /// Legacy activities may contain a number or trend with no expiry date.
    /// Generic status and validated warmup minutes need no reading timestamp.
    func hasExpiredReading(at now: Date) -> Bool {
      if isStale { return true }
      if isWarmup { return false }
      let hasReading = unitText == "mg/dL" || unitText == "mmol/L" ||
        !trendSymbol.isEmpty || !deltaText.isEmpty
      return hasReading && !LiveActivityReadingTime.isCurrent(recordedAt, at: now)
    }

    private enum CodingKeys: String, CodingKey {
      case stageCode
      case stageLabel
      case languageCode
      case isWarmup
      case valueText
      case unitText
      case lastReadingText
      case lifeText
      case detailText
      case trendSymbol
      case deltaText
      case isStale
      case recordedAt
    }

    init(
      stageCode: String,
      stageLabel: String,
      languageCode: String = LiveActivityLanguage.english.rawValue,
      isWarmup: Bool = false,
      valueText: String,
      unitText: String,
      lastReadingText: String,
      lifeText: String,
      detailText: String,
      trendSymbol: String,
      deltaText: String,
      isStale: Bool,
      recordedAt: Date?
    ) {
      self.stageCode = stageCode
      self.stageLabel = stageLabel
      self.languageCode = LiveActivityLanguage(payloadLanguageCode: languageCode).rawValue
      self.isWarmup = isWarmup
      self.valueText = valueText
      self.unitText = unitText
      self.lastReadingText = lastReadingText
      self.lifeText = lifeText
      self.detailText = detailText
      self.trendSymbol = trendSymbol
      self.deltaText = deltaText
      self.isStale = isStale
      self.recordedAt = recordedAt
    }

    init(from decoder: Decoder) throws {
      let values = try decoder.container(keyedBy: CodingKeys.self)
      stageCode = try values.decodeIfPresent(String.self, forKey: .stageCode) ?? "pending"
      stageLabel = try values.decodeIfPresent(String.self, forKey: .stageLabel) ?? ""
      let payloadLanguageCode = try values.decodeIfPresent(String.self, forKey: .languageCode)
      languageCode = LiveActivityLanguage(payloadLanguageCode: payloadLanguageCode).rawValue
      isWarmup = try values.decodeIfPresent(Bool.self, forKey: .isWarmup) ?? false
      valueText = try values.decodeIfPresent(String.self, forKey: .valueText) ?? "--"
      unitText = try values.decodeIfPresent(String.self, forKey: .unitText) ?? ""
      lastReadingText = try values.decodeIfPresent(String.self, forKey: .lastReadingText) ?? "--"
      lifeText = try values.decodeIfPresent(String.self, forKey: .lifeText) ?? ""
      detailText = try values.decodeIfPresent(String.self, forKey: .detailText) ?? ""
      trendSymbol = try values.decodeIfPresent(String.self, forKey: .trendSymbol) ?? ""
      deltaText = try values.decodeIfPresent(String.self, forKey: .deltaText) ?? ""
      isStale = try values.decodeIfPresent(Bool.self, forKey: .isStale) ?? false
      recordedAt = try values.decodeIfPresent(Date.self, forKey: .recordedAt)
    }
  }

  // Retained for ActivityKit schema compatibility. This display-only value is
  // always the OpenGlucose brand, never the connected sensor identity.
  var sensorName: String
}
#endif
