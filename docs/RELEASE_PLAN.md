# Release plan

Releases follow the other Dyre's AddOns: a tag `v<TOC version>` on main builds
and tests the package, the `release` environment waits for approval, then the
workflow makes the GitHub release and uploads the same ZIP to CurseForge.

Repository settings: the `release` environment with its reviewer and the secret
`CF_API_TOKEN`; the variables `ENABLE_GITHUB_RELEASES`,
`ENABLE_CURSEFORGE_UPLOADS`, `CURSEFORGE_PROJECT_ID` (1880333),
`CURSEFORGE_GAME_VERSION_ID`, and `CURSEFORGE_CLASSIC_GAME_VERSION_ID`.

The settings pages for the Consumables, Swing Timer, and pet taunt warning need
the Dyre's Buff Reminders and Dyre's Threat and Combat Tools releases that share
them: release those first. With older ones the page shows a button instead.
