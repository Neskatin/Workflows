# Workflows

Reusable GitHub Actions workflows for building, testing, publishing, and deploying .NET and JavaScript/TypeScript projects.

All workflows support both GitHub-hosted Linux runners (`ubuntu-latest`) and self-hosted Linux runners.

## Workflows Overview

| Stage       | Workflow                                                                         | Purpose                                                                                                                 |
| ----------- | -------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------- |
| **Build**   | [`build-version.yml`](.github/workflows/build-version.yml)                       | Calculate build/release versions from the workflow run (`yyyyMMdd.<run_number>`) or GitVersion                          |
| **Build**   | [`build-dotnet.yml`](.github/workflows/build-dotnet.yml)                         | Restore, audit, license-check, lint, build, test, and package .NET solutions (`.sln` / `.slnx`)                         |
| **Build**   | [`build-javascript.yml`](.github/workflows/build-javascript.yml)                 | Install, audit, license-check, lint, i18n-check, build, test, and package JS/TS projects (`pnpm`, `npm`, `yarn`, `bun`) |
| **Publish** | [`publish-nuget-github.yml`](.github/workflows/publish-nuget-github.yml)         | Push `.nupkg` artifacts to GitHub Packages                                                                              |
| **Publish** | [`publish-npm-github.yml`](.github/workflows/publish-npm-github.yml)             | Push scoped npm `.tgz` artifacts to GitHub Packages                                                                     |
| **Publish** | [`publish-docker-ghcr.yml`](.github/workflows/publish-docker-ghcr.yml)           | Load Docker image archives, apply OCI labels and version/branch tags, and push to GHCR (or another registry)            |
| **Deploy**  | [`deploy-tag-repository.yml`](.github/workflows/deploy-tag-repository.yml)       | Create and push annotated or lightweight Git tags                                                                       |
| **Deploy**  | [`deploy-run-dotnet.yml`](.github/workflows/deploy-run-dotnet.yml)               | Download a published .NET console app artifact and run it with arguments                                                |
| **Deploy**  | [`deploy-run-efbundle.yml`](.github/workflows/deploy-run-efbundle.yml)           | Run an EF Core migration bundle against SQL Server, PostgreSQL, or MySQL (with optional Azure OIDC login)               |
| **Deploy**  | [`deploy-run-javascript.yml`](.github/workflows/deploy-run-javascript.yml)       | Download a JavaScript artifact and execute one or more commands (`node`, `npx`, `pnpm dlx`, `yarn dlx`, `bunx`)         |
| **Deploy**  | [`deploy-run-version-check.yml`](.github/workflows/deploy-run-version-check.yml) | Poll an HTTP API or JSON file and verify the deployed version matches the expected version                              |

End-to-end sample pipelines are included in [`sample-dotnet.yml`](.github/workflows/sample-dotnet.yml) and [`sample-angular.yml`](.github/workflows/sample-angular.yml).

Every merge to `main` runs [`ci.yml`](.github/workflows/ci.yml), which calculates the version with GitVersion ([`GitVersion.yml`](GitVersion.yml)) and, once approved in the `Workflows` environment, tags the commit as `v<major>.<minor>.<patch>`. Bump the version with `+semver: major|minor|patch` in a commit message; without one, the patch version is incremented.

## Quick Start

Reference reusable workflows with your chosen `<ref>` (tag, branch, or commit SHA):

```yaml
uses: Neskatin/Workflows/.github/workflows/<workflow>.yml@<ref>
```

### .NET Pipeline Example

```yaml
name: CI/CD

on:
  push:
    branches: [main]

permissions:
  contents: read

jobs:
  version:
    uses: Neskatin/Workflows/.github/workflows/build-version.yml@<ref>
    with:
      versionSource: semver

  build:
    needs: version
    uses: Neskatin/Workflows/.github/workflows/build-dotnet.yml@<ref>
    with:
      lint: true
      test: true
      publishTargets: >-
        [
          {"projects": "src/MyLib/*.csproj", "mode": "nuget", "includeSymbols": true},
          {"projects": "src/MyApi/*.csproj", "mode": "docker"}
        ]
      version: ${{ needs.version.outputs.json }}
      artifactSuffix: _ci

  publish_nuget:
    needs: build
    permissions:
      contents: read
      packages: write
    uses: Neskatin/Workflows/.github/workflows/publish-nuget-github.yml@<ref>
    with:
      artifactName: nuget-packages_ci
      dotnetVersion: ${{ needs.build.outputs.dotnetVersion }}

  publish_docker:
    needs: [version, build]
    permissions:
      contents: read
      packages: write
    uses: Neskatin/Workflows/.github/workflows/publish-docker-ghcr.yml@<ref>
    with:
      images: '[{"artifactName": "docker_ci", "imageName": "my-api"}]'
      version: ${{ needs.version.outputs.json }}

  tag:
    needs: [version, publish_nuget, publish_docker]
    permissions:
      contents: write
    uses: Neskatin/Workflows/.github/workflows/deploy-tag-repository.yml@<ref>
    with:
      tags: '[{"prefix": "v", "useVersionCore": true, "annotated": true, "force": false}]'
      version: ${{ needs.version.outputs.json }}
```

### JavaScript / Angular Pipeline Example

```yaml
name: CI/CD

on:
  push:
    branches: [main]

permissions:
  contents: read

jobs:
  version:
    uses: Neskatin/Workflows/.github/workflows/build-version.yml@<ref>

  build:
    needs: version
    uses: Neskatin/Workflows/.github/workflows/build-javascript.yml@<ref>
    with:
      packageManager: pnpm
      lint: true
      test: true
      publishTargets: >-
        [
          {"mode": "standard", "outputPath": "dist/my-app"},
          {"mode": "npm", "packageName": "@my-owner/my-lib", "outputPath": "dist/my-lib"},
          {"mode": "docker", "outputPath": "dist/my-app", "imageName": "my-app", "dockerfile": "Dockerfile"}
        ]
      version: ${{ needs.version.outputs.json }}
      artifactSuffix: _ci

  publish_npm:
    needs: build
    permissions:
      contents: read
      packages: write
    uses: Neskatin/Workflows/.github/workflows/publish-npm-github.yml@<ref>
    with:
      artifactName: npm-packages_ci
      packageManager: pnpm
      nodeVersion: ${{ needs.build.outputs.nodeVersion }}

  publish_docker:
    needs: [version, build]
    permissions:
      contents: read
      packages: write
    uses: Neskatin/Workflows/.github/workflows/publish-docker-ghcr.yml@<ref>
    with:
      images: '[{"artifactName": "docker_ci", "imageName": "my-app"}]'
      version: ${{ needs.version.outputs.json }}
```

## Core Conventions

- **JSON string inputs**: GitHub Actions `workflow_call` only supports `string`, `boolean`, and `number` inputs. Lists and objects (`publishTargets`, `preBuildArtifacts`, `additionalDotnetVersions`, `images`, `tags`, `version`) are passed as JSON strings and validated with `jq`.
- **Version propagation**: Pass `version: ${{ needs.<version-job>.outputs.json }}` from `build-version.yml` to build, publish, and tagging jobs.
- **Unique artifact names**: Use `artifactSuffix` (e.g. `_pr`, `_ci`, `_web`) when running multiple build jobs in the same workflow run so artifact names do not collide.
- **Explicit caller permissions**: GitHub requires calling jobs to grant permissions needed by reusable workflows:
  - `publish-nuget-github.yml`, `publish-npm-github.yml`, `publish-docker-ghcr.yml`: `contents: read`, `packages: write`
  - `deploy-tag-repository.yml`: `contents: write`
  - `deploy-run-efbundle.yml` (only when `azureClientId` is set): `contents: read`, `id-token: write`
- **Pre-release safety**: Package versions (`build-dotnet.yml` NuGet, `build-javascript.yml` `package.json`) and Docker version tags (`publish-docker-ghcr.yml`) use `version.packageVersion`. With `versionSource: semver`, non-`main`/`master` branches keep their pre-release tag (e.g. `1.2.3-feature.1`) and `publish-npm-github.yml` publishes them under `prereleaseTag` (default `next`) instead of `latest`.

## Consumer Repository Requirements

### .NET Projects (`build-dotnet.yml`)

- `global.json` in `rootDirectory` to pin the active .NET SDK.
- A `.slnx` or `.sln` solution file in `rootDirectory`.
- Local tool manifest (`.config/dotnet-tools.json` or `dotnet-tools.json`) containing only the tools required by enabled features:
  - `nuget-license` when `lint: true` (`dotnet tool install nuget-license`)
  - `reportgenerator` when `test: true` (`dotnet tool install dotnet-reportgenerator-globaltool`)
  - `dotnet-ef` when using the `efbundle` publish mode (`dotnet tool install dotnet-ef`), unless installed on the runner
- License config files in `rootDirectory` when `lint: true`:
  - `nuget-allowed-types.json` (required)
  - Optional: `nuget-ignored-packages.json`, `nuget-url-mappings.json`, `nuget-file-mappings.json`, `nuget-package-overrides.json`
- Optional `NuGet.config`: any source pointing to `nuget.pkg.github.com` is authenticated automatically using `secrets.packagesToken` or `GITHUB_TOKEN`.
- Optional `appsettings.json`: stamped with a `Version` object (`Core`, `SemVer`, `FullSemVer`, `Sha`, `ShortSha`) when `publishTargets` is non-empty and `version` is supplied.

### JavaScript Projects (`build-javascript.yml`)

- `.nvmrc` in `rootDirectory` specifying the Node.js version.
- `package.json` and matching lockfile (dependencies are installed with `--frozen-lockfile` / `npm ci` / `--immutable`). If `package.json` defines a `packageManager` field, it takes precedence over the `packageManager` workflow input.
- Scripts in `package.json`:
  - `build` (always required)
  - `license`, `lint`, and `i18n` (required when `lint: true`)
  - `test` (required when `test: true`; JUnit files matching `junit*.xml` are summarized in the job summary and uploaded together with `coverage/**`)
- Optional `.npmrc`: registries referencing `npm.pkg.github.com` are authenticated automatically via `NODE_AUTH_TOKEN` (for `pnpm` through a user-level npmrc, as pnpm 11 ignores environment variables for tokens in the project `.npmrc`).
- Automatic version stamping (when `publishTargets` is non-empty and `version` is supplied):
  - `package.json` `"version"` fields updated to `version.packageVersion`
  - `version.json` files updated with a `Version` object
  - `?x-version=0` query strings in `index.html` and `manifest.webmanifest` replaced with `?x-version=<shortSha>`
- GitHub Packages npm publishing requires scoped packages matching `@<owner>/<name>`.

---

## Workflow Reference

### `build-version.yml`

Calculates version values from the workflow run (`yyyyMMdd.<run_number>`) or from GitVersion (`semver`). Performs a full-history checkout (`fetch-depth: 0`). In `semver` mode, uses `global.json` and `dotnet-tools.json` when present, falling back to the latest active .NET SDK and latest `GitVersion.Tool`.

#### Inputs

| Input           | Type     | Default            | Description                                                                   |
| --------------- | -------- | ------------------ | ----------------------------------------------------------------------------- |
| `versionSource` | `string` | `"runName"`        | Version source: `runName` (`yyyyMMdd.<run_number>`) or `semver` (GitVersion)  |
| `rootDirectory` | `string` | `"."`              | Directory containing `GitVersion.yml`, `global.json`, and `dotnet-tools.json` |
| `config`        | `string` | `"GitVersion.yml"` | GitVersion configuration file path relative to `rootDirectory`                |
| `runName`       | `string` | `""`               | Optional `yyyyMMdd.revision` override for `runName` mode                      |
| `runsOn`        | `string` | `"ubuntu-latest"`  | Runner label                                                                  |

#### Outputs

| Output                   | Description                                                                                              |
| ------------------------ | -------------------------------------------------------------------------------------------------------- |
| `VERSION_CORE`           | Three-part version (e.g. `1.2.3` or `20260925.2.0`)                                                      |
| `VERSION_SEMVER`         | Display/tag version (e.g. `1.2.3-beta.1` or `20260925.2`)                                                |
| `VERSION_FULLSEMVER`     | Full version including build metadata (e.g. `1.2.3-beta.1+4`)                                            |
| `VERSION_SHA`            | Full Git commit SHA                                                                                      |
| `VERSION_SHORTSHA`       | Short Git commit SHA                                                                                     |
| `VERSION_ASSEMBLY`       | Four-part numeric version for .NET assemblies                                                            |
| `VERSION_SEMVER_RELEASE` | Release-ready version (strips pre-release tag on `main`/`master` in `semver` mode)                       |
| `VERSION_PACKAGE`        | Version for NuGet/npm packages and Docker version tags (retains pre-release tag outside `main`/`master`) |
| `json`                   | Single JSON object `{core, semver, fullSemver, sha, shortSha, assembly, semverRelease, packageVersion}`  |

---

### `build-dotnet.yml`

Restores, audits, checks licenses, lints (`dotnet format`), builds, tests (VSTest or Microsoft Testing Platform) with code coverage (`reportgenerator`), and packages .NET projects.

#### Inputs

| Input                      | Type      | Default           | Description                                                                                                                         |
| -------------------------- | --------- | ----------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| `rootDirectory`            | `string`  | `"."`             | Directory containing the .NET solution and `global.json`                                                                            |
| `additionalDotnetVersions` | `string`  | `"[]"`            | JSON array of extra .NET SDK versions to install alongside `global.json` (e.g. `["8.0.x", "9.0.x"]`)                                |
| `lint`                     | `boolean` | `true`            | Run `nuget-license` using `nuget-allowed-types.json` in `rootDirectory` and run `dotnet format --verify-no-changes`                 |
| `test`                     | `boolean` | `true`            | Run unit tests, generate coverage reports, and upload `test-results<suffix>`                                                        |
| `testRunner`               | `string`  | `"vstest"`        | Test runner: `vstest` (coverlet) or `mtp` (Microsoft Testing Platform)                                                              |
| `nugetLockFile`            | `boolean` | `false`           | Enforce `packages.lock.json` via `dotnet restore --locked-mode`                                                                     |
| `nugetAuditEnabled`        | `boolean` | `true`            | Enable NuGet vulnerability audit during restore                                                                                     |
| `nugetAuditMode`           | `string`  | `"direct"`        | Audit scope: `direct` or `all`                                                                                                      |
| `nugetAuditFailBuild`      | `boolean` | `false`           | Treat `NU1901`–`NU1904` audit warnings as errors                                                                                    |
| `nugetAuditLevel`          | `string`  | `"high"`          | Minimum audit severity: `low`, `moderate`, `high`, or `critical`                                                                    |
| `preBuildArtifacts`        | `string`  | `"[]"`            | JSON array of artifacts to download and copy before building (see below)                                                            |
| `publishTargets`           | `string`  | `"[]"`            | JSON array of publish target definitions (see below)                                                                                |
| `publishArtifacts`         | `boolean` | `true`            | Upload publish target outputs as workflow artifacts                                                                                 |
| `version`                  | `string`  | `"{}"`            | Version JSON from `build-version.yml` (`json` output); required when `publishTargets` is non-empty and `publishArtifacts` is `true` |
| `artifactSuffix`           | `string`  | `""`              | Suffix appended to uploaded artifact names                                                                                          |
| `runsOn`                   | `string`  | `"ubuntu-latest"` | Runner label                                                                                                                        |

#### Secrets & Outputs

| Kind   | Name            | Required | Description                                                                                         |
| ------ | --------------- | -------- | --------------------------------------------------------------------------------------------------- |
| Secret | `packagesToken` | No       | Token with `read:packages` for GitHub Packages owned by other accounts (defaults to `GITHUB_TOKEN`) |
| Output | `dotnetVersion` | —        | Resolved .NET SDK version from `dotnet --version`                                                   |

#### `publishTargets` Schema

Each entry requires `projects` (glob relative to `rootDirectory`, fails if no project matches) and `mode`:

| Mode       | Uploaded Artifact                | Optional Keys                                                                                                    |
| ---------- | -------------------------------- | ---------------------------------------------------------------------------------------------------------------- |
| `standard` | `dotnet<artifactSuffix>`         | —                                                                                                                |
| `zip`      | `zip<artifactSuffix>`            | —                                                                                                                |
| `nuget`    | `nuget-packages<artifactSuffix>` | `includeSymbols` (`boolean`, default `true`)                                                                     |
| `docker`   | `docker<artifactSuffix>`         | Uses .NET SDK `/t:PublishContainer` and writes `.tar.gz` archives                                                |
| `efbundle` | `efbundle<artifactSuffix>`       | `startupProject`, `context`, `framework`, `runtime`, `selfContained` (`false`), `noBuild` (`true`), `outputName` |

When `test: true`, TRX files and merged coverage reports are uploaded as `test-results<artifactSuffix>`.

#### `preBuildArtifacts` Schema

Shared by `build-dotnet.yml` and `build-javascript.yml`. Each entry downloads an artifact from the current workflow run before build steps execute:

| Key                 | Required | Default         | Description                                   |
| ------------------- | -------- | --------------- | --------------------------------------------- |
| `artifactName`      | Yes      | —               | Name of the artifact to download              |
| `sourcePath`        | No       | `"."`           | Path inside the artifact to copy from         |
| `targetPath`        | No       | `rootDirectory` | Destination path relative to repository root  |
| `contents`          | No       | `"**"`          | Bash globstar pattern selecting files to copy |
| `cleanTargetFolder` | No       | `false`         | Delete `targetPath` before copying            |
| `overWrite`         | No       | `true`          | Overwrite existing destination files          |

---

### `build-javascript.yml`

Installs dependencies with a frozen lockfile, runs the package manager's audit (`pnpm audit`, `npm audit`, `yarn npm audit`, or `bun audit`; `yarn` and `bun` fall back to `npm audit`), license/lint/i18n checks, builds, runs unit tests, stamps versions, and packages JavaScript/TypeScript projects.

#### Inputs

| Input               | Type      | Default           | Description                                                                                                                         |
| ------------------- | --------- | ----------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| `rootDirectory`     | `string`  | `"."`             | Directory containing `package.json` and `.nvmrc`                                                                                    |
| `packageManager`    | `string`  | `"pnpm"`          | Package manager: `pnpm`, `npm`, `yarn`, or `bun` (ignored if `package.json` defines `packageManager`)                               |
| `lint`              | `boolean` | `true`            | Run `license`, `lint`, and `i18n` scripts                                                                                           |
| `test`              | `boolean` | `true`            | Run `test` script, summarize JUnit XML, and upload `test-results<suffix>`                                                           |
| `auditEnabled`      | `boolean` | `true`            | Run the package manager's audit after install                                                                                       |
| `auditMode`         | `string`  | `"direct"`        | Audit scope: `direct` or `all`                                                                                                      |
| `auditFailBuild`    | `boolean` | `false`           | Fail the build on qualifying vulnerabilities or when the audit cannot produce a report                                              |
| `auditLevel`        | `string`  | `"high"`          | Minimum audit severity: `low`, `moderate`, `high`, or `critical`                                                                    |
| `preBuildArtifacts` | `string`  | `"[]"`            | JSON array of artifacts to download and copy before building (same schema as `build-dotnet.yml`)                                    |
| `publishTargets`    | `string`  | `"[]"`            | JSON array of publish target definitions (see below)                                                                                |
| `publishArtifacts`  | `boolean` | `true`            | Upload publish target outputs as workflow artifacts                                                                                 |
| `version`           | `string`  | `"{}"`            | Version JSON from `build-version.yml` (`json` output); required when `publishTargets` is non-empty and `publishArtifacts` is `true` |
| `artifactSuffix`    | `string`  | `""`              | Suffix appended to uploaded artifact names                                                                                          |
| `runsOn`            | `string`  | `"ubuntu-latest"` | Runner label                                                                                                                        |

#### Secrets & Outputs

| Kind   | Name                    | Required | Description                                                                                         |
| ------ | ----------------------- | -------- | --------------------------------------------------------------------------------------------------- |
| Secret | `packagesToken`         | No       | Token with `read:packages` for GitHub Packages owned by other accounts (defaults to `GITHUB_TOKEN`) |
| Output | `nodeVersion`           | —        | Resolved Node.js version                                                                            |
| Output | `packageManagerVersion` | —        | Resolved package manager version                                                                    |
| Output | `packageManagerName`    | —        | Resolved package manager name                                                                       |

#### `publishTargets` Schema

| Mode       | Uploaded Artifact              | Keys                                                                                                                                                                                                          |
| ---------- | ------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `standard` | `spa<artifactSuffix>`          | `outputPath` (default `"dist"`)                                                                                                                                                                               |
| `zip`      | `zip<artifactSuffix>`          | `outputPath` (default `"dist"`)                                                                                                                                                                               |
| `npm`      | `npm-packages<artifactSuffix>` | `outputPath` (default `"dist"`), `packageName` (optional; sets `name` in output `package.json`)                                                                                                               |
| `docker`   | `docker<artifactSuffix>`       | `imageName` (**required**), `outputPath` (default `"dist"`, copied to `app/` in build context), `dockerfile` (default `"Dockerfile"`), `additionalFiles` (optional list of paths relative to `rootDirectory`) |

When `test: true`, JUnit XML and `coverage/**` are uploaded as `test-results<artifactSuffix>`.

---

### `publish-nuget-github.yml`

Downloads a NuGet artifact and pushes `.nupkg` packages to `https://nuget.pkg.github.com/<owner>/index.json`. Symbol packages (`.snupkg`) are not supported by GitHub Packages and are skipped with a notice.

**Required caller permissions:** `contents: read`, `packages: write`.

#### Inputs & Secrets

| Kind   | Name            | Type      | Default / Required | Description                                              |
| ------ | --------------- | --------- | ------------------ | -------------------------------------------------------- |
| Input  | `artifactName`  | `string`  | `"nuget-packages"` | Artifact name containing `.nupkg` files                  |
| Input  | `skipDuplicate` | `boolean` | `true`             | Pass `--skip-duplicate` to `dotnet nuget push`           |
| Input  | `owner`         | `string`  | `""`               | GitHub Packages owner (defaults to repository owner)     |
| Input  | `dotnetVersion` | `string`  | `"10.x"`           | .NET SDK version to install                              |
| Input  | `environment`   | `string`  | `""`               | Optional GitHub environment name                         |
| Input  | `runsOn`        | `string`  | `"ubuntu-latest"`  | Runner label                                             |
| Secret | `token`         | —         | Optional           | Token with `write:packages` (defaults to `GITHUB_TOKEN`) |

---

### `publish-npm-github.yml`

Downloads an npm tarball artifact, validates that every package is scoped to `@<owner>`, and publishes to `https://npm.pkg.github.com/`. Pre-release versions (containing `-`) are published under `prereleaseTag` instead of `latest`. Yarn uses `npm publish` internally because Yarn Berry cannot publish prebuilt tarballs.

**Required caller permissions:** `contents: read`, `packages: write`.

#### Inputs, Secrets & Outputs

| Kind   | Name                    | Type     | Default / Required | Description                                              |
| ------ | ----------------------- | -------- | ------------------ | -------------------------------------------------------- |
| Input  | `artifactName`          | `string` | `"npm-packages"`   | Artifact name containing `.tgz` files                    |
| Input  | `scope`                 | `string` | `""`               | npm scope (defaults to `@<repository owner>`)            |
| Input  | `packageManager`        | `string` | `"pnpm"`           | Package manager: `pnpm`, `npm`, `yarn`, or `bun`         |
| Input  | `prereleaseTag`         | `string` | `"next"`           | npm dist-tag used for pre-release versions               |
| Input  | `nodeVersion`           | `string` | `"24.x"`           | Node.js version to install                               |
| Input  | `environment`           | `string` | `""`               | Optional GitHub environment name                         |
| Input  | `runsOn`                | `string` | `"ubuntu-latest"`  | Runner label                                             |
| Secret | `token`                 | —        | Optional           | Token with `write:packages` (defaults to `GITHUB_TOKEN`) |
| Output | `nodeVersion`           | —        | —                  | Resolved Node.js version                                 |
| Output | `packageManagerVersion` | —        | —                  | Resolved package manager version                         |
| Output | `packageManagerName`    | —        | —                  | Resolved package manager name                            |

---

### `publish-docker-ghcr.yml`

Downloads Docker image archives (`.tar`, `.tar.gz`, `.tgz`), loads them, adds `org.opencontainers.image.source` (plus `revision` and `version`) labels if missing so GHCR links the package to the repository, tags them, and pushes to the registry.

**Generated tags:** `latest` (when on `defaultBranch`), `<packageVersion>`, `<semver>` (if different from `packageVersion`), `<branch>-<shortSha>`, `<branch>`, and `pr-<number>` (on pull requests).

**Required caller permissions:** `contents: read`, `packages: write`.

#### Inputs & Secrets

| Kind   | Name               | Type     | Default / Required | Description                                                                                                                                                    |
| ------ | ------------------ | -------- | ------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Input  | `images`           | `string` | `"[]"`             | Non-empty JSON array of `{artifactName, imageName, archive?}`. `archive` (file name or glob) is required when an artifact contains more than one image archive |
| Input  | `registry`         | `string` | `"ghcr.io"`        | Container registry host                                                                                                                                        |
| Input  | `owner`            | `string` | `""`               | Registry namespace (defaults to lowercase repository owner)                                                                                                    |
| Input  | `version`          | `string` | `"{}"`             | Version JSON from `build-version.yml` (`json` output; required)                                                                                                |
| Input  | `defaultBranch`    | `string` | `"main"`           | Branch that receives the `latest` tag                                                                                                                          |
| Input  | `environment`      | `string` | `""`               | Optional GitHub environment name                                                                                                                               |
| Input  | `runsOn`           | `string` | `"ubuntu-latest"`  | Runner label                                                                                                                                                   |
| Secret | `registryUsername` | —        | Optional           | Registry username (defaults to `github.actor`)                                                                                                                 |
| Secret | `registryPassword` | —        | Optional           | Registry password/token (defaults to `GITHUB_TOKEN`)                                                                                                           |

---

### `deploy-tag-repository.yml`

Creates and pushes one or more annotated or lightweight Git tags. Tags pushed with `GITHUB_TOKEN` do not trigger other workflows.

**Required caller permissions:** `contents: write`.

#### Inputs & Outputs

| Kind   | Name          | Type     | Default / Required                                                               | Description                                                             |
| ------ | ------------- | -------- | -------------------------------------------------------------------------------- | ----------------------------------------------------------------------- |
| Input  | `tags`        | `string` | `'[{"prefix": "v", "useVersionCore": true, "annotated": true, "force": false}]'` | JSON array of tag definitions (see below)                               |
| Input  | `version`     | `string` | `"{}"`                                                                           | Version JSON from `build-version.yml` (required for version-based tags) |
| Input  | `environment` | `string` | `""`                                                                             | Optional GitHub environment name                                        |
| Input  | `runsOn`      | `string` | `"ubuntu-latest"`                                                                | Runner label                                                            |
| Output | `tags`        | —        | —                                                                                | Space-separated list of created tags                                    |

#### `tags` Entry Keys

| Key              | Default | Description                                                                                |
| ---------------- | ------- | ------------------------------------------------------------------------------------------ |
| `prefix`         | `""`    | Tag prefix (e.g. `v`, `nuget-v`). Ignored when `customTag` is set                          |
| `useVersionCore` | `false` | Use `version.core` (`true`) or `version.semver` (`false`). Ignored when `customTag` is set |
| `annotated`      | `false` | Create an annotated tag with version and build metadata                                    |
| `force`          | `false` | Overwrite an existing tag locally and remotely                                             |
| `customTag`      | `""`    | Static tag name without version suffix (e.g. `latest`, `stable`)                           |

---

### `deploy-run-dotnet.yml`

Downloads a `standard` .NET build artifact and executes `dotnet <artifact>/<projectName>/<projectName>.dll <arguments>`. Performs no repository checkout.

#### Inputs

| Input           | Type     | Default / Required | Description                                        |
| --------------- | -------- | ------------------ | -------------------------------------------------- |
| `artifactName`  | `string` | `"dotnet"`         | Artifact name containing the published console app |
| `projectName`   | `string` | **Required**       | Project folder and DLL name inside the artifact    |
| `arguments`     | `string` | `""`               | Command-line arguments passed to the console app   |
| `dotnetVersion` | `string` | `"10.x"`           | .NET SDK version to install                        |
| `environment`   | `string` | `""`               | Optional GitHub environment name                   |
| `runsOn`        | `string` | `"ubuntu-latest"`  | Runner label                                       |

---

### `deploy-run-efbundle.yml`

Downloads an EF Core migration bundle artifact, captures the current migration ID from `__EFMigrationsHistory` (reporting `0` on a fresh database), and runs the bundle against the target database. Capture requires `sqlcmd` (`sqlserver`), `psql` (`postgres`), or `mysql` (`mysql`) on the runner.

**Required caller permissions:** `contents: read` and `id-token: write` when `azureClientId` is set (OIDC login via `azure/login`).

#### Inputs, Secrets & Outputs

| Kind   | Name                  | Type     | Default / Required | Description                                                                                                        |
| ------ | --------------------- | -------- | ------------------ | ------------------------------------------------------------------------------------------------------------------ |
| Input  | `artifactName`        | `string` | `"efbundle"`       | Artifact name containing the migration bundle                                                                      |
| Input  | `bundlePath`          | `string` | `""`               | Relative path to the bundle inside the artifact (auto-detected if only one bundle exists)                          |
| Input  | `targetMigration`     | `string` | `""`               | Target migration ID/name, `0` to roll back all, or empty for latest                                                |
| Input  | `additionalArguments` | `string` | `""`               | Additional bundle CLI flags (e.g. `--verbose`)                                                                     |
| Input  | `databaseProvider`    | `string` | `"sqlserver"`      | Database provider for current migration capture: `sqlserver`, `postgres`, or `mysql`                               |
| Input  | `azureClientId`       | `string` | `""`               | Optional Azure client/app ID for OIDC `azure/login`                                                                |
| Input  | `azureTenantId`       | `string` | `""`               | Azure tenant ID (required when `azureClientId` is set)                                                             |
| Input  | `azureSubscriptionId` | `string` | `""`               | Azure subscription ID (required when `azureClientId` is set)                                                       |
| Input  | `environment`         | `string` | `""`               | Optional GitHub environment name                                                                                   |
| Input  | `runsOn`              | `string` | `"ubuntu-latest"`  | Runner label                                                                                                       |
| Secret | `connectionString`    | —        | **Required**       | Full database connection string passed to the bundle                                                               |
| Output | `currentMigration`    | —        | —                  | Migration ID before the bundle ran (`0` on a fresh database); can be passed to a rollback job as `targetMigration` |

---

### `deploy-run-javascript.yml`

Downloads a JavaScript artifact, prepares Node.js and the selected package manager command runner (without installing project dependencies), and runs each non-empty line of `commands` in its own shell process. Performs no repository checkout.

#### Inputs & Outputs

| Kind   | Name                    | Type     | Default / Required | Description                                                |
| ------ | ----------------------- | -------- | ------------------ | ---------------------------------------------------------- |
| Input  | `artifactName`          | `string` | `"javascript"`     | Artifact name containing the scripts or files              |
| Input  | `rootDirectory`         | `string` | `"."`              | Relative working directory inside the downloaded artifact  |
| Input  | `nodeVersion`           | `string` | `"24.x"`           | Node.js version to install                                 |
| Input  | `packageManager`        | `string` | `"npm"`            | Command runner to prepare: `pnpm`, `npm`, `yarn`, or `bun` |
| Input  | `commands`              | `string` | **Required**       | Newline-separated commands to execute                      |
| Input  | `environment`           | `string` | `""`               | Optional GitHub environment name                           |
| Input  | `runsOn`                | `string` | `"ubuntu-latest"`  | Runner label                                               |
| Output | `nodeVersion`           | —        | —                  | Resolved Node.js version                                   |
| Output | `packageManagerVersion` | —        | —                  | Resolved package manager version                           |
| Output | `packageManagerName`    | —        | —                  | Resolved package manager name                              |

---

### `deploy-run-version-check.yml`

Polls an HTTP endpoint or JSON file URL and verifies that the deployed application reports `expectedVersion`. Retries on transient errors or HTTP non-2xx responses.

#### Inputs

| Input             | Type     | Default / Required | Description                                                                                                   |
| ----------------- | -------- | ------------------ | ------------------------------------------------------------------------------------------------------------- |
| `expectedVersion` | `string` | **Required**       | Expected version string to match                                                                              |
| `versionUrl`      | `string` | **Required**       | Endpoint or JSON file URL                                                                                     |
| `mode`            | `string` | `"api"`            | Retrieval mode: `api` (plain text or JSON) or `file` (JSON file; requires `jqExpression`)                     |
| `jqExpression`    | `string` | `""`               | `jq` expression to extract the version from JSON (e.g. `.Version.SemVer`); empty reads raw text in `api` mode |
| `retryCount`      | `number` | `3`                | Number of retries before failing                                                                              |
| `retryDelay`      | `number` | `10`               | Seconds between retries                                                                                       |
| `environment`     | `string` | `""`               | Optional GitHub environment name                                                                              |
| `runsOn`          | `string` | `"ubuntu-latest"`  | Runner label                                                                                                  |

---

## Sample Projects & Workflows

This repository includes two runnable sample projects under [`sample/`](sample/) wired to manual (`workflow_dispatch`) sample workflows:

- [`sample-dotnet.yml`](.github/workflows/sample-dotnet.yml) → [`sample/dotnet/`](sample/dotnet/) (.NET API, NuGet library, and xUnit/MTP test project)
- [`sample-angular.yml`](.github/workflows/sample-angular.yml) → [`sample/angular/`](sample/angular/) (Angular app, publishable library, i18n check, and Vitest tests)

Both sample workflows accept three boolean inputs: `prValidation` (default `true`), `ciBuild` (default `true`), and `publish` (default `false`).

## Local Development & Testing

Workflows can be linted, formatted, and executed locally using [`actionlint`](https://github.com/rhysd/actionlint), Prettier, and [`act`](https://github.com/nektos/act) (Docker or Podman).

```bash
# Install pinned act + actionlint into ~/.local/bin, check Docker/Podman, and create .secrets
make setup

# Lint all workflows (actionlint + shellcheck when installed)
make lint

# Check or apply Prettier formatting (YAML, Markdown, JSON, ...)
make format-check
make format

# Run sample workflows locally with act
make sample-dotnet-pr       # .NET PR validation only
make sample-dotnet          # .NET PR validation + CI build
make sample-angular-pr      # Angular PR validation only
make sample-angular         # Angular PR validation + CI build
```

Additional targets: `make list` (list jobs seen by `act`), `make sample-dotnet-publish`, `make sample-angular-publish`, and `make clean` (remove `.act/` artifacts and cache). Pass extra `act` flags via `ACT_ARGS`, e.g. `make sample-dotnet ACT_ARGS="-j build_pr --verbose"`.

For publish runs or private GitHub Packages access, [`scripts/act.sh`](scripts/act.sh) loads `.secrets` (copied from [`.secrets.example`](.secrets.example)) and automatically falls back to `gh auth token` when `GITHUB_TOKEN` is not set.

## Contributing & Changelog

- See [CONTRIBUTING.md](CONTRIBUTING.md) for contribution guidelines and our Code of Conduct.
- See [CHANGELOG.md](CHANGELOG.md) for release history and breaking change notes.

## License

This project is licensed under the [MIT License](LICENSE).
