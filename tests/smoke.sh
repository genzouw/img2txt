#!/usr/bin/env bash
# 失敗した変換がキャッシュに残らないことを、起動したコンテナへ要求を送って確かめる。
# 使い方: tests/smoke.sh <ビルド済みのイメージ名>（リポジトリのルートで実行する）
set -euo pipefail

image=${1:?usage: tests/smoke.sh <image>}
# コンテナ内の Apache から自分自身の画像を取得させ、外部への通信をなくす
source_url='http://localhost:8080/source.png'
source_path=/var/www/localhost/htdocs/source.png

container=$(docker run -d -p 127.0.0.1::8080 "$image")
body=$(mktemp)
trap 'docker rm -f "$container" >/dev/null; rm -f "$body"' EXIT
base_url="http://$(docker port "$container" 8080/tcp | head -n 1)"

fail() {
  echo "NG: $1" >&2
  exit 1
}

# request <幅> [画像の URL]: 応答本文を $body に保存し、ステータスコードを出力する
request() {
  curl -sS --max-time 30 -o "$body" -w '%{http_code}' "${base_url}/?url=${2:-$source_url}&w=$1"
}

# expect_status <期待するステータス> <幅> <説明> [画像の URL]
expect_status() {
  local actual
  actual=$(request "$2" "${4:-}")
  [[ $actual == "$1" ]] || fail "$3: HTTP $1 を期待したが $actual"
}

expect_ansi() {
  expect_status 200 "$1" "$2"
  grep -q $'\e\\[38;5;' "$body" || fail "$2: 変換結果が返らない"
}

db_files() {
  docker exec "$container" find /var/www/localhost/db -type f
}

# イメージはアプリを含まない（compose.yaml がマウントする）ため、同じ配置へコピーする
docker exec "$container" sh -c 'mkdir -p /var/www/localhost/db && rm -f /var/www/localhost/htdocs/*'
docker cp html/index.php "$container:/var/www/localhost/htdocs/index.php"

for _ in $(seq 30); do
  curl -sf -o /dev/null "$base_url/" && break
  sleep 1
done

expect_status 502 20 '画像が 404'
[[ -z $(db_files) ]] || fail '取得に失敗した後にファイルが残っている'

docker exec "$container" sh -c "echo 'not an image' >$source_path"
expect_status 422 20 '画像でない'
[[ -z $(db_files) ]] || fail '変換に失敗した後にファイルが残っている'

echo 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg==' |
  docker exec -i "$container" sh -c "base64 -d >$source_path"
expect_ansi 20 '失敗した後の再要求'

# 有効な画像でも http/https 以外では取得しない。
# file:///dev/zero は制限が外れるとディスクを使い切るため、テストには使わない
expect_status 502 22 'file スキーム' "file://$source_path"

# サイズの上限を超える応答は保存しない
docker exec "$container" truncate -s 20000001 /var/www/localhost/htdocs/large.png
expect_status 502 23 'サイズの上限超過' 'http://localhost:8080/large.png'
[[ $(db_files | wc -l) -eq 1 ]] || fail '取得を拒否した後にファイルが残っている'

# 修正前の実装が残した空のキャッシュは作り直す
cache_name=$(printf '%s' "${source_url}#21" | openssl dgst -sha256 -r | cut -d ' ' -f 1)
docker exec "$container" touch "/var/www/localhost/db/$cache_name"
expect_ansi 21 '空のキャッシュが残っている'

docker exec "$container" rm "$source_path"
expect_ansi 20 'キャッシュからの応答'

echo OK
