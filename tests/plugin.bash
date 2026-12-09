#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
expect_failure() {
  if "$@" > "$fixture/output" 2>&1; then
    fail "Expected failure: $*"
  fi
}

# Redirect the real Git transport to an isolated repository, without network.
upstream=$fixture/upstream
git init --quiet "$upstream"
git -C "$upstream" config user.email test@example.com
git -C "$upstream" config user.name 'Plugin test'
printf '[project]\nname = "spawn-agent"\nversion = "0.1.1"\n' > "$upstream/pyproject.toml"
git -C "$upstream" add pyproject.toml
git -C "$upstream" commit --quiet -m fixture
for tag in 0.1.1 v0.1.1 v0.2.0 0.10.0 1.0.0 v2.0.0 10.0.0 v0.3.0-rc1 unrelated; do
  git -C "$upstream" tag "$tag"
done
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0="url.file://$upstream.insteadOf"
export GIT_CONFIG_VALUE_0=https://github.com/zerosetup/spawn-agent.git
[[ $("$root/bin/list-all") == '0.1.1 0.2.0 0.10.0 1.0.0 2.0.0 10.0.0' ]] || fail 'Version filtering or ordering'

export ASDF_INSTALL_TYPE=version ASDF_INSTALL_VERSION=0.1.1
export ASDF_DOWNLOAD_PATH="$fixture/download with spaces"
export ASDF_INSTALL_PATH="$fixture/install with spaces"
"$root/bin/download"
[[ -f $ASDF_DOWNLOAD_PATH/source/pyproject.toml ]] || fail 'Missing downloaded project'
[[ $(git -C "$ASDF_DOWNLOAD_PATH/source" describe --tags --exact-match) == 0.1.1 ]] || fail 'Wrong tag preference'
expect_failure "$root/bin/download"
ASDF_DOWNLOAD_PATH="$fixture/prefixed" ASDF_INSTALL_VERSION=0.2.0 "$root/bin/download"
expect_failure env ASDF_INSTALL_VERSION=99.0.0 "$root/bin/download"
expect_failure env ASDF_INSTALL_TYPE=ref "$root/bin/download"
expect_failure env ASDF_INSTALL_VERSION=../bad "$root/bin/download"
expect_failure env ASDF_INSTALL_TYPE=ref "$root/bin/install"
expect_failure env ASDF_INSTALL_VERSION=../bad "$root/bin/install"
expect_failure env ASDF_DOWNLOAD_PATH="$fixture/absent" "$root/bin/install"
expect_failure env ASDF_SPAWN_AGENT_PYTHON="$fixture/absent" "$root/bin/install"

# Emulate venv and pip to check hook behavior without installing dependencies.
export ASDF_SPAWN_AGENT_PYTHON="$fixture/fake runtime"
cat > "$ASDF_SPAWN_AGENT_PYTHON" <<'RUNTIME'
#!/usr/bin/env bash
set -euo pipefail
if [[ $1 == -c ]]; then
  [[ ${REJECT_PYTHON:-0} == 0 ]]
elif [[ $1 == -m && $2 == venv ]]; then
  mkdir -p "$3/bin"
  cat > "$3/bin/python" <<'VENV'
#!/usr/bin/env bash
set -euo pipefail
if [[ $1 == -m && $2 == pip ]]; then
  [[ $3 == install && $4 == --disable-pip-version-check ]]
  [[ -f $5/pyproject.toml ]]
  [[ ${REJECT_PIP:-0} == 0 ]]
  touch "$(dirname "$0")/spawn-agent"
  chmod +x "$(dirname "$0")/spawn-agent"
elif [[ $1 == -c ]]; then
  [[ $2 == 'from spawn_agent.cli import main; main()' ]]
  shift 2
  printf '%s\n' "$@"
else
  exit 1
fi
VENV
  chmod +x "$3/bin/python"
else
  exit 1
fi
RUNTIME
chmod +x "$ASDF_SPAWN_AGENT_PYTHON"
expect_failure env REJECT_PYTHON=1 "$root/bin/install"
expect_failure env REJECT_PIP=1 "$root/bin/install"
[[ ! -e $ASDF_INSTALL_PATH/bin/spawn-agent ]] || fail 'Exposed failed install'
"$root/bin/install"
[[ -x $ASDF_INSTALL_PATH/bin/spawn-agent ]] || fail 'Missing executable wrapper'
[[ $(ls -A "$ASDF_INSTALL_PATH/bin") == spawn-agent ]] || fail 'Unexpected exposed commands'
[[ $("$ASDF_INSTALL_PATH/bin/spawn-agent" serve --host 'value with spaces') == $'serve\n--host\nvalue with spaces' ]] || fail 'Argument forwarding'

# Empty upstream and transport errors must not become bogus version lists.
git init --quiet "$fixture/empty"
GIT_CONFIG_KEY_0="url.file://$fixture/empty.insteadOf" "$root/bin/list-all" > "$fixture/versions"
[[ ! -s $fixture/versions || $(cat "$fixture/versions") == '' ]] || fail 'Empty upstream'
expect_failure env GIT_CONFIG_KEY_0="url.file://$fixture/missing.insteadOf" "$root/bin/list-all"
printf 'All plugin tests passed.\n'
