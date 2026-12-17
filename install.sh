#!/usr/bin/env bash
# ==============================================================================
# Install (or update) the Isaac Lab server tools.
#
#   sudo ./install.sh               install to /opt/isaac-lab, pull/build images
#   sudo ./install.sh --no-images   install scripts only (skip pull/build)
#
# Safe to re-run: keeps /etc/isaac-lab/isaac-lab.conf, the student registry and
# any edits you made to /opt/isaac-lab/ros/extras.
# ==============================================================================
set -euo pipefail

PREFIX="/opt/isaac-lab"
ETC="/etc/isaac-lab"
SRC="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
IMAGES=1
[ "${1:-}" = "--no-images" ] && IMAGES=0

die() { echo "error: $*" >&2; exit 1; }
[ "${EUID}" -eq 0 ] || die "run with sudo: sudo ./install.sh"

# ---- Prerequisites ----
command -v docker > /dev/null || die "Docker is not installed."
docker info > /dev/null 2>&1   || die "Docker daemon is not running."
if ! grep -qi nvidia <<< "$(docker info 2>/dev/null)" && ! command -v nvidia-ctk > /dev/null; then
    die "NVIDIA Container Toolkit not found (install it and run: nvidia-ctk runtime configure --runtime=docker)."
fi

# ---- Files ----
echo "-> Installing to ${PREFIX}"
mkdir -p "${PREFIX}"
rm -rf "${PREFIX:?}/bin" "${PREFIX:?}/lib" "${PREFIX:?}/config"
cp -a "${SRC}/bin" "${SRC}/lib" "${SRC}/config" "${PREFIX}/"
cp -a "${SRC}/README.md" "${SRC}/STUDENTS.md" "${PREFIX}/"

mkdir -p "${PREFIX}/ros"
for f in Dockerfile env.sh bashrc install-extras.sh; do cp -a "${SRC}/ros/${f}" "${PREFIX}/ros/"; done
if [ -d "${PREFIX}/ros/extras" ]; then
    echo "   keeping your existing ${PREFIX}/ros/extras"
else
    cp -a "${SRC}/ros/extras" "${PREFIX}/ros/"
fi

chmod 755 "${PREFIX}"/bin/*
for cmd in isaac-sim ros2-shell isaac-lab-admin; do
    ln -sf "${PREFIX}/bin/${cmd}" "/usr/local/bin/${cmd}"
done

# ---- Config + registry ----
mkdir -p "${ETC}"
if [ -f "${ETC}/isaac-lab.conf" ]; then
    echo "   keeping your existing ${ETC}/isaac-lab.conf (new defaults: ${PREFIX}/config/isaac-lab.conf)"
else
    cp "${SRC}/config/isaac-lab.conf" "${ETC}/isaac-lab.conf"
fi
touch "${ETC}/users"
chmod 644 "${ETC}/isaac-lab.conf" "${ETC}/users"

# ---- Images ----
if [ "${IMAGES}" = 1 ]; then
    isaac-lab-admin pull-isaac
    isaac-lab-admin build-ros
fi

cat <<EOF

Installed. Next steps:
  1. Register yourself first and test:   sudo isaac-lab-admin add-user ${SUDO_USER:-<you>}
                                         (log out and in), then: isaac-sim start
  2. Register each student:              sudo isaac-lab-admin add-user <student>
  3. Firewall (if ufw is active):        isaac-lab-admin firewall 10.231.0.0/16
  4. Give students STUDENTS.md:          ${PREFIX}/STUDENTS.md
EOF
