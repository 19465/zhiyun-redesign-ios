#!/usr/bin/env bash
set -e
GIT="/f/dsh-home/dsh-ops/shells/niubash-prepared/e3765d439d5d873f50e910706e380ece9fa29d6349c02cf383cb54aeae4e4701/winuxcmd/usr/bin/git.exe"
MSG="${1:-chore: update overlay}"
cd "$(dirname "$0")"
"$GIT" -c http.proxy=http://127.0.0.1:7897 -c http.sslVerify=false config user.email "19465@users.noreply.github.com"
"$GIT" -c http.proxy=http://127.0.0.1:7897 -c http.sslVerify=false config user.name "19465"
"$GIT" -c http.proxy=http://127.0.0.1:7897 -c http.sslVerify=false add -A
"$GIT" -c http.proxy=http://127.0.0.1:7897 -c http.sslVerify=false commit -m "$MSG" || echo "nothing to commit"
"$GIT" -c http.proxy=http://127.0.0.1:7897 -c http.sslVerify=false push origin main
echo "PUSHED: $MSG"
