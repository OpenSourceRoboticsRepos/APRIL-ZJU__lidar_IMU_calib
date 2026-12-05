
# ---- appended by docker/ (replication): headless driver without Pangolin window ----
add_executable(li_calib_headless
        docker/headless_calib.cpp
        src/ui/calib_helper.cpp)
target_link_libraries(li_calib_headless li_calib_lib ${thirdparty_libraries})
