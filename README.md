# Isaac Lab server (admin guide)

Multi-student Isaac Sim 6.0.1 + ROS 2 Jazzy setup for one shared GPU server,
built on Docker. Each student gets:

- **`isaac-sim start`**: their own headless Isaac Sim container. They view and
  control it with the Isaac Sim WebRTC Streaming Client on their own PC.
- **`ros2-shell`**: their own ROS 2 Jazzy container, with a terminal that works
  over SSH or RDP. RViz and rqt open on their RDP desktop.
- Their **home folder mounted at the same path** in both containers. A file at
  `/home/alice/scenes/lab.usd` has that same path in Isaac Sim, ROS and on the
  host, just like a normal desktop install.
- Their own **slot**, worked out from their UID (`UID - UID_BASE`), which gives
  them a private `ROS_DOMAIN_ID` and streaming ports. Several students can run
  at once without seeing each other's topics or clashing on ports, and a
  student always gets the same slot.

```
            student's PC                              GPU server (10.231.8.1)
 ┌──────────────────────────┐          ┌───────────────────────────────────────────────┐
 │ WebRTC client ───────────┼─ 492NN ─►│ isaac-sim-alice  (Isaac Sim, GPU, slot NN) ─┐ │
 │                          │  482NN   │                                             │ │ ROS_DOMAIN_ID=NN
 │ RDP / SSH / VS Code ─────┼─────────►│ ros2-alice       (ROS 2 Jazzy, RViz, bags) ─┘ │
 └──────────────────────────┘          │ both: --network host, run as alice, ~ mounted │
                                       └───────────────────────────────────────────────┘
```

## Layout

```
bin/isaac-sim          student command: start/stop/logs/python/shell for Isaac Sim
bin/ros2-shell         student command: ROS 2 terminals, `run`, restart
bin/isaac-lab-admin    admin command: add/remove students, status, build images
lib/common.sh          shared helpers (config, slots, container args)
config/isaac-lab.conf  default site config → installed to /etc/isaac-lab/
ros/Dockerfile         shared ROS image (osrf/ros:jazzy-desktop + tools)
ros/install-extras.sh  installs apt/pip/PPA lists (shared image and personal images)
ros/extras/jazzy/      apt/pip/PPA lists baked into the ROS image (edit these)
install.sh             installs everything to /opt/isaac-lab
STUDENTS.md            the guide to hand to students
```

## Install

Prerequisites, which you already have on this server: the NVIDIA driver with
graphics libraries (`libnvidia-gl`, `libnvidia-encode`), Docker, and the NVIDIA
Container Toolkit.

```bash
git clone <this repo> ~/isaac-lab-server   # or copy the folder over
cd ~/isaac-lab-server
sudo ./install.sh                           # pulls Isaac Sim, builds the ROS image
```

This puts the tools in `/opt/isaac-lab`, links the three commands into
`/usr/local/bin`, and creates `/etc/isaac-lab/isaac-lab.conf` (site settings)
and `/etc/isaac-lab/users` (the student registry). Re-running it updates the
scripts and keeps your config, registry and `ros/extras` edits.

## Test as yourself first

```bash
sudo isaac-lab-admin add-user deviceadm
# log out completely and back in (RDP: Log Out, not just close the window)
isaac-sim start       # wait for "ready", then connect with the WebRTC client
ros2-shell            # in another terminal: ros2 topic list
```

Isaac Sim runs as the student's own UID, so files it writes belong to them.
The image's install folder `/isaac-sim` is only open to its own group (GID
1234), so containers are started with `--group-add 1234` (`ISAAC_IMAGE_GID` in
the config; check it if a future image changes ownership). If Isaac Sim
crashes, its container is kept until the next start, so `isaac-sim logs 300`
shows what happened.

## Add students

Create accounts the usual way first, with the UIDs that match your other lab
machines. `add-user` only registers an existing account: it never creates
users or changes UIDs.

```bash
sudo isaac-lab-admin add-user alice    # registers alice, adds her to the docker group
isaac-lab-admin list                   # everyone's UID, slot, ROS domain and ports
```

A user's slot is `UID - UID_BASE` (default `UID_BASE=1000`), and it must come
out between 0 and `MAX_SLOTS` (101, the highest safe `ROS_DOMAIN_ID` on Linux).
So with the default, UIDs 1000–1101 work: UID 1005 gets slot 5,
`ROS_DOMAIN_ID=5`, signal port 49205 and stream port 48205. If your lab's UIDs
are in another range, such as 20000+, set `UID_BASE` in
`/etc/isaac-lab/isaac-lab.conf` so they fit. `add-user` refuses accounts whose
UID falls outside the range.

Students must log out and back in once after being added.

`sudo isaac-lab-admin remove-user alice` unregisters a student, stops their
containers and removes them from the `docker` group.

> **About the `docker` group:** membership is effectively root on this
> machine. A student *could* deliberately mount `/` into a container and change
> the host. Everyday mistakes stay inside their containers or their home
> folder. You accepted this trade-off; rootless Docker is the upgrade path if
> it becomes a concern.

## Firewall

Slot N uses signal port `49200+N/tcp` and stream port `48200+N/udp`. If ufw is
active, run this to print the rules for the full slot range:

```bash
isaac-lab-admin firewall 10.231.0.0/16
```

The server looks like a Proxmox VM, so check that the Proxmox firewall (if
enabled) allows the same ranges.

## Day-to-day

| Task | Command |
|---|---|
| Who is running what, and GPU memory per user | `isaac-lab-admin status` |
| Add apt/pip packages to the ROS image for everyone | edit `/opt/isaac-lab/ros/extras/jazzy/*.txt`, then `sudo isaac-lab-admin build-ros` |
| Rebuild students' personal images after that | `sudo isaac-lab-admin rebuild-personal` (or they run `ros2-shell build`) |
| Upgrade Isaac Sim | set `ISAAC_IMAGE` in `/etc/isaac-lab/isaac-lab.conf`, then `sudo isaac-lab-admin pull-isaac` |
| Cap CPU/RAM per Isaac Sim | `ISAAC_CPUS` / `ISAAC_MEMORY` in the config |
| Check for GPU faults | `sudo journalctl -k -b \| grep -i xid` |

Students pick up a rebuilt ROS image with `ros2-shell restart`. `ros2-shell`
reminds them when their container is out of date.

### Personal ROS images

Students who need their own apt or pip packages can run `ros2-shell build`.
It builds `isaac-lab/ros-jazzy-user:<user>` from the package lists in their
`~/.isaac-lab/ros/` folder, as a small layer on top of the shared image, and
`ros2-shell` then uses that image for them automatically. A student can also
supply their own `Dockerfile` there (it must start `ARG BASE` / `FROM ${BASE}`).

- **Disk:** the base layers are shared. Each personal image only adds the size
  of its extra packages. `isaac-lab-admin status` lists personal images and
  their sizes.
- **After `build-ros`:** students' personal images still sit on the old shared
  image. `build-ros` lists who is affected, and `ros2-shell` warns them.
  `sudo isaac-lab-admin rebuild-personal` rebuilds them all, running as each
  student.
- **`remove-user`** also deletes the student's personal image.
- **Unused images:** `docker image prune` reclaims space from old shared
  images that no personal image uses any more.

## Settings worth knowing (`/etc/isaac-lab/isaac-lab.conf`)

- `RMW_IMPLEMENTATION`: used by both Isaac Sim's ROS 2 bridge and the ROS
  container, so they always match. Defaults to Fast DDS. Each user's
  containers share a private `/dev/shm/isaac-lab-<uid>`, so Fast DDS
  shared-memory transport works between their Isaac Sim and ROS containers,
  without clashing with other users' Isaac Sim instances.
- `ROS_DISCOVERY_RANGE=LOCALHOST`: sets `ROS_AUTOMATIC_DISCOVERY_RANGE` in every
  container the kit starts, so ROS 2 only finds nodes on this server. Containers
  use host networking, so they all still see each other (same domain), but
  other machines on the LAN don't. Set it to `SUBNET` to allow LAN traffic.
  Containers you start yourself outside the kit need the same variable (and
  `network_mode: host`) to behave the same way.
- `UID_BASE` / `MAX_SLOTS`: how UIDs map to slots (see *Add students*).
- `ROS_GPU=1`: gives ROS containers the GPU, for CUDA nodes. RViz over RDP
  doesn't need it.
- `ISAAC_START_TIMEOUT`: how long `isaac-sim start` waits. The first start per
  student compiles shaders into their own cache, which takes 10+ minutes. Later
  starts are much faster.

## Known limits

- **GPU sharing:** GPU memory can't be capped. How much each Isaac Sim instance
  uses depends heavily on the scene, so the 96 GB card fits several students
  but large scenes add up quickly. Use `isaac-lab-admin status` to see usage.
- **One viewer per instance:** Each Isaac Sim instance accepts one streaming
  client at a time.
- **Asset cache:** The Hub asset cache is per student (`~/.cache/ov/hub`). The
  `OmniHub … failed to launch` warnings seen earlier mean assets are
  re-downloaded every time. That's slower, but it works.
- **Custom ROS messages in Isaac Sim:** Isaac Sim uses its own internal Jazzy
  libraries, which only cover standard message types. A workspace with custom
  interfaces must be built with Python 3.12, which the Jazzy container uses,
  and sourced inside Isaac Sim (`isaac-sim shell`). See the Isaac Sim docs,
  "ROS 2 Installation (Default)".
