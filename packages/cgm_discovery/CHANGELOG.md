# Changelog

## Unreleased

- Reject GATT layouts that expose competing beta families.
- Add an offline read plan for standard Device Information and classify
  self-reported GS1, GS3 and Anytime 5P labels, including exact V1140 and
  V1150 firmware labels. No session or measurement support is implied.

## 0.0.1

- Classify possible SIBIONICS, Yuwell Anytime and FreeStyle Libre advertisements.
- Check supplied SIBIONICS and Anytime service layouts without Bluetooth I/O.
- Keep Libre discovery-only and disable all session capabilities for every
  candidate. Cover malformed, ambiguous and unsupported cases with synthetic tests.
