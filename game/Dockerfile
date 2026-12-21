FROM debian:bookworm-slim AS export
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip libfontconfig1 libx11-6 libxcursor1 libxi6 libxinerama1 libxrandr2 libgl1 libasound2
WORKDIR /tmp
RUN set -eu; base=https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable; \
    curl -fsSL --retry 3 "${base}_linux.x86_64.zip" -o editor.zip; \
    echo "df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893  editor.zip" | sha256sum -c -; \
    unzip editor.zip; mv Godot_v4.8-stable_linux.x86_64 /usr/local/bin/godot; \
    curl -fsSL --retry 3 "${base}_export_templates.tpz" -o templates.tpz; \
    echo "b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78  templates.tpz" | sha256sum -c -; \
    templates=/root/.local/share/godot/export_templates/4.8.stable; mkdir -p "$templates"; \
    unzip -p templates.tpz templates/web_nothreads_release.zip > "$templates/web_nothreads_release.zip"; \
    rm editor.zip templates.tpz
WORKDIR /game
COPY project.godot lab.tscn export_presets.cfg ./
COPY fonts/ fonts/
COPY scripts/ scripts/
RUN mkdir /site && godot --headless --import && godot --headless --export-release Web /site/index.html \
    && test -s /site/index.wasm && test -s /site/index.pck && cp fonts/LICENSE.txt /site/fonts-license.txt

FROM nginx:alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=export /site/ /usr/share/nginx/html/
COPY licenses/ /usr/share/nginx/html/licenses/
HEALTHCHECK --interval=20s --timeout=5s --retries=3 CMD wget -qO- http://127.0.0.1/ | grep -q 'BetaLab 3D'
