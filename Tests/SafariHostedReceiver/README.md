# Isolated macOS WebKit receiver QA (not Safari or Riftlet app)
Do not merge. The exact candidate receiver at be4c20d5 runs in four app-owned
nonpersistent WebKit contexts. Both production/fixture blobs are hash-pinned.
Only Apple WebKit's loadSimulatedRequest serves source and synthetic HTML for a
reserved invalid HTTPS origin. No site requests, Apple Events, browser preferences,
TLS trust changes, credentials, personal Mac, signed Riftlet, or real attachment
claims. The native metadata in each fixture is synthetic.

Earlier actual Safari runs: plain HTTP failed closed with zero inputs as intended,
while Safari exposed Navigation, DataTransfer, showPicker and ImageBitmap. The
temporary HTTPS leaf command was rejected by the standard runner. Do not override
that trust error. The embedded WebKit run is separate and cannot replace native
Safari or 57-matrix evidence. Cases: Claude direct and synthetic portalled menu;
Gemini rich editor; Claude route change targets retire before input. Each positive
case requires two exact-image START receipts and preserves the draft, selection
and prior attachment; all cases require zero sends/submits.
