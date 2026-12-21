"""LeRobot plugin: bimanual ROBOTIS OMX (`bi_omx_follower` robot, `bi_omx_leader` teleoperator).

The official lerobot CLIs (`lerobot-record`, `lerobot-teleoperate`, `lerobot-rollout`, ...) import every
installed distribution whose name starts with `lerobot_robot_` at startup (`register_third_party_plugins`).
Importing this module registers both config classes, so `--robot.type=bi_omx_follower` and
`--teleop.type=bi_omx_leader` work with no lerobot code changes.
"""

from .robots.bi_omx_follower import BiOmxFollower, BiOmxFollowerConfig, OmxFollowerArmConfig
from .teleoperators.bi_omx_leader import BiOmxLeader, BiOmxLeaderConfig, OmxLeaderArmConfig

__all__ = [
    "BiOmxFollower",
    "BiOmxFollowerConfig",
    "OmxFollowerArmConfig",
    "BiOmxLeader",
    "BiOmxLeaderConfig",
    "OmxLeaderArmConfig",
]
