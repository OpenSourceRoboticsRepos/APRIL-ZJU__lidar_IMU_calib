---
venue: IROS
year: 2020
repo: APRIL-ZJU__lidar_IMU_calib
url: https://github.com/APRIL-ZJU/lidar_IMU_calib
commit: 4c75b8d
paper: Targetless Calibration of LiDAR-IMU System Based on Continuous-time Batch Estimation
languages: C++
ros: ROS 1 Melodic
upstream_docker: none
replication_files: CLAUDE.md, Dockerfile, .dockerignore, docker/headless_calib.cpp, docker/headless.cmake, docker/licalib_headless.launch, docker/run_demo.sh, docker/fetch_data.sh
base_image: ros:melodic-ros-base-bionic
gpu_required: "no"
data: downloaded Garage-01.bag from authors' Google Drive (63 MB, baked into image at build time)
demo: headless full LI-Calib pipeline (init, association, batch opt, 7 refinements, time-offset refinement, map save) on Garage-01 VLP-16 + /imu1/data_sync
run_command: docker build --progress=plain -t osrr/april-zju__lidar_imu_calib:demo . && docker run --rm --name osrr_licalib osrr/april-zju__lidar_imu_calib:demo
result: success
result_detail: "Garage-01 (297 scans, 11982 IMU samples): all 9 Ceres solves converged, LiDAR residual 0.0146->0.0074 m, p_IinL=(0.001,-0.110,-0.147) m, euler_ItoL=(0.12,-0.28,-90.89) deg, time offset 5.8 ms, |g|=9.79; RESULT: PASS in ~2 min"
fixes: submodules (Kontiki, Pangolin) cloned at pinned commits; Ceres 1.14.0 built from source with CMake 3.10 syntax; added undeclared ros-melodic-angles; flann/ext lz4.h clash with roslz4 fixed by symlinking system lz4 headers; headless driver executable (no Pangolin window) appended to in-image CMakeLists copy
image_size: 2.39 GB
build_minutes: 12
work_minutes: 40
date: "2026-12-05"
---

## Summary

LI-Calib builds in a ROS Melodic / Ubuntu 18.04 image with Ceres 1.14.0, Kontiki and Pangolin at the submodule commits, and the ndt_omp version pinned. The upstream tool is a Pangolin GUI. Its `show_ui:=false` path runs the whole pipeline, but it still enters the rendering loop afterwards. To avoid that, a small headless driver (`docker/headless_calib.cpp`) subclasses the GUI-independent `CalibrHelper` and runs the same sequence. I tested it on the authors' Garage-01 bag. The calibration converged to a plausible extrinsic (about -90.9 deg yaw, 0.18 m lever arm, 5.8 ms time offset) and wrote the CSV and PCD maps. Result: PASS.

## Repository

- ROS 1 catkin package `li_calib`, C++14. Dependencies: Ceres, Eigen, PCL/pcl_ros, velodyne_msgs, Kontiki (header-only continuous-time B-spline, submodule), Pangolin (GUI, submodule), and ndt_omp (separate catkin package from `depend_pack.rosinstall`).
- Entry point `test/li_calib_gui.cpp`: `CalibInterface` (Pangolin) derives from `CalibrHelper` (`src/ui/calib_helper.cpp`), which runs Initialization, DataAssociation, BatchOptimization and Refinement, then saves the calibration result and the map.
- Data: 10 rosbags (Court-01..05, Garage-01..05, about 60 MB each) on Google Drive, each with 3 IMUs and a VLP-16. The ground-truth extrinsic is not distributed.
- Submodule folders are empty in the checkout. There is no Dockerfile.

## Steps

1. Read the README, CMakeLists.txt, launch file, calib.sh and the UI/helper sources. `CalibrHelper` has no GUI dependency, so a headless driver only needs to subclass it (its state is protected).
2. Listed the Google Drive folder with gdown (`--json`). Garage-01.bag is 63 MB. A direct `drive.usercontent.google.com/download?...&confirm=t` curl works, giving an identical md5 (32710135...), so the bag is fetched at build time with `docker/fetch_data.sh`.
3. Wrote the Dockerfile: `ros:melodic-ros-base-bionic`, Ceres 1.14.0 from source, Kontiki 909a1fc, Pangolin 86eb497 (built into `thirdparty/build-pangolin` as the CMakeLists expects), ndt_omp 8f51f7b, then `catkin_make`.
4. Build 1 failed: `cmake -S/-B` and `cmake --install` are not available in bionic's CMake 3.10. Switched to mkdir/cd plus `make install`.
5. Build 2 failed: `vlp_common.h: fatal error: angles/angles.h: No such file`. `angles` is not declared in package.xml. Added `ros-melodic-angles`.
6. Build 3 failed: `/usr/include/flann/ext/lz4.h: error: conflicting declaration 'typedef struct LZ4_stream_t LZ4_stream_t'`. This is the known Melodic flann vs roslz4 clash. Replaced the flann lz4.h/lz4hc.h with symlinks to the system lz4 headers.
7. Build 4 succeeded. The first run failed because roslaunch found two `licalib_headless.launch` files in the package (a copy in launch/ and the original in docker/). `run_demo.sh` now uses the full path to `docker/licalib_headless.launch`.
8. Rebuilt and ran. The demo passed and the container exited with code 0.

## Result

```
[demo] IMU samples: 11982, LiDAR scans: 297
[Initialization] Done. Euler_ItoL initial degree:  0.41866  -2.0272 -87.8382
================ Iteration 0 ==================
Ceres Solver Report: Iterations: 15, Initial cost: 3.403900e+07, Final cost: 2.482189e+04, Termination: CONVERGENCE
[LiDAR] Error size, average: 25506; 0.0146136
...
================ Iteration 8 ==================
Surfel point number: 35203
Ceres Solver Report: Iterations: 12, Initial cost: 2.452227e+04, Final cost: 2.419444e+04, Termination: CONVERGENCE
[LiDAR] Error size, average: 35203; 0.0074203
P_IinL      : 0.00114958  -0.110286  -0.146717
euler_ItoL  : 0.123122 -0.28367 -90.8864
time offset : 0.00578083
Save NDT target map to /data/Garage-01/NDT_target_map.pcd; size: 432902
Save surfel map to /data/Garage-01/surfel_map.pcd; size: 3640939
Save refined map to /data/Garage-01/refined_map.pcd; size: 8667648
[demo] p_IinL [m]         : 0.00114958  -0.110286  -0.146717
[demo] euler_ItoL [deg]   : 0.123122 -0.28367 -90.8864
[demo] time_offset [s]    : 0.00578083
[demo] gravity            : 0.718476 -2.33961  9.47914 (|g|=9.79)
[demo] surfel points      : 35203
[demo] RESULT: PASS
```

Run time is about 2 minutes on CPU (single-threaded except NDT/OpenMP).

## How to reproduce

```bash
git clone --recurse-submodules -b osrr-replication https://github.com/OpenSourceRoboticsRepos/APRIL-ZJU__lidar_IMU_calib.git
cd APRIL-ZJU__lidar_IMU_calib
docker build --progress=plain -t osrr/april-zju__lidar_imu_calib:demo .
docker run --rm --name osrr_licalib osrr/april-zju__lidar_imu_calib:demo
# other bag / IMU: -v /bags:/bags -e BAG=/bags/Court-01.bag -e NDT_RES=1.0 -e IMU_TOPIC=/imu2/data_sync
```

The ROS master runs inside the container on port 11379 (`roslaunch -p 11379`).

## Limitations / notes

- PASS checks that every step finished, that the values are finite, that |p_IinL| < 1 m and that |g| is within 0.5 of 9.8. The dataset has no ground-truth extrinsic, so accuracy was not checked against the paper's numbers. The result is still physically plausible: about a -90 deg yaw mount and a 0.18 m lever arm, and it is close to the hand-eye initial rotation (-87.8 deg).
- Only Garage-01 with imu1 was run. The paper evaluates 10 bags x 3 IMUs with repeatability statistics.
- The headless executable is an extra target appended to the in-image copy of CMakeLists.txt. Upstream files are unchanged. The original GUI binary `li_calib_gui` is also built and can be used with X11 (see the Dockerfile header).
- The upstream `show_ui:=false` path would also run the pipeline, but it then enters the Pangolin `renderingLoop()` with no window, which is why I used the separate driver.
- No GPU is used, and no CPU/GPU split applies.
