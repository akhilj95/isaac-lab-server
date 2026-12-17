#!/usr/bin/env bash
# ==============================================================================
# isaac-lab-install-extras <dir>
# Installs the packages listed in <dir>/ppa-list.txt, apt-packages.txt and
# requirements.txt. Used for both the shared image (site extras) and students'
# personal images (~/.isaac-lab/ros). Blank lines and # comments are ignored;
# missing or empty files are skipped.
# ==============================================================================
set -euo pipefail
D="${1:?usage: isaac-lab-install-extras <dir>}"
export DEBIAN_FRONTEND=noninteractive

has_entries() { [ -f "$1" ] && grep -qvE '^[[:space:]]*(#|$)' "$1"; }
entries()     { grep -vE '^[[:space:]]*(#|$)' "$1" | sed 's/[[:space:]]*#.*$//; s/^[[:space:]]*//; s/[[:space:]]*$//'; }

if has_entries "${D}/ppa-list.txt"; then
    echo "== PPAs"
    apt-get update
    apt-get install -y --no-install-recommends software-properties-common
    entries "${D}/ppa-list.txt" | xargs -r -I {} add-apt-repository -y {}
fi

if has_entries "${D}/apt-packages.txt"; then
    echo "== apt packages"
    apt-get update
    entries "${D}/apt-packages.txt" | xargs -r apt-get install -y --no-install-recommends
    rm -rf /var/lib/apt/lists/*
fi

if has_entries "${D}/requirements.txt"; then
    echo "== pip packages"
    python3 -m pip install --no-cache-dir --break-system-packages -r "${D}/requirements.txt"
fi
