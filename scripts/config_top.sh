# Camera setup: overhead camera only (top). Default when CONFIG is not set.
# Its datasets and policies are named *_top and only work with this setup.
USE_WRIST_CAMS=0
CAMERA_SETUP="top"   # appended to the dataset / policy name
# Index with the wrist cameras unplugged: 0 = C615 (then the MacBook built-in camera and iPhone).
# Plugging in or removing other cameras changes it (see config.sh).
TOP_CAM_INDEX=0          # HD Webcam C615
source scripts/config.sh
