# Change Log

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](http://keepachangelog.com/)
and this project adheres to [Semantic Versioning](http://semver.org/).

## [Unreleased]

Port of the Azure DevOps `SecureHive.Pipeline.Templates` to GitHub Actions reusable workflows.

### Upgrading notes (breaking)

- All workflows were replaced. The old `templates/` drafts are removed; reusable workflows now live in
  `.github/workflows/` as `build-*.yml`, `publish-*.yml` and `deploy-*.yml`.
- List/object parameters are JSON string inputs (`publishTargets`, `preBuildArtifacts`, `images`, `tags`, `version`).
- The version object is passed as `version: ${{ needs.<version job>.outputs.json }}`.
- `jobNameSuffix` is replaced by `artifactSuffix`; `dependsOn` by the caller's `needs`.
- Publish jobs need `packages: write`, tagging needs `contents: write` granted by the caller.
- npm packages must be scoped to the repository owner to be published to GitHub Packages.

### Added

- `build-version.yml`, `build-dotnet.yml`, `build-javascript.yml`, `build-renovate.yml`.
- `publish-nuget-github.yml` and `publish-npm-github.yml` (GitHub Packages), `publish-docker-ghcr.yml` (ghcr.io).
- `deploy-tag-repository.yml`, `deploy-run-version-check.yml`, `deploy-run-dotnet.yml`,
  `deploy-run-efbundle.yml` (optional `azure/login` via OIDC), `deploy-run-javascript.yml`.
- `sample-dotnet.yml` and `sample-angular.yml` with the `sample/` projects.
- `build-dotnet.yml` `additionalDotnetVersions` input (JSON list) to install extra .NET SDKs for multi-targeting
  while `global.json` keeps selecting the active SDK.
- Local testing with act and actionlint (`Makefile`, `.actrc`, `scripts/setup-local.sh`, `scripts/act.sh`, `.secrets.example`).
- `.github/pull_request_template.md`, `AGENTS.md` rules.

### Changed

- Packages are published to GitHub Packages and Docker images to ghcr.io instead of Azure Artifacts.
- Test results are uploaded as `test-results<suffix>` artifact and summarized in the job summary.
- `runName` versions use `yyyyMMdd.<run_number>` (overridable via the `runName` input).
- Publish targets that match no project now fail the build.

### Removed

- Azure Artifacts promotion to feed views (no GitHub Packages equivalent).
- Locking `NuGet.config`/`.npmrc` to an Azure Artifacts upstream feed on `main`.
- Publishing `.snupkg` symbol packages (not supported by GitHub Packages).

### Fixed

- `.tar.gz` Docker archives produced by the .NET container build are now loaded and pushed.
- JavaScript builds with `npmAuditFailBuild: true` fail when `npm audit` cannot produce a vulnerability report.

## [1.0.0] - 2025-10-24

- [Workflow-2](https://github.com/Neskatin/Workflows/issues/2) Initial Angular Pipelines
- [Workflow-3](https://github.com/Neskatin/Workflows/issues/3) Initial .NET Pipelines
