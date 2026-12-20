# Contributing

Contribute only code you can license under GPL-3.0-only. Test with the default offline preview.

Use fictional samples for tests. Run `flutter test` and include a reproduction or screenshot for UI changes. Keep credentials, real account data, logs, build outputs and signing files out of patches. Report sensitive issues privately to the maintainer.

## Automated checks

Mobile checks run for changes to code, dependencies, tests, assets and Android settings. Use Flutter 3.44.4 to reproduce them.

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
flutter test --no-pub --dart-define=API_BASE_URL=https://kizuna-free-beta.onrender.com
```

The tests use fixtures. Never add real logins, API keys or live writes. If a dependency update targets a different Flutter SDK, use the pinned SDK to run `flutter pub get`, review the lockfile diff and rerun all checks before merging.

Maintainers can open Actions > Mobile checks > Run workflow and select the preview option to compile an offline demo. The debug APK expires from Actions after three days and has a separate app ID. Official signed APKs are distributed through Releases.

## After publishing

Beta monitoring checks the service, database readiness, policy pages and most recently published release daily at 03:17 UTC and when a release is published. It also runs on demand. Upload the signed Kizuna APK, matching -source.zip and SHA256SUMS.txt to a draft before publishing. The monitor expects the original signing certificate, package com.kizuna.beta, no Play billing and a two-space separator in the checksum file. It never signs, uploads or deploys code.

Dependabot proposes workflow updates weekly and grouped package updates monthly. Review the proposed versions and test results. Merging and release approval stay manual.
