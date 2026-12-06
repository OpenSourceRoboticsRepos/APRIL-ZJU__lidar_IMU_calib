# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

**LI-Calib** (IROS 2020, "Targetless Calibration of LiDAR-IMU System Based on Continuous-time Batch Estimation"): estimates the 6-DoF extrinsic transform and the time offset between a Velodyne VLP-16 and an IMU, with no target. The IMU trajectory is a continuous-time B-spline (Kontiki); IMU residuals and LiDAR point-to-surfel distances are minimised jointly with Ceres. ROS 1 catkin package `li_calib` (tested by the authors on Kinetic/Melodic), C++14.

## Build

Upstream (catkin workspace, see README):

```bash
cd ~/catkin_ws/src && git clone https://github.com/APRIL-ZJU/lidar_IMU_calib
wstool init && wstool merge lidar_IMU_calib/depend_pack.rosinstall && wstool update   # ndt_omp
cd lidar_IMU_calib && ./build_submodules.sh        # fetches Kontiki + Pangolin, builds thirdparty/build-pangolin
cd ../.. && catkin_make
```

Dependencies: ROS (pcl_ros, velodyne_msgs, tf, rosbag), Ceres 1.14, Eigen3, Boost, OpenMP, Pangolin (GUI), Kontiki (header-only, submodule), `ndt_omp` (separate catkin package, APRIL-ZJU fork).

## Run

```bash
./calib.sh   # loops over bags/IMU topics and calls: roslaunch li_calib licalib_gui.launch path_bag:=... topic_imu:=... show_ui:=true
```

Launch params (`launch/licalib_gui.launch`): `topic_imu`, `path_bag`, `bag_start` [s], `bag_durr` [s] (data used), `scan4map` [s] (scans used for the NDT map), `ndtResolution` (0.5 indoor / 1.0 outdoor), `time_offset_padding`, `show_ui`. In the GUI the user presses Initialization -> DataAssociation -> BatchOptimization -> Refinement (repeat) -> SaveMap. With `show_ui:=false` the constructor of `CalibInterface` runs that sequence automatically (7 refinements + 1 with time offset), but then still enters the Pangolin `renderingLoop()`.

Outputs go to a folder next to the bag named after the bag stem: `calib_result.csv` (one row per iteration: p_IinL, q_ItoL, time_offset, gravity, biases), `NDT_target_map.pcd`, `surfel_map.pcd`, `refined_map.pcd`.

Data: 10 bags (Court-01..05 outdoor, Garage-01..05 indoor, ~60 MB each) on the authors' Google Drive; topics `/imu{1,2,3}/data[_sync]`, `/velodyne_packets` (VelodyneScan, unpacked in `include/utils/vlp_common.h`). Only VLP_16 is supported.

## Architecture

- `test/li_calib_gui.cpp` - `main`: `CalibInterface(nh).renderingLoop()`.
- `src/ui/calib_ui.cpp` (`CalibInterface : CalibrHelper`) - Pangolin GUI, buttons bound to the helper steps.
- `src/ui/calib_helper.cpp` (`CalibrHelper`) - pipeline driver independent of the GUI: reads params, loads bag (`IO::LioDataset`, `include/utils/dataset_reader.h`), `Initialization()` (gyro-only SO3 spline + hand-eye rotation from NDT LiDAR odometry, `InertialInitializer`), `DataAssociation()` (NDT map from first `scan4map` s, undistort scans, point-to-surfel association `SurfelAssociation`), `BatchOptimization()`/`Refinement()` (`TrajectoryManager::trajInitFromSurfel`, Kontiki SplitTrajectory + Ceres), `saveCalibResult()`, `saveMap()`.
- `src/core/` - `trajectory_manager`, `inertial_initializer`, `lidar_odometry` (ndt_omp), `surfel_association`; `include/core/scan_undistortion.h`, `calibration.hpp` (CalibParamManager) header-only.

## Docker (replication)

Files added for replication (untracked): `Dockerfile`, `.dockerignore`, `docker/`.

- `Dockerfile` - `ros:melodic-ros-base-bionic`, Ceres 1.14.0 from source, Kontiki/Pangolin at the submodule commits, ndt_omp pinned, `catkin_make`; downloads `Garage-01.bag` (63 MB) into `/data` at build time (`docker/fetch_data.sh`).
- `docker/headless_calib.cpp` + `docker/headless.cmake` - extra executable `li_calib_headless` (appended to the in-image copy of `CMakeLists.txt`) that subclasses `CalibrHelper` and runs the full `show_ui:=false` sequence with no Pangolin window, prints the final extrinsics and `[demo] RESULT: PASS|FAIL`.
- `docker/licalib_headless.launch`, `docker/run_demo.sh` - default CMD; env `BAG`, `IMU_TOPIC`, `NDT_RES`, `N_REFINE`, ROS master port 11379.

```bash
docker build --progress=plain -t osrr/april-zju__lidar_imu_calib:demo .
docker run --rm --name osrr_licalib osrr/april-zju__lidar_imu_calib:demo
```

<!-- osrr-prebuilt-image -->
- Prebuilt image (instead of building): the fork's GitHub Actions workflow (`.github/workflows/osrr-docker.yml`)
  builds this Dockerfile on every push to `osrr-replication` and publishes it as a public package (linux/amd64):
  `docker pull ghcr.io/opensourceroboticsrepos/april-zju__lidar_imu_calib:demo`
  `docker tag ghcr.io/opensourceroboticsrepos/april-zju__lidar_imu_calib:demo osrr/april-zju__lidar_imu_calib:demo`
  then use the same `docker run` command as above. The demo itself still runs locally (data/GPU as noted above).
