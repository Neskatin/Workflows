# AGENTS.md

The purpose of this project is to create reusable GitHub Actions workflows.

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
- Add `CHANGELOG.md` entries under the version `ci.yml` will tag on merge (latest `v*` tag + the `+semver` bump), never under an already released version.
- Keep the sample workflows `workflow_dispatch`-only with `publish` defaulting to `false` unless the user explicitly asks otherwise.
- Validate exact job, output, and artifact names with `rg` before wiring dependent jobs.

Validation:

```bash
make lint                 # actionlint (+ shellcheck when installed)
make format-check         # Prettier (YAML, Markdown, JSON, ...); fix with `make format`
make sample-dotnet-pr     # run the .NET sample locally with act
make sample-angular-pr    # run the Angular sample locally with act
```
