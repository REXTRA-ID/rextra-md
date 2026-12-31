# Aplikasi HP versi web, untuk pengguna yang membuka REXTRA di laptop.

FROM debian:12-slim AS build
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils \
    && rm -rf /var/lib/apt/lists/*
# Versi yang sama dengan CI (.github/workflows/ci.yml).
RUN git clone --quiet --depth 1 --branch 3.47.4 https://github.com/flutter/flutter.git /flutter
ENV PATH="/flutter/bin:$PATH"
RUN flutter config --no-analytics > /dev/null && flutter precache --web

WORKDIR /app
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get --enforce-lockfile

COPY . .
# Diisi Coolify saat build. Tanpa nilai bawaan, supaya versi uji tidak
# diam-diam memakai server lain.
ARG API_BASE_URL
RUN test -n "$API_BASE_URL" || { echo "API_BASE_URL belum diisi" >&2; exit 1; }
RUN flutter build web --release --no-pub --dart-define=API_BASE_URL="$API_BASE_URL"

FROM nginx:1.29-alpine
COPY --from=build /app/build/web /usr/share/nginx/html
COPY nginx.conf /etc/nginx/conf.d/default.conf
EXPOSE 80
HEALTHCHECK --interval=5s --timeout=3s --retries=6 CMD ["wget", "-qO", "/dev/null", "http://127.0.0.1/index.html"]
