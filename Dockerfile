# syntax=docker/dockerfile:1
# Stage 1: ansize (Go) を最新の Go + Alpine でビルドして単一バイナリ化する。
# 元実装は `FROM genzouw/ansize:1.0.3` (alpine 3.10.3 EOL) に依存しており、
# その base image に積み上がった CVE がそのまま img2txt に流れ込んでいたため、
# 自前ビルドに切り替えて外部 image への依存を断ち切る。
# Alpine のマイナー版を固定すると公式 golang イメージの更新対象から外れた際に
# Go のパッチ版更新も止まるため、最新のサポート対象 Alpine へ追従する `-alpine` を使う。
FROM golang:1.27-alpine AS ansize-builder

# hadolint ignore=DL3018
RUN apk add --no-cache git

WORKDIR /src
# jhchen/ansize は go.mod を持たない古い GOPATH 形式のため、
# clone 後にこちら側で go mod init + tidy して依存を解決する。
RUN git clone --depth=1 https://github.com/jhchen/ansize.git . \
  && go mod init ansize \
  && go mod tidy \
  && CGO_ENABLED=0 go build -ldflags='-s -w' -o /out/ansize .

# Stage 2: ランタイムは alpine + Apache + PHP 8.5
FROM alpine:3.25

LABEL maintainer="genzouw <genzouw@gmail.com>"

# ベースイメージに含まれる既存パッケージ（busybox 等）のセキュリティ修正版も取り込むため、
# 先に apk upgrade を実行する。
# hadolint ignore=DL3018
RUN apk upgrade --no-cache \
  && apk add \
  --no-cache \
    apache2 \
    bash \
    curl \
    openssl \
    'php85>=8.5.12-r0' \
    'php85-apache2>=8.5.12-r0' \
    'php85-iconv>=8.5.12-r0' \
    'php85-openssl>=8.5.12-r0' \
    'php85-phar>=8.5.12-r0' \
    tzdata \
    unzip \
    ; \
  sed -i '/#LoadModule deflate_module modules\/mod_deflate.so/s/^#//' /etc/apache2/httpd.conf

RUN addgroup -g 1000 -S appgroup \
  && adduser -u 1000 -S -G appgroup appuser \
  && sed -i 's/^Listen 80$/Listen 8080/' /etc/apache2/httpd.conf \
  && sed -i 's/^User apache$/# User apache/' /etc/apache2/httpd.conf \
  && sed -i 's/^Group apache$/# Group apache/' /etc/apache2/httpd.conf \
  && mkdir -p /run/apache2 \
  && chown -R appuser:appgroup \
       /var/www/localhost \
       /var/log/apache2 \
       /run/apache2

COPY --from=ansize-builder /out/ansize /usr/local/bin/ansize

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:8080/ || exit 1

USER appuser

ENTRYPOINT ["/usr/sbin/httpd"]
CMD ["-D", "FOREGROUND"]
