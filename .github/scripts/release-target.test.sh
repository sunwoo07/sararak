#!/usr/bin/env bash
# release-target.sh를 임시 저장소와 가짜 gh로 돌려 본다. 실행: bash .github/scripts/release-target.test.sh
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; script="$here/release-target.sh"; wf="$here/../workflows/release.yml"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
# shellcheck disable=SC2016 # 가짜 gh 안에서 펼쳐질 변수
printf '#!/bin/sh\n[ -n "$RELEASED" ]\n' > "$tmp/bin/gh"; chmod +x "$tmp/bin/gh"
export PATH="$tmp/bin:$PATH" GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

git init -q "$tmp/src" && cd "$tmp/src"
mkdir app && echo '{"flutter":"3.50.1"}' > app/.fvmrc
echo 'version: 1.0.2+3' > app/pubspec.yaml && git add -A && git commit -qm bump
git tag -a v1.0.2 -m v1.0.2
tagged="$(git rev-parse HEAD)"
# 실제처럼 스크립트는 태그 뒤 커밋에만 있고, 작업 트리 안의 것을 실행한다.
mkdir -p .github/scripts && cp "$script" .github/scripts/ && git add -A && git commit -qm ci
head="$(git rev-parse HEAD)"
git clone -q --depth=1 "file://$tmp/src" "$tmp/work" 2>/dev/null && cd "$tmp/work"
script="$tmp/run.sh"; cp .github/scripts/release-target.sh "$script"

fail() { echo "FAIL: $1"; echo "$out"; exit 1; }
# 태그가 이미 있고 릴리스가 없으면 태그 커밋을 체크아웃해 빌드한다(v1.0.2가 6997e44에 있는 경우).
out="$(RELEASED='' bash .github/scripts/release-target.sh 2>/dev/null)"
grep -qx "sha=$tagged" <<<"$out" || fail "기존 태그 커밋을 빌드하지 않음"
[ "$(git rev-parse HEAD)" = "$tagged" ] || fail "작업 트리가 태그 커밋이 아님"
grep -qx "flutter=3.50.1" <<<"$out" || fail "flutter 버전 없음"
grep -q '^skip=' <<<"$out" && fail "건너뛰면 안 됨"

# 태그가 없으면 푸시된 커밋 그대로 빌드한다.
git -C "$tmp/src" tag -d v1.0.2 >/dev/null
git -C "$tmp/work" checkout -q "$head"; git -C "$tmp/work" tag -d v1.0.2 >/dev/null
out="$(RELEASED='' bash "$script" 2>/dev/null)"
grep -qx "sha=$head" <<<"$out" || fail "태그가 없을 때 HEAD를 빌드하지 않음"

# 릴리스가 이미 있으면 건너뛴다.
out="$(RELEASED=1 bash "$script" 2>/dev/null)"
grep -qx "skip=1" <<<"$out" || fail "릴리스가 있는데 건너뛰지 않음"

# 수동 실행은 main에서만, 겹친 실행은 차례로. 실제 동작은 GitHub에서만 볼 수 있어 선언만 확인한다.
grep -qx "    if: github.ref == 'refs/heads/main'" "$wf" || { echo "FAIL: main 제한 없음"; exit 1; }
grep -qx "  cancel-in-progress: false" "$wf" || { echo "FAIL: concurrency 없음"; exit 1; }
echo "ok"
