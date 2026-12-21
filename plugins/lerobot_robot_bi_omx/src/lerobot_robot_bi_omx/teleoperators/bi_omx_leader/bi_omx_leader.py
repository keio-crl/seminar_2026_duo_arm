"""Bimanual OMX leader, modeled on lerobot's `BiSOLeader` but wrapping two `OmxLeader` arms."""

import logging
from functools import cached_property

from lerobot.lerobot_types import RobotAction
from lerobot.teleoperators.omx_leader import OmxLeader, OmxLeaderConfig
from lerobot.teleoperators.teleoperator import Teleoperator
from lerobot.utils.bimanual import BimanualMixin
from lerobot.utils.decorators import check_if_not_connected

from .config_bi_omx_leader import BiOmxLeaderConfig

logger = logging.getLogger(__name__)


class BiOmxLeader(BimanualMixin, Teleoperator):
    config_class = BiOmxLeaderConfig
    name = "bi_omx_leader"

    def __init__(self, config: BiOmxLeaderConfig):
        super().__init__(config)
        self.config = config

        def make(arm, side: str) -> OmxLeader:
            return OmxLeader(
                OmxLeaderConfig(
                    id=f"{config.id}_{side}" if config.id else None,
                    calibration_dir=config.calibration_dir,
                    port=arm.port,
                    gripper_open_pos=arm.gripper_open_pos,
                )
            )

        self.left_arm = make(config.left_arm_config, "left")
        self.right_arm = make(config.right_arm_config, "right")

    @cached_property
    def action_features(self) -> dict[str, type]:
        return {
            **{f"left_{k}": v for k, v in self.left_arm.action_features.items()},
            **{f"right_{k}": v for k, v in self.right_arm.action_features.items()},
        }

    @cached_property
    def feedback_features(self) -> dict[str, type]:
        # OmxLeader has no force feedback.
        return {}

    def setup_motors(self) -> None:
        self.left_arm.setup_motors()
        self.right_arm.setup_motors()

    @check_if_not_connected
    def get_action(self) -> RobotAction:
        return {
            **{f"left_{k}": v for k, v in self.left_arm.get_action().items()},
            **{f"right_{k}": v for k, v in self.right_arm.get_action().items()},
        }

    def send_feedback(self, feedback: dict[str, float]) -> None:
        raise NotImplementedError("OMX leader arms do not support feedback.")
