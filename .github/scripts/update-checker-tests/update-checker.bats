#!/usr/bin/env bats

# Tests for update-checker.sh, on add-ons that first-time-setup.sh creates.
# Run them from the template root directory:
#   bats .github/scripts/update-checker-tests
# Run both scripts with Bash 3.2, which macOS ships, in Docker:
#   TEST_BASH_VERSION=3.2 bats .github/scripts/update-checker-tests
# After an intended change of the output, update the expected files and review their diff:
#   UPDATE_EXPECTED=true bats .github/scripts/update-checker-tests

setup_file() {
  export TEMPLATE_DIR="$(cd "${BATS_TEST_DIRNAME}/../../.." && pwd)"
  if [ -n "${TEST_BASH_VERSION:-}" ]; then
    # The checker needs git, which the image doesn't have.
    # Git has to trust the mounted add-ons, because the container may see another owner.
    docker build -q -t "update-checker-tests:${TEST_BASH_VERSION}" - >/dev/null <<DOCKERFILE
FROM bash:${TEST_BASH_VERSION}
RUN apk add --no-cache git && git config --system safe.directory '*'
DOCKERFILE
  fi
}

setup() {
  WORKSPACE="$(cd "${BATS_TEST_TMPDIR}" && pwd -P)/workspace"
  mkdir "${WORKSPACE}"
}

# Pipe the script to Bash in the add-on directory, as `ddev utility addon-update-checker` does,
# with stdout and stderr in separate files: check [<directory in the workspace> [<argument>]]
check() {
  local dir="${WORKSPACE}${1:+/$1}"
  local cmd=(bash -s "${@:2}")
  if [ -n "${TEST_BASH_VERSION:-}" ]; then
    cmd=(docker run --rm -i -v "${WORKSPACE}:${WORKSPACE}:ro" -w "${dir}" "update-checker-tests:${TEST_BASH_VERSION}" "${cmd[@]}")
  fi
  status=0
  (cd "${dir}" && "${cmd[@]}") < "${TEMPLATE_DIR}/.github/scripts/update-checker.sh" > "${BATS_TEST_TMPDIR}/raw" 2> "${BATS_TEST_TMPDIR}/stderr" || status=$?
  sed "s|${WORKSPACE}|/path/to|g" "${BATS_TEST_TMPDIR}/raw" > "${BATS_TEST_TMPDIR}/stdout"
  cat "${BATS_TEST_TMPDIR}/stdout" "${BATS_TEST_TMPDIR}/stderr"
  # Everything goes to stdout, so captured output stays in order
  [ ! -s "${BATS_TEST_TMPDIR}/stderr" ]
}

# Compare the output with a file in expected/
assert_expected() {
  local expected="${BATS_TEST_DIRNAME}/expected/$1"
  if [ "${UPDATE_EXPECTED:-}" = "true" ]; then
    cp "${BATS_TEST_TMPDIR}/stdout" "${expected}"
  fi
  diff -u "${expected}" "${BATS_TEST_TMPDIR}/stdout"
}

# Check how many lines of the output contain a text: assert_count <count> <text>
assert_count() {
  [ "$(grep -cF -- "$2" "${BATS_TEST_TMPDIR}/stdout")" -eq "$1" ]
}

# Edit files in place, with GNU sed and BSD sed (macOS): edit_files <sed script> <file>...
edit_files() {
  local file
  for file in "${@:2}"; do
    sed -i.bak "$1" "${file}"
    rm "${file}.bak"
  done
}

# An add-on as "Use this template" creates it
create_fresh_addon() {
  local dir="${WORKSPACE}/$1"
  mkdir "${dir}"
  (cd "${TEMPLATE_DIR}" && git ls-files -z --cached --others --exclude-standard | tar -cf - --null -T -) | tar -xf - -C "${dir}"
  git -C "${dir}" init -q
  local cmd=(./.github/scripts/first-time-setup.sh "ddev/$1")
  if [ -n "${TEST_BASH_VERSION:-}" ]; then
    # The container runs as root, so give the new files back to the owner of the directory
    cmd=(docker run --rm -v "${dir}:${dir}" -w "${dir}" "update-checker-tests:${TEST_BASH_VERSION}" bash -c '"$@" && chown -R "$(stat -c %u:%g .)" .' bash "${cmd[@]}")
  fi
  (cd "${dir}" && "${cmd[@]}")
  git -C "${dir}" add -A
}

# An add-on that fell behind the template
create_outdated_addon() {
  create_fresh_addon "$1"
  cd "${WORKSPACE}/$1"

  mkdir -p commands/web images
  printf '#!/bin/bash\necho one\n' > commands/web/one
  printf 'echo two\n   \necho three' > commands/web/two
  touch images/template-button.png .github/workflows/test-update-checker.yml
  rm .editorconfig
  echo 'tests/ export-ignore' > .gitattributes
  echo 'MIT License' > LICENSE
  cat > install.yaml <<'YAML'
name: outdated
project_files:
  - commands/web/one
  - commands
pre_install_actions:
  - |
    #ddev-nodisplay
    echo hello
dependencies:
  - redis
ddev_version_constraint: '>= v1.24.3'
YAML
  cat > README.md <<'MD'
![project is maintained](https://img.shields.io/maintenance/yes/2024.svg)

# Add-on Template

Run `ddev get ddev/ddev-addon-template`.
MD
  cat > docker-compose.outdated.yaml <<'YAML'
services:
  outdated:
    build: .
    image: ${ADDON_TEMPLATE_DOCKER_IMAGE:-busybox:stable}
    volumes:
      - ".:/mnt/ddev_config"
      - "ddev-global-cache:/mnt/ddev-global-cache"
YAML
  # Not a heredoc, because bats would rewrite its @test line
  printf '@test "install from release" {\n  ddev get addon-template\n}\n' > tests/test.bats
  cat > .github/workflows/tests.yml <<'YAML'
on:
  push:
    paths-ignore: ["**.md"]
  workflow_dispatch:
    inputs:
      debug_enabled:
        description: Debug with tmate
jobs:
  tests:
    # Used to run on ubuntu-18.04
    runs-on: ubuntu-24.04-arm
YAML
  echo '## The Issue' > .github/PULL_REQUEST_TEMPLATE.md
  git add -A
}

# An add-on with nothing but install.yaml
create_bare_addon() {
  mkdir "${WORKSPACE}/$1"
  echo "name: $1" > "${WORKSPACE}/$1/install.yaml"
  git -C "${WORKSPACE}/$1" init -q
}

@test "a fresh add-on passes" {
  create_fresh_addon ddev-fresh
  check ddev-fresh
  [ "${status}" -eq 0 ]
  assert_expected fresh.md
}

@test "an outdated add-on gets a fix for every finding" {
  create_outdated_addon ddev-outdated
  check ddev-outdated
  [ "${status}" -eq 1 ]
  assert_expected outdated.md
}

@test "a bare add-on gets a fix for every missing file" {
  create_bare_addon ddev-bare
  check ddev-bare
  [ "${status}" -eq 1 ]
  # outdated.md already covers the instructions
  edit_files '/^## How to apply these fixes$/,$d' "${BATS_TEST_TMPDIR}/stdout"
  assert_expected bare.md
}

@test "an add-on without test.bats passes, but hears what's missing" {
  create_fresh_addon ddev-fresh
  cd "${WORKSPACE}/ddev-fresh/tests"

  # The settings can be in any file in tests/
  sed '/^@test/,$d' test.bats > setup.bash
  mv test.bats other.bats
  edit_files '/export DDEV_NO/d; /export CI=true/d; /bats_load_library/d' other.bats
  git add -A
  check ddev-fresh
  [ "${status}" -eq 0 ]
  assert_count 0 'INFO'

  edit_files '/export CI=true/d; /bats_load_library/d' setup.bash
  git add -A
  check ddev-fresh
  [ "${status}" -eq 0 ]
  assert_count 1 'Directory: /path/to/ddev-fresh/tests'
  assert_count 1 'has: `export CI=true`, `bats_load_library`.'
  assert_count 1 'Upstream: https://raw.githubusercontent.com/ddev/ddev-addon-template/main/tests/test.bats'
  assert_count 1 'All checks passed, no actions needed.'

  # Files in subdirectories, such as bats itself, don't count, and neither does the note
  edit_files '/GITHUB_ENV/d' setup.bash other.bats
  mkdir bats
  echo 'GITHUB_ENV export CI=true bats_load_library' > bats/README
  rm ../LICENSE
  git add -A
  check ddev-fresh
  [ "${status}" -eq 1 ]
  assert_count 1 'has: `GITHUB_ENV`, `export CI=true`, `bats_load_library`.'
  assert_count 1 '## ddev-fresh: 1 action needed'
}

@test "the version constraint can have any format that DDEV accepts" {
  local constraint i=0
  for constraint in "'>= v1.24.10'" '">= v1.25.0"' "'>=v1.25'" "'>= 1.25.1'" "'~1.25'" "'^v2.0.0'"; do
    i=$((i + 1))
    mkdir "${WORKSPACE}/new-${i}"
    echo "ddev_version_constraint: ${constraint}" > "${WORKSPACE}/new-${i}/install.yaml"
  done
  check
  assert_count 6 'Running add-on update checker in:'
  assert_count 0 '`ddev_version_constraint` is missing'

  i=0
  for constraint in "'>= v1.24.9'" "'>=1.23.10'" "'~1.24'" "'< v1.25'" ""; do
    i=$((i + 1))
    mkdir "${WORKSPACE}/old-${i}"
    echo "ddev_version_constraint: ${constraint}" > "${WORKSPACE}/old-${i}/install.yaml"
  done
  check
  assert_count 5 '`ddev_version_constraint` is missing'
}

@test "the formatting is checked in all text files outside tests/testdata" {
  create_fresh_addon ddev-fresh
  cd "${WORKSPACE}/ddev-fresh"
  mkdir images
  printf '#!/usr/bin/env bash\n  \necho hi' > script.sh
  printf 'text' > "images/with space.txt"
  printf 'text\n  \ntext' > tests/testdata/fixture.txt
  # Binary files
  printf 'a\0b' > data.bin
  cp "${TEMPLATE_DIR}/images/gh-tmate.jpg" images/photo.jpg
  git add -A
  check ddev-fresh
  [ "${status}" -eq 1 ]
  assert_count 1 '## ddev-fresh: 3 actions needed'
  assert_count 2 'File: '
  assert_count 1 'File: /path/to/ddev-fresh/script.sh'
  assert_count 1 'File: /path/to/ddev-fresh/images/with space.txt'
}

@test "the directory can be an argument" {
  create_fresh_addon ddev-fresh
  check "" "${WORKSPACE}/ddev-fresh"
  [ "${status}" -eq 0 ]
  assert_count 1 'Running add-on update checker in: /path/to/ddev-fresh'
  check "" ddev-fresh
  [ "${status}" -eq 0 ]
}

@test "a service with build: needs image:" {
  create_fresh_addon ddev-fresh
  printf 'services:\n  other:\n    build: .\n' > "${WORKSPACE}/ddev-fresh/docker-compose.other.yaml"
  git -C "${WORKSPACE}/ddev-fresh" add -A
  check ddev-fresh
  [ "${status}" -eq 1 ]
  assert_count 1 '- Problem: has `build:` without `image:`, which DDEV needs to work offline.'
}

@test "a service with build: needs an image name that DDEV can get the base image from" {
  create_fresh_addon ddev-fresh
  cd "${WORKSPACE}/ddev-fresh"
  local image
  for image in 'busybox:stable-${DDEV_SITENAME}-built' '${OTHER_DOCKER_IMAGE:-busybox:stable}-${DDEV_SITENAME}-other-built'; do
    echo "# ${image}"
    printf 'services:\n  other:\n    build: .\n    image: %s\n' "${image}" > docker-compose.other.yaml
    git add -A
    check ddev-fresh
    [ "${status}" -eq 0 ]
  done

  for image in 'busybox:stable' 'busybox:stable-built' 'busybox:stable-${DDEV_SITENAME}-other' 'busybox:stable-${DDEV_SITENAME}built'; do
    echo "# ${image}"
    printf 'services:\n  other:\n    build: .\n    image: %s\n' "${image}" > docker-compose.other.yaml
    git add -A
    check ddev-fresh
    [ "${status}" -eq 1 ]
    assert_count 1 '## ddev-fresh: 1 action needed'
    assert_count 1 '- Problem: the `image:` next to `build:` has no `-${DDEV_SITENAME}-built` suffix'
  done
}

@test ".ddev has to be mounted read-only, unless a comment says why" {
  create_fresh_addon ddev-fresh
  cd "${WORKSPACE}/ddev-fresh"
  local mount
  for mount in '".:/mnt/ddev_config"' "'.:/mnt/ddev_config'" '.:/mnt/ddev_config' './:/mnt/ddev_config:rw' \
    '.:/mnt/ddev_config:cached' '../.ddev:/config' '"${DDEV_APPROOT}/.ddev:/mnt/ddev_config"'; do
    echo "# ${mount}"
    printf 'services:\n  other:\n    volumes:\n      - %s\n' "${mount}" > docker-compose.other.yaml
    git add -A
    check ddev-fresh
    [ "${status}" -eq 1 ]
    assert_count 1 '## ddev-fresh: 1 action needed'
    assert_count 1 '- Problem: mounts `.ddev` read-write'
  done

  cat > docker-compose.other.yaml <<'YAML'
services:
  other:
    volumes:
      - ".:/mnt/ddev_config:ro"
      - .:/mnt/ddev_config:ro,z
      - ../.ddev:/config:z,ro
      - ".:/mnt/ddev_config" # The service saves its settings there
      # - ".:/mnt/ddev_config"
      - ./other:/etc/other
      - ../:/var/www/html
YAML
  git add -A
  check ddev-fresh
  [ "${status}" -eq 0 ]
}

@test "ddev-global-cache can't be mounted, unless a comment says why" {
  create_fresh_addon ddev-fresh
  cd "${WORKSPACE}/ddev-fresh"
  local mount
  for mount in '"ddev-global-cache:/mnt/ddev-global-cache"' 'ddev-global-cache:/mnt/ddev-global-cache:ro'; do
    echo "# ${mount}"
    printf 'services:\n  other:\n    volumes:\n      - %s\n' "${mount}" > docker-compose.other.yaml
    git add -A
    check ddev-fresh
    [ "${status}" -eq 1 ]
    assert_count 1 '## ddev-fresh: 1 action needed'
    assert_count 1 '- Problem: mounts `ddev-global-cache`'
  done

  cat > docker-compose.other.yaml <<'YAML'
services:
  other:
    volumes:
      - ddev-global-cache:/mnt/ddev-global-cache:ro # The browser trusts mkcert/rootCA.pem
      # - ddev-global-cache:/mnt/ddev-global-cache
      - other-cache:/cache
volumes:
  ddev-global-cache:
    external: true
YAML
  git add -A
  check ddev-fresh
  [ "${status}" -eq 0 ]
}

@test "only GitHub's Ubuntu runners without a comment have to be the newest" {
  create_fresh_addon ddev-fresh
  cat >> "${WORKSPACE}/ddev-fresh/.github/workflows/tests.yml" <<'YAML'
  other:
    strategy:
      matrix:
        include:
          - runner: ubuntu-22.04
          - runner: ubuntu-24.04-arm # MongoDB 8 doesn't start on the newer kernel
          - runner: ubuntu-24.04-8core
          - runner: ubuntu-26.04
          - runner: ubuntu-latest
YAML
  git -C "${WORKSPACE}/ddev-fresh" add -A
  check ddev-fresh
  [ "${status}" -eq 1 ]
  assert_count 1 '## ddev-fresh: 1 action needed'
  assert_count 1 '- Problem: runs on `ubuntu-22.04`, but `ubuntu-26.04` is available.'
}

@test "actions in all workflows have to be the newest major version" {
  create_fresh_addon ddev-fresh
  cat > "${WORKSPACE}/ddev-fresh/.github/workflows/release.yml" <<'YAML'
jobs:
  release:
    steps:
      # - uses: actions/checkout@v1
      - uses: actions/checkout@v4
      - uses: "actions/cache@v4.2.0"
      - name: Upload
        uses: actions/upload-artifact@v7
      - uses: actions/github-script@v7 # v9 breaks our script
      - uses: actions/setup-node@49933ea5288caeca8642d1e84afbd3f7d6820020 # v4.4.0
      - uses: other/action@v1
      - uses: ./.github/workflows/tests.yml
YAML
  echo '      - uses: actions/cache/restore@v3' > "${WORKSPACE}/ddev-fresh/.github/workflows/other.yaml"
  git -C "${WORKSPACE}/ddev-fresh" add -A
  check ddev-fresh
  [ "${status}" -eq 1 ]
  assert_count 1 '## ddev-fresh: 3 actions needed'
  assert_count 1 'File: /path/to/ddev-fresh/.github/workflows/release.yml'
  assert_count 1 '- Problem: uses `actions/checkout@v4`, but `actions/checkout@v7` is available.'
  assert_count 1 '- Problem: uses `actions/cache@v4.2.0`, but `actions/cache@v6` is available.'
  assert_count 1 '- Problem: uses `actions/cache/restore@v3`, but `actions/cache/restore@v6` is available.'
  assert_count 2 'https://github.com/actions/cache/releases'
}

@test "a workspace gets one summary and one set of instructions" {
  create_bare_addon ddev-bare
  create_bare_addon ddev-bare2
  create_fresh_addon ddev-fresh
  mkdir "${WORKSPACE}/not-an-add-on"
  check
  [ "${status}" -eq 1 ]
  # DDEV's TestUtilityAddonUpdateCheckerCmd relies on this line
  assert_count 3 'Running add-on update checker in:'
  assert_count 1 '## ddev-bare: 11 actions needed'
  assert_count 1 '## ddev-fresh: OK'
  assert_count 1 'All checks passed, no actions needed.'
  assert_count 1 'Checked 3 add-ons: 2 need changes (ddev-bare: 11, ddev-bare2: 11), 1 passes.'
  assert_count 1 '## How to apply these fixes'
  assert_count 0 'give your AI coding tool this prompt'
}

@test "a workspace that passes gets one hint" {
  create_fresh_addon ddev-one
  create_fresh_addon ddev-two
  check
  [ "${status}" -eq 0 ]
  assert_count 1 'Checked 2 add-ons: all pass.'
  assert_count 1 'give your AI coding tool this prompt'
  assert_count 1 'each add-on in /path/to that come from the template'
  assert_count 0 '## How to apply these fixes'
}

@test "a directory without add-ons is an error" {
  check
  [ "${status}" -eq 1 ]
  assert_count 1 'ERROR: No install.yaml found in'
}
