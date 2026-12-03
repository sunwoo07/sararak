#!/usr/bin/env bash
# 릴리스할 버전과 빌드할 커밋을 정하고 그 커밋을 체크아웃한다. 결과는 GITHUB_OUTPUT 형식(key=value)으로 출력한다.
set -euo pipefail
# 태그 커밋에는 이 파일이 없을 수 있어, 체크아웃 전에 bash가 끝까지 읽도록 중괄호로 감싼다.
{
ver="$(sed -nE 's/^version: *([^+ ]+).*/\1/p' app/pubspec.yaml)"
echo "ver=$ver"
if gh release view "v$ver" >/dev/null 2>&1; then
  echo "v$ver 릴리스가 이미 있음" >&2
  echo "skip=1"
  exit 0
fi
# 태그가 이미 있으면 gh release create가 --target을 무시하므로 태그가 가리키는 커밋을 빌드한다.
if [ -n "$(git ls-remote --tags origin "refs/tags/v$ver")" ]; then
  git fetch -q --depth=1 origin "+refs/tags/v$ver:refs/tags/v$ver"
  git checkout -q "v$ver^{commit}"
  echo "v$ver 태그가 이미 있어 그 커밋을 빌드함" >&2
fi
echo "sha=$(git rev-parse HEAD)"
echo "flutter=$(jq -r .flutter app/.fvmrc)"
exit
}
