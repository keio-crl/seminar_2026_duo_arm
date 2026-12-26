# Camera setup: overhead camera + one wrist camera per arm (top, left_wrist, right_wrist).
# Use with CONFIG=scripts/config_wrist.sh. Its datasets and policies are named *_wrist and only work with this setup.
USE_WRIST_CAMS=1
CAMERA_SETUP="wrist"   # appended to the dataset / policy name
# Indices with all three USB cameras plugged in: 0 = Innomaker @0x01110000 (stalled repeatedly),
# 1 = Innomaker @0x01120000, 2 = C615, 3 = MacBook built-in camera, 4 = iPhone (see config.sh).
TOP_CAM_INDEX=2          # HD Webcam C615
LEFT_WRIST_CAM_INDEX=0   # Innomaker; left/right not verified
RIGHT_WRIST_CAM_INDEX=1  # Innomaker; left/right not verified
source scripts/config.sh
