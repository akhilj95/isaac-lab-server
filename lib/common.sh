# shellcheck shell=bash
# ==============================================================================
# Shared helpers for isaac-sim, ros2-shell and isaac-lab-admin.
# Sourced, not executed.
# ==============================================================================

ISAAC_LAB_CONF="${ISAAC_LAB_CONF:-/etc/isaac-lab/isaac-lab.conf}"
ME="$(id -un)"

die()  { echo "error: $*" >&2; exit 1; }
note() { echo "-> $*"; }

load_config() {
    [ -r "${ISAAC_LAB_CONF}" ] || die "config not found: ${ISAAC_LAB_CONF} (has the admin run install.sh?)"
    # shellcheck disable=SC1090
    source "${ISAAC_LAB_CONF}"
    : "${ISAAC_IMAGE:?ISAAC_IMAGE not set in ${ISAAC_LAB_CONF}}"
    : "${ROS_IMAGE:?ROS_IMAGE not set in ${ISAAC_LAB_CONF}}"
    ROS_DISTRO="${ROS_DISTRO:-jazzy}"
    RMW_IMPLEMENTATION="${RMW_IMPLEMENTATION:-rmw_fastrtps_cpp}"
    USERS_FILE="${USERS_FILE:-/etc/isaac-lab/users}"
    MAX_SLOTS="${MAX_SLOTS:-99}"
    SIGNAL_PORT_BASE="${SIGNAL_PORT_BASE:-49200}"
    STREAM_PORT_BASE="${STREAM_PORT_BASE:-48200}"
    HTTP_PORT_BASE="${HTTP_PORT_BASE:-8300}"
    ISAAC_CPUS="${ISAAC_CPUS:-}"
    ISAAC_MEMORY="${ISAAC_MEMORY:-}"
    ISAAC_START_TIMEOUT="${ISAAC_START_TIMEOUT:-1200}"
    ISAAC_IMAGE_GID="${ISAAC_IMAGE_GID:-1234}"
    ISAAC_ACCEPT_EULA="${ISAAC_ACCEPT_EULA:-Y}"
    ISAAC_PRIVACY_CONSENT="${ISAAC_PRIVACY_CONSENT:-Y}"
    ROS_WS_DEFAULT="${ROS_WS_DEFAULT:-ros2_ws}"
    ROS_GPU="${ROS_GPU:-0}"
    ROS_PARALLEL_WORKERS="${ROS_PARALLEL_WORKERS:-8}"
}

# Print the slot number registered for a user (empty if none).
user_slot() {
    local user="${1:-${ME}}"
    [ -r "${USERS_FILE}" ] || return 0
    awk -v u="${user}" '$1 == u { print $2; exit }' "${USERS_FILE}"
}

# Set SLOT, ROS_DOMAIN_ID and the port variables for the current user.
# shellcheck disable=SC2034  # used by the scripts that source this file
require_slot() {
    SLOT="$(user_slot "${ME}")"
    [ -n "${SLOT}" ] || die "user '${ME}' is not registered. Ask the admin to run:  sudo isaac-lab-admin add-user ${ME}"
    ROS_DOMAIN_ID="${SLOT}"
    SIGNAL_PORT=$(( SIGNAL_PORT_BASE + SLOT ))
    STREAM_PORT=$(( STREAM_PORT_BASE + SLOT ))
    HTTP_PORT=$((   HTTP_PORT_BASE   + SLOT ))
}

require_docker() {
    command -v docker > /dev/null 2>&1 || die "docker is not installed on this machine."
    if ! docker info > /dev/null 2>&1; then
        if grep -qw docker <<< "$(id -nG "${ME}")" && ! grep -qw docker <<< "$(id -nG)"; then
            die "you were added to the docker group, but this session predates it. Log out completely (RDP: use Log Out, not just close the window) and log back in."
        fi
        die "cannot talk to Docker. Ask the admin to run:  sudo isaac-lab-admin add-user ${ME}"
    fi
}

server_ip() { hostname -I 2>/dev/null | awk '{ print $1 }'; }

container_running() { [ -n "$(docker ps -q --filter "name=^/$1\$")" ]; }
container_exists()  { [ -n "$(docker ps -aq --filter "name=^/$1\$")" ]; }

# -it when attached to a terminal, -i otherwise (so piping/scripting works).
# Decided once here: inside $(...) stdout is a pipe, so it can't be tested there.
# shellcheck disable=SC2034  # used by the sourcing scripts
if [ -t 0 ] && [ -t 1 ]; then TTY_FLAG="-it"; else TTY_FLAG="-i"; fi

# Arguments shared by every container a student starts: run as the student,
# with their home mounted at the same path, so files and paths look exactly
# like a normal desktop install.
# shellcheck disable=SC2034  # USER_ARGS is used by the sourcing script
user_container_args() {
    USER_ARGS=(
        --network host
        --ipc host
        -u "$(id -u):$(id -g)"
        -v /etc/passwd:/etc/passwd:ro
        -v /etc/group:/etc/group:ro
        -v /etc/localtime:/etc/localtime:ro
        -v "${HOME}:${HOME}"
        -e HOME="${HOME}"
        -e USER="${ME}"
        -e ROS_DOMAIN_ID="${ROS_DOMAIN_ID}"
        -e RMW_IMPLEMENTATION="${RMW_IMPLEMENTATION}"
        --label "isaac-lab.user=${ME}"
    )
}

# Working directory inside the container: the current directory if it is
# inside the student's home (mounted at the same path), otherwise home.
container_workdir() {
    case "${PWD}/" in
        "${HOME}/"*) echo "${PWD}" ;;
        *)           echo "${HOME}" ;;
    esac
}
