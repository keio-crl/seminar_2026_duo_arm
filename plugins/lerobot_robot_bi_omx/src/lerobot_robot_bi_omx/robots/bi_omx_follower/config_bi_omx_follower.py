"""Config for a bimanual OMX follower (two ROBOTIS OMX arms + cameras)."""

from dataclasses import dataclass, field

from lerobot.cameras import CameraConfig
from lerobot.robots.config import RobotConfig


@dataclass
class OmxFollowerArmConfig:
    """Per-arm settings. Mirrors `OmxFollowerConfig` minus the registry fields (id, calibration_dir)."""

    port: str
    disable_torque_on_disconnect: bool = True
    max_relative_target: float | dict[str, float] | None = None
    # Clip goal positions to (min, max) per joint. Strongly recommended for OMX: see OmxFollowerConfig.
    joint_limits: dict[str, tuple[float, float]] | None = None
    use_degrees: bool = False
    # Cameras attached to this arm (e.g. a wrist camera). Keys get a `left_` / `right_` prefix.
    cameras: dict[str, CameraConfig] = field(default_factory=dict)


@RobotConfig.register_subclass("bi_omx_follower")
@dataclass
class BiOmxFollowerConfig(RobotConfig):
    left_arm_config: OmxFollowerArmConfig
    right_arm_config: OmxFollowerArmConfig

    # Cameras not attached to a specific arm (e.g. a top/front view). Keys are kept as-is.
    cameras: dict[str, CameraConfig] = field(default_factory=dict)

    # Every camera frame is resized to (width / factor, height / factor) inside `get_observation`,
    # so recording and inference see exactly the same image size. 1 disables resizing.
    image_downscale: int = 4

    def __post_init__(self):
        super().__post_init__()
        if self.image_downscale < 1:
            raise ValueError(f"image_downscale must be >= 1, got {self.image_downscale}")
        all_cams = {
            **self.cameras,
            **{f"left_{k}": v for k, v in self.left_arm_config.cameras.items()},
            **{f"right_{k}": v for k, v in self.right_arm_config.cameras.items()},
        }
        for name, cam in all_cams.items():
            if cam.width is None or cam.height is None:
                raise ValueError(
                    f"Camera '{name}' must set width and height explicitly: the downscaled feature shape "
                    "is computed from them before connecting."
                )
            if cam.width % self.image_downscale or cam.height % self.image_downscale:
                raise ValueError(
                    f"Camera '{name}' size {cam.width}x{cam.height} is not divisible by "
                    f"image_downscale={self.image_downscale}."
                )
