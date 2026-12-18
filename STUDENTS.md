# Using Isaac Sim and ROS 2 on the GPU server

The server runs Isaac Sim 6.0.1 and ROS 2 Jazzy for you in containers. You
don't install either of them. You use two commands:

| Command | What it does |
|---|---|
| `isaac-sim start` | starts *your* Isaac Sim, which you view from your own PC |
| `ros2-shell` | opens a ROS 2 terminal (run it again for more terminals) |

Your home folder looks the same everywhere: in Isaac Sim, in ROS terminals and
on the server. Save scenes, scripts, code and recordings anywhere in your home.

## One-time setup

1. **Get an account.** Ask the admin to register you. Then **log out completely
   and back in once**. In RDP, use *Log Out* from the menu; just closing the
   window doesn't count.
2. **Install the viewer on your PC.** Download the *Isaac Sim WebRTC Streaming
   Client 2.0.0* for your OS from the
   [Isaac Sim 6.0.1 download page](https://docs.isaacsim.omniverse.nvidia.com/6.0.1/installation/download.html).
3. **Check your settings.** Log in to the server over SSH or RDP and run:
   ```bash
   isaac-sim info
   ```
   This shows the server address and your personal **signal** and **stream**
   ports. You'll type these into the WebRTC client.

## Running Isaac Sim

```bash
isaac-sim start
```

Wait until it says **ready**. The first time takes 10+ minutes while it compiles
shaders, and later starts are much faster. Then, in the WebRTC client on your
PC, enter the server, signal port and stream port, and click **Connect**. You
get the full Isaac Sim window.

- **Opening your files:** Use *File > Open*, then type a path in your home,
  for example `/home/<you>/scenes/hospital.usd`. If a scene references other
  files such as textures or sub-USDs, keep them in the same folder.
- **Stopping:** Use *File > Exit* in Isaac Sim, or run `isaac-sim stop`.
  **Please stop it when you're done.** The GPU is shared, and an idle Isaac
  Sim still holds GPU memory.
- **Status and logs:** `isaac-sim status` and `isaac-sim logs -f`. Full logs
  are in `~/.nvidia-omniverse/logs/Kit/`.
- **Standalone Python scripts:** Run `isaac-sim python my_script.py` from the
  folder the script is in.
- **Extra Python packages for Isaac Sim:**
  `isaac-sim python -m pip install --user <package>`. These are kept separate
  from your ROS Python packages.

> **Avoid:** dragging NavMesh sliders on big scenes such as the hospital. Each
> step of the drag rebuilds the NavMesh and can crash Isaac Sim. Type the value
> in instead.

## Running ROS 2

```bash
ros2-shell
```

This opens a terminal with ROS 2 Jazzy ready to use. The prompt starts with
`(ros2-jazzy)`. Run `ros2-shell` again in other terminals for more ROS
terminals; they all share your one ROS container.

Your ROS container and your Isaac Sim automatically share a private
`ROS_DOMAIN_ID` (it comes from your user ID, so it's always the same), so you
see your own simulation's topics and not other students'. ROS 2 here only
talks to things on this server, not to other machines in the lab. Once you
press *Play* in Isaac Sim with a ROS 2 graph, try:

```bash
ros2 topic list
```

### Your workspace

Your workspace is `~/ros2_ws`. These commands work from any folder:

| | |
|---|---|
| `cw` | go to the workspace |
| `cb` | build the whole workspace |
| `cbp <pkg>` | build just one package |
| `ct` | run tests |

Put packages in `~/ros2_ws/src`. The workspace is sourced automatically in new
ROS terminals. To use a different folder, add `export ROS_WS=~/my_ws` to your
`~/.bashrc`.

### Recording data

```bash
mkdir -p ~/bags
ros2 bag record -a -o ~/bags/run1          # inside a ros2-shell terminal
# or, without opening a shell:
ros2-shell run ros2 bag record -a -o ~/bags/run1
```

### RViz and other GUI tools

Log in with **RDP**, open a terminal *in the RDP desktop*, run `ros2-shell`,
then run `rviz2`. The window appears on the RDP desktop. Over plain SSH, stick
to command-line tools.

### Editing code with VS Code

Use the **Remote - SSH** extension to open your home folder on the server, and
edit as usual. Run `ros2-shell` in VS Code's terminal to build and run.

### Installing packages

Everyone starts from the same shared ROS image. You can add to it in several
ways:

| What you need | How | Kept? |
|---|---|---|
| ROS packages from source | clone into `~/ros2_ws/src`, then `cb` | yes |
| pip package, quick | `pip install --user <pkg>` inside `ros2-shell` | yes (in your home) |
| apt / ROS / pip packages, properly | your **personal image** (below) | yes |
| just trying an apt package out | `ros2-shell root`, then `apt install …` | until `ros2-shell restart` |

#### Your personal image

```bash
ros2-shell build        # first time: creates ~/.isaac-lab/ros/ with example files
```

Add packages to `~/.isaac-lab/ros/apt-packages.txt` (apt and `ros-jazzy-…`
packages) and/or `requirements.txt` (pip), one per line. Then:

```bash
ros2-shell build        # builds your image: the shared one plus your packages
ros2-shell restart      # switches your ROS container to it
```

From then on, `ros2-shell` uses your personal image automatically.
`ros2-shell status` shows which image you're on. If the admin updates the
shared image, `ros2-shell` tells you to run `ros2-shell build` again so your
packages sit on top of the new version.

- **To go back to the shared image:** `ros2-shell reset-image`, then
  `ros2-shell restart`. Your package lists are kept.
- **For full control:** put your own `Dockerfile` in `~/.isaac-lab/ros/`. See
  the `README.txt` there.
- **Share useful packages:** if something would help everyone, ask the admin
  to add it to the shared image instead.

## Cheat sheet

```
isaac-sim start | stop | status | info | logs -f | python <script> | shell
ros2-shell | run <cmd> | status | restart | stop | build | reset-image
```

If something is stuck, `isaac-sim stop` and `ros2-shell restart` fix most
problems.
