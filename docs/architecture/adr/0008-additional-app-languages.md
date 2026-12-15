# ADR 0008 — Extend the app language choices

- Status: Proposed
- Date: 2026-12-15
- Owners: `@shroominic`
- Extends [ADR 0004](0004-app-localization.md)

## Context

OpenGlucose 0.2.0 adds Spanish, German and French. A device may list several
preferred languages. A user may also choose a different language inside the
app. Recovery instructions, live status and privacy information need to agree
even when the app starts offline or restores a session.

## Decision

Keep the local `openHealth.appLanguage` setting. Preserve `system`, `en`
and `zh-Hans`. Add `es`, `de` and `fr`. A missing or unknown preference
selects System. In System mode, use the first supported language in device
order, ignoring region. All Chinese variants use Simplified Chinese. If none
match, use English. Apply the choice before restoring a sensor session.

Flutter owns the app catalogs. Use generated messages for sync, pairing and
recovery, including errors raised before a screen exists. The picker shows
each language in its own language and, where different, the current language.
A user can always find their way back after changing the setting.

Native live surfaces receive a resolved language code, including `zh` for
Simplified Chinese. Continue to use semantic state and freshness for privacy
decisions. Reject conflicting glucose and countdown fields on public surfaces.
Keep Android language resources together for offline changes. The operating
system selects the language for its permission dialogs and Mac application
menus. The Mac status popover follows the app preference.

Apply decimal separators and local dates at presentation time. Never parse a
translated label to choose a sensor action. Leave storage, time instants,
export formats, measurement units and the live reading payload numeric format
unchanged.

## Alternatives

Using only the first device locale would ignore a supported second choice.
Downloading native translations on demand could leave an offline user without
the selected notification language. Sending raw diagnostic text to widgets
would expose private details and prevent consistent recovery guidance.

## Consequences

A new language requires a complete catalog, platform resources, live surface
copy, accessibility labels and tests. Bundling all Android languages has a
small size cost. Older builds treat an unrecognized preference as System.
Changing language does not require a health data migration.

## Follow-up controls

Run `flutter gen-l10n` in `openhealth` and commit the generated files.
Check message and placeholder parity, preference restoration, fallbacks,
translated layouts at larger type sizes, native redaction and menu behavior.
Review permission, wellness and sensor-transfer wording with fluent speakers
and verify live surfaces on devices before external distribution.
