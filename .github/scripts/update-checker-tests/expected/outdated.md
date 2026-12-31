## ddev-outdated: 46 actions needed
Running add-on update checker in: /path/to/ddev-outdated

File: /path/to/ddev-outdated/images/template-button.png
- Problem: only the template needs this file.
  Fix: delete it. If the add-on uses it, rename it instead.

File: /path/to/ddev-outdated/.github/workflows/test-update-checker.yml
- Problem: only the template needs this file.
  Fix: delete it. If the add-on uses it, rename it instead.

File: /path/to/ddev-outdated/README.md
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/README_ADDON.md
- Problem: missing `ddev add-on get`.
  Fix: add the install instructions as upstream has them, with this add-on's repo.
- Problem: mentions `ddev get`, which was replaced.
  Fix: use `ddev add-on get` instead.
- Problem: has the `project is maintained` badge.
  Fix: remove it. The `last commit` badge replaces it.
- Problem: missing the `add-on registry` badge.
  Fix: add it as upstream has it, with this add-on's repo in the links.
- Problem: missing the `tests` badge.
  Fix: add it as upstream has it, with this add-on's repo in the links.
- Problem: missing the `last commit` badge.
  Fix: add it as upstream has it, with this add-on's repo in the links.
- Problem: missing the `release` badge.
  Fix: add it as upstream has it, with this add-on's repo in the links.
- Problem: mentions `ddev/ddev-addon-template`.
  Fix: replace it with this add-on's repo.
- Problem: mentions `Add-on Template`.
  Fix: replace it with this add-on's name.

File: /path/to/ddev-outdated/install.yaml
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/install.yaml
- Problem: `ddev_version_constraint` is missing, or doesn't require DDEV v1.24.10 or newer.
  Fix: set `ddev_version_constraint: '>= v1.24.10'`. If it already requires a newer version, keep that version and write it in this format.
- Problem: has `#ddev-nodisplay`, which DDEV no longer uses.
  Fix: remove the tag and keep the rest of the action.
- Problem: dependency `redis` has no owner.
  Fix: use the `owner/repo` format, for example `ddev/ddev-redis`.

File: /path/to/ddev-outdated/commands/web/one
- Problem: missing `#ddev-generated`. The file is listed in `install.yaml` (project_files).
  Fix: add it near the top in the file's comment syntax, below any shebang, so DDEV can update and remove the file.
- Problem: missing `#ddev-generated`. Its directory `commands` is listed in `install.yaml` (project_files).
  Fix: add it near the top in the file's comment syntax, below any shebang, so DDEV can update and remove the file.
- Problem: starts with `#!/bin/bash`.
  Fix: use `#!/usr/bin/env bash` instead.
- Problem: not executable.
  Fix: run `chmod +x "/path/to/ddev-outdated/commands/web/one"`.

File: /path/to/ddev-outdated/commands/web/two
- Problem: missing `#ddev-generated`. Its directory `commands` is listed in `install.yaml` (project_files).
  Fix: add it near the top in the file's comment syntax, below any shebang, so DDEV can update and remove the file.
- Problem: no shebang on the first line.
  Fix: add one that fits the script, such as `#!/usr/bin/env bash`.
- Problem: not executable.
  Fix: run `chmod +x "/path/to/ddev-outdated/commands/web/two"`.
- Problem: no newline at the end of the file.
  Fix: add one.
- Problem: has lines with only spaces or tabs.
  Fix: remove the whitespace from those lines.

File: /path/to/ddev-outdated/docker-compose.outdated.yaml
- Problem: the `image:` next to `build:` has no `-${DDEV_SITENAME}-built` suffix, which DDEV needs to work offline.
  Fix: use `image: <base image>-${DDEV_SITENAME}-built`, where `<base image>` is the image the build starts from, with its tag. If `ddev_version_constraint` requires v1.25.5 or newer, `<base image>-${DDEV_SITENAME}-<service>-built` works too.
- Problem: mounts `.ddev` read-write, so the service can change hooks that DDEV runs on the host.
  Fix: use `.:/mnt/ddev_config:ro`. If the service has to write to `.ddev`, keep the mount with a comment on the same line saying why.
- Problem: mounts `ddev-global-cache`, which has the key of the mkcert certificate authority. DDEV v1.25.6 and newer run global commands without it.
  Fix: remove the mount. If the service reads or writes files there, keep it with a comment on the same line saying why.
- Problem: mentions `ADDON_TEMPLATE`.
  Fix: replace it with this add-on's name in upper case with underscores, such as `REDIS_INSIGHT`.

File: /path/to/ddev-outdated/tests/test.bats
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/tests/test.bats
- Problem: missing `# bats test_tags=release`.
  Fix: add it on the line above the `install from release` test.
- Problem: missing `ddev add-on get`.
  Fix: install the add-on the way the upstream tests do. Keep the add-on's own checks.
- Problem: missing `GITHUB_ENV` in `teardown()`.
  Fix: use the upstream `teardown()`, and keep any cleanup the add-on adds.
- Problem: missing `export DDEV_NONINTERACTIVE=true`.
  Fix: add it to `setup()` as upstream has it.
- Problem: missing `export DDEV_NO_INSTRUMENTATION=true`.
  Fix: add it to `setup()` as upstream has it.
- Problem: missing `export CI=true`.
  Fix: add it to `setup()` as upstream has it.
- Problem: missing `GITHUB_REPO`.
  Fix: export it in `setup()` as upstream does, with this add-on's repo.
- Problem: missing `bats_load_library`.
  Fix: load the bats libraries as the upstream `setup()` does, including `BATS_LIB_PATH`.
- Problem: mentions `addon-template`.
  Fix: replace it with this add-on's name.

File: /path/to/ddev-outdated/.github/workflows/tests.yml
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/.github/workflows/tests.yml
- Problem: doesn't use `ddev/github-action-add-on-test@v2`.
  Fix: run the tests with it as upstream does. Keep the add-on's own inputs, env, secrets and extra steps.
- Problem: mentions tmate, which was replaced upstream.
  Fix: set the description of the debug input to `Enable remote debugging session`, and drop other mentions of tmate.
- Problem: expected `paths-ignore:` twice, found 1.
  Fix: add `paths-ignore: ["**.md"]` to both `pull_request` and `push`.
- Problem: no `os:` matrix.
  Fix: add `os: [ubuntu-latest, ubuntu-26.04-arm]` and `runs-on: ${{ matrix.os }}`. Keep the existing matrix entries. If the matrix already has another key for the runner, rename it to `os`. If an image the add-on uses has no arm64 build (`docker manifest inspect <image>`), use `os: [ubuntu-latest]` with a comment saying why.
- Problem: runs on `ubuntu-24.04-arm`, but `ubuntu-26.04-arm` is available.
  Fix: use `ubuntu-26.04-arm`. If the add-on can't run there, keep the old label with a comment on the same line saying why.

File: /path/to/ddev-outdated/.github/PULL_REQUEST_TEMPLATE.md
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/.github/PULL_REQUEST_TEMPLATE.md
- Problem: missing `--pr REPLACE_ME_WITH_THIS_PR_NUMBER` in the `ddev add-on get` command.
  Fix: copy the command from upstream, with this add-on's repo in place of `ddev/ddev-addon-template`. If nothing in the file is specific to the add-on, replace the whole file the same way.
- Problem: missing the `## Short Summary (TL;DR)` section.
  Fix: add it as upstream has it.

File: /path/to/ddev-outdated/LICENSE
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/LICENSE
- Problem: not the Apache License.
  Fix: ask the user before replacing it with the upstream file.

File: /path/to/ddev-outdated/.gitattributes
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/.gitattributes
- Problem: missing `.editorconfig`.
  Fix: add the missing line as upstream has it, and keep the add-on's own entries. Also `export-ignore` anything that isn't part of the add-on, such as `.gitignore`, or `images/` when only the README uses it.

File: /path/to/ddev-outdated/.editorconfig
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/.editorconfig
- Problem: the file is missing.
  Fix: copy from upstream.

## How to apply these fixes

Paste this whole output into your AI coding tool, or ask it:
"Run `ddev utility addon-update-checker` and follow the instructions in its output."

Instructions for the AI agent:

Goal: every add-on above passes the checker and matches the current template, except for what is specific to the add-on.

Rules:
- Keep what is specific to the add-on, such as extra matrix entries, bats tags, env, secrets, workflow steps, cron times, tests and health checks.
- Ask the user before any change that alters what the add-on does or tests, and when you can't tell whether something is specific to the add-on. Carry on with the rest in the meantime.
- Change only what the template needs. Don't reformat or refactor anything else.
- Follow the add-on's own AI instructions, such as `AGENTS.md`. If it has none, use https://raw.githubusercontent.com/ddev/.github/main/AGENTS.md for branch names, commit messages and PR descriptions.
- Don't run the bats tests locally. They create DDEV projects, and CI runs them anyway.
- Don't push or open a PR before the user agrees.

Steps:
1. Clone https://github.com/ddev/ddev-addon-template into a temp directory, to compare with. If you can't run commands, use the `Upstream:` links, and give the user the changed files and the commands to run.
2. Start a new branch from the up-to-date default branch. If the add-on has uncommitted changes or is on another branch, ask the user first.
3. Fix the findings above.
4. Compare these files with the template too. The checker only looks for known strings, so it misses things like wrong indentation, a setting in the wrong place or outdated comments.
   - `.github/workflows/tests.yml`
   - `.github/PULL_REQUEST_TEMPLATE.md`
   - `.github/ISSUE_TEMPLATE/bug_report.yml`
   - `.github/ISSUE_TEMPLATE/feature_request.yml`
   - `tests/test.bats` (the `setup()` and `teardown()` scaffolding)
   - `.gitattributes`
   - `.editorconfig`
   - `LICENSE`
   - `install.yaml` (only the structure, the comments there are examples)
   - `README.md` (badges and install instructions, compared with `README_ADDON.md`)
5. Run `ddev utility addon-update-checker -d <add-on dir>` until it exits with 0, or until only findings are left that the user wants to keep. Without DDEV, use `curl -fsSL https://ddev.com/s/addon-update-checker.sh | bash -s <add-on dir>`.
6. Make one commit per add-on. If that's too much to review in one PR, split it by topic into several branches, each with one commit and one PR. The commit subject becomes the PR title, and the commit body becomes the PR description, so it follows the add-on's `.github/PULL_REQUEST_TEMPLATE.md`. Afterwards, `git archive HEAD | tar -t` has to list only the add-on files, `LICENSE` and `README.md`.
7. Tell the user what changed in each add-on, and what you left different from the template and why.
8. Once the user agrees, push and open the PRs. Replace `REPLACE_ME_WITH_THIS_PR_NUMBER` in each description with the number of that PR, and list the PR links.
