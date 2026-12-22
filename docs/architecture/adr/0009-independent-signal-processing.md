# ADR 0009 — Build signal processing independently of vendor and GPL code

- Status: Proposed
- Date: 2026-12-22
- Owners: `@shroominic`

## Context

Some sensors send raw values that need calibration. An earlier private Libre 2
prototype used a converter derived from GPL-3.0 code. Distributing it inside the
app would place GPL obligations on the combined program. OpenGlucose stays under
the MIT License. The app also needs an optional way to reduce noise on the chart.

## Decision

Add `cgm_signal`, a pure Dart package with no dependencies. Write it from general
statistics and synthetic tests. It accepts no vendor constants, factory tables or
code derived from another glucose app.

Calibrate raw signals only from meter checks that the user enters. Reject weak
evidence and return no value far outside the checked range. Treat each result
as provisional.

Offer signal cleanup in **Settings → Glucose & display**, off by default. Apply
it only to the drawn line or dots. Readings, statistics, exports, AI summaries,
the menu bar and lock-screen displays keep the original values. Label the chart
while cleanup is active ([synthetic example](../../images/signal-cleanup.png)). Never change a value below 70 mg/dL or below a higher
personal limit.

## Alternatives

- Including the GPL converter behind a beta switch still distributes it.
- Reimplementing vendor factory calibration needs a source with a compatible
  license and validation for each sensor variant. This decision does not prevent
  that work.
- Filtering stored readings would lose the original measurement.

## Consequences

A user needs a blood glucose meter to calibrate a raw sensor. The result cannot
match a factory calibration by default, and its accuracy is unknown until it is
compared with reference measurements. Extended pressure lows stay visible.

## Follow-up controls

Enabling a raw sensor requires a reviewed driver, a stored calibration bound to
one wear session, visible provisional labels and redacted device evidence.
Removing the setting needs no data conversion. An older app ignores the saved
choice.
