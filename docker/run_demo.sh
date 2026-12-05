#!/usr/bin/env bash
# Headless LI-Calib demo: calibrate VLP-16 <-> IMU on a Garage/Court bag.
# Env: BAG (default /data/Garage-01.bag), IMU_TOPIC (/imu1/data_sync),
#      NDT_RES (0.5 indoor / 1.0 outdoor), N_REFINE (7), ROS_PORT (11379)
set -o pipefail
source /root/catkin_ws/devel/setup.bash
BAG=${BAG:-/data/Garage-01.bag}
IMU_TOPIC=${IMU_TOPIC:-/imu1/data_sync}
NDT_RES=${NDT_RES:-0.5}
N_REFINE=${N_REFINE:-7}
ROS_PORT=${ROS_PORT:-11379}
export ROS_MASTER_URI=http://localhost:${ROS_PORT}
export ROS_HOME=/tmp/ros
if [ ! -f "$BAG" ]; then
  echo "[demo] bag $BAG not found"; echo "[demo] RESULT: FAIL"; exit 1
fi
echo "[demo] bag=$BAG imu=$IMU_TOPIC ndt=$NDT_RES refine=$N_REFINE"
roslaunch -p "$ROS_PORT" /root/catkin_ws/src/lidar_IMU_calib/docker/licalib_headless.launch \
  path_bag:="$BAG" topic_imu:="$IMU_TOPIC" ndtResolution:="$NDT_RES" n_refine:="$N_REFINE" 2>&1 | tee /tmp/demo.log
grep -q "\[demo\] RESULT: PASS" /tmp/demo.log && exit 0 || { grep -q "RESULT:" /tmp/demo.log || echo "[demo] RESULT: FAIL"; exit 1; }
