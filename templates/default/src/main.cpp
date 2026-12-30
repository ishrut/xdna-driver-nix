// Lists the NPUs XRT can see and opens each one.
#include <xrt/xrt_device.h>
#include <xrt/experimental/xrt_system.h>

#include <exception>
#include <iostream>

int main()
{
  try {
    auto count = xrt::system::enumerate_devices();
    std::cout << "XRT devices: " << count << "\n";
    if (count == 0) {
      std::cerr << "no NPU found (is amdxdna loaded? see /dev/accel)\n";
      return 1;
    }

    for (unsigned int i = 0; i < count; ++i) {
      xrt::device device{i};
      std::cout << "  [" << i << "] "
                << device.get_info<xrt::info::device::name>() << " @ "
                << device.get_info<xrt::info::device::bdf>() << "\n";
    }
  }
  catch (const std::exception& e) {
    std::cerr << "error: " << e.what() << "\n";
    return 1;
  }
  return 0;
}
