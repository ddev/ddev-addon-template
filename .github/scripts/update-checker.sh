#!/usr/bin/env bash

# DDEV Add-on Update Checker
#
# This script validates that a DDEV add-on follows the current template standards.
# It checks various files and configurations to ensure compatibility and best practices:
#   - README.md badges and documentation
#   - install.yaml configuration and version constraints
#   - Test files (*.bats) structure and requirements
#   - GitHub workflows and templates
#   - Docker Compose files for offline usage support, and mounts that services rarely need
#   - File formatting (trailing newlines, whitespace)
#   - Proper shebangs in command files
#   - Command files are executable
#
# Usage:
#   curl -fsSL https://ddev.com/s/addon-update-checker.sh | bash           # run in current directory
#   curl -fsSL https://ddev.com/s/addon-update-checker.sh | bash -s /path  # run in specific directory
#
# If the target directory contains install.yaml, checks run there. Otherwise, immediate
# subdirectories that contain install.yaml are each checked (workspace mode).
#
# Note: This script is removed from add-ons created from this template.
# Add-on developers should always use the remote version via curl.
#
# The script only reports. It must not make network calls or change files or git state.
#
# DDEV's own tests run this script from the main branch and look for the line
# "Running add-on update checker in: <path>" once per add-on.
#
# Run the tests, with the local Bash and with Bash 3.2 (for template maintainers):
#   bats .github/scripts/update-checker-tests
#   TEST_BASH_VERSION=3.2 bats .github/scripts/update-checker-tests

# Backticks and ${{ }} in single quotes are markdown and workflow syntax here
# shellcheck disable=SC2016

set -o errexit
set -o nounset

UPSTREAM=https://raw.githubusercontent.com/ddev/ddev-addon-template/main

# Newest Ubuntu version that GitHub-hosted runners offer, bump it when GitHub adds a new one:
# https://docs.github.com/en/actions/reference/runners/github-hosted-runners
NEWEST_UBUNTU=26.04

# Newest major versions of actions that add-ons use, bump them when an action has a new one
NEWEST_ACTIONS=(
  'actions/cache@v6'
  'actions/checkout@v7'
  'actions/download-artifact@v8'
  'actions/github-script@v9'
  'actions/setup-node@v7'
  'actions/setup-python@v7'
  'actions/upload-artifact@v7'
  'softprops/action-gh-release@v3'
)

# Add-on files that come from the template, as "<path>" or "<path>|<what to compare>"
TEMPLATE_FILES=(
  '.github/workflows/tests.yml'
  '.github/PULL_REQUEST_TEMPLATE.md'
  '.github/ISSUE_TEMPLATE/bug_report.yml'
  '.github/ISSUE_TEMPLATE/feature_request.yml'
  'tests/test.bats|the `setup()` and `teardown()` scaffolding'
  '.gitattributes'
  '.editorconfig'
  'LICENSE'
  'install.yaml|only the structure, the comments there are examples'
  'README.md|badges and install instructions, compared with `README_ADDON.md`'
)

# Color support - disabled when NO_COLOR is set or stdout is not a terminal
if [[ -z "${NO_COLOR:-}" && -t 1 ]]; then
  COLOR_GREEN='\033[0;32m'
  COLOR_RED='\033[0;31m'
  COLOR_RESET='\033[0m'
else
  COLOR_GREEN=''
  COLOR_RED=''
  COLOR_RESET=''
fi

# Findings of the current add-on, one entry per finding in each array (Bash 3.2 has no maps)
finding_files=()
finding_problems=()
finding_fixes=()

# Number of findings that need an action, INFO findings don't count
action_count=0

# Record something that has to change: add_action <file or directory> <problem> <fix>
add_action() {
  finding_files+=("$1")
  finding_problems+=("Problem: $2")
  finding_fixes+=("$3")
  action_count=$((action_count + 1))
}

# Record something worth knowing that doesn't fail the check: add_info <file or directory> <problem> <fix>
add_info() {
  finding_files+=("$1")
  finding_problems+=("INFO: $2")
  finding_fixes+=("$3")
}

# Check for unnecessary files and suggest removal
check_remove_file() {
  local file=$1
  if [[ -f "$file" ]]; then
    add_action "$file" 'only the template needs this file.' \
      'delete it. If the add-on uses it, rename it instead.'
  fi
}

# Check README.md for required conditions
check_readme() {
  local readme="README.md"
  local badge

  if [[ ! -f "$readme" ]]; then
    add_action "$readme" 'the file is missing.' \
      "copy from upstream, replace the template's names with this add-on's, and describe the add-on."
    return
  fi

  # Check for 'ddev add-on get'
  if ! grep -q "ddev add-on get" "$readme"; then
    add_action "$readme" 'missing `ddev add-on get`.' \
      "add the install instructions as upstream has them, with this add-on's repo."
  fi

  # Check for 'ddev get'
  if grep -q "ddev get" "$readme"; then
    add_action "$readme" 'mentions `ddev get`, which was replaced.' \
      'use `ddev add-on get` instead.'
  fi

  # Check for required badges and replacements
  if grep -q "project is maintained" "$readme"; then
    add_action "$readme" 'has the `project is maintained` badge.' \
      'remove it. The `last commit` badge replaces it.'
  fi

  # Ensure the required badges are present
  for badge in "add-on registry" "tests" "last commit" "release"; do
    if ! grep -q "$badge" "$readme"; then
      add_action "$readme" "missing the \`$badge\` badge." \
        "add it as upstream has it, with this add-on's repo in the links."
    fi
  done
}

# Check install.yaml for required conditions
check_install_yaml() {
  local install_yaml="install.yaml"

  # Minimum required DDEV version v1.24.10
  local min_ddev_major=1
  local min_ddev_minor=24
  local min_ddev_patch=10

  if [[ ! -f "$install_yaml" ]]; then
    add_action "$install_yaml" 'the file is missing.' \
      "copy from upstream, and list this add-on's own files."
    return
  fi

  # Check for ddev_version_constraint >= minimum required version, such as '>= v1.25.0' or '~1.25'
  local has_valid_version=false
  local constraint major minor patch
  local constraint_re="^ddev_version_constraint:[[:space:]]*['\"]?(>=|~|\^)[[:space:]]*v?([0-9]+)(\.([0-9]+))?(\.([0-9]+))?"
  constraint=$(grep "^ddev_version_constraint:" "$install_yaml" | head -1)
  if [[ "$constraint" =~ $constraint_re ]]; then
    major=${BASH_REMATCH[2]}
    minor=${BASH_REMATCH[4]:-0}
    patch=${BASH_REMATCH[6]:-0}
    if (( major > min_ddev_major )) || \
       (( major == min_ddev_major && minor > min_ddev_minor )) || \
       (( major == min_ddev_major && minor == min_ddev_minor && patch >= min_ddev_patch )); then
      has_valid_version=true
    fi
  fi

  if [[ "$has_valid_version" != "true" ]]; then
    local min_version="v${min_ddev_major}.${min_ddev_minor}.${min_ddev_patch}"
    add_action "$install_yaml" "\`ddev_version_constraint\` is missing, or doesn't require DDEV $min_version or newer." \
      "set \`ddev_version_constraint: '>= $min_version'\`. If it already requires a newer version, keep that version and write it in this format."
  fi

  # Check for #ddev-nodisplay tag
  if grep -q "#ddev-nodisplay" "$install_yaml"; then
    add_action "$install_yaml" 'has `#ddev-nodisplay`, which DDEV no longer uses.' \
      'remove the tag and keep the rest of the action.'
  fi
}

# Check tests/*.bats for required conditions
check_test_bats() {
  local test_bats="tests/test.bats"
  local bats_files
  local file
  local fix_setup='add it to `setup()` as upstream has it.'

  # Find any .bats files in tests directory
  bats_files=()
  while IFS= read -r file; do
    [[ -n "$file" ]] && bats_files+=("$file")
  done < <(find tests -maxdepth 1 -name "*.bats" -type f 2>/dev/null)

  if [[ ${#bats_files[@]} -eq 0 ]]; then
    add_action "$test_bats" 'no `.bats` file in `tests/`.' \
      "copy from upstream, set \`GITHUB_REPO\` to this add-on's repo, and write \`health_checks()\` for what the add-on does."
    return
  fi

  # Without tests/test.bats, only name what's missing, because the setup can be in any file
  if [[ ! -f "$test_bats" ]]; then
    local setting missing=""
    for setting in "ddev add-on get" "GITHUB_ENV" "DDEV_NONINTERACTIVE=true" "DDEV_NO_INSTRUMENTATION=true" "export CI=true" "GITHUB_REPO" "bats_load_library"; do
      if ! find tests -maxdepth 1 -type f -exec cat {} + | grep -F -- "$setting" >/dev/null; then
        missing="${missing:+$missing, }\`$setting\`"
      fi
    done
    if [[ -n "$missing" ]]; then
      add_info "tests" "there is no \`test.bats\`, and no file directly in this directory has: $missing." \
        "add what's missing where the add-on sets up and tears down its tests, as the upstream \`setup()\` and \`teardown()\` do. Don't create \`test.bats\`. If something is left out on purpose, leave it and say so."
    fi
    return
  fi

  # Check for test_tags=release
  if grep -q "install from release" "$test_bats" && ! grep -q "# bats test_tags=release" "$test_bats"; then
    add_action "$test_bats" 'missing `# bats test_tags=release`.' \
      'add it on the line above the `install from release` test.'
  fi

  # Check for ddev add-on get
  if ! grep -q "ddev add-on get" "$test_bats"; then
    add_action "$test_bats" 'missing `ddev add-on get`.' \
      "install the add-on the way the upstream tests do. Keep the add-on's own checks."
  fi

  # Check for GITHUB_ENV usage
  if ! grep -q "GITHUB_ENV" "$test_bats"; then
    add_action "$test_bats" 'missing `GITHUB_ENV` in `teardown()`.' \
      'use the upstream `teardown()`, and keep any cleanup the add-on adds.'
  fi

  # Check for DDEV_NONINTERACTIVE=true
  if ! grep -q "DDEV_NONINTERACTIVE=true" "$test_bats"; then
    add_action "$test_bats" 'missing `export DDEV_NONINTERACTIVE=true`.' "$fix_setup"
  fi

  # Check for DDEV_NO_INSTRUMENTATION=true
  if ! grep -q "DDEV_NO_INSTRUMENTATION=true" "$test_bats"; then
    add_action "$test_bats" 'missing `export DDEV_NO_INSTRUMENTATION=true`.' "$fix_setup"
  fi

  # Check for CI=true
  if ! grep -q "export CI=true" "$test_bats"; then
    add_action "$test_bats" 'missing `export CI=true`.' "$fix_setup"
  fi

  # Check for GITHUB_REPO
  if ! grep -q "GITHUB_REPO" "$test_bats"; then
    add_action "$test_bats" 'missing `GITHUB_REPO`.' \
      "export it in \`setup()\` as upstream does, with this add-on's repo."
  fi

  # Check for bats_load_library
  if ! grep -q "bats_load_library" "$test_bats"; then
    add_action "$test_bats" 'missing `bats_load_library`.' \
      'load the bats libraries as the upstream `setup()` does, including `BATS_LIB_PATH`.'
  fi
}

# Check for correct shebang in commands/**/* files
check_shebang() {
  local file
  while IFS= read -r -d '' file; do
    [[ -f "$file" && -r "$file" ]] || continue
    local first_line
    first_line=$(head -n1 "$file" 2>/dev/null || echo "")
    if [[ "$first_line" != "#!"* ]]; then
      add_action "$file" 'no shebang on the first line.' \
        'add one that fits the script, such as `#!/usr/bin/env bash`.'
    elif [[ "$first_line" == "#!/bin/bash" ]]; then
      add_action "$file" 'starts with `#!/bin/bash`.' 'use `#!/usr/bin/env bash` instead.'
    fi
  done < <(find commands -type f -print0 2>/dev/null || true)
}

# Check that certain commands/**/* files are executable
check_command_executability() {
  local file
  while IFS= read -r -d '' file; do
    if [[ ! -x "$file" ]]; then
      add_action "$file" 'not executable.' "run \`chmod +x \"$PWD/$file\"\`."
    fi
  done < <(find commands -type f -print0 2>/dev/null || true)
}

# Check .github/workflows/tests.yml for required conditions
check_tests_workflow() {
  local tests_yml=".github/workflows/tests.yml"
  local runner_re='^ubuntu-([0-9]+\.[0-9]+)(-arm)?$'

  if [[ ! -f "$tests_yml" ]]; then
    add_action "$tests_yml" 'the file is missing.' 'copy from upstream.'
    return
  fi

  # Check for ddev/github-action-add-on-test@v2
  if ! grep -q "ddev/github-action-add-on-test@v2" "$tests_yml"; then
    add_action "$tests_yml" "doesn't use \`ddev/github-action-add-on-test@v2\`." \
      "run the tests with it as upstream does. Keep the add-on's own inputs, env, secrets and extra steps."
  fi
  # Check for tmate, which was replaced upstream
  if grep -qi "tmate" "$tests_yml"; then
    add_action "$tests_yml" 'mentions tmate, which was replaced upstream.' \
      'set the description of the debug input to `Enable remote debugging session`, and drop other mentions of tmate.'
  fi
  # Check for at least 2 instances of paths-ignore
  local paths_ignore_count
  paths_ignore_count=$(grep -o "paths-ignore:" "$tests_yml" 2>/dev/null | wc -l)
  paths_ignore_count=$((paths_ignore_count)) # macOS pads the output of wc
  if (( paths_ignore_count < 2 )); then
    add_action "$tests_yml" "expected \`paths-ignore:\` twice, found $paths_ignore_count." \
      'add `paths-ignore: ["**.md"]` to both `pull_request` and `push`.'
  fi
  # Check for an 'os:' matrix, which makes it easy to add more runners, for example to test arm64
  if ! grep -q "matrix.os" "$tests_yml"; then
    add_action "$tests_yml" 'no `os:` matrix.' \
      "add \`os: [ubuntu-latest, ubuntu-$NEWEST_UBUNTU-arm]\` and \`runs-on: \${{ matrix.os }}\`. Keep the existing matrix entries. If the matrix already has another key for the runner, rename it to \`os\`. If an image the add-on uses has no arm64 build (\`docker manifest inspect <image>\`), use \`os: [ubuntu-latest]\` with a comment saying why."
  fi

  # Check for runners older than the newest one, unless a comment on the same line says why
  local label version newest
  while IFS= read -r label; do
    # Skip labels of other runners, such as ubuntu-24.04-8core
    [[ "$label" =~ $runner_re ]] || continue
    version="${BASH_REMATCH[1]}"
    (( ${version/./} < ${NEWEST_UBUNTU/./} )) || continue
    newest="ubuntu-$NEWEST_UBUNTU${BASH_REMATCH[2]}"
    add_action "$tests_yml" "runs on \`$label\`, but \`$newest\` is available." \
      "use \`$newest\`. If the add-on can't run there, keep the old label with a comment on the same line saying why."
  done < <(grep -Ev '(^|[[:space:]])#' "$tests_yml" | grep -Eo 'ubuntu-[0-9][-.[:alnum:]]*' | sort -u)
}

# Check all workflows for actions older than the newest major version, unless a comment on the
# same line says why. This also skips actions pinned to a commit.
check_action_versions() {
  local file used newest repo
  local used_re='@v([0-9]+)(\.[0-9.]+)?$'

  for file in .github/workflows/*.yml .github/workflows/*.yaml; do
    [[ -f "$file" ]] || continue
    while IFS= read -r used; do
      [[ "$used" =~ $used_re ]] || continue
      for newest in "${NEWEST_ACTIONS[@]}"; do
        # An action can have others in subdirectories, such as actions/cache/restore
        [[ "${used%@*}/" == "${newest%@*}/"* ]] || continue
        (( BASH_REMATCH[1] < ${newest##*@v} )) || continue
        repo="${newest%@*}"
        newest="${used%@*}@${newest##*@}"
        add_action "$file" "uses \`$used\`, but \`$newest\` is available." \
          "use \`$newest\`, and check https://github.com/$repo/releases for breaking changes since the old version. To keep the old version, say why in a comment on the same line."
      done
    done < <(grep -Ev '(^|[[:space:]])#' "$file" | sed -nE "s/^[[:space:]-]*uses:[[:space:]]*['\"]?([^'\"[:space:]]+).*/\1/p" | sort -u)
  done
}

# Check docker-compose.*.yaml files for 'build:' with 'image:' usage, and for mounts that services rarely need
check_docker_compose_yaml() {
  local file mounts
  local fix_image='use `image: <base image>-${DDEV_SITENAME}-built`, where `<base image>` is the image the build starts from, with its tag. If `ddev_version_constraint` requires v1.25.5 or newer, `<base image>-${DDEV_SITENAME}-<service>-built` works too.'
  while IFS= read -r -d '' file; do
    [[ -f "$file" && -r "$file" ]] || continue
    file="${file#./}"
    if grep -q "build:" "$file" && ! grep -q "image:" "$file"; then
      add_action "$file" 'has `build:` without `image:`, which DDEV needs to work offline.' "$fix_image"
    elif grep -q "build:" "$file" && grep -q "image:" "$file" && ! grep -Eq "image:.*-\\\$\{DDEV_SITENAME\}(-[[:alnum:]._-]+)?-built" "$file"; then
      add_action "$file" 'the `image:` next to `build:` has no `-${DDEV_SITENAME}-built` suffix, which DDEV needs to work offline.' "$fix_image"
    fi

    # Mounts in the short syntax without quotes, skipping lines with a comment, which says why the add-on needs them
    mounts=$(grep -v '#' "$file" | sed -nE "s/^[[:space:]]*-[[:space:]]+['\"]?([^'\"[:space:]]+:[^'\"[:space:]]+)['\"]?[[:space:]]*$/\1/p" || true)
    # .ddev itself, not the files and directories in it
    if grep -E '^(\.|\.\./\.ddev|\$\{DDEV_APPROOT\}/\.ddev)/?:' <<< "$mounts" | grep -Evq ':([[:alnum:]]+,)*ro(,[[:alnum:]]+)*$'; then
      add_action "$file" 'mounts `.ddev` read-write, so the service can change hooks that DDEV runs on the host.' \
        'use `.:/mnt/ddev_config:ro`. If the service has to write to `.ddev`, keep the mount with a comment on the same line saying why.'
    fi
    if grep -q '^ddev-global-cache:' <<< "$mounts"; then
      add_action "$file" 'mounts `ddev-global-cache`, which has the key of the mkcert certificate authority. DDEV v1.25.6 and newer run global commands without it.' \
        'remove the mount. If the service reads or writes files there, keep it with a comment on the same line saying why.'
    fi
  done < <(find . -name "docker-compose.*.yaml" -print0 2>/dev/null || true)
}

# Check for required GitHub template files
check_github_templates() {
  local templates=(
    ".github/ISSUE_TEMPLATE/bug_report.yml"
    ".github/ISSUE_TEMPLATE/feature_request.yml"
    ".github/PULL_REQUEST_TEMPLATE.md"
  )
  local template

  for template in "${templates[@]}"; do
    if [[ ! -f "$template" ]]; then
      add_action "$template" 'the file is missing.' \
        "copy from upstream, with this add-on's repo in place of \`ddev/ddev-addon-template\` where it's mentioned."
      continue
    fi
    # Check PULL_REQUEST_TEMPLATE.md for the required PR testing instruction
    if [[ "$template" == ".github/PULL_REQUEST_TEMPLATE.md" ]]; then
      if ! grep -q -- "--pr REPLACE_ME_WITH_THIS_PR_NUMBER" "$template"; then
        add_action "$template" 'missing `--pr REPLACE_ME_WITH_THIS_PR_NUMBER` in the `ddev add-on get` command.' \
          "copy the command from upstream, with this add-on's repo in place of \`ddev/ddev-addon-template\`. If nothing in the file is specific to the add-on, replace the whole file the same way."
      fi
      if ! grep -q "Short Summary" "$template"; then
        add_action "$template" 'missing the `## Short Summary (TL;DR)` section.' 'add it as upstream has it.'
      fi
    fi
  done
}

# Check all files for "addon-template" mentions
check_addon_template_mentions() {
  local file
  for file in install.yaml README.md docker-compose.*.yaml tests/test.bats .github/PULL_REQUEST_TEMPLATE.md; do
    [[ -f "$file" ]] || continue
    if grep -q "ddev/ddev-addon-template" "$file"; then
      add_action "$file" 'mentions `ddev/ddev-addon-template`.' "replace it with this add-on's repo."
    elif grep -q "addon-template" "$file"; then
      add_action "$file" 'mentions `addon-template`.' "replace it with this add-on's name."
    fi
    if grep -q "ADDON_TEMPLATE" "$file"; then
      add_action "$file" 'mentions `ADDON_TEMPLATE`.' "replace it with this add-on's name in upper case with underscores, such as \`REDIS_INSIGHT\`."
    fi
    if grep -q "Add-on Template" "$file"; then
      add_action "$file" 'mentions `Add-on Template`.' "replace it with this add-on's name."
    fi
  done
}

# Check LICENSE file for Apache License
check_license() {
  local license_file="LICENSE"

  if [[ ! -f "$license_file" ]]; then
    add_action "$license_file" 'the file is missing.' 'copy from upstream, and replace `[yyyy]` in the copyright line with the current year.'
    return
  fi

  if ! grep -q "Apache License" "$license_file"; then
    add_action "$license_file" 'not the Apache License.' \
      'ask the user before replacing it with the upstream file.'
  fi
}

# Check that files listed in install.yaml project_files/global_files contain #ddev-generated
check_ddev_generated() {
  local install_yaml="install.yaml"

  local line entry in_section section dir_file
  local fix_generated="add it near the top in the file's comment syntax, below any shebang, so DDEV can update and remove the file."
  local list_item_re='^[[:space:]]*-[[:space:]]+(.*)'

  for section in project_files global_files; do
    in_section=false
    while IFS= read -r line; do
      # Detect section header
      if [[ "$line" == "${section}:" ]]; then
        in_section=true
        continue
      fi

      [[ "$in_section" != "true" ]] && continue

      # A top-level YAML key (starts with a letter) ends the section
      [[ "$line" =~ ^[a-zA-Z] ]] && break

      # Match non-commented list entries with any indentation: "- <value>"
      [[ "$line" =~ $list_item_re ]] || continue
      entry="${BASH_REMATCH[1]}"

      [[ -z "$entry" ]] && continue

      # Skip entries with environment variable interpolation (can't resolve at check time)
      [[ "$entry" =~ \$\{ ]] && continue

      # For directories, check all files inside recursively
      if [[ -d "$entry" ]]; then
        while IFS= read -r -d '' dir_file; do
          if ! grep -q "#ddev-generated" "$dir_file" 2>/dev/null; then
            add_action "$dir_file" "missing \`#ddev-generated\`. Its directory \`$entry\` is listed in \`install.yaml\` ($section)." "$fix_generated"
          fi
        done < <(find "$entry" -type f -print0 2>/dev/null)
        continue
      fi

      [[ ! -f "$entry" ]] && continue

      if ! grep -q "#ddev-generated" "$entry" 2>/dev/null; then
        add_action "$entry" "missing \`#ddev-generated\`. The file is listed in \`install.yaml\` ($section)." "$fix_generated"
      fi
    done < "$install_yaml"
  done
}

# Check that dependencies in install.yaml use org/repo format
check_dependencies() {
  local install_yaml="install.yaml"

  local line entry in_section
  local list_item_re='^[[:space:]]*-[[:space:]]+(.*)'

  in_section=false
  while IFS= read -r line; do
    if [[ "$line" == "dependencies:" ]]; then
      in_section=true
      continue
    fi

    [[ "$in_section" != "true" ]] && continue

    # A top-level YAML key (starts with a letter) ends the section
    [[ "$line" =~ ^[a-zA-Z] ]] && break

    [[ "$line" =~ $list_item_re ]] || continue
    entry="${BASH_REMATCH[1]}"

    [[ -z "$entry" ]] && continue

    if [[ "$entry" != */* ]]; then
      local example_repo
      if [[ "$entry" == ddev-* ]]; then
        example_repo="ddev/$entry"
      else
        example_repo="ddev/ddev-$entry"
      fi
      add_action 'install.yaml' "dependency \`$entry\` has no owner." "use the \`owner/repo\` format, for example \`$example_repo\`."
    fi
  done < "$install_yaml"
}

# Check .gitattributes
check_gitattributes() {
  local gitattributes=".gitattributes"
  local fix_export_ignore="Also \`export-ignore\` anything that isn't part of the add-on, such as \`.gitignore\`, or \`images/\` when only the README uses it."
  local fix_line="add the missing line as upstream has it, and keep the add-on's own entries. $fix_export_ignore"

  if [[ ! -f "$gitattributes" ]]; then
    add_action "$gitattributes" 'the file is missing.' "copy from upstream. $fix_export_ignore"
    return
  fi

  if ! grep -q "tests" "$gitattributes"; then
    add_action "$gitattributes" 'missing `tests/`.' "$fix_line"
  fi
  if ! grep -q ".editorconfig" "$gitattributes"; then
    add_action "$gitattributes" 'missing `.editorconfig`.' "$fix_line"
  fi
}

# Check for trailing newline and whitespace-only lines in all files
check_file_formatting() {
  local file

  # Check if git command exists
  if ! command -v git >/dev/null 2>&1; then
    add_info '.' 'the `git` command was not found, so the file formatting checks were skipped.' \
      'install Git and run the checker again.'
    return
  fi

  # Check for untracked files
  if [[ -n "$(git ls-files --others --exclude-standard 2>/dev/null)" ]]; then
    add_action '.' 'there are untracked files, so the file formatting checks were skipped.' \
      "run \`git add -A\`, after removing or ignoring the files that don't belong in the repo, and run the checker again."
    return
  fi

  # Get all tracked text files from git (-I skips binary files), excluding test data
  while IFS= read -r -d '' file; do
    # Check if file ends with a newline
    if [[ -n "$(tail -c 1 "$file" 2>/dev/null)" ]]; then
      add_action "$file" 'no newline at the end of the file.' 'add one.'
    fi

    # Check for lines containing only whitespace
    if grep -qn '^[[:space:]]\+$' "$file" 2>/dev/null; then
      add_action "$file" 'has lines with only spaces or tabs.' 'remove the whitespace from those lines.'
    fi
  done < <(git grep -Ilz '' -- . ':!tests/testdata/' 2>/dev/null)
}

# Check .editorconfig
check_editorconfig() {
  local editorconfig=".editorconfig"

  if [[ ! -f "$editorconfig" ]]; then
    add_action "$editorconfig" 'the file is missing.' 'copy from upstream.'
    return
  fi

  if ! grep -q "charset = utf-8" "$editorconfig"; then
    add_action "$editorconfig" 'missing `charset = utf-8`.' "add it as upstream has it, and keep the add-on's own settings."
  fi
}

# Run checks in the current directory (which must contain install.yaml)
run_checks() {
  finding_files=()
  finding_problems=()
  finding_fixes=()
  action_count=0

  # Check unnecessary files
  check_remove_file "docker-compose.addon-template.yaml"
  check_remove_file "README_ADDON.md"
  check_remove_file "README_DEBUG.md"
  check_remove_file "images/gh-tmate.jpg"
  check_remove_file "images/template-button.png"
  check_remove_file ".github/scripts/first-time-setup.sh"
  check_remove_file ".github/scripts/update-checker.sh"
  check_remove_file ".github/workflows/first-time-setup.yml"
  check_remove_file ".github/workflows/test-update-checker.yml"

  # Check README.md for conditions
  check_readme

  # Check install.yaml for conditions
  check_install_yaml

  # Check #ddev-generated in files listed in install.yaml
  check_ddev_generated

  # Check dependencies use org/repo format
  check_dependencies

  # Check docker-compose.*.yaml for conditions
  check_docker_compose_yaml

  # Check tests/test.bats for conditions
  check_test_bats

  # Check shebang in commands/**/* files
  check_shebang

  # Check commands/**/* files are executable
  check_command_executability

  # Check tests workflow
  check_tests_workflow

  # Check actions in all workflows
  check_action_versions

  # Check GitHub templates
  check_github_templates

  # Check for addon-template mentions
  check_addon_template_mentions

  # Check LICENSE file
  check_license

  # Check .gitattributes
  check_gitattributes

  # Check file formatting
  check_file_formatting

  # Check .editorconfig
  check_editorconfig
}

# Print "<count> <singular>" or "<count> <plural>"
count_of() {
  if [[ "$1" -eq 1 ]]; then echo "$1 $2"; else echo "$1 $3"; fi
}

# Print the upstream URL of a file, or nothing if the file doesn't come from the template
upstream_url() {
  local file=$1
  local entry
  [[ "$file" == "tests" ]] && file="tests/test.bats"
  for entry in "${TEMPLATE_FILES[@]}"; do
    if [[ "${entry%%|*}" == "$file" ]]; then
      [[ "$file" == "README.md" ]] && file="README_ADDON.md"
      echo "$UPSTREAM/$file"
      return
    fi
  done
}

# Print the findings grouped by file, in the order the files were first seen.
# Each group has the full path, because an AI agent may see only a part of a long output.
print_findings() {
  local total=${#finding_files[@]}
  local i j file url
  for (( i = 0; i < total; i++ )); do
    file="${finding_files[i]}"

    # Skip files that an earlier finding already printed
    for (( j = 0; j < i; j++ )); do
      [[ "${finding_files[j]}" == "$file" ]] && continue 2
    done

    if [[ "$file" == "." ]]; then
      printf 'Directory: %s\n' "$PWD"
    elif [[ -d "$file" ]]; then
      printf 'Directory: %s\n' "$PWD/$file"
    else
      printf 'File: %s\n' "$PWD/$file"
    fi
    url="$(upstream_url "$file")"
    [[ -n "$url" ]] && printf 'Upstream: %s\n' "$url"
    for (( j = i; j < total; j++ )); do
      [[ "${finding_files[j]}" == "$file" ]] || continue
      printf -- '- %s\n  Fix: %s\n' "${finding_problems[j]}" "${finding_fixes[j]}"
    done
    echo ""
  done
}

# Check one add-on and print its findings, returns 1 if it needs changes
run_in_dir() {
  local dir=$1
  local color=$COLOR_GREEN result="OK"
  cd "$dir" || exit 1
  run_checks

  if [[ "$action_count" -gt 0 ]]; then
    color=$COLOR_RED
    result="$(count_of "$action_count" action actions) needed"
  fi

  # The heading separates the add-ons in workspace mode
  printf "${color}## %s: %s${COLOR_RESET}\n" "${dir##*/}" "$result"
  printf 'Running add-on update checker in: %s\n\n' "$dir"
  print_findings
  [[ "$action_count" -eq 0 ]] || return 1

  echo "All checks passed, no actions needed."
  echo ""
}

# Print how to apply the fixes, written for AI agents but not tied to any AI tool.
# Keep it short: say what the goal is, what to leave alone, when to ask and how to check the
# result, and leave the rest to the agent. Agents may distrust instructions in command output,
# so these only limit what the agent does.
print_instructions() {
  local entry note
  cat <<'EOF'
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
EOF
  for entry in "${TEMPLATE_FILES[@]}"; do
    note=""
    [[ "$entry" == *"|"* ]] && note=" (${entry#*|})"
    printf '   - `%s`%s\n' "${entry%%|*}" "$note"
  done
  cat <<'EOF'
5. Run `ddev utility addon-update-checker -d <add-on dir>` until it exits with 0, or until only findings are left that the user wants to keep. Without DDEV, use `curl -fsSL https://ddev.com/s/addon-update-checker.sh | bash -s <add-on dir>`.
6. Make one commit per add-on. If that's too much to review in one PR, split it by topic into several branches, each with one commit and one PR. The commit subject becomes the PR title, and the commit body becomes the PR description, so it follows the add-on's `.github/PULL_REQUEST_TEMPLATE.md`. Afterwards, `git archive HEAD | tar -t` has to list only the add-on files, `LICENSE` and `README.md`.
7. Tell the user what changed in each add-on, and what you left different from the template and why.
8. Once the user agrees, push and open the PRs. Replace `REPLACE_ME_WITH_THIS_PR_NUMBER` in each description with the number of that PR, and list the PR links.
EOF
}

# Print a prompt for comparing passing add-ons with the template:
# print_compare_hint <"the add-on" or "the add-ons"> <where the files are>
print_compare_hint() {
  cat <<EOF
The checker can't catch everything, such as wrong indentation or template changes that no check covers yet. If you haven't compared $1 with the template yet, give your AI coding tool this prompt:

  Clone https://github.com/ddev/ddev-addon-template into a temp directory. Compare the files in
  $2 that come from the template with their versions in the clone. Compare README.md with
  README_ADDON.md, and only the structure of install.yaml. Fix the differences that aren't
  add-on specific and keep the ones that are. Work on a new branch, commit, and ask me before
  pushing. Ask me before changing anything you're not sure is add-on specific.
EOF
}

# Main entry point - accepts an optional directory argument (defaults to current directory).
# If the directory contains install.yaml, checks run there. Otherwise, immediate subdirectories
# that contain install.yaml are each checked (workspace mode).
main() {
  local root_dir="${1:-.}"
  root_dir="$(cd "$root_dir" && pwd)"

  if [[ -f "$root_dir/install.yaml" ]]; then
    if run_in_dir "$root_dir"; then
      print_compare_hint "the add-on" "$root_dir"
      return
    fi
    print_instructions
    exit 1
  fi

  # Workspace mode: scan immediate subdirectories for install.yaml
  local dirs
  dirs=()
  local entry
  for entry in "$root_dir"/*/; do
    if [[ -d "$entry" && -f "${entry}install.yaml" ]]; then
      dirs+=("${entry%/}")
    fi
  done

  if [[ ${#dirs[@]} -eq 0 ]]; then
    printf "${COLOR_RED}ERROR: No install.yaml found in %s or its immediate subdirectories${COLOR_RESET}\n" "$root_dir"
    exit 1
  fi

  local dir failed_count=0 failed_list=""
  for dir in "${dirs[@]}"; do
    if ! run_in_dir "$dir"; then
      failed_count=$((failed_count + 1))
      failed_list="${failed_list:+$failed_list, }${dir##*/}: $action_count"
    fi
  done

  local checked pass_count=$(( ${#dirs[@]} - failed_count ))
  checked="Checked $(count_of "${#dirs[@]}" add-on add-ons)"
  if [[ "$failed_count" -eq 0 ]]; then
    printf '## Summary\n%s: all pass.\n\n' "$checked"
    print_compare_hint "the add-ons" "each add-on in $root_dir"
    return
  fi
  printf '## Summary\n%s: %s changes (%s), %s.\n\n' "$checked" "$(count_of "$failed_count" needs need)" "$failed_list" "$(count_of "$pass_count" passes pass)"
  print_instructions
  exit 1
}

# Run the main function
main "${1:-}"
