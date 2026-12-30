import CryptoKit
import Flutter
import Foundation
import HealthKit
import UIKit

/// Foreground-only chart snapshots. The glucose writer has its own authorization
/// flow. This channel never requests write access or stores HealthKit objects.
final class AppleHealthChartChannel: NSObject {
  private let channel: FlutterMethodChannel
  private let glucoseWriter: AppleHealthGlucoseWriter
  private lazy var store = HKHealthStore()
  private let reads: AppleHealthChartReads

  init(messenger: FlutterBinaryMessenger) {
    glucoseWriter = AppleHealthGlucoseWriter(messenger: messenger)
    channel = FlutterMethodChannel(
      name: "openglucose/health_chart",
      binaryMessenger: messenger
    )
    reads = AppleHealthChartReads(active: UIApplication.shared.applicationState == .active)
    super.init()
    let center = NotificationCenter.default
    for name in [
      UIApplication.willResignActiveNotification, UIApplication.didEnterBackgroundNotification,
    ] {
      center.addObserver(self, selector: #selector(suspendReads), name: name, object: nil)
    }
    center.addObserver(
      self, selector: #selector(resumeReads), name: UIApplication.didBecomeActiveNotification,
      object: nil
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(Self.failure("unavailable"))
        return
      }
      self.handle(call, result: result)
    }
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
    reads.setActive(false)
  }

  @objc private func suspendReads() { reads.setActive(false) }
  @objc private func resumeReads() { reads.setActive(true) }

  /// Reject the entire scope if any kind is unknown or repeated. Only the
  /// chart allowlist can contribute types, including all six food quantities.
  static func authorizationTypes(_ arguments: Any?) -> Set<HKObjectType>? {
    guard let arguments = arguments as? [String: Any], arguments.count == 1 else {
      return nil
    }
    let names: [String]
    if let name = arguments["kind"] as? String {
      names = [name]
    } else if let group = arguments["kinds"] as? [String] {
      names = group
    } else {
      return nil
    }
    guard !names.isEmpty, names.count <= AppleHealthChartQuery.Kind.allCases.count,
      Set(names).count == names.count
    else { return nil }
    var types = Set<HKObjectType>()
    for name in names {
      guard let samples = AppleHealthChartQuery.Kind(rawValue: name)?.sampleTypes else {
        return nil
      }
      for sample in samples { types.insert(sample) }
    }
    return types
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard ["authorize", "read", "cancel"].contains(call.method) else {
      result(FlutterMethodNotImplemented)
      return
    }
    if call.method == "authorize" {
      guard HKHealthStore.isHealthDataAvailable() else {
        result(Self.failure("unavailable"))
        return
      }
      guard let types = Self.authorizationTypes(call.arguments) else {
        result(Self.failure("invalid_request"))
        return
      }
      // A permission sheet can itself make the app inactive. It is independent
      // of chart reads and must still report its completion after dismissal.
      let authorization = AppleHealthChartAuthorization { outcome in
        switch outcome {
        case .completed(let completed): result(completed)
        case .timedOut: result(Self.failure("authorization_timeout"))
        }
      }
      store.requestAuthorization(toShare: [], read: types) {
        [weak authorization] completed, error in
        // This tells us only whether the authorization request completed.
        // HealthKit intentionally does not disclose a person's read decision.
        let success = completed && error == nil
        DispatchQueue.main.async { [weak authorization] in
          authorization?.complete(success)
        }
      }
      return
    }

    guard let arguments = call.arguments as? [String: Any],
      let name = arguments["kind"] as? String,
      let kind = AppleHealthChartQuery.Kind(rawValue: name)
    else {
      result(Self.failure("invalid_request"))
      return
    }
    if call.method == "cancel" {
      guard arguments.count == 1 else {
        result(Self.failure("invalid_request"))
        return
      }
      reads.cancel(kind)
      result(true)
      return
    }
    guard HKHealthStore.isHealthDataAvailable(), let types = kind.sampleTypes else {
      result(Self.failure("unavailable"))
      return
    }
    guard let request = AppleHealthChartQuery(kind: kind, arguments: arguments) else {
      result(Self.failure("invalid_request"))
      return
    }
    guard let read = reads.begin(kind, stop: store.stop, result: result) else { return }
    if let options = kind.statisticsOptions, let type = types.first as? HKQuantityType {
      readHourly(request, type: type, options: options, read: read)
    } else {
      readSamples(request, remaining: types[...], samples: [], read: read)
    }
  }

  /// Nutrition is one opt-in with six independently authorized quantities.
  /// Share the same response limit across all six even on iOS 14, where a
  /// single sample query cannot select more than one type.
  private func readSamples(
    _ request: AppleHealthChartQuery,
    remaining: ArraySlice<HKSampleType>,
    samples: [HKSample],
    read: AppleHealthChartReads.Read
  ) {
    guard let type = remaining.first else {
      DispatchQueue.global(qos: .userInitiated).async { [weak self, weak read] in
        let response: Any
        do {
          response = try request.intervals(from: samples)
        } catch {
          response = Self.failure("read_failed")
        }
        DispatchQueue.main.async { [weak self, weak read] in
          guard let read else { return }
          self?.reads.finish(read, response: response)
        }
      }
      return
    }
    let capacity = AppleHealthChartQuery.limit - samples.count
    let query = HKSampleQuery(
      sampleType: type,
      predicate: request.predicate,
      limit: capacity + 1,
      sortDescriptors: nil
    ) { [weak self, weak read] query, batch, error in
      DispatchQueue.main.async {
        guard let self, let read, self.reads.accept(query, for: read) else { return }
        let values: [HKSample]
        if let error {
          if let failure = Self.readError(error) {
            self.reads.finish(read, response: failure)
            return
          }
          // A nutrition component may have no accessible records. Other
          // components are still independently eligible.
          values = []
        } else if let batch {
          values = batch
        } else {
          self.reads.finish(read, response: Self.failure("read_failed"))
          return
        }
        guard values.count <= capacity else {
          self.reads.finish(read, response: Self.failure("too_many_samples"))
          return
        }
        self.readSamples(
          request, remaining: remaining.dropFirst(), samples: samples + values, read: read
        )
      }
    }
    if reads.attach(query, to: read) { store.execute(query) }
  }

  private func readHourly(
    _ request: AppleHealthChartQuery,
    type: HKQuantityType,
    options: HKStatisticsOptions,
    read: AppleHealthChartReads.Read
  ) {
    let query = HKStatisticsCollectionQuery(
      quantityType: type,
      quantitySamplePredicate: request.predicate,
      options: options,
      anchorDate: request.hourAnchor,
      intervalComponents: DateComponents(hour: 1)
    )
    query.initialResultsHandler = { [weak self, weak read] query, collection, error in
      DispatchQueue.main.async {
        guard let self, let read, self.reads.accept(query, for: read) else { return }
        let response: Any
        if let error {
          if let failure = Self.readError(error) {
            response = failure
          } else {
            response = [[String: Any]]()
          }
        } else if let collection {
          do {
            let buckets = collection.statistics()
            // A rolling 24-hour window intersects at most 25 clock hours.
            guard buckets.count <= 25 else { throw AppleHealthChartQuery.Failure.overflow }
            response = try buckets.compactMap { bucket -> [String: Any]? in
              let quantity = options == .cumulativeSum
                ? bucket.sumQuantity() : bucket.averageQuantity()
              return try request.hourlyRow(
                quantity: quantity, start: bucket.startDate, end: bucket.endDate
              )
            }
          } catch {
            response = Self.failure("read_failed")
          }
        } else {
          response = Self.failure("read_failed")
        }
        self.reads.finish(read, response: response)
      }
    }
    if reads.attach(query, to: read) { store.execute(query) }
  }

  // nil means no accessible data. Never infer read authorization from a query.
  static func readError(_ error: Error) -> FlutterError? {
    let nsError = error as NSError
    guard nsError.domain == HKErrorDomain, let code = HKError.Code(rawValue: nsError.code)
    else { return failure("read_failed") }
    switch code {
    case .errorNoData, .errorAuthorizationDenied, .errorAuthorizationNotDetermined,
      .errorRequiredAuthorizationDenied:
      return nil
    case .errorHealthDataUnavailable, .errorHealthDataRestricted:
      return failure("unavailable")
    default:
      return failure("read_failed")
    }
  }

  fileprivate static func failure(_ code: String) -> FlutterError {
    FlutterError(code: code, message: "Apple Health request failed.", details: nil)
  }
}

/// Independent write-only endpoint for manual glucose export. The Flutter
/// health plugin requests permission only when the user enables export.
final class AppleHealthGlucoseWriter {
  private let channel: FlutterMethodChannel
  private lazy var store = HKHealthStore()

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "openglucose/healthkit_glucose",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "write" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let self, HKHealthStore.isHealthDataAvailable(),
        let sample = Self.sample(from: call.arguments)
      else {
        result(false)
        return
      }
      guard self.store.authorizationStatus(for: sample.quantityType) == .sharingAuthorized else {
        result(Self.denied())
        return
      }
      self.store.save(sample) { success, error in
        DispatchQueue.main.async {
          if let error, Self.permissionDenied(error) {
            result(Self.denied())
          } else {
            result(success && error == nil)
          }
        }
      }
    }
  }

  private static func denied() -> FlutterError {
    FlutterError(code: "denied", message: nil, details: nil)
  }

  static func permissionDenied(_ error: Error) -> Bool {
    let error = error as NSError
    guard error.domain == HKErrorDomain,
      let code = HKError.Code(rawValue: error.code)
    else { return false }
    return [.errorAuthorizationDenied, .errorAuthorizationNotDetermined,
      .errorRequiredAuthorizationDenied].contains(code)
  }

  static func sample(from arguments: Any?, now: Date = Date()) -> HKQuantitySample? {
    guard let fields = arguments as? [String: Any], fields.count == 2,
      let micros = fields["timeUs"] as? NSNumber,
      CFGetTypeID(micros) == CFNumberGetTypeID(), !CFNumberIsFloatType(micros),
      micros.int64Value >= 1000,
      let value = fields["mgdl"] as? NSNumber,
      CFGetTypeID(value) == CFNumberGetTypeID(), CFNumberIsFloatType(value),
      value.doubleValue.isFinite, value.doubleValue > 0,
      let type = HKQuantityType.quantityType(forIdentifier: .bloodGlucose)
    else { return nil }
    let instant = Date(timeIntervalSince1970: Double(micros.int64Value) / 1_000_000)
    guard instant <= now else { return nil }

    // The export cursor can group different confirmed values at one instant.
    // Identity uses exactly the two fields being shared, independent of time
    // zone, locale, sensor identity, batch order or app launch. Version 1
    // represents an immutable sample, never an instruction to replace one.
    let identity = "openglucose.glucose.v1/\(micros.int64Value)/\(value.doubleValue.bitPattern)"
    let digest = SHA256.hash(data: Data(identity.utf8))
    return HKQuantitySample(
      type: type,
      quantity: HKQuantity(unit: HKUnit(from: "mg/dL"), doubleValue: value.doubleValue),
      start: instant,
      end: instant,
      metadata: [
        HKMetadataKeyWasUserEntered: false,
        HKMetadataKeySyncIdentifier: Data(digest).base64EncodedString(),
        HKMetadataKeySyncVersion: 1,
      ]
    )
  }
}

/// One main-run-loop deadline per permission sheet. HealthKit cannot cancel
/// its prompt, so its callback must not retain the Flutter reply after timeout.
final class AppleHealthChartAuthorization {
  enum Outcome: Equatable {
    case completed(Bool)
    case timedOut
  }

  private var reply: ((Outcome) -> Void)?
  private weak var timer: Timer?

  init(reply: @escaping (Outcome) -> Void) {
    self.reply = reply
    // The run loop owns the timer, which keeps this request alive until one
    // path finishes. Do not tie its lifetime to UIApplication active state.
    let deadline = Timer(fire: Date(timeIntervalSinceNow: 90), interval: 0, repeats: false) {
      [self] _ in timeout()
    }
    timer = deadline
    RunLoop.main.add(deadline, forMode: .common)
  }

  func complete(_ success: Bool) { finish(.completed(success)) }
  func timeout() { finish(.timedOut) }

  private func finish(_ outcome: Outcome) {
    guard let reply else { return }
    self.reply = nil
    timer?.invalidate()
    timer = nil
    reply(outcome)
  }
}

/// Main-queue ownership for each snapshot and its current HealthKit query.
/// Check both identities before continuing a nutrition chain. HealthKit may
/// deliver a callback after stop(), even after a new read for the same kind.
final class AppleHealthChartReads {
  typealias Kind = AppleHealthChartQuery.Kind

  final class Read {
    fileprivate let kind: Kind
    fileprivate let stop: (HKQuery) -> Void
    fileprivate let result: FlutterResult
    fileprivate var query: HKQuery?

    fileprivate init(
      _ kind: Kind, stop: @escaping (HKQuery) -> Void, result: @escaping FlutterResult
    ) {
      self.kind = kind
      self.stop = stop
      self.result = result
    }
  }

  private var active: Bool
  private var pending: [Kind: Read] = [:]

  init(active: Bool) { self.active = active }

  func setActive(_ active: Bool) {
    self.active = active
    if !active {
      for kind in Array(pending.keys) { cancel(kind) }
    }
  }

  func begin(
    _ kind: Kind, stop: @escaping (HKQuery) -> Void, result: @escaping FlutterResult
  ) -> Read? {
    guard active else {
      result(AppleHealthChartChannel.failure("cancelled"))
      return nil
    }
    cancel(kind)
    let read = Read(kind, stop: stop, result: result)
    pending[kind] = read
    // Bound the full sequence even if the Dart engine detaches before its
    // timeout can send cancel. A later request has a different identity.
    DispatchQueue.main.asyncAfter(deadline: .now() + 30) { [weak self, weak read] in
      guard let self, let read, self.pending[kind] === read else { return }
      self.cancel(kind)
    }
    return read
  }

  func attach(_ query: HKQuery, to read: Read) -> Bool {
    guard pending[read.kind] === read, read.query == nil else { return false }
    read.query = query
    return true
  }

  func accept(_ query: HKQuery, for read: Read) -> Bool {
    guard pending[read.kind] === read, read.query === query else { return false }
    read.query = nil
    return true
  }

  func finish(_ read: Read, response: Any) {
    guard pending[read.kind] === read else { return }
    pending.removeValue(forKey: read.kind)
    read.result(response)
  }

  func cancel(_ kind: Kind) {
    guard let read = pending.removeValue(forKey: kind) else { return }
    if let query = read.query {
      read.query = nil
      read.stop(query)
    }
    read.result(AppleHealthChartChannel.failure("cancelled"))
  }
}

struct AppleHealthChartQuery {
  struct Metric {
    let name: String
    let identifier: HKQuantityTypeIdentifier
    let unit: HKUnit
    let multiplier: Double

    init(_ name: String, _ identifier: HKQuantityTypeIdentifier, _ unit: HKUnit, scale: Double = 1) {
      self.name = name
      self.identifier = identifier
      self.unit = unit
      self.multiplier = scale
    }

    func value(_ quantity: HKQuantity) throws -> Double {
      // HealthKit throws an Objective-C exception for incompatible units.
      guard quantity.is(compatibleWith: unit) else { throw Failure.unexpectedType }
      let value = quantity.doubleValue(for: unit) * multiplier
      let isPercent = identifier == .oxygenSaturation || identifier == .bodyFatPercentage
      guard value.isFinite, value >= 0, !isPercent || value <= 100
      else { throw Failure.invalidValue }
      return value
    }
  }

  enum Kind: String, CaseIterable {
    case sleep, workout, mindful
    case nutrition, water, caffeine
    case activeEnergy, basalEnergy, steps, distance, exerciseTime, flights
    case heartRate, restingHeartRate, heartRateVariability, respiratoryRate
    case oxygenSaturation, weight, bodyFat

    var metrics: [Metric] {
      switch self {
      case .sleep, .workout, .mindful: return []
      case .nutrition:
        return [
          Metric("calories", .dietaryEnergyConsumed, .kilocalorie()),
          Metric("carbs", .dietaryCarbohydrates, .gram()),
          Metric("protein", .dietaryProtein, .gram()),
          Metric("fat", .dietaryFatTotal, .gram()),
          Metric("sugar", .dietarySugar, .gram()),
          Metric("fiber", .dietaryFiber, .gram()),
        ]
      case .water: return [Metric(rawValue, .dietaryWater, .literUnit(with: .milli))]
      case .caffeine: return [Metric(rawValue, .dietaryCaffeine, .gramUnit(with: .milli))]
      case .activeEnergy: return [Metric(rawValue, .activeEnergyBurned, .kilocalorie())]
      case .basalEnergy: return [Metric(rawValue, .basalEnergyBurned, .kilocalorie())]
      case .steps: return [Metric(rawValue, .stepCount, .count())]
      case .distance: return [Metric(rawValue, .distanceWalkingRunning, .meterUnit(with: .kilo))]
      case .exerciseTime: return [Metric(rawValue, .appleExerciseTime, .minute())]
      case .flights: return [Metric(rawValue, .flightsClimbed, .count())]
      case .heartRate: return [Metric(rawValue, .heartRate, .count().unitDivided(by: .minute()))]
      case .restingHeartRate:
        return [Metric(rawValue, .restingHeartRate, .count().unitDivided(by: .minute()))]
      case .heartRateVariability:
        return [Metric(rawValue, .heartRateVariabilitySDNN, .secondUnit(with: .milli))]
      case .respiratoryRate:
        return [Metric(rawValue, .respiratoryRate, .count().unitDivided(by: .minute()))]
      case .oxygenSaturation: return [Metric(rawValue, .oxygenSaturation, .percent(), scale: 100)]
      case .weight: return [Metric(rawValue, .bodyMass, .gramUnit(with: .kilo))]
      case .bodyFat: return [Metric(rawValue, .bodyFatPercentage, .percent(), scale: 100)]
      }
    }

    var sampleTypes: [HKSampleType]? {
      switch self {
      case .sleep: return HKObjectType.categoryType(forIdentifier: .sleepAnalysis).map { [$0] }
      case .workout: return [HKObjectType.workoutType()]
      case .mindful: return HKObjectType.categoryType(forIdentifier: .mindfulSession).map { [$0] }
      default:
        let requested = metrics
        let types = requested.compactMap { HKObjectType.quantityType(forIdentifier: $0.identifier) }
        return types.count == requested.count ? types : nil
      }
    }

    var statisticsOptions: HKStatisticsOptions? {
      switch self {
      case .activeEnergy, .basalEnergy, .steps, .distance, .exerciseTime, .flights:
        return .cumulativeSum
      case .heartRate, .respiratoryRate:
        return .discreteAverage
      default: return nil
      }
    }
  }

  enum Failure: Error {
    case overflow
    case unexpectedType
    case invalidValue
  }

  static let limit = 4096
  let kind: Kind
  let startMs: Int64
  let endMs: Int64

  init?(kind: Kind, arguments: [String: Any], now: Date = Date()) {
    let nowMs = Int64(now.timeIntervalSince1970 * 1000)
    guard arguments.count == 3, arguments["kind"] as? String == kind.rawValue,
      let startMs = Self.milliseconds(arguments["startMs"]),
      let endMs = Self.milliseconds(arguments["endMs"]),
      startMs >= 0, endMs > startMs, endMs <= nowMs,
      endMs - startMs <= 24 * 60 * 60 * 1000
    else { return nil }
    self.kind = kind
    self.startMs = startMs
    self.endMs = endMs
  }

  private static func milliseconds(_ value: Any?) -> Int64? {
    guard let number = value as? NSNumber,
      CFGetTypeID(number) == CFNumberGetTypeID(), !CFNumberIsFloatType(number)
    else { return nil }
    return number as? Int64
  }

  private var startDate: Date { Date(timeIntervalSince1970: Double(startMs) / 1000) }
  private var endDate: Date { Date(timeIntervalSince1970: Double(endMs) / 1000) }

  var hourAnchor: Date {
    Calendar.current.dateInterval(of: .hour, for: startDate)?.start
      ?? Date(timeIntervalSince1970: floor(startDate.timeIntervalSince1970 / 3600) * 3600)
  }

  var predicate: NSPredicate {
    // HealthKit's bounds are [start, end). Request completed records in
    // (start, end], including sleep which may have started before the chart.
    let afterEnd = Date(timeIntervalSinceReferenceDate: endDate.timeIntervalSinceReferenceDate.nextUp)
    let completed = HKQuery.predicateForSamples(
      withStart: Date(timeIntervalSinceReferenceDate: startDate.timeIntervalSinceReferenceDate.nextUp),
      end: afterEnd, options: .strictEndDate
    )
    if kind.statisticsOptions != nil {
      // An aggregate cannot be split reliably after HealthKit has summed it.
      // Only include samples wholly inside the query window.
      let startsInside = HKQuery.predicateForSamples(
        withStart: startDate, end: afterEnd, options: .strictStartDate
      )
      return NSCompoundPredicate(andPredicateWithSubpredicates: [completed, startsInside])
    }
    guard kind == .sleep else { return completed }
    let asleep: NSPredicate
    if #available(iOS 16.0, *) {
      asleep = HKCategoryValueSleepAnalysis.predicateForSamples(
        equalTo: HKCategoryValueSleepAnalysis.allAsleepValues
      )
    } else {
      asleep = HKQuery.predicateForCategorySamples(
        with: .equalTo, value: HKCategoryValueSleepAnalysis.asleep.rawValue
      )
    }
    return NSCompoundPredicate(andPredicateWithSubpredicates: [completed, asleep])
  }

  func hourlyRow(quantity: HKQuantity?, start: Date, end: Date) throws -> [String: Any]? {
    guard kind.statisticsOptions != nil, let metric = kind.metrics.first
    else { throw Failure.unexpectedType }
    guard let quantity, end > start, end > startDate, start <= endDate,
      let from = Int64(exactly: (max(startDate, start).timeIntervalSince1970 * 1000).rounded()),
      let until = Int64(exactly: (min(endDate, end).timeIntervalSince1970 * 1000).rounded()),
      until > startMs, from <= until
    else { return nil }
    return [
      "kind": kind.rawValue, "startMs": from, "endMs": until,
      "metric": metric.name, "value": try metric.value(quantity),
    ]
  }

  static func foodName(_ raw: String?) -> String? {
    guard let raw else { return nil }
    var name = ""
    var needsSpace = false
    for scalar in raw.unicodeScalars {
      if scalar.properties.isWhitespace {
        needsSpace = !name.isEmpty
        continue
      }
      // Includes bidirectional overrides, isolates, and invisible marks.
      switch scalar.properties.generalCategory {
      case .control, .format: continue
      default: break
      }
      let length = name.utf16.count + (needsSpace ? 1 : 0) + scalar.utf16.count
      guard length <= 80 else { break }
      if needsSpace { name.append(" ") }
      name.unicodeScalars.append(scalar)
      needsSpace = false
    }
    return name.isEmpty ? nil : name
  }

  func intervals(from samples: [HKSample]) throws -> [[String: Any]] {
    guard samples.count <= Self.limit else { throw Failure.overflow }
    guard kind.statisticsOptions == nil, let types = kind.sampleTypes
    else { throw Failure.unexpectedType }
    let metrics = kind.metrics
    return try samples.compactMap { sample in
      guard types.contains(sample.sampleType) else { throw Failure.unexpectedType }
      guard let start = Int64(exactly: (sample.startDate.timeIntervalSince1970 * 1000).rounded()),
        let end = Int64(exactly: (sample.endDate.timeIntervalSince1970 * 1000).rounded()),
        sample.endDate <= endDate, start >= 0, start <= end, end > startMs, end <= endMs,
        start < end || !metrics.isEmpty
      else { return nil }
      var row: [String: Any] = ["kind": kind.rawValue, "startMs": start, "endMs": end]
      switch kind {
      case .sleep:
        guard let sleep = sample as? HKCategorySample else { throw Failure.unexpectedType }
        if #available(iOS 16.0, *) {
          guard let stage = HKCategoryValueSleepAnalysis(rawValue: sleep.value),
            HKCategoryValueSleepAnalysis.allAsleepValues.contains(stage)
          else { return nil }
        } else {
          guard sleep.value == HKCategoryValueSleepAnalysis.asleep.rawValue else { return nil }
        }
      case .workout:
        guard sample is HKWorkout else { throw Failure.unexpectedType }
      case .mindful:
        guard sample is HKCategorySample else { throw Failure.unexpectedType }
      default:
        guard let quantity = sample as? HKQuantitySample,
          let metric = metrics.first(where: {
            $0.identifier.rawValue == quantity.quantityType.identifier
          })
        else { throw Failure.unexpectedType }
        row["metric"] = metric.name
        row["value"] = try metric.value(quantity.quantity)
        if kind == .nutrition,
          let food = Self.foodName(sample.metadata?[HKMetadataKeyFoodType] as? String)
        {
          row["food"] = food
        }
      }
      return row
    }
  }
}
