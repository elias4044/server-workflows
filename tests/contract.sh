#!/usr/bin/env bash
# Exercise the exact run blocks using only fake network responses.
set -euo pipefail
export RUNNER_TEMP="$(mktemp -d)"
trap 'rm -rf "$RUNNER_TEMP"' EXIT
cd "$RUNNER_TEMP"
sed -n '/^        run: |$/,/^  [^ ]\|^      - /p' "$OLDPWD/.github/workflows/deploy.yml" |
  awk '/^        run: [|]$/ {n++;next} /^          / {print substr($0,11) > ("step" n)}'
for script in step*; do bash -n "$script"; done
export MODE=deploy BRANCH=main SERVICE=worker PACKAGE='' CHANNEL=main APP=example
export GITHUB_REF=refs/heads/main GITHUB_EVENT_NAME=push GITHUB_REPOSITORY=Demo/Project GITHUB_REPOSITORY_OWNER=Demo
export GITHUB_ENV="$PWD/env" GITHUB_OUTPUT="$PWD/out" GITHUB_STEP_SUMMARY="$PWD/summary"
bash step1
grep -qx 'IMAGE=ghcr.io/demo/project-worker' env
reject() { if "$@"; then echo 'Expected rejection'; exit 1; fi; }
reject env GITHUB_EVENT_NAME=pull_request bash step1
reject env GITHUB_REF=refs/heads/feature bash step1
reject env SERVICE=bad/name bash step1
reject env MODE=typo bash step1
export HOST=example.invalid IP='' KEY=fake HEALTH='' GITHUB_SHA=abc
curl() {
  case "$*" in
    *application.deploy*) printf '%s' "${CODE:-200}" ;;
    *) echo '{"status":"ok","revision":"abc"}' ;;
  esac
}
export -f curl
bash step4
grep -qx 'rollout=requested' out
reject env CODE=403 bash step4
reject env CODE=302 bash step4
HEALTH=https://example.invalid/health bash step4
grep -qx 'rollout=verified' out

# No registry, server, or webhook is contacted.
export TOKEN=fake GITHUB_ACTOR=demo GITHUB_SERVER_URL=https://example.invalid GITHUB_RUN_ID=123
export IMAGE=ghcr.io/demo/project-worker
docker() { echo "$*" >> "$RUNNER_TEMP/commands"; }
export -f docker
bash step3
grep -qx 'image=ghcr.io/demo/project-worker:abc' out
test "$(tail -1 commands)" = 'push ghcr.io/demo/project-worker:main'
curl() { cat > "$RUNNER_TEMP/body"; }
export -f curl
export WEBHOOK=https://example.invalid SERVICE=worker BUILD=success DEPLOY=success RESULT=requested
bash step5
jq -e '.embeds[0].title | contains("unverified")' body
RESULT=verified bash step5
jq -e '.embeds[0].title | contains("Revision verified")' body
DEPLOY=failure bash step5
jq -e '.embeds[0].title | contains("failed")' body
curl() { return 1; }
export -f curl
bash step5 | grep -q 'warning'
