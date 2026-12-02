//
//  AprilTagLibrary.c
//  AeroEye
//
//  Single translation unit that compiles the vendored AprilTag C library.
//  Keeping it as one file avoids adding every upstream source file to the
//  Xcode target while still producing the same symbols.
//
//  Upstream: https://github.com/AprilRobotics/apriltag (BSD-2-Clause).
//  Swift wrapper: https://github.com/keyqcloud/SwiftAprilTag (MIT).
//

#include "apriltag.c"
#include "apriltag_pose.c"
#include "apriltag_quad_thresh.c"
#include "tagStandard41h12.c"

#include "common/g2d.c"
#include "common/homography.c"
#include "common/image_u8.c"

// image_u8.c and image_u8_parallel.c each contain a file-local `convolve`.
#define convolve image_u8_parallel_convolve
#include "common/image_u8_parallel.c"
#undef convolve

// image_u8.c and image_u8x3.c each contain a file-local `convolve`.
#define convolve image_u8x3_convolve
#include "common/image_u8x3.c"
#undef convolve

#include "common/matd.c"
#include "common/pnm.c"
#include "common/pthreads_cross.c"
#include "common/string_util.c"
#include "common/svd22.c"
#include "common/time_util.c"
#include "common/unionfind.c"
#include "common/workerpool.c"
#include "common/zarray.c"
#include "common/zhash.c"
#include "common/zmaxheap.c"
