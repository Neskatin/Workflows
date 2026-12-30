# Change Log

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](http://keepachangelog.com/)
and this project adheres to [Semantic Versioning](http://semver.org/).

## [1.0.2]

### Upgrading notes (breaking)

- `build-javascript.yml`: rename the audit inputs, as they apply to every package manager:
  - `npmAuditEnabled` → `auditEnabled`
  - `npmAuditMode` → `auditMode`
  - `npmAuditFailBuild` → `auditFailBuild`
  - `npmAuditLevel` → `auditLevel`

### Added

- `pr.yml`: checks formatting (oxfmt) and lints the workflows and scripts (actionlint + ShellCheck) on every pull request to `main`.
- `make check`: formats and lints everything in one go.
- `renovate.json5`: monthly Renovate pull requests for the used actions, dev tooling, and the tool versions pinned in `scripts/`.

### Changed

- `build-javascript.yml`: the vulnerability audit uses the package manager's own command (`pnpm audit`,
  `yarn npm audit`, `bun audit`). `yarn` and `bun` fall back to `npm audit` when it returns no report.
- `ci.yml`: a release is only tagged after approval in the `Workflows` environment.
- Dev tooling uses pnpm instead of npm and oxfmt instead of Prettier.
- `make lint` downloads a pinned ShellCheck version and also checks `scripts/*.sh`.

### Removed

- `sample-dotnet.yml`, `sample-angular.yml`, the `sample/` projects and the `make sample-*` targets.

### Fixed

- `build-javascript.yml`: private GitHub Packages can be installed with pnpm 11; the token line is written to a
  user-level npmrc instead of the project `.npmrc`.
- `build-javascript.yml`: pnpm projects are audited instead of failing on the missing `package-lock.json`.

## [1.0.1]

### Upgrading notes (breaking)

- When using .NET linting, rename the license configuration files in `rootDirectory`:
  - `nuget-whitelist.json` → `nuget-allowed-types.json` (required)
  - `nuget-file-mapping.json` → `nuget-file-mappings.json`
  - `nuget-ignore.json` → `nuget-ignored-packages.json`
  - `nuget-overwride.json` → `nuget-package-overrides.json`
  - `nuget-url-mapping.json` → `nuget-url-mappings.json`

### Added

- `ci.yml`: tags every merge to `main` with the GitVersion version (`v<major>.<minor>.<patch>`),
  configured by the root `GitVersion.yml` and `dotnet-tools.json`.

### Changed

- `.github/pull_request_template.md` version bump section defaults to `+semver: patch`.

## [1.0.0]

Port of the Azure DevOps `SecureHive.Pipeline.Templates` to GitHub Actions reusable workflows.

### Upgrading notes (breaking)

- All workflows were replaced. The old `templates/` drafts are removed; reusable workflows now live in
  `.github/workflows/` as `build-*.yml`, `publish-*.yml` and `deploy-*.yml`.
- List/object parameters are JSON string inputs (`publishTargets`, `preBuildArtifacts`, `images`, `tags`, `version`).
- The version object is passed as `version: ${{ needs.<version job>.outputs.json }}`.
- `jobNameSuffix` is replaced by `artifactSuffix`; `dependsOn` by the caller's `needs`.
- Publish jobs need `packages: write`, tagging needs `contents: write` granted by the caller.
- npm packages must be scoped to the repository owner to be published to GitHub Packages.
- When using .NET linting, rename `license-*.json` configuration files to `nuget-*.json` in `rootDirectory`.

### Added

- `build-version.yml`, `build-dotnet.yml`, `build-javascript.yml`, `build-renovate.yml`.
- `publish-nuget-github.yml` and `publish-npm-github.yml` (GitHub Packages), `publish-docker-ghcr.yml` (ghcr.io).
- `deploy-tag-repository.yml`, `deploy-run-version-check.yml`, `deploy-run-dotnet.yml`,
  `deploy-run-efbundle.yml` (optional `azure/login` via OIDC), `deploy-run-javascript.yml`.
- `sample-dotnet.yml` and `sample-angular.yml` with the `sample/` projects.
- `build-version.yml` `packageVersion` (`VERSION_PACKAGE`) version value for package versions and Docker version tags.
- `publish-docker-ghcr.yml` `images[].archive` to select one image archive from an artifact with several images.
- `publish-npm-github.yml` `prereleaseTag` input (default `next`): pre-release versions are no longer published as `latest`.
- `build-dotnet.yml` `additionalDotnetVersions` input (JSON list) to install extra .NET SDKs for multi-targeting
  while `global.json` keeps selecting the active SDK.
- Local testing with act and actionlint (`Makefile`, `.actrc`, `scripts/setup-local.sh`, `scripts/act.sh`, `.secrets.example`).
- `.github/pull_request_template.md`, `AGENTS.md` rules.

### Changed

- Packages are published to GitHub Packages and Docker images to ghcr.io instead of Azure Artifacts.
- Test results are uploaded as `test-results<suffix>` artifact and summarized in the job summary.
- `runName` versions use `yyyyMMdd.<run_number>` (overridable via the `runName` input).
- Publish targets that match no project now fail the build.
- NuGet/npm package versions and Docker version tags use `packageVersion` instead of `core`, so GitVersion
  branch builds publish pre-release versions (e.g. `1.2.3-feature.1`) instead of overwriting release `1.2.3`.
- Default `dotnetVersion` is `10.x` (was `8.x`) and default `nodeVersion` is `24.x` (was `20.x`); .NET 8 and Node 20 are end of life.

### Removed

- Azure Artifacts promotion to feed views (no GitHub Packages equivalent).
- Locking `NuGet.config`/`.npmrc` to an Azure Artifacts upstream feed on `main`.
- Publishing `.snupkg` symbol packages (not supported by GitHub Packages).

### Fixed

- `build-dotnet.yml` only requires `nuget-license` when `lint: true` and `reportgenerator` when `test: true`;
  repositories without a local tool manifest can build with lint and tests disabled.
- `deploy-run-efbundle.yml` no longer fails on a fresh database without `__EFMigrationsHistory`
  (current migration is reported as `0`).
- `publish-docker-ghcr.yml` fails with a list of archives instead of silently pushing only the last image when an
  artifact contains several image archives.
- Artifact download patterns work when several entries reference the same artifact.

- `.tar.gz` Docker archives produced by the .NET container build are now loaded and pushed.
- JavaScript builds with `npmAuditFailBuild: true` fail when `npm audit` cannot produce a vulnerability report.

## [1.0.0] - 2025-10-24

- [Workflow-2](https://github.com/Neskatin/Workflows/issues/2) Initial Angular Pipelines
- [Workflow-3](https://github.com/Neskatin/Workflows/issues/3) Initial .NET Pipelines
