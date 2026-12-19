# AGENTS.md

This file is for coding agents working in this repository. The main job is to help users consume and maintain the reusable GitHub Actions workflows in `.github/workflows/`.

## What This Repo Provides

Reusable workflows (`on: workflow_call`):

- `build-version.yml`: calculate run-name or GitVersion values (`outputs.json` + `VERSION_*`).
- `build-dotnet.yml`: restore, lint, test, audit, build, and package .NET artifacts.
- `build-javascript.yml`: install, lint, test, audit, build, version, and package JS/Angular artifacts.
- `build-renovate.yml`: run self-hosted Renovate against the current GitHub repository.
- `publish-nuget-github.yml`: publish `.nupkg` artifacts to GitHub Packages.
- `publish-npm-github.yml`: publish `.tgz` artifacts to GitHub Packages (npm).
- `publish-docker-ghcr.yml`: load Docker image archives and push them to `ghcr.io`.
- `deploy-tag-repository.yml`: create and push Git tags.
- `deploy-run-version-check.yml`: check a deployed version endpoint or JSON file.
- `deploy-run-dotnet.yml`: download and run a published .NET console app artifact.
- `deploy-run-efbundle.yml`: download and run an EF Core migration bundle artifact.
- `deploy-run-javascript.yml`: download a script artifact and run JavaScript deployment, smoke-test, or verification commands.

Working examples:

- `.github/workflows/sample-dotnet.yml` (builds `sample/dotnet`)
- `.github/workflows/sample-angular.yml` (builds `sample/angular`)

Use those samples as the first reference when wiring a real repository.

## How Consumers Reference These Workflows

From another repository, call a workflow at job level and pin a tag:

```yaml
jobs:
  version:
    uses: Neskatin/Workflows/.github/workflows/build-version.yml@v2
    with:
      rootDirectory: .
```

Inside this repository's samples, use local paths:

```yaml
uses: ./.github/workflows/build-dotnet.yml
```

## Minimum .NET Workflow

PR validation only:

```yaml
on:
  pull_request:
    branches: [main]

permissions:
  contents: read

jobs:
  build:
    uses: Neskatin/Workflows/.github/workflows/build-dotnet.yml@v2
    with:
      rootDirectory: .
      lint: true
      test: true
      testRunner: vstest
      nugetLockFile: false
      nugetAuditEnabled: true
      nugetAuditMode: direct
      nugetAuditFailBuild: false
      nugetAuditLevel: high
      publishTargets: "[]"
      artifactSuffix: _pr
```

Build and upload artifacts:

```yaml
jobs:
  version:
    uses: Neskatin/Workflows/.github/workflows/build-version.yml@v2
    with:
      rootDirectory: .

  build:
    needs: version
    uses: Neskatin/Workflows/.github/workflows/build-dotnet.yml@v2
    with:
      rootDirectory: .
      lint: false
      test: false
      publishTargets: >-
        [
          {"projects": "src/MyApi/*.csproj", "mode": "standard"},
          {"projects": "src/MyApi/*.csproj", "mode": "zip"},
          {"projects": "src/MyApi/*.csproj", "mode": "docker"},
          {"projects": "src/MyLib/*.csproj", "mode": "nuget", "includeSymbols": true}
        ]
      publishArtifacts: true
      version: ${{ needs.version.outputs.json }}
      artifactSuffix: _ci
```

## Minimum JavaScript Or Angular Workflow

```yaml
jobs:
  version:
    uses: Neskatin/Workflows/.github/workflows/build-version.yml@v2

  build:
    needs: version
    uses: Neskatin/Workflows/.github/workflows/build-javascript.yml@v2
    with:
      rootDirectory: .
      packageManager: pnpm
      lint: false
      test: false
      publishTargets: >-
        [
          {"mode": "standard", "outputPath": "dist/my-app"},
          {"mode": "zip", "outputPath": "dist/my-app"},
          {"mode": "npm", "packageName": "@neskatin/my-lib", "outputPath": "dist/my-lib"},
          {"mode": "docker", "outputPath": "dist/my-app", "imageName": "my-app", "dockerfile": "Dockerfile"}
        ]
      publishArtifacts: true
      version: ${{ needs.version.outputs.json }}
      artifactSuffix: _ci
```

Important: `build-javascript.yml` requires `.nvmrc` in `rootDirectory`. It uses `package.json` `packageManager` when present; otherwise it uses the `packageManager` input.

## Publishing Packages

All publish workflows need `packages: write` granted by the calling job.

```yaml
publish_nuget:
  needs: build
  permissions:
    contents: read
    packages: write
  uses: Neskatin/Workflows/.github/workflows/publish-nuget-github.yml@v2
  with:
    artifactName: nuget-packages_ci
    skipDuplicate: true
    dotnetVersion: ${{ needs.build.outputs.dotnetVersion }}

publish_npm:
  needs: build
  permissions:
    contents: read
    packages: write
  uses: Neskatin/Workflows/.github/workflows/publish-npm-github.yml@v2
  with:
    artifactName: npm-packages_ci
    scope: "@neskatin"
    packageManager: pnpm

publish_docker:
  needs: [version, build]
  permissions:
    contents: read
    packages: write
  uses: Neskatin/Workflows/.github/workflows/publish-docker-ghcr.yml@v2
  with:
    images: '[{"artifactName": "docker_ci", "imageName": "my-app"}]'
    version: ${{ needs.version.outputs.json }}
```

When one Docker artifact contains several image archives (e.g. two `docker` targets in `build-dotnet.yml`), add `archive` per `images` entry: `[{"artifactName": "docker_ci", "imageName": "my-api", "archive": "myapi.tar.gz"}]`. `build-dotnet.yml` names archives `<lowercase assembly name>.tar.gz` by default.

GitHub Packages rules to keep in mind:

- npm package names must be scoped to the lowercase repository owner (`@neskatin/...`).
- `.snupkg` symbol packages are not supported and are skipped.
- There are no feed views; Azure Artifacts promotion has no equivalent.

## Tagging A Release

```yaml
tag:
  needs: [version, publish_nuget]
  permissions:
    contents: write
  uses: Neskatin/Workflows/.github/workflows/deploy-tag-repository.yml@v2
  with:
    tags: '[{"prefix": "v", "useVersionCore": true, "annotated": true, "force": false}]'
    version: ${{ needs.version.outputs.json }}
```

## Version Wiring Rules

- Always pass `version: ${{ needs.<version job>.outputs.json }}` and list the version job in `needs`.
- Individual values are also available: `needs.<job>.outputs.VERSION_CORE`, `VERSION_SEMVER`, `VERSION_FULLSEMVER`, `VERSION_SHA`, `VERSION_SHORTSHA`, `VERSION_ASSEMBLY`, `VERSION_SEMVER_RELEASE`, `VERSION_PACKAGE`.
- NuGet/npm package versions and Docker version tags use `packageVersion` (falls back to `core`). With `versionSource: semver` it keeps the pre-release tag outside `main`/`master`, so branch builds never publish a release version. npm pre-releases are published under the `prereleaseTag` dist-tag (default `next`).
- Required fields for publishing: `core`, `semver`, `fullSemver`, `sha`, `shortSha`. Build workflows intentionally fail if `publishTargets` is not empty and those values are missing.
- Set `publishArtifacts: false` to skip build and package uploads during PR validation. Test results and coverage are uploaded when testing is enabled. Jobs that download build or package outputs require `publishArtifacts: true`.

## Artifact Names

Artifact names are generated from the publish mode and `artifactSuffix`.

`build-dotnet.yml`: `dotnet<suffix>`, `zip<suffix>`, `nuget-packages<suffix>`, `docker<suffix>`, `efbundle<suffix>`.

`build-javascript.yml`: `spa<suffix>`, `zip<suffix>`, `npm-packages<suffix>`, `docker<suffix>`.

Both upload test results as `test-results<suffix>`. When a later job downloads an artifact, the name must match exactly.

## Required Consumer Files

.NET consumers generally need:

- A `.sln` or `.slnx` in `rootDirectory`.
- `global.json` because `build-dotnet.yml` uses `actions/setup-dotnet` with `global-json-file`.
- A local tool manifest containing `nuget-license` when `lint: true` and `dotnet-reportgenerator-globaltool` when `test: true`.
- License config files such as `license-whitelist.json`; see `sample/dotnet`.
- `GitVersion.yml` when using `versionSource: semver`.
- For `testRunner: mtp`, a .NET 10 SDK, `global.json` with `test.runner` set to `Microsoft.Testing.Platform`, MTP-enabled test projects, and packages such as `Microsoft.Testing.Extensions.TrxReport` and `Microsoft.Testing.Extensions.CodeCoverage` aligned to the same MTP major version as the test framework.

JavaScript/Angular consumers generally need:

- `.nvmrc` in `rootDirectory`.
- `package.json` and lockfile.
- Build, lint, and test scripts matching the package manager commands used by the workflow.
- `GitVersion.yml` when using `versionSource: semver`.

## Pull Request Template

- When I ask for a PR Template, use the template in `.github/pull_request_template.md`
- Look at `GitVersion.yml` if it exists, for the Version bump commit message
- Keep yourself as short as possible
- Remove unnecessary parts and do not add unnecessary details
- Do NOT remove the checkbox list items which are not checked
- Do NOT run the tests to generate the template, if I have tests which cover it then I run it before I asked to generate it
- Print me the template as Markdown so I can copy it into my PR

## Maintenance Rules For Agents

- Preserve existing workflow style: large header comment, documented inputs, section comments before major steps.
- Keep scripts Bash-based and Linux-runner compatible; use `set -euo pipefail` in every `run` block.
- Under `set -e`, do not end a block or a `case` branch with `[ cond ] && action`; use `if` statements.
- Pass `${{ }}` values to scripts through `env:`, never inline them into the script body.
- Inputs can only be `string`, `boolean`, or `number`; use JSON strings for lists/objects and parse them with `jq`.
- Use `::error::`, `::warning::`, `::group::`, `$GITHUB_ENV`, `$GITHUB_OUTPUT`, `$GITHUB_PATH`, and `$GITHUB_STEP_SUMMARY`.
- Update `README.md` (including the inputs reference), `CHANGELOG.md`, and the sample workflows when changing inputs, outputs, artifact names, or required consumer files.
- Keep the sample workflows `workflow_dispatch`-only with `publish` defaulting to `false` unless the user explicitly asks otherwise.
- Validate exact job, output, and artifact names with `rg` before wiring dependent jobs.

Validation:

```bash
git diff --check
make lint                 # actionlint (+ shellcheck when installed)
make format-check         # Prettier (YAML, Markdown, JSON, ...); fix with `make format`
make sample-dotnet-pr     # run the .NET sample locally with act
make sample-angular-pr    # run the Angular sample locally with act
dotnet test sample/dotnet/DotnetPipelineSample.slnx
cd sample/angular && npm test -- --watch=false && npm run build
```
