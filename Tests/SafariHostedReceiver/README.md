# Owned loopback fixture in Apple Safari
Disposable test branch; do not merge to main. No Apple Events, operator consent,
web account, real AI site, real data, signed Riftlet binary, or native-click path.
This tests Safari's actual built-in page engine against an exact candidate receiver
snapshot (signed 68 source tree checkpoint be4c20d5036d7bbad78f283633d66c5779a13df5).
Both source blobs are checked by SHA-1 git object hash before loading.

Four synthetic cases: direct Claude field, Claude portalled picker before
detached file input, Gemini picker and rich-text composer, Claude route
round-trip between staging and commit. Successful cases require two distinct
verified PNG receipts, exactly one input/change per operation, unchanged prior
attachment/text/backward selection and zero send/submit/unrelated updates.
Route round-trip requires retirement before input. No outbound site URLs
are configured; the report sends closed synthetic counts to loopback only.
The synthetic native metadata deliberately does not claim real host binding.
Successful fixtures never satisfy the 57-row signed native website matrix.

Safari run 1 confirmed the engine features but correctly rejected plain HTTP before
touching drafts. This fixture now uses normal HTTPS to localhost. Only the disposable
runner gets a one-day non-CA leaf scoped to SSL for localhost, with no external SAN;
the ephemeral key is never uploaded or reused. Trust is removed after the test.
No general trust-check disabling, no AuthorizationDB writes, no Safari settings changes.
