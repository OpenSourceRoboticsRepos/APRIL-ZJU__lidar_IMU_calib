// Headless driver for LI-Calib (replication helper, not upstream).
// Runs the same pipeline as calib_ui.cpp with show_ui:=false
// (Initialization -> DataAssociation -> BatchOptimization -> 7x Refinement ->
//  Refinement with time-offset estimation -> SaveMap) but without creating any
// Pangolin window, then prints the estimated extrinsics and a RESULT line.
#include <ui/calib_helper.h>
#include <cmath>

using namespace licalib;

class HeadlessCalib : public CalibrHelper {
 public:
  explicit HeadlessCalib(ros::NodeHandle& nh) : CalibrHelper(nh) {}

  int run(int n_refine) {
    if (calib_step_ == Error) { std::cout << "[demo] cannot open bag" << std::endl; return 2; }
    std::cout << "[demo] IMU samples: " << dataset_reader_->get_imu_data().size()
              << ", LiDAR scans: " << dataset_reader_->get_scan_data().size() << std::endl;
    Initialization();
    if (calib_step_ != InitializationDone) return fail("Initialization");
    DataAssociation();
    if (calib_step_ != DataAssociationDone) return fail("DataAssociation");
    BatchOptimization();
    if (calib_step_ != BatchOptimizationDone) return fail("BatchOptimization");
    for (int i = 0; i < n_refine; ++i) {
      Refinement();
      if (calib_step_ != RefineDone) return fail("Refinement");
    }
    opt_time_offset_ = true;
    Refinement();
    if (calib_step_ != RefineDone) return fail("Refinement(time offset)");
    saveMap();

    auto v = traj_manager_->getCalibParamManager();
    Eigen::Vector3d euler = (v->q_LtoI.conjugate()).toRotationMatrix().eulerAngles(0, 1, 2) * 180.0 / M_PI;
    Eigen::Vector3d p_IinL = v->q_LtoI.inverse() * (-v->p_LinI);
    std::cout << "\n[demo] ===== LI-Calib result (" << topic_imu_ << ") =====\n"
              << "[demo] p_IinL [m]         : " << p_IinL.transpose() << "\n"
              << "[demo] euler_ItoL [deg]   : " << euler.transpose() << "\n"
              << "[demo] time_offset [s]    : " << v->time_offset << "\n"
              << "[demo] gravity            : " << v->gravity.transpose() << " (|g|=" << v->gravity.norm() << ")\n"
              << "[demo] gyro_bias          : " << v->gyro_bias.transpose() << "\n"
              << "[demo] acce_bias          : " << v->acce_bias.transpose() << "\n"
              << "[demo] surfel points      : " << surfel_association_->get_surfel_points().size() << "\n"
              << "[demo] cache folder       : " << cache_path_ << std::endl;
    bool ok = p_IinL.allFinite() && euler.allFinite() && std::isfinite(v->time_offset) &&
              p_IinL.norm() < 1.0 && std::abs(v->gravity.norm() - 9.8) < 0.5;
    std::cout << "[demo] RESULT: " << (ok ? "PASS" : "FAIL") << std::endl;
    return ok ? 0 : 1;
  }

 private:
  int fail(const char* step) {
    std::cout << "[demo] step " << step << " failed" << std::endl
              << "[demo] RESULT: FAIL" << std::endl;
    return 1;
  }
};

int main(int argc, char** argv) {
  ros::init(argc, argv, "li_calib_headless");
  ros::NodeHandle n("~");
  int n_refine = 7;
  n.param<int>("n_refine", n_refine, 7);
  HeadlessCalib app(n);
  return app.run(n_refine);
}
