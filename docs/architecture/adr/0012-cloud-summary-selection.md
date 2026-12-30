# 0012. Optional cloud summaries

- Date 2026-12-30
- Status Proposed
- Owner @shroominic

## Context

[Issue #92](https://github.com/shroominic/OpenGlucose/issues/92) identified
that testing a provider could transmit personal statistics. A model can also
return unsupported claims or instructions, even when the prompt asks it to
avoid them.

## Decision

Keep Trends and the rest of the dashboard independent of cloud AI. Never
switch to a remote model to recover from a local failure. Leave cloud AI
off by default. Use one explicit OpenAI-compatible chat completions gateway
with a user-supplied key. Authentication options select headers only.

Require separate confirmation for each connection test and summary.
Show the resolved destination and model for both. The connection test uses
only a fixed prompt and accepts only an acknowledgement. It has no access
to the health repository. A summary sends aggregate statistics under the
[summary contract](../ai-summary-evidence.md). The provider can select only
two or three names. OpenGlucose computes every displayed value locally.

## Alternatives

A combined test and summary could disclose personal information during
setup. Free text with a phrase filter cannot reliably exclude instructions
in all supported languages. A native Messages endpoint or a local model
runtime would need its own compatibility, resource and safety review.

## Consequences and follow-up

Users with a provider that only accepts native Messages need a compatible
gateway. Each approved request can incur provider charges. A provider can
retain the request and choose a biased subset of statistics. Review consent,
provider terms, output handling and the [test evidence](../ai-summary-evidence.md)
before distribution. If review fails, disable the cloud controls and keep
local Trends available. Never restore acceptance of provider prose.
