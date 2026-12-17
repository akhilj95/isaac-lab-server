# syntax=docker/dockerfile:1.6
# ==============================================================================
# Shared ROS 2 image for all students on the Isaac Sim server.
# Built once by the admin (sudo isaac-lab-admin build-ros). Students never
# build it: they run it as themselves with their home folder mounted, so there
# is no user baked in here (the host's /etc/passwd is mounted at run time).
#
# To add packages for everyone, edit extras/<distro>/*.txt, not this file.
# ==============================================================================
ARG ROS_DISTRO=jazzy
FROM osrf/ros:${ROS_DISTRO}-desktop

ARG ROS_DISTRO
ARG DEBIAN_FRONTEND=noninteractive

# ---------- 1. Dev tooling, both DDS implementations, rosbag2 MCAP ----------
RUN apt-get update && apt-get install -y --no-install-recommends \
        ros-${ROS_DISTRO}-rmw-fastrtps-cpp \
        ros-${ROS_DISTRO}-rmw-cyclonedds-cpp \
        ros-${ROS_DISTRO}-rosbag2-storage-mcap \
        build-essential cmake gdb \
        clang clang-format clangd \
        git wget curl nano vim tmux less htop \
        iputils-ping iproute2 xauth \
        python3-pip python3-venv \
        python3-colcon-common-extensions \
        python3-rosdep python3-vcstool python3-pytest \
        libgl1 libgl1-mesa-dri libglx-mesa0 libegl-mesa0 libglu1-mesa mesa-utils \
        libxkbcommon-x11-0 libxcb-cursor0 \
    && rm -rf /var/lib/apt/lists/*

RUN rosdep init 2>/dev/null || true

# ---------- 2. Site extras (declarative; see extras/README.md) ----------
# The same helper is used by students' personal images (ros2-shell build).
COPY install-extras.sh /usr/local/bin/isaac-lab-install-extras
RUN chmod 0755 /usr/local/bin/isaac-lab-install-extras
COPY extras /tmp/extras
RUN isaac-lab-install-extras "/tmp/extras/${ROS_DISTRO}" && rm -rf /tmp/extras

# ---------- 3. Shell setup used by ros2-shell ----------
COPY env.sh  /etc/isaac-lab-ros/env.sh
COPY bashrc  /etc/isaac-lab-ros/bashrc
RUN chmod 0644 /etc/isaac-lab-ros/env.sh /etc/isaac-lab-ros/bashrc

# The container just idles; students attach shells with `ros2-shell`.
CMD ["sleep", "infinity"]
