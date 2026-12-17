# Site-wide extras for the shared ROS image

Everything here is baked into `isaac-lab/ros:<distro>` for **all** students.
Edit the files for your distro, then rebuild:

```bash
sudo isaac-lab-admin build-ros
```

Students then pick up the new image with `ros2-shell restart`.

| File                         | What goes in it                                   |
|------------------------------|---------------------------------------------------|
| `<distro>/apt-packages.txt`  | apt / released ROS packages, one per line         |
| `<distro>/requirements.txt`  | pip packages (installed system-wide in the image) |
| `<distro>/ppa-list.txt`      | extra PPAs needed by the apt packages             |

Blank lines and `#` comments are ignored; missing or empty files are skipped.

Packages only one student needs belong in **their** personal image
(`~/.isaac-lab/ros/`, built with `ros2-shell build`) or their workspace
(`~/ros2_ws/src`), not here.
