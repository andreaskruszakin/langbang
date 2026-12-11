# AGENTS.md

Facts an agent needs in this repo that the README doesn't spell out. Read the README first for what
LangBang is, how to run it and where things are.

## Building and testing

- iOS code compiles only on a Mac with Xcode. The devbox has no Swift, so copy the tree to the Mac
  (`rsync` over `ssh mac`) and build there.
- `swift test` runs the round engine and the models (`Package.swift` covers `LangBang/Domain` and
  `LangBang/Core/Models` only). Everything else needs `xcodebuild` and a simulator.
- The Xcode project uses folder-synchronized groups: a new file in `LangBang/` is in the app without
  touching `project.pbxproj`.
- `scripts/langbang-install.sh` puts the app on a paired iPhone, `scripts/langbang-shots.sh` takes
  stills and `scripts/langbang-walkthrough.sh` records a take to `exports/`.
- `scripts/langbang-testflight.sh check` archives the app for a real iPhone, unsigned, in the Mac's
  test account (`ssh mac-agent`) and prints the bundle id, version, build number, icon and privacy
  keys Apple reads. `scripts/langbang-testflight.sh upload` sends a build to TestFlight. It archives
  unsigned and signs at export with a distribution certificate Apple keeps in its cloud, through an
  App Store Connect API key with Admin access, so nothing needs the Mac's keychain. On the devbox the
  team, key id and issuer id are in `~/.config/langbang/env` and the key in
  `~/.config/langbang/AuthKey_<id>.p8`; the Mac's test account has its own copy of the key. The app
  record in App Store Connect is called LangBangDemo, and its internal tester group is Andreas.

## Traps

- The Mac's test account (`ssh mac-agent`) has no audio device, so in its simulator clips never play
  and Talk can't call. Builds, stills of still screens and tests that don't play media run there;
  feed tests, EXP, stickers and `TalkLive` run in the logged-in account (`ssh mac`).

- `ContentLibrary` decodes `words.json` and `clips.json` with `try?`. A field that fails to decode
  empties all content without an error, so run `swift test` after any content change.
- An `.accessibilityIdentifier` on a container overrides the identifiers inside it. UI tests inside
  the dictionary sheet find words by their label for that reason.
- A UI test that opens the dictionary or a sheet on a bang passes `-freezeAt 2.05`: with hands-free
  on, the bang moves on by itself and pulls its buttons off screen.

## Shipping

Branch as `<type>/<slug>`, open a PR, and squash-merge it once the tests that cover it pass on the Mac.
The repo has no CI. Log every change in `Docs/CHANGELOG.md`, newest first.
