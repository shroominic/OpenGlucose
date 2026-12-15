# Meal-response evidence contract

`cgm_core` provides `MealResponseAnalytics` as a pure-Dart calculation. It
joins each logged meal with identified local glucose samples. It describes
the timing of recorded observations. It cannot establish what caused a
glucose change. Use it for wellness reference only.

## Inputs and identity

The caller passes a `HealthEventType.meal` and `IdentifiedGlucoseReading`
values. Each selected meal and glucose record must have a non-empty, unique
local or imported record ID. IDs must be unique after trimming whitespace.
The result contains IDs, timestamps, source types, counts, metrics and any
logged carbohydrate amount. It omits meal descriptions, notes and raw glucose
series. Validation errors omit record IDs.

All arithmetic uses UTC instants. The algorithm sorts inputs by instant,
source name, and record ID. Duplicate timestamps in a relevant window
disqualify the result.

## Default qualification

The baseline covers `[meal - 30 minutes, meal)`. The response window covers
`[meal, meal + 2 hours]`. Coverage is the elapsed time from the first to the
last accepted response sample divided by the response window duration. Gap
checks include both outer edges, the baseline and the interval that crosses
the meal time.

| Requirement | Core default | Glance journal |
| --- | --- | --- |
| Baseline samples | At least 2 | At least 3 |
| Response samples | At least 3 | At least 9 |
| Response coverage | At least 50% | At least 75% |
| Largest gap | Up to 30 minutes | Up to 15 minutes |
| Glucose sources | One | One |

Raw and calibration records, missing timestamps, non-finite values and
non-positive values are ineligible. When the caller supplies a reference
time the response cannot qualify before the two-hour window ends.

Display-provisional readings and readings after the caller's supplied `now`
instant are excluded by default. The evidence object records each exclusion by
baseline or post-meal window, so a sample outside one meal's windows does not
inflate that meal's evidence. A caller can retain provisional readings for
inspection, but that response receives `provisionalReadings` and is never
sufficient. Sparse, gapped, future, provisional, duplicate, out-of-order,
DST-crossing, and mixed-source data have deterministic results.

## Output

Every `MealResponse` includes `MealResponseEvidence` with the following fields.

- Calculation version and meal event ID
- Exact baseline and response windows
- Accepted baseline and response sample IDs
- Source summary, sample count, active span, sample cadence, observed span,
  and largest gap
- Duplicate counts, accepted-provisional counts, and per-window
  provisional/future exclusion counts

Each response has a qualification status. Only a sufficient response exposes
the signed difference between the highest response sample and the baseline
mean, time to peak, and trapezoidal glucose-delta area. The area uses adjacent
accepted samples and can be negative. It excludes the unobserved outer edges.

## Integration boundary

Open a saved manual meal from Log or the Now chart. Glance evaluates only
the current session in memory. It uses the same display adjustment and unit
as Now. Array positions identify records only within this snapshot. Nothing
is written to storage, sent to AI, or uploaded. Imported health events,
coffee entries and archived sensors are outside this calculation. Sample
mode uses only synthetic data.

Before two hours have elapsed, the sheet shows when to check again. It
withholds all values if qualification fails. When sufficient, it shows the
reading count, baseline mean, highest observed glucose, signed change and
local peak time. It flags other logged meals in the same window and explains
that timing cannot establish a cause. Changing the meal time hides the old
observation. Saving retains its ID, tags and optional nutrition fields.

Log can show all manual events or one category. This filter affects only
the list. Hidden meals still count for the overlap notice and remain on
the chart. Coffee and meals use distinct categories, as do moods and notes.
The filter resets if the last matching event is deleted or an event of
another kind is added. It never writes a preference or alters a record.

The calculation has no Flutter, SQLite, HealthKit, Health Connect or network
dependency. A future consumer that saves derived observations must retain the
calculation version and stable source record IDs.
