# medfit 0.22.2

A test-only fix for CRAN's macOS builders. On three macOS flavors a locale test failed because `sort()` returned C order even after the session collation was set to `en_US.UTF-8`; the test now skips there. The collation probe is a helper with its own test.

The package R code, documentation and exported interface are identical to v0.21.3 and v0.22.1.
