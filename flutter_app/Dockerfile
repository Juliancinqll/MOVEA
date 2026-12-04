# Móvea (Flutter web) para Railway: compila la app y la sirve con nginx.
#
# Variables de Railway (se leen al COMPILAR, y quedan dentro del JavaScript público):
#   GOOGLE_CLIENT_ID  ID de cliente OAuth web (subida a Google Drive)
#   GOOGLE_API_KEY    clave del selector de carpetas de Drive
# Sin ellas la app funciona, pero los botones de subir a Drive no aparecen.

# --- 1. Compilar -----------------------------------------------------------
ARG FLUTTER_VERSION=stable
FROM ghcr.io/cirruslabs/flutter:${FLUTTER_VERSION} AS build

ARG GOOGLE_CLIENT_ID=""
ARG GOOGLE_API_KEY=""

WORKDIR /app
# Primero las dependencias, para aprovechar la caché de Docker.
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get
COPY . .
RUN flutter pub get --offline \
 && flutter build web --release \
      --dart-define=GOOGLE_CLIENT_ID=${GOOGLE_CLIENT_ID} \
      --dart-define=GOOGLE_API_KEY=${GOOGLE_API_KEY}

# --- 2. Servir -------------------------------------------------------------
FROM nginx:1.27-alpine
# nginx sustituye ${PORT} en las plantillas al arrancar (Railway asigna el puerto).
ENV PORT=8080
COPY nginx.conf /etc/nginx/templates/default.conf.template
COPY --from=build /app/build/web /usr/share/nginx/html
EXPOSE 8080
