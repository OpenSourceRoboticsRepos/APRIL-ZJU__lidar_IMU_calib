# LI-Calib (IROS 2020) - Targetless LiDAR-IMU calibration, replication image.
#
# Build (from the repo root):
#   docker build --progress=plain -t osrr/april-zju__lidar_imu_calib:demo .
# Run the headless demo (Garage-01.bag, VLP-16 + /imu1/data_sync, baked into the image):
#   docker run --rm --name osrr_licalib osrr/april-zju__lidar_imu_calib:demo
# Other bags / IMUs (download more from the authors' Drive folder, mount them):
#   docker run --rm --name osrr_licalib -v /path/to/bags:/bags \
#     -e BAG=/bags/Court-01.bag -e NDT_RES=1.0 -e IMU_TOPIC=/imu2/data_sync \
#     osrr/april-zju__lidar_imu_calib:demo
# Original Pangolin GUI (needs X11):
#   xhost +local:; docker run --rm -it --name osrr_licalib -e DISPLAY -v /tmp/.X11-unix:/tmp/.X11-unix \
#     osrr/april-zju__lidar_imu_calib:demo bash -c 'source devel/setup.bash && \
#     roslaunch -p 11379 li_calib licalib_gui.launch path_bag:=/data/Garage-01.bag topic_imu:=/imu1/data_sync show_ui:=true'
#
# Pinned: ROS Melodic / Ubuntu 18.04 (tested by authors), Ceres 1.14.0 (README),
# Kontiki 909a1fc and Pangolin 86eb497 (submodule commits), ndt_omp 8f51f7b.
FROM ros:melodic-ros-base-bionic

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      git curl build-essential cmake ca-certificates \
      libgoogle-glog-dev libgflags-dev libatlas-base-dev libsuitesparse-dev libeigen3-dev \
      libglew-dev libgl1-mesa-dev libegl1-mesa-dev libxkbcommon-dev wayland-protocols \
      ros-melodic-pcl-ros ros-melodic-velodyne-msgs ros-melodic-tf ros-melodic-rosbag \
      ros-melodic-roslaunch \
    && rm -rf /var/lib/apt/lists/*

# Ceres 1.14.0
RUN git clone --depth 1 -b 1.14.0 https://github.com/ceres-solver/ceres-solver.git /tmp/ceres \
 && mkdir /tmp/ceres/build && cd /tmp/ceres/build \
 && cmake .. -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=OFF -DBUILD_EXAMPLES=OFF -DBUILD_BENCHMARKS=OFF \
 && make -j"$(nproc)" install && cd / \
 && rm -rf /tmp/ceres

WORKDIR /root/catkin_ws
COPY . src/lidar_IMU_calib
RUN cd src/lidar_IMU_calib/thirdparty \
 && rm -rf Kontiki Pangolin \
 && git clone https://github.com/APRIL-ZJU/Kontiki.git && git -C Kontiki checkout 909a1fc1be0edffc4aec13b78802a4cc9a3a2770 \
 && git clone https://github.com/stevenlovegrove/Pangolin.git && git -C Pangolin checkout 86eb4975fc4fc8b5d92148c2e370045ae9bf9f5d \
 && mkdir build-pangolin && cd build-pangolin \
 && cmake ../Pangolin -DBUILD_EXAMPLES=OFF -DBUILD_TESTS=OFF -DBUILD_TOOLS=OFF -DBUILD_PANGOLIN_PYTHON=OFF \
 && make -j"$(nproc)"
RUN git clone https://github.com/APRIL-ZJU/ndt_omp.git src/ndt_omp \
 && git -C src/ndt_omp checkout 8f51f7ba596b4f42def952778db5f17c03f50634

# angles is used by include/utils/vlp_common.h but not declared in package.xml
RUN apt-get update && apt-get install -y --no-install-recommends ros-melodic-angles && rm -rf /var/lib/apt/lists/*
# Melodic: flann's bundled lz4.h clashes with roslz4 (rosbag) -> use the system lz4 headers
RUN mv /usr/include/flann/ext/lz4.h /usr/include/flann/ext/lz4.h.bak \
 && mv /usr/include/flann/ext/lz4hc.h /usr/include/flann/ext/lz4hc.h.bak \
 && ln -s /usr/include/lz4.h /usr/include/flann/ext/lz4.h \
 && ln -s /usr/include/lz4hc.h /usr/include/flann/ext/lz4hc.h

# Headless driver (docker/headless_calib.cpp) appended to the in-image copy of CMakeLists.txt
RUN cat src/lidar_IMU_calib/docker/headless.cmake >> src/lidar_IMU_calib/CMakeLists.txt \
 && . /opt/ros/melodic/setup.sh \
 && catkin_make -DCMAKE_BUILD_TYPE=Release -j"$(nproc)"

# Sample data: Garage-01.bag (63 MB) from the authors' Google Drive
RUN src/lidar_IMU_calib/docker/fetch_data.sh /data/Garage-01.bag

ENV ROS_MASTER_URI=http://localhost:11379
CMD ["/root/catkin_ws/src/lidar_IMU_calib/docker/run_demo.sh"]
