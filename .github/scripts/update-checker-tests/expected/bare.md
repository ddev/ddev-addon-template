## ddev-bare: 11 actions needed
Running add-on update checker in: /path/to/ddev-bare

File: /path/to/ddev-bare/README.md
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/README_ADDON.md
- Problem: the file is missing.
  Fix: copy from upstream, replace the template's names with this add-on's, and describe the add-on.

File: /path/to/ddev-bare/install.yaml
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/install.yaml
- Problem: `ddev_version_constraint` is missing, or doesn't require DDEV v1.24.10 or newer.
  Fix: set `ddev_version_constraint: '>= v1.24.10'`. If it already requires a newer version, keep that version and write it in this format.

File: /path/to/ddev-bare/tests/test.bats
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/tests/test.bats
- Problem: no `.bats` file in `tests/`.
  Fix: copy from upstream, set `GITHUB_REPO` to this add-on's repo, and write `health_checks()` for what the add-on does.

File: /path/to/ddev-bare/.github/workflows/tests.yml
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/.github/workflows/tests.yml
- Problem: the file is missing.
  Fix: copy from upstream.

File: /path/to/ddev-bare/.github/ISSUE_TEMPLATE/bug_report.yml
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/.github/ISSUE_TEMPLATE/bug_report.yml
- Problem: the file is missing.
  Fix: copy from upstream, with this add-on's repo in place of `ddev/ddev-addon-template` where it's mentioned.

File: /path/to/ddev-bare/.github/ISSUE_TEMPLATE/feature_request.yml
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/.github/ISSUE_TEMPLATE/feature_request.yml
- Problem: the file is missing.
  Fix: copy from upstream, with this add-on's repo in place of `ddev/ddev-addon-template` where it's mentioned.

File: /path/to/ddev-bare/.github/PULL_REQUEST_TEMPLATE.md
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/.github/PULL_REQUEST_TEMPLATE.md
- Problem: the file is missing.
  Fix: copy from upstream, with this add-on's repo in place of `ddev/ddev-addon-template` where it's mentioned.

File: /path/to/ddev-bare/LICENSE
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/LICENSE
- Problem: the file is missing.
  Fix: copy from upstream, and replace `[yyyy]` in the copyright line with the current year.

File: /path/to/ddev-bare/.gitattributes
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/.gitattributes
- Problem: the file is missing.
  Fix: copy from upstream. Also `export-ignore` anything that isn't part of the add-on, such as `.gitignore`, or `images/` when only the README uses it.

Directory: /path/to/ddev-bare
- Problem: there are untracked files, so the file formatting checks were skipped.
  Fix: run `git add -A`, after removing or ignoring the files that don't belong in the repo, and run the checker again.

File: /path/to/ddev-bare/.editorconfig
Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/.editorconfig
- Problem: the file is missing.
  Fix: copy from upstream.

