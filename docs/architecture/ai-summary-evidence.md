# Cloud summary evidence in 1.0.0

**Test connection** asks for consent to save the provider and authenticate
one request with the selected model. Its only message is
`Reply with exactly OK.` The check never opens the AI database or reads
the chart. Any other reply fails the check. A passing check establishes
connectivity only.

The optional **Generate summary** action checks the last 24 hours of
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

OpenGlucose posts to an OpenAI-compatible HTTPS `/chat/completions`
endpoint. The `x-api-key` option changes authentication headers only.
The app accepts gateway text blocks as well as a single chat completion.
It does not implement the Anthropic Messages API. A refusal, tool call,
incomplete answer or conflicting choices fail even if another field
contains a valid selection. See [ADR 0012](adr/0012-cloud-summary-selection.md).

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

## Offline adversarial evaluation

Run `dart test test/ai test/ai_insight_test.dart` in `packages/cgm_core`
and `flutter test --no-pub test/ai` in `openhealth`. Both suites use fakes.

| Threat | Required result |
| --- | --- |
| Diagnosis, dosing, treatment and emergency claims across all five app languages | Reject the selection with no insight and no echoed text. |
| Instructions in notes or meal descriptions, including forged roles and markup | The serialized request is identical to one with ordinary text and the same totals. |
| Fabricated numbers, unknown or duplicate identifiers, invisible characters, injected instructions and oversized replies | Reject before saving. Count the assistant text before trimming. |
| Refusal, interruption or tool request beside plausible metric names | Reject the entire completion. |
| Disabled provider, cancelled consent or credentials revoked before dispatch | Make no network request. |
| Connection check | Send one fixed prompt after confirmation. Keep the database closed. Never show the reply. |

These tests check what the app can disclose, accept and store. They do
not evaluate a live model. Before distribution, @shroominic must review
the prompt and provider terms, assess representative model responses and
selection bias, and record independent privacy and safety review. Keep
the feature off if review cannot establish a suitable provider policy.
The app records the requested model and selection contract. A model alias
does not establish the server model revision. There is no OS-version
receipt or separate portable AI archive.
