# cgm_signal

Vendor-neutral signal processing for OpenGlucose. Pure Dart, MIT-licensed, no
runtime dependencies, no I/O and no sensor protocol knowledge.

## Provenance

This package was written from general statistics. It contains no vendor
constants, factory calibration tables or code from another glucose app. The
earlier GPL-licensed Libre converter is not a source for it. Do not add
coefficients or model corrections from such a source. See
[ADR 0009](../../docs/architecture/adr/0009-independent-signal-processing.md).

## Calibration

`calibrateSignal` pairs meter checks with nearby raw samples and fits one
weighted straight line. It returns a `SignalCalibration` or a rejection reason.

- It needs at least three checks at different times, at least 30 mg/dL apart
  from lowest to highest.
- It ignores a check while the raw signal is changing quickly, or with fewer
  than two raw samples nearby to show that.
- Each check must be predicted by the others within 20% on average.
- `estimate` returns null more than 24 hours from a check, far outside the
  checked range, or outside 40 to 400 mg/dL.

These limits stop weak calibrations. They do not establish accuracy. A straight
line does not correct for temperature, sensor warmup, drift or the delay between
blood and tissue glucose. Every result is provisional. Keep the raw value, label
the estimate and keep it out of exports, alerts and confirmed history.

No driver in the app uses the calibration yet. Integrating one needs its own
review and comparison with reference measurements.

## Cleanup

`cleanSignal` prepares a trace for display. `spikes` bridges a single sample
that is far from agreeing neighbours. `smooth` also applies a Gaussian-weighted
local line, which follows a steady rise without delay.

- A value below the protected limit is never changed, and no value is drawn
  below that limit unless it was observed there.
- The newest value is never changed.
- Values never influence each other across a gap or a change of quality.

A pressure low can last many minutes. The filter cannot tell it from a real low,
so it keeps both.

```sh
dart pub get
dart analyze --fatal-infos
dart test
```
