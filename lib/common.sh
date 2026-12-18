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
    ROS_DISCOVERY_RANGE="${ROS_DISCOVERY_RANGE:-LOCALHOST}"
    USERS_FILE="${USERS_FILE:-/etc/isaac-lab/users}"
    UID_BASE="${UID_BASE:-1000}"
    MAX_SLOTS="${MAX_SLOTS:-101}"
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

# Is the user in the registry? (one username per line; extra columns ignored)
is_registered() {
    [ -r "${USERS_FILE}" ] && awk -v u="$1" '$1 == u { found = 1 } END { exit !found }' "${USERS_FILE}"
}

# Slot for a user, derived from their UID (empty if the user doesn't exist).
uid_slot() {
    local uid
    uid="$(id -u "$1" 2>/dev/null)" || return 0
    echo $(( uid - UID_BASE ))
}

slot_in_range() { [ -n "$1" ] && (( $1 >= 0 && $1 <= MAX_SLOTS )); }

# Set SLOT, ROS_DOMAIN_ID and the port variables for the current user.
# shellcheck disable=SC2034  # used by the scripts that source this file
require_slot() {
    is_registered "${ME}" || die "user '${ME}' is not registered. Ask the admin to run:  sudo isaac-lab-admin add-user ${ME}"
    SLOT="$(uid_slot "${ME}")"
    slot_in_range "${SLOT}" || die "your UID $(id -u) gives slot ${SLOT}, outside 0..${MAX_SLOTS}. Ask the admin to adjust UID_BASE in ${ISAAC_LAB_CONF}."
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
#
# Shared memory: each user gets their own /dev/shm/isaac-lab-<uid>, mounted as
# /dev/shm in all of THEIR containers. Isaac Sim and ROS of the same user can
# still use shared memory together (Fast DDS SHM transport), but users never
# collide: Isaac Sim creates fixed-name segments that another user's instance
# can't open (with --ipc=host they all shared the server's /dev/shm).
# shellcheck disable=SC2034  # USER_ARGS is used by the sourcing script
user_container_args() {
    local shm_dir
    shm_dir="/dev/shm/isaac-lab-$(id -u)"
    mkdir -p "${shm_dir}" && chmod 700 "${shm_dir}"
    USER_ARGS=(
        --network host
        -v "${shm_dir}:/dev/shm"
        -u "$(id -u):$(id -g)"
        -v /etc/passwd:/etc/passwd:ro
        -v /etc/group:/etc/group:ro
        -v /etc/localtime:/etc/localtime:ro
        -v "${HOME}:${HOME}"
        -e HOME="${HOME}"
        -e USER="${ME}"
        -e ROS_DOMAIN_ID="${ROS_DOMAIN_ID}"
        -e RMW_IMPLEMENTATION="${RMW_IMPLEMENTATION}"
        -e ROS_AUTOMATIC_DISCOVERY_RANGE="${ROS_DISCOVERY_RANGE}"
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
