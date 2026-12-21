"""Config for a bimanual OMX leader (two ROBOTIS OMX leader arms)."""

from dataclasses import dataclass

from lerobot.teleoperators.config import TeleoperatorConfig


@dataclass
class OmxLeaderArmConfig:
    """Per-arm settings. Mirrors `OmxLeaderConfig` minus the registry fields (id, calibration_dir)."""

    port: str
    gripper_open_pos: float = 60.0


@TeleoperatorConfig.register_subclass("bi_omx_leader")
@dataclass
class BiOmxLeaderConfig(TeleoperatorConfig):
    left_arm_config: OmxLeaderArmConfig
    right_arm_config: OmxLeaderArmConfig
