# shellcheck shell=bash
# ==============================================================================
# ROS environment for every ros2-shell session (interactive or `ros2-shell run`).
# Sources ROS and, if it has been built, the student's workspace overlay.
# ==============================================================================
# The ROS setup scripts reference unset variables, so relax `set -u` while sourcing.
case $- in *u*) _isaac_lab_had_u=1; set +u ;; esac

# shellcheck disable=SC1090
source "/opt/ros/${ROS_DISTRO}/setup.bash"

# Students can point ROS_WS somewhere else in their ~/.bashrc.
export ROS_WS="${ROS_WS:-${HOME}/${ROS_WS_DEFAULT:-ros2_ws}}"
if [ -f "${ROS_WS}/install/local_setup.bash" ]; then
    # shellcheck disable=SC1091
    source "${ROS_WS}/install/local_setup.bash"
fi

[ -f /usr/share/colcon_argcomplete/hook/colcon-argcomplete.bash ] && \
    source /usr/share/colcon_argcomplete/hook/colcon-argcomplete.bash

if [ -n "${XDG_RUNTIME_DIR:-}" ]; then
    mkdir -p "${XDG_RUNTIME_DIR}" 2>/dev/null && chmod 0700 "${XDG_RUNTIME_DIR}" 2>/dev/null
fi

[ -n "${_isaac_lab_had_u:-}" ] && set -u
unset _isaac_lab_had_u
true
