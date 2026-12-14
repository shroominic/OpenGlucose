# Cloud summary evidence in 0.2.0

The optional **Test with aggregates** action checks the last 24 hours of
sensor history. It requires at least 24 distinct final readings spanning
12 hours. Each request requires confirmation of the destination and model.
Saving a provider alone sends nothing. Disabling or replacing a credential
invalidates pending work. Revocation cannot withdraw data already sent.

The app fixes the time window, unit, reference range and eligible readings
before asking for confirmation. The window includes its start and excludes
its end. It applies the chart calibration to retained history before
comparing observations at each instant.
Raw, calibration, provisional, undated, nonpositive and nonfinite readings
are excluded. Identical observations at one instant count once. Conflicting
values at that instant are omitted. These rules do not edit sensor history.

The request uses the aggregate fields in the
[data handling guide](../privacy/data-handling.md#ai). The range statistic
is the percentage of readings between the same inclusive limits used by
the chart and Trends. Each confirmed send discloses those limits in mg/dL
in the range label. The app defaults to 70–120 mg/dL. The confirmation and
result also show the converted limits when the user prefers mmol/L.
Existing core callers that omit bounds retain 70–180 mg/dL. Gaps contribute
no inferred readings. Only manual meal, exercise and note
events in the separate AI database can contribute counts or a carbohydrate
total. The service does not query the Log, imported samples or chart records.
No dates, event IDs, free text, language setting or sensor IDs are included.

## Provider contract

The assistant content must be a JSON array of two or three distinct names
from `average`, `range`, `spread` and `inRange`. For example,
`["range","average"]` selects the minimum and maximum followed by the
mean. The HTTP response has a 64 KiB limit after decompression. The selection
has a limit of 256 UTF-16 code units. Any other shape, unknown name, prose
or provider-supplied number fails before storage. There is no automatic retry.

OpenGlucose calculates all values and units locally. The settings view
localizes the labels and shows the reading count and wellness notice.
The existing insight record stores a canonical summary, disclaimer, window,
model and `summary-selection-v1` tag. Older records stay unchanged. The app
does not interpret a stored body or tag as proof of verified evidence.

## Compatibility and safety

For OpenGlucose 0.2.0 and the bundled cgm_core update, the maintainer
(`@shroominic`) owns review of this safety restriction. The earlier flow
saved arbitrary provider prose. That could persist fabricated measurements
or medical instructions. A prompt or a list of blocked phrases could miss
such content in any supported language. The updated path therefore rejects
prose immediately, with no compatibility fallback.

Existing `AiProvider`, `generateSummaryInsight` and `AiInsight` signatures
and stored JSON continue to work. Custom test providers should return a
selection such as `'["average","spread"]'` from `generate`. Use
`generateVerifiedSummary` for the selected local values and reading count.
Handle `AiGenerationException` without logging request or response contents.
Provider error bodies and transport causes are no longer returned.

Synthetic tests cover the contract, English and Chinese confirmation,
credential changes and local rendering. They do not establish model quality,
provider retention behavior or physical-device compatibility. The release
review in the data handling guide still applies.
