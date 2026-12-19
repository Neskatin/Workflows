# GitHub Actions Reusable Workflows

Reusable GitHub Actions workflows for .NET and JavaScript/Angular projects. They cover versioning, build validation, artifact creation, publishing to **GitHub Packages** (NuGet, npm) and the **GitHub Container Registry** (Docker), repository tagging, Renovate, and simple deployment helpers.

This is the GitHub port of the Azure DevOps `SecureHive.Pipeline.Templates`. The workflows do the same work as the Azure DevOps templates; the differences are listed in [Differences to the Azure DevOps templates](#differences-to-the-azure-devops-templates).

## Repository Layout

```text
.github/
  workflows/
    build-version.yml             # Calculate run-name or GitVersion values for downstream jobs
    build-dotnet.yml              # Build, lint, test, audit, and package .NET artifacts
    build-javascript.yml          # Build, lint, test, audit, and package JavaScript artifacts
    build-renovate.yml            # Run self-hosted Renovate for the current GitHub repository
    publish-nuget-github.yml      # Publish NuGet packages to GitHub Packages
    publish-npm-github.yml        # Publish npm packages to GitHub Packages
    publish-docker-ghcr.yml       # Push Docker image artifacts to ghcr.io
    deploy-tag-repository.yml     # Create and push Git tags
    deploy-run-version-check.yml  # Verify a deployed version endpoint or version file
    deploy-run-dotnet.yml         # Run a published .NET console app artifact
    deploy-run-efbundle.yml       # Run an EF Core migration bundle artifact
    deploy-run-javascript.yml     # Run JavaScript deployment, smoke-test, or verification commands
    sample-dotnet.yml             # End-to-end example for sample/dotnet
    sample-angular.yml            # End-to-end example for sample/angular
  pull_request_template.md
sample/
  dotnet/                         # .NET API, library, and tests
  angular/                        # Angular app and library
scripts/                          # Local tooling (act / actionlint setup and wrapper)
Makefile                          # Local shortcuts (lint, run samples with act)
```

GitHub only allows reusable workflows directly in `.github/workflows/`, so the Azure DevOps folders (`build/`, `publish/`, `deploy/`) are now file name prefixes.

## Prerequisites

- GitHub Actions enabled on the consuming repository.
- Linux runners (GitHub-hosted `ubuntu-latest` or self-hosted with `bash`, `git`, `jq`, `curl`, `zip`, Docker for docker targets).
- `GitVersion.yml` when `versionSource: semver` is selected.
- For .NET builds: a `.sln`/`.slnx` in `rootDirectory`, `global.json` (used by `actions/setup-dotnet`), and a local tool manifest with `nuget-license` when `lint: true` and `dotnet-reportgenerator-globaltool` when `test: true`. Multi-targeted projects can install extra SDKs/runtimes via `additionalDotnetVersions`; `global.json` keeps selecting the active SDK. MTP test runs (`testRunner: mtp`) require a .NET 10 SDK, MTP-enabled test projects, and `global.json` with `test.runner` set to `Microsoft.Testing.Platform`.
- For JavaScript builds: `.nvmrc` and `package.json` plus lockfile in `rootDirectory`. `pnpm`, `npm`, `yarn`, and `bun` are supported; `package.json` `packageManager` wins over the `packageManager` input.

## Usage

Reference the workflows with `uses:` and pin a tag:

```yaml
name: CI

on:
  pull_request:
    branches: [main]
  push:
    branches: [main]

permissions:
  contents: read

jobs:
  version:
    uses: Neskatin/Workflows/.github/workflows/build-version.yml@v2
    with:
      rootDirectory: .
      # versionSource: semver      # use GitVersion instead of the run name
      # config: GitVersion.yml

  build:
    needs: version
    uses: Neskatin/Workflows/.github/workflows/build-dotnet.yml@v2
    with:
      rootDirectory: .
      lint: ${{ github.event_name == 'pull_request' }}
      test: ${{ github.event_name == 'pull_request' }}
      testRunner: vstest
      publishTargets: >-
        [
          {"projects": "src/MyApi/*.csproj", "mode": "standard"},
          {"projects": "src/MyApi/*.csproj", "mode": "docker"},
          {"projects": "src/MyLib/*.csproj", "mode": "nuget", "includeSymbols": true}
        ]
      publishArtifacts: ${{ github.event_name == 'push' }}
      version: ${{ needs.version.outputs.json }}
      artifactSuffix: _ci

  publish_nuget:
    if: github.event_name == 'push'
    needs: build
    permissions:
      contents: read
      packages: write
    uses: Neskatin/Workflows/.github/workflows/publish-nuget-github.yml@v2
    with:
      artifactName: nuget-packages_ci
      dotnetVersion: ${{ needs.build.outputs.dotnetVersion }}

  publish_docker:
    if: github.event_name == 'push'
    needs: [version, build]
    permissions:
      contents: read
      packages: write
    uses: Neskatin/Workflows/.github/workflows/publish-docker-ghcr.yml@v2
    with:
      images: '[{"artifactName": "docker_ci", "imageName": "my-api"}]'
      version: ${{ needs.version.outputs.json }}

  tag:
    needs: [version, publish_nuget, publish_docker]
    permissions:
      contents: write
    uses: Neskatin/Workflows/.github/workflows/deploy-tag-repository.yml@v2
    with:
      version: ${{ needs.version.outputs.json }}
```

The complete, runnable examples are [`sample-dotnet.yml`](.github/workflows/sample-dotnet.yml) and [`sample-angular.yml`](.github/workflows/sample-angular.yml). Use them as the first reference when wiring a real repository.

### JSON inputs

Reusable workflow inputs can only be `string`, `boolean`, or `number`, so the Azure DevOps object/list parameters are passed as JSON strings (YAML `>-` keeps them readable):

| Input                      | Workflow(s)                                                                | Shape                                                                                                                                                                 |
| -------------------------- | -------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `version`                  | build-dotnet, build-javascript, publish-docker-ghcr, deploy-tag-repository | `${{ needs.<version job>.outputs.json }}` → `{core, semver, fullSemver, sha, shortSha, assembly, semverRelease, packageVersion}`                                      |
| `publishTargets`           | build-dotnet                                                               | `[{projects, mode: standard\|zip\|nuget\|docker\|efbundle, includeSymbols?, startupProject?, context?, framework?, runtime?, selfContained?, noBuild?, outputName?}]` |
| `publishTargets`           | build-javascript                                                           | `[{mode: standard\|zip\|npm\|docker, outputPath?, packageName?, dockerfile?, imageName?, additionalFiles?: []}]`                                                      |
| `preBuildArtifacts`        | build-dotnet, build-javascript                                             | `[{artifactName, sourcePath?, targetPath?, contents?, cleanTargetFolder?, overWrite?}]`                                                                               |
| `additionalDotnetVersions` | build-dotnet                                                               | `["8.0.x", "9.0.x"]` — installed next to the `global.json` SDK, which stays active                                                                                    |
| `images`                   | publish-docker-ghcr                                                        | `[{artifactName, imageName, archive?}]` — `archive` (file name or glob) is required when one artifact holds several image archives                                    |
| `tags`                     | deploy-tag-repository                                                      | `[{prefix?, useVersionCore?, annotated?, force?, customTag?}]`                                                                                                        |

Build workflows fail early when `publishTargets` is not empty and the version fields are missing.

### Artifact names

Artifact names are the publish mode plus `artifactSuffix` (the replacement for `jobNameSuffix`):

| Workflow         | standard         | zip           | package                  | docker           | efbundle           |
| ---------------- | ---------------- | ------------- | ------------------------ | ---------------- | ------------------ |
| build-dotnet     | `dotnet<suffix>` | `zip<suffix>` | `nuget-packages<suffix>` | `docker<suffix>` | `efbundle<suffix>` |
| build-javascript | `spa<suffix>`    | `zip<suffix>` | `npm-packages<suffix>`   | `docker<suffix>` | –                  |

With `publishArtifacts: false`, the build and packaging steps still run. Downstream jobs that consume build or package outputs require `publishArtifacts: true`. When tests are enabled, the workflow uploads test results and available coverage as `test-results<suffix>` regardless of `publishArtifacts`.

### Permissions

Callers grant permissions per job; a reusable workflow can never get more than its caller.

| Workflow                                                      | Required permissions                                                                                    |
| ------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------- |
| build-*                                                       | `contents: read` (+ `packages: read` when restoring private GitHub Packages from another repository)    |
| publish-nuget-github, publish-npm-github, publish-docker-ghcr | `contents: read`, `packages: write`                                                                     |
| deploy-tag-repository                                         | `contents: write`                                                                                       |
| deploy-run-efbundle with `azureClientId`                      | `contents: read`, `id-token: write`                                                                     |
| build-renovate                                                | `contents: write`, `pull-requests: write`, `issues: write` (a PAT/App token via `token` is recommended) |

### GitHub Packages

- **NuGet** is pushed to `https://nuget.pkg.github.com/<owner>/index.json`. Packages without `RepositoryUrl` get the current repository URL so GitHub links them to the repo. GitHub Packages does not host symbol packages; `.snupkg` files are skipped with a notice.
- **npm** packages must be scoped to the (lowercase) owner, e.g. `@neskatin/my-lib`; set `packageName` on the `npm` publish target. They are published to `https://npm.pkg.github.com`.
- **Docker** images are pushed to `ghcr.io/<owner>/<imageName>` with the tags `latest` (default branch only), `<core>`, `<semver>`, `<branch>-<shortSha>`, `<branch>` and `pr-<number>`. The `org.opencontainers.image.source` label is added when missing so the package is linked to the repository.
- **Restoring** from GitHub Packages: build workflows authenticate `NuGet.config` sources pointing at `nuget.pkg.github.com` and `.npmrc` files referencing `npm.pkg.github.com` with `secrets.packagesToken` (falls back to `GITHUB_TOKEN`). Grant the consuming repository access to the package, or pass a PAT with `read:packages` for packages owned by other repositories.

### Environments

Publish and deploy workflows accept an optional `environment` input (approvals, environment secrets, deployment history). Leave it empty to run without one.

## Local Testing

Run and lint the workflows locally with [act](https://github.com/nektos/act) and [actionlint](https://github.com/rhysd/actionlint) instead of spending Actions minutes.

```bash
make setup                 # installs act + actionlint into ~/.local/bin, enables the Podman socket if Docker is missing
make lint                  # actionlint over all workflows (includes shellcheck when installed)
make sample-dotnet-pr      # .NET sample: PR validation only
make sample-dotnet         # .NET sample: PR validation + CI build (artifacts land in .act/artifacts)
make sample-angular-pr
make sample-angular
make sample-dotnet ACT_ARGS="-j build_pr"   # pass extra act arguments
```

- `.actrc` maps `ubuntu-latest` to `catthehacker/ubuntu:act-latest` and enables the local artifact and cache servers under `.act/` (git-ignored).
- `scripts/act.sh` uses Docker when it is reachable, otherwise the Podman user socket (`DOCKER_HOST=unix://$XDG_RUNTIME_DIR/podman/podman.sock`).
- Secrets: `cp .secrets.example .secrets` (git-ignored). When no `GITHUB_TOKEN` is set, `scripts/act.sh` uses `gh auth token` if the GitHub CLI is installed. A token is only needed for GitHub API / GitHub Packages access.
- The `*-publish` targets really publish to GitHub Packages and push tags. Use them only with a token that is allowed to do so.
- act does not support everything GitHub does (for example environments with approvals and OIDC). The PR validation and CI build paths are the ones intended for local testing.

## Differences to the Azure DevOps templates

- Publishing targets GitHub Packages and ghcr.io instead of Azure Artifacts and Docker service connections.
- `promot-azure-artifacts.yml` (feed views) has no GitHub equivalent and was removed.
- The "lock NuGet.config/.npmrc to the Azure Artifacts feed on main" step was removed: GitHub Packages has no upstream proxy for nuget.org/npmjs.
- `.snupkg` symbol packages are not published (not supported by GitHub Packages).
- `dependsOn` → caller `needs`; `jobNameSuffix` → `artifactSuffix` (affects artifact names only).
- Object parameters → JSON string inputs; the version object → `needs.<job>.outputs.json`.
- `runName` versions are `yyyyMMdd.<run_number>` (override with the `runName` input) because GitHub has no editable build number.
- Docker image archives created by the .NET container build (`.tar.gz`) are now loaded as well.
- Publish targets that match no projects fail the build instead of silently producing nothing.
- `deploy-run-efbundle` uses `azure/login` (OIDC) instead of an `AzureCLI@2` service connection; the connection string is a required secret.
- `deploy-run-javascript` takes `commands` as a newline-separated string (one command per line).
- Test results are published as an artifact plus the job summary instead of the Azure DevOps Tests tab.

## Inputs Reference

Each workflow file starts with a header describing purpose, features and usage. The tables below list all inputs.

#### `build-dotnet.yml`

| Input                      | Type    | Default         | Description                                              |
| -------------------------- | ------- | --------------- | -------------------------------------------------------- |
| `rootDirectory`            | string  | `.`             | Root directory of the .NET project                       |
| `additionalDotnetVersions` | string  | `[]`            | JSON list of additional .NET SDK versions to install     |
| `lint`                     | boolean | `true`          | Run linting and license validation                       |
| `test`                     | boolean | `true`          | Run unit tests                                           |
| `testRunner`               | string  | `vstest`        | Test runner: vstest or mtp                               |
| `nugetLockFile`            | boolean | `false`         | Enforce NuGet lock file (--locked-mode)                  |
| `nugetAuditEnabled`        | boolean | `true`          | Enable NuGet vulnerability audit                         |
| `nugetAuditMode`           | string  | `direct`        | NuGet audit mode: direct or all                          |
| `nugetAuditFailBuild`      | boolean | `false`         | Fail the build on NuGet audit findings                   |
| `nugetAuditLevel`          | string  | `high`          | Minimum NuGet audit severity                             |
| `preBuildArtifacts`        | string  | `[]`            | JSON list of artifacts to download and copy before build |
| `publishTargets`           | string  | `[]`            | JSON list of publish targets (projects + mode + options) |
| `publishArtifacts`         | boolean | `true`          | Upload build and package outputs as workflow artifacts   |
| `version`                  | string  | `{}`            | Version JSON from build-version.yml                      |
| `artifactSuffix`           | string  | `""`            | Suffix appended to artifact names                        |
| `runsOn`                   | string  | `ubuntu-latest` | Runner label (ubuntu-latest, self-hosted, ...)           |

| Secret          | Required | Description                                                  |
| --------------- | -------- | ------------------------------------------------------------ |
| `packagesToken` | no       | Token for GitHub Packages restore (defaults to GITHUB_TOKEN) |

| Output          | Description               |
| --------------- | ------------------------- |
| `dotnetVersion` | Resolved .NET SDK version |

#### `build-javascript.yml`

| Input               | Type    | Default         | Description                                              |
| ------------------- | ------- | --------------- | -------------------------------------------------------- |
| `rootDirectory`     | string  | `.`             | Root directory of the project                            |
| `packageManager`    | string  | `pnpm`          | Package manager: pnpm, npm, yarn, or bun                 |
| `lint`              | boolean | `true`          | Run linting and license validation                       |
| `test`              | boolean | `true`          | Run unit tests                                           |
| `npmAuditEnabled`   | boolean | `true`          | Enable npm vulnerability audit                           |
| `npmAuditMode`      | string  | `direct`        | npm audit mode: direct or all                            |
| `npmAuditFailBuild` | boolean | `false`         | Fail on qualifying npm audit findings or audit errors    |
| `npmAuditLevel`     | string  | `high`          | Minimum npm audit severity                               |
| `preBuildArtifacts` | string  | `[]`            | JSON list of artifacts to download and copy before build |
| `publishTargets`    | string  | `[]`            | JSON list of publish targets (mode + options)            |
| `publishArtifacts`  | boolean | `true`          | Upload build and package outputs as workflow artifacts   |
| `version`           | string  | `{}`            | Version JSON from build-version.yml                      |
| `artifactSuffix`    | string  | `""`            | Suffix appended to artifact names                        |
| `runsOn`            | string  | `ubuntu-latest` | Runner label (ubuntu-latest, self-hosted, ...)           |

The audit uses `npm audit` for every package manager and requires an npm lockfile. An unavailable audit report fails the build when `npmAuditFailBuild` is enabled. Otherwise, the workflow logs a warning.

| Secret          | Required | Description                                                  |
| --------------- | -------- | ------------------------------------------------------------ |
| `packagesToken` | no       | Token for GitHub Packages install (defaults to GITHUB_TOKEN) |

| Output                  | Description                      |
| ----------------------- | -------------------------------- |
| `nodeVersion`           | Resolved Node.js version         |
| `packageManagerVersion` | Resolved package manager version |
| `packageManagerName`    | Resolved package manager name    |

#### `build-renovate.yml`

| Input             | Type    | Default                     | Description                                                        |
| ----------------- | ------- | --------------------------- | ------------------------------------------------------------------ |
| `nodeVersion`     | string  | `22.x`                      | Node.js version                                                    |
| `packageManager`  | string  | `npm`                       | Package manager: pnpm, npm, yarn, or bun                           |
| `renovateVersion` | string  | `latest`                    | Renovate version                                                   |
| `configFileNames` | string  | `renovate.json`             | Repository Renovate config file names (comma-separated)            |
| `onboarding`      | boolean | `false`                     | Enable Renovate onboarding                                         |
| `requireConfig`   | string  | _required_                  | Require repository Renovate config: required, optional, or ignored |
| `logLevel`        | string  | `info`                      | Renovate log level                                                 |
| `gitUserName`     | string  | `Renovate Bot`              | Git user name                                                      |
| `gitUserEmail`    | string  | `renovate@securehive.local` | Git user email                                                     |
| `runsOn`          | string  | `ubuntu-latest`             | Runner label (ubuntu-latest, self-hosted, ...)                     |

| Secret  | Required | Description                               |
| ------- | -------- | ----------------------------------------- |
| `token` | no       | Renovate token (defaults to GITHUB_TOKEN) |

#### `build-version.yml`

| Input           | Type   | Default          | Description                                    |
| --------------- | ------ | ---------------- | ---------------------------------------------- |
| `versionSource` | string | `runName`        | Version source: runName or semver              |
| `rootDirectory` | string | `.`              | Root directory used for versioning             |
| `config`        | string | `GitVersion.yml` | GitVersion configuration file path             |
| `runName`       | string | `""`             | Run name override (yyyyMMdd.revision)          |
| `runsOn`        | string | `ubuntu-latest`  | Runner label (ubuntu-latest, self-hosted, ...) |

| Output                   | Description                           |
| ------------------------ | ------------------------------------- |
| `VERSION_CORE`           | Package-safe three-part version       |
| `VERSION_SEMVER`         | Display/tag version                   |
| `VERSION_FULLSEMVER`     | Full version including metadata       |
| `VERSION_SHA`            | Full Git SHA                          |
| `VERSION_SHORTSHA`       | Short Git SHA                         |
| `VERSION_ASSEMBLY`       | Four-part .NET assembly version       |
| `VERSION_SEMVER_RELEASE` | Release-ready version                 |
| `VERSION_PACKAGE`        | Package and image tag version         |
| `json`                   | All version values as one JSON object |

#### `deploy-run-dotnet.yml`

| Input           | Type   | Default         | Description                                        |
| --------------- | ------ | --------------- | -------------------------------------------------- |
| `artifactName`  | string | `dotnet`        | Artifact name containing the published console app |
| `projectName`   | string | _required_      | Name of the console app project                    |
| `arguments`     | string | `""`            | Arguments for the console app                      |
| `dotnetVersion` | string | `10.x`          | .NET SDK version                                   |
| `environment`   | string | `""`            | GitHub environment name                            |
| `runsOn`        | string | `ubuntu-latest` | Runner label (ubuntu-latest, self-hosted, ...)     |

#### `deploy-run-efbundle.yml`

| Input                 | Type   | Default         | Description                                           |
| --------------------- | ------ | --------------- | ----------------------------------------------------- |
| `artifactName`        | string | `efbundle`      | Artifact name containing the EF Core migration bundle |
| `bundlePath`          | string | `""`            | Bundle path inside the artifact                       |
| `targetMigration`     | string | `""`            | Target EF Core migration                              |
| `additionalArguments` | string | `""`            | Additional EF Core bundle arguments                   |
| `databaseProvider`    | string | `sqlserver`     | Database provider for current migration capture       |
| `azureClientId`       | string | `""`            | Azure client (app) id for azure/login (optional)      |
| `azureTenantId`       | string | `""`            | Azure tenant id for azure/login                       |
| `azureSubscriptionId` | string | `""`            | Azure subscription id for azure/login                 |
| `environment`         | string | `""`            | GitHub environment name                               |
| `runsOn`              | string | `ubuntu-latest` | Runner label (ubuntu-latest, self-hosted, ...)        |

| Secret             | Required | Description                |
| ------------------ | -------- | -------------------------- |
| `connectionString` | yes      | Database connection string |

| Output             | Description                                                |
| ------------------ | ---------------------------------------------------------- |
| `currentMigration` | EF Core migration id before the bundle ran ('0' when none) |

#### `deploy-run-javascript.yml`

| Input            | Type   | Default         | Description                                              |
| ---------------- | ------ | --------------- | -------------------------------------------------------- |
| `artifactName`   | string | `javascript`    | Artifact name containing the JavaScript files or scripts |
| `rootDirectory`  | string | `.`             | Directory inside the downloaded artifact                 |
| `nodeVersion`    | string | `24.x`          | Node.js version                                          |
| `packageManager` | string | `npm`           | Package manager command runner (pnpm                     | npm | yarn | bun) |
| `commands`       | string | _required_      | Newline-separated commands to run                        |
| `environment`    | string | `""`            | GitHub environment name                                  |
| `runsOn`         | string | `ubuntu-latest` | Runner label (ubuntu-latest, self-hosted, ...)           |

| Output                  | Description                      |
| ----------------------- | -------------------------------- |
| `nodeVersion`           | Resolved Node.js version         |
| `packageManagerVersion` | Resolved package manager version |
| `packageManagerName`    | Package manager name             |

#### `deploy-run-version-check.yml`

| Input             | Type   | Default         | Description                                    |
| ----------------- | ------ | --------------- | ---------------------------------------------- |
| `expectedVersion` | string | _required_      | Expected version                               |
| `versionUrl`      | string | _required_      | URL to retrieve the deployed version           |
| `mode`            | string | `api`           | Version retrieval mode: api or file            |
| `jqExpression`    | string | `""`            | jq expression to extract version from JSON     |
| `retryCount`      | number | `3`             | Number of retries                              |
| `retryDelay`      | number | `10`            | Seconds between retries                        |
| `environment`     | string | `""`            | GitHub environment name                        |
| `runsOn`          | string | `ubuntu-latest` | Runner label (ubuntu-latest, self-hosted, ...) |

#### `deploy-tag-repository.yml`

| Input         | Type   | Default                                                                        | Description                                    |
| ------------- | ------ | ------------------------------------------------------------------------------ | ---------------------------------------------- |
| `tags`        | string | `[{"prefix": "v", "useVersionCore": true, "annotated": true, "force": false}]` | JSON list of tag definitions                   |
| `version`     | string | `{}`                                                                           | Version JSON from build-version.yml            |
| `environment` | string | `""`                                                                           | GitHub environment name                        |
| `runsOn`      | string | `ubuntu-latest`                                                                | Runner label (ubuntu-latest, self-hosted, ...) |

| Output | Description                          |
| ------ | ------------------------------------ |
| `tags` | Space-separated list of created tags |

#### `publish-docker-ghcr.yml`

| Input           | Type   | Default         | Description                                       |
| --------------- | ------ | --------------- | ------------------------------------------------- |
| `images`        | string | `[]`            | JSON list of Docker images to publish             |
| `registry`      | string | `ghcr.io`       | Container registry host                           |
| `owner`         | string | `""`            | Registry namespace (defaults to repository owner) |
| `version`       | string | `{}`            | Version JSON from build-version.yml               |
| `defaultBranch` | string | `main`          | Default branch name for the latest tag            |
| `environment`   | string | `""`            | GitHub environment name                           |
| `runsOn`        | string | `ubuntu-latest` | Runner label (ubuntu-latest, self-hosted, ...)    |

| Secret             | Required | Description                          |
| ------------------ | -------- | ------------------------------------ |
| `registryUsername` | no       | Container registry username          |
| `registryPassword` | no       | Container registry password or token |

#### `publish-npm-github.yml`

| Input            | Type   | Default         | Description                                         |
| ---------------- | ------ | --------------- | --------------------------------------------------- |
| `artifactName`   | string | `npm-packages`  | Artifact name containing npm packages               |
| `scope`          | string | `""`            | npm package scope (defaults to @<repository owner>) |
| `packageManager` | string | `pnpm`          | Package manager: pnpm, npm, yarn, or bun            |
| `prereleaseTag`  | string | `next`          | npm dist-tag for pre-release versions               |
| `nodeVersion`    | string | `24.x`          | Node.js version                                     |
| `environment`    | string | `""`            | GitHub environment name                             |
| `runsOn`         | string | `ubuntu-latest` | Runner label (ubuntu-latest, self-hosted, ...)      |

| Secret  | Required | Description                                          |
| ------- | -------- | ---------------------------------------------------- |
| `token` | no       | Token for GitHub Packages (defaults to GITHUB_TOKEN) |

| Output                  | Description                      |
| ----------------------- | -------------------------------- |
| `nodeVersion`           | Resolved Node.js version         |
| `packageManagerVersion` | Resolved package manager version |
| `packageManagerName`    | Resolved package manager name    |

#### `publish-nuget-github.yml`

| Input           | Type    | Default          | Description                                          |
| --------------- | ------- | ---------------- | ---------------------------------------------------- |
| `artifactName`  | string  | `nuget-packages` | Artifact name containing NuGet packages              |
| `skipDuplicate` | boolean | `true`           | Skip pushing duplicate packages                      |
| `owner`         | string  | `""`             | GitHub Packages owner (defaults to repository owner) |
| `dotnetVersion` | string  | `10.x`           | .NET SDK version                                     |
| `environment`   | string  | `""`             | GitHub environment name                              |
| `runsOn`        | string  | `ubuntu-latest`  | Runner label (ubuntu-latest, self-hosted, ...)       |

| Secret  | Required | Description                                          |
| ------- | -------- | ---------------------------------------------------- |
| `token` | no       | Token for GitHub Packages (defaults to GITHUB_TOKEN) |

## Contributing

Please read [CONTRIBUTING.md](CONTRIBUTING.md) for details on our code of conduct and the process for submitting pull requests.

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
