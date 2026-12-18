# Contributing

## Changelog entries

[CHANGELOG.md](../CHANGELOG.md) follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) with [Semantic Versioning](https://semver.org/spec/v2.0.0.html). The newest release is at the top.

- Add an entry under `## [Unreleased]` in each pull request that changes behavior, arguments, packaging or documentation users rely on.
- Group entries under `Added`, `Changed`, `Deprecated`, `Removed`, `Fixed` or `Security`, and omit empty groups. `Known limitations` may be added when a release ships with notable open issues.
- Start each entry with the affected measure or measure family (for example ``- `modify_existing_heat_recovery`: ...``) and link the pull request and any closed issue.
- Mark renamed or removed arguments, changed defaults and changed choice values as **Breaking**. They affect saved OSWs and BOSS mappings. Before 1.0.0 they may ship in a minor release.
- Give each release a `Compatibility:` line listing the BuildingSync, OpenStudio, Ruby and openstudio-standards versions it was tested with.
- Leave out routine `measure.xml` refreshes (version IDs and checksums).

Template for a new release section:

```markdown
## [X.Y.Z] - YYYY-MM-DD

Compatibility: BuildingSync 2.7.0, OpenStudio 3.10.0, Ruby 3.2.2, openstudio-standards 0.8.2.

### Added
- `measure_name`: new capability ([#NN](https://github.com/BuildingSync/buildingsync-measures-gem/pull/NN)).

### Changed
- **Breaking** `measure_name`: argument `old_name` renamed to `new_name`.

### Deprecated
### Removed
### Fixed
```

The link references at the bottom of the changelog follow this pattern:

```markdown
[Unreleased]: https://github.com/BuildingSync/buildingsync-measures-gem/compare/vX.Y.Z...HEAD
[X.Y.Z]: https://github.com/BuildingSync/buildingsync-measures-gem/compare/vPREVIOUS...vX.Y.Z
```
