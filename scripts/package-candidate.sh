#!/usr/bin/env bash
set -euo pipefail

out=${1:?output directory required}
[[ $GITHUB_REPOSITORY == CristianNichifor/digital-public-administration-lab ]]
[[ $GITHUB_REF == refs/heads/dev ]]
[[ $GITHUB_SHA =~ ^[0-9a-f]{40}$ && $GITHUB_SHA == "$(git rev-parse HEAD)" ]]
[[ $GITHUB_RUN_ID =~ ^[1-9][0-9]*$ && $GITHUB_RUN_ATTEMPT =~ ^[1-9][0-9]*$ ]]
[[ -s dist/index.html && ! -L dist ]]
[[ -s dist/_headers ]]
payload=$(mktemp -d)
trap 'rm -rf -- "$payload"' EXIT
mkdir "$payload/functions"
# The host middleware imports these two local modules.
mkdir "$payload/src"
cp src/projects.ts src/security-headers.ts "$payload/src/"
cp functions/_middleware.ts "$payload/functions/"
cp wrangler.toml "$payload/"
cp -R dist "$payload/"
[[ -s "$payload/dist/bureaucracy-as-code/index.html" ]]
index=dist/index.html
unexpected=$(find "$payload" ! -type f ! -type d -print -quit)
[[ -z $unexpected ]]

mkdir -- "$out"
tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner \
  -C "$payload" -czf "$out/candidate.tar.gz" .
digest=$(sha256sum < "$out/candidate.tar.gz")
jq -n --arg hash "${digest%% *}" '{
  schema: 1, repository: env.GITHUB_REPOSITORY, source_ref: env.GITHUB_REF,
  commit: env.GITHUB_SHA, artifact_sha256: $hash, gate: "staging",
  run_id: env.GITHUB_RUN_ID, run_attempt: env.GITHUB_RUN_ATTEMPT
}' > "$out/candidate.json"

# Exercise the exact archive, including files outside the public directory.
tar -xOzf "$out/candidate.tar.gz" "./$index" | cmp - dist/index.html
tar -xOzf "$out/candidate.tar.gz" ./dist/_headers | cmp - dist/_headers
tar -xOzf "$out/candidate.tar.gz" ./functions/_middleware.ts | cmp - functions/_middleware.ts
