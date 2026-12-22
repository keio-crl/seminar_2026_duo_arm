"""Bimanual OMX follower, modeled on lerobot's `BiSOFollower` but wrapping two `OmxFollower` arms.

Observation keys: `left_<joint>.pos`, `right_<joint>.pos`, top-level camera keys as-is, per-arm camera keys
prefixed with `left_` / `right_`. All camera images are downscaled by `config.image_downscale`.
"""

import logging
from functools import cached_property

import cv2
import numpy as np
from lerobot.lerobot_types import RobotAction, RobotObservation
from lerobot.robots.omx_follower import OmxFollower, OmxFollowerConfig
from lerobot.robots.robot import Robot
from lerobot.utils.bimanual import BimanualMixin
from lerobot.utils.decorators import check_if_not_connected

from .config_bi_omx_follower import BiOmxFollowerConfig, OmxFollowerArmConfig

logger = logging.getLogger(__name__)


def _make_arm(config: BiOmxFollowerConfig, arm: OmxFollowerArmConfig, side: str, cameras) -> OmxFollower:
    return OmxFollower(
        OmxFollowerConfig(
            id=f"{config.id}_{side}" if config.id else None,
            calibration_dir=config.calibration_dir,
            port=arm.port,
            disable_torque_on_disconnect=arm.disable_torque_on_disconnect,
            max_relative_target=arm.max_relative_target,
            joint_limits=arm.joint_limits,
            use_degrees=arm.use_degrees,
            cameras=cameras,
        )
    )


def downscale_image(img: np.ndarray, factor: int) -> np.ndarray:
    """Resize an HWC (or HW) image by 1/factor per side. INTER_AREA for color, NEAREST for depth."""
    if factor == 1:
        return img
    h, w = img.shape[:2]
    size = (w // factor, h // factor)
    if img.ndim == 3 and img.shape[2] == 1:
        return cv2.resize(img[..., 0], size, interpolation=cv2.INTER_NEAREST)[..., None]
    if img.ndim == 2:
        return cv2.resize(img, size, interpolation=cv2.INTER_NEAREST)
    return cv2.resize(img, size, interpolation=cv2.INTER_AREA)


class BiOmxFollower(BimanualMixin, Robot):
    config_class = BiOmxFollowerConfig
    name = "bi_omx_follower"

    def __init__(self, config: BiOmxFollowerConfig):
        super().__init__(config)
        self.config = config

        # Top-level cameras are opened by the left arm, but keep unprefixed keys.
        self._top_level_cam_keys = set(config.cameras)
        collisions = (self._top_level_cam_keys & set(config.left_arm_config.cameras)) | (
            self._top_level_cam_keys & set(config.right_arm_config.cameras)
        )
        if collisions:
            raise ValueError(f"Top-level camera names collide with per-arm camera names: {sorted(collisions)}")

        self.left_arm = _make_arm(
            config, config.left_arm_config, "left", {**config.left_arm_config.cameras, **config.cameras}
        )
        self.right_arm = _make_arm(config, config.right_arm_config, "right", config.right_arm_config.cameras)
        self.supports_position_hold = (
            self.left_arm.supports_position_hold and self.right_arm.supports_position_hold
        )
        # For code that expects `robot.cameras`. Keys match the observation keys, so per-arm cameras with the
        # same name (e.g. `wrist` on both arms) do not overwrite each other.
        self.cameras = {
            **{self._left_key(k): cam for k, cam in self.left_arm.cameras.items()},
            **{f"right_{k}": cam for k, cam in self.right_arm.cameras.items()},
        }

    def _left_key(self, key: str) -> str:
        return key if key in self._top_level_cam_keys else f"left_{key}"

    @property
    def _motors_ft(self) -> dict[str, type]:
        return {
            **{f"left_{k}": v for k, v in self.left_arm._motors_ft.items()},
            **{f"right_{k}": v for k, v in self.right_arm._motors_ft.items()},
        }

    @property
    def _cameras_ft(self) -> dict[str, tuple]:
        f = self.config.image_downscale
        out: dict[str, tuple] = {}
        for k, (h, w, c) in self.left_arm._cameras_ft.items():
            out[self._left_key(k)] = (h // f, w // f, c)
        for k, (h, w, c) in self.right_arm._cameras_ft.items():
            out[f"right_{k}"] = (h // f, w // f, c)
        return out

    @cached_property
    def observation_features(self) -> dict[str, type | tuple]:
        return {**self._motors_ft, **self._cameras_ft}

    @cached_property
    def action_features(self) -> dict[str, type]:
        return self._motors_ft

    def setup_motors(self) -> None:
        self.left_arm.setup_motors()
        self.right_arm.setup_motors()

    @check_if_not_connected
    def get_observation(self) -> RobotObservation:
        f = self.config.image_downscale
        obs: RobotObservation = {}
        for key, value in self.left_arm.get_observation().items():
            obs[self._left_key(key)] = downscale_image(value, f) if isinstance(value, np.ndarray) else value
        for key, value in self.right_arm.get_observation().items():
            obs[f"right_{key}"] = downscale_image(value, f) if isinstance(value, np.ndarray) else value
        return obs

    @check_if_not_connected
    def send_action(self, action: RobotAction) -> RobotAction:
        left = {k.removeprefix("left_"): v for k, v in action.items() if k.startswith("left_")}
        right = {k.removeprefix("right_"): v for k, v in action.items() if k.startswith("right_")}
        sent_left = self.left_arm.send_action(left)
        sent_right = self.right_arm.send_action(right)
        return {
            **{f"left_{k}": v for k, v in sent_left.items()},
            **{f"right_{k}": v for k, v in sent_right.items()},
        }
