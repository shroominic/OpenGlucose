# Changelog

## 0.0.1

- Reserve the `cbio` driver contract for offline GS1 research.
- Add app-derived `FF30` discovery candidates and `FF31`/`FF32` UUID constants.
- Keep all capabilities false and fail scan/connect without transport access.
- Add strict offline plaintext ACK and packed-record inspection, with synthetic
  integrity, bounds, bit-field, and counter tests. Raw fields have no assigned units.
- Add synthetic contract tests. No live protocol or glucose support is claimed.
- Add separate offline `08` raw-data, `F0/04` storage, and `F0/03` time parsers
  with exact frame bounds and synthetic rejection tests. Keep payload and
  processed words distinct. No units, epoch or sensor state are inferred.
- Add separate offline `F0/02` activation-state and expected `07`/`03` ACK
  inspection. Preserve all state and result bytes without granting write
  permission. Test command separation and empty history with synthetic fixtures.
