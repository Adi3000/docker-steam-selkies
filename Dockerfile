FROM ghcr.io/selkies-project/selkies/base:2.3.0-debiantrixie

# renovate: datasource=github-releases depName=GloriousEggroll/proton-ge-custom
ARG GE_PROTON_VERSION=11-19
ARG UMU_VERSION=1.4.4
ARG PROTON_QT_VERSION=v2.16.0
ARG PROOT_VERSION=0.3.11
# renovate: datasource=github-releases depName=rclone/rclone
ARG RCLONE_VERSION=1.76.1
ENV DEBIAN_FRONTEND=noninteractive \
    SELKIES_INTERPOSER=/usr/lib/selkies_input_interposer.so \
    FAKE_UDEV_LIB=/opt/lib/libudev.so.1.0.0-fake \
    NVIDIA_DRIVER_CAPABILITIES=all \
    DISABLE_DRI3=false
USER 0
RUN \
  echo "**** validate arch ****" && \
  ARCH="$(dpkg --print-architecture)" && \
  if [ "${ARCH}" != "amd64" ]; then \
    echo "This image only supports amd64 (detected: ${ARCH})." && \
    echo "If you're building on a different host arch, use your engine's cross-build flag (e.g. docker --platform=linux/amd64)." && \
    exit 1; \
  fi && \
  echo "**** add icon ****" && \
  mkdir -p /usr/share/selkies/www && \
  curl -fL -o \
    /usr/share/selkies/www/icon.png \
    https://raw.githubusercontent.com/linuxserver/docker-templates/master/linuxserver.io/img/steam-logo.png \
    || true && \
  echo "**** enable contrib/non-free repos (Debian) ****" && \
  if [ -f /etc/apt/sources.list.d/debian.sources ]; then \
    sed -i 's/^Components: main$/Components: main contrib non-free non-free-firmware/' /etc/apt/sources.list.d/debian.sources || true; \
  elif [ -f /etc/apt/sources.list ]; then \
    sed -i 's/ main$/ main contrib non-free non-free-firmware/' /etc/apt/sources.list || true; \
  fi && \
  echo "**** install Steam + KDE Plasma + Sunshine prereqs ****" && \
  dpkg --add-architecture i386 && \
  apt-get update && \
  apt-get install -y --no-install-recommends \
    bubblewrap \
    libc6:i386 \
    libegl1:i386 \
    libfakechroot:amd64 \
    libfakechroot:i386 \
    libfreetype6 \
    libfreetype6:i386 \
    libgbm1:i386 \
    libgl1:i386 \
    libgl1-mesa-dri:i386 \
    libinput10 \
    libevdev2 \
    libatk1.0-0 \
    libglib2.0-bin \
    libatk-bridge2.0-0 \
    mesa-libgallium:i386 \
    mesa-va-drivers:i386 \
    mesa-vulkan-drivers:i386 \
    steam-libs \
    steam-libs-amd64 \
    steam-libs-i386 \
    zenity \
    wget \
    ca-certificates \
    curl \
    jq \
    locales \
    python3 \
    unzip && \
  echo "**** install steam ****" && \
  curl -o \
    /tmp/steam.deb -L \
    "https://cdn.fastly.steamstatic.com/client/installer/steam.deb" && \
  echo "**** install additional locales  ****" && \
  sed -i 's/^# *fr_FR.UTF-8 UTF-8/fr_FR.UTF-8 UTF-8/' /etc/locale.gen && \
  locale-gen fr_FR.UTF-8 && \
  echo "**** install UmU ****" && \
  UMU_ASSETS_URL=$(curl -sL -XGET "https://api.github.com/repos/Open-Wine-Components/umu-launcher/releases"   | jq -r --arg version "$UMU_VERSION"   '.[] | select(.tag_name | contains($version)) | .assets_url') && \
  UMU_URL=$(curl -sL "$UMU_ASSETS_URL" |  jq -r '.[] | select(.name | endswith("amd64_debian-13.deb")) | .browser_download_url' ) && \
  echo "Downloading UMU ${UMU_VERSION} from ${UMU_URL}" && \
  wget -O /tmp/umu.deb "${UMU_URL}" && \
  echo "**** download rclone ****" && \
  RCLONE_URL="https://github.com/rclone/rclone/releases/download/v${RCLONE_VERSION}/rclone-v${RCLONE_VERSION}-linux-amd64.deb" && \
  echo "Downloading rclone ${RCLONE_VERSION} from ${RCLONE_URL}" && \
  wget -O /tmp/rclone.deb "${RCLONE_URL}" && \
  echo "**** install ProtonQT ****" && \
  PROTON_QT_ASSETS_URL=$(curl -sL -XGET "https://api.github.com/repos/DavidoTek/ProtonUp-Qt/releases"   | jq -r --arg version "$PROTON_QT_VERSION"   '.[] | select(.tag_name | contains($version)) | .assets_url') && \
  PROTON_QT_URL=$(curl -sL "$PROTON_QT_ASSETS_URL" |  jq -r '.[] | select(.name | endswith("x86_64.AppImage")) | .browser_download_url' ) && \
  echo "Downloading ProtonQT ${PROTON_QT_VERSION} from ${PROTON_QT_URL}" && \
  wget -O /tmp/protonqt.AppImage "${PROTON_QT_URL}" && \
  cd /tmp && chmod +x ./protonqt.AppImage && ./protonqt.AppImage --appimage-extract && mv squashfs-root /opt/protonup-qt && cd - &&\
  GE_PROTON_ASSETS_URL=$(curl -sL -XGET "https://api.github.com/repos/GloriousEggroll/proton-ge-custom/releases"   | jq -r --arg version "$GE_PROTON_VERSION"   '.[] | select(.tag_name | contains($version)) | .assets_url') && \
  GE_PROTON_URL=$(curl -sL "$GE_PROTON_ASSETS_URL" |  jq -r '.[] | select(.name | endswith("x86_64.tar.gz")) | .browser_download_url' ) && \
  echo "Downloading GE-Proton ${GE_PROTON_VERSION} from ${GE_PROTON_URL}" && \
  wget -O /tmp/ge_proton.tar.gz "${GE_PROTON_URL}" && \
  tar xf /tmp/ge_proton.tar.gz -C /tmp && \
  mv "/tmp/GE-Proton${GE_PROTON_VERSION}-x86_64" /opt/GE-Proton && \
  echo "**** install steamgrid ****" && \
  STEAMGRID_ASSETS_URL=$(curl -sL -XGET "https://api.github.com/repos/boppreh/steamgrid/releases" | jq -r '.[] | select(.tag_name | contains("v3.4.0")) | .assets_url') && \
  STEAMGRID_URL=$(curl -sL "$STEAMGRID_ASSETS_URL" | jq -r '.[] | select(.name | endswith("linux.zip")) | .browser_download_url') && \
  echo "Downloading steamgrid v3.4.0 from ${STEAMGRID_URL}" && \
  wget -O /tmp/steamgrid.zip "${STEAMGRID_URL}" && \
  unzip -o /tmp/steamgrid.zip -d /tmp/steamgrid && \
  cp /tmp/steamgrid/steamgrid /usr/local/bin/steamgrid && \
  chmod +x /usr/local/bin/steamgrid && \
  echo "**** proot-apps ****" && \
  mkdir /proot-apps/ && \
  PROOT_ASSETS_URL=$(curl -sL -XGET "https://api.github.com/repos/selkies-project/proot-next/releases"   | jq -r --arg version "$PROOT_VERSION"   '.[] | select(.tag_name | contains($version)) | .assets_url') && \
  PROOT_URL=$(curl -sL "$PROOT_ASSETS_URL" |  jq -r '.[] | select(.name | endswith("x86_64")) | .browser_download_url' ) && \
  echo "Downloading proot-next ${PROOT_VERSION}} from ${PROOT_URL}" && \
  wget -O /usr/local/bin/proot "${PROOT_URL}" && chmod a+x /usr/local/bin/proot && \
  apt-get install -y --no-install-recommends  \
    /tmp/umu.deb \
    /tmp/rclone.deb \
    /tmp/steam.deb && \
  echo "**** Finalize setup ****" && \
    mkdir -p /home/ubuntu/.local/bin && \
    chown 1000:1000 -R /home/ubuntu/.local && \
    ln -sf /usr/local/bin/proot /home/ubuntu/.local/bin/bwrap && \
    for lib in `ls /opt/lib/*`; do ln -sf "$lib" /usr/lib/ ; done && \
  echo "**** cleanup ****" && \
  printf "Build-date: ${BUILD_DATE}\nVersion: ${VERSION}" > /build_version && \
  apt-get clean && \
  rm -rf \
    /var/lib/apt/lists/* \
    /tmp/* \
    /var/tmp/*

COPY root /

RUN  chown -R 1000:1000 /etc/service

RUN mkdir -p /home/ubuntu/.config/rclone && \
    printf '%s\n' \
      '[games]' \
      'type = s3' \
      'provider = Other' \
      'access_key_id = rustfsadmin' \
      'secret_access_key = rustfsadmin' \
      'endpoint = http://rustfs:9000' \
      'region = us-east-1' \
      'acl = private' \
      > /home/ubuntu/.config/rclone/rclone.conf && \
    chown -R 1000:1000 /home/ubuntu/.config

USER ubuntu

