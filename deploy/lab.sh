#!/usr/bin/env bash
# Deployment strategy lab: nginx in front of two app versions, on one machine.
#
#   deploy/lab.sh up                start app-blue (v1), app-green (v2), and nginx on :8080
#   deploy/lab.sh use <strategy>    point nginx at deploy/nginx/<strategy>.conf
#   deploy/lab.sh hits [n] [group]  send n requests and count which version answered
#   deploy/lab.sh users [n]         send n users and count how many got the flagged feature
#   deploy/lab.sh roll              rolling update: replace 3 v1 replicas with v2, one at a time
#   deploy/lab.sh down              remove everything
#
# v1 and v2 are the same image with a different GIT_SHA label, so you can tell them apart.
# In production they would be two different image digests.
set -euo pipefail
cd "$(dirname "$0")"
IMAGE="${IMAGE:-api-cicd-workflows:local}"

app() {  # app <name> <version>: start one app container on the lab network
  docker run -d --name "$1" --network lab -e GIT_SHA="$2" \
    -e FLAGS_FILE=/app/flags/flags.json -v "$PWD/flags:/app/flags:ro" "$IMAGE" >/dev/null
  until docker exec "$1" python -c "import urllib.request as u; u.urlopen('http://localhost:8000/health')" 2>/dev/null; do sleep 0.3; done
}

use() {  # FOCUS: every strategy is just a different nginx file plus a reload
  docker cp "nginx/$1.conf" lab-nginx:/etc/nginx/conf.d/default.conf >/dev/null
  docker exec lab-nginx nginx -s reload 2>/dev/null
  sleep 0.5
  echo "nginx now uses $1.conf"
}

hits() {  # hits [n] [group]: which version answered each request?
  for _ in $(seq "${1:-20}"); do
    curl -s -H "X-Group: ${2:-}" localhost:8080/api/version | grep -o '"git_sha":"[^"]*"'
  done | sort | uniq -c
}

case "${1:-}" in
  up)
    docker image inspect "$IMAGE" >/dev/null 2>&1 || docker build -t "$IMAGE" ..
    docker network create lab >/dev/null
    app app-blue v1
    app app-green v2
    docker run -d --name lab-nginx --network lab -p 8080:80 nginx:1.27-alpine >/dev/null
    use blue ;;
  use) use "$2" ;;
  hits) hits "${2:-20}" "${3:-}" ;;
  users)
    for i in $(seq "${2:-100}"); do
      curl -s -H "X-User: user$i" -H 'Content-Type: application/json' \
        -d '{"message":"outage"}' localhost:8080/api/score
      echo
    done | grep -c explanation || true ;;
  roll)
    for i in 1 2 3; do app "app-$i" v1; done
    use rolling
    hits 12
    for i in 1 2 3; do  # FOCUS: replace one replica at a time; the other two keep serving
      docker rm -f "app-$i" >/dev/null
      app "app-$i" v2
      use rolling
      echo "--- after replacing app-$i:"; hits 12
    done ;;
  down) docker rm -f lab-nginx app-blue app-green app-1 app-2 app-3 >/dev/null 2>&1 || true
        docker network rm lab >/dev/null 2>&1 || true ;;
  *) sed -n '2,10p' "$0"; exit 1 ;;
esac
