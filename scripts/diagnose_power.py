"""Power / camera-stall diagnostic for the bimanual OMX setup.

Runs the same leader -> follower teleoperation as lerobot-teleoperate and, every control tick, logs to CSV:
  - leader input voltage (min/max over the 6 motors of each arm). The leaders have no external supply, so
    this is the USB 5 V of the hub they share with the cameras, as seen by the motors;
  - leader current (sum over the 6 motors of each arm);
  - age of the latest frame of every camera (how long since the camera delivered a frame).
When a camera's frame becomes older than 500 ms (the limit at which lerobot stops), the stall is reported,
logging continues for a few seconds, then the run stops and a before/after summary is printed.

Takes the same robot/teleop arguments as lerobot-teleoperate; use scripts/diagnose_power.sh.
Motor registers (XL330): Present_Input_Voltage in 0.1 V, Present_Current in mA. Values are sampled once
per tick (~33 ms), so dips shorter than that may be missed.
"""

import csv
import logging
import math
import os
import statistics
import time
from datetime import datetime
from pathlib import Path

from lerobot.cameras.opencv import OpenCVCameraConfig  # noqa: F401  (registers `type: opencv`)
from lerobot.configs import parser
from lerobot.robots.utils import make_robot_from_config
from lerobot.scripts.lerobot_teleoperate import TeleoperateConfig
from lerobot.teleoperators.utils import make_teleoperator_from_config
from lerobot.utils.import_utils import register_third_party_plugins

STALL_MS = 500.0  # lerobot's read_latest() limit
AFTER_STALL_S = 3.0  # keep logging this long after the first stall
WINDOW_S = 2.0  # "just before the stall" window for the summary


def read_power(arm) -> tuple[float, float, float]:
    """(min V, max V, total mA) of one leader arm; NaN when the read fails."""
    try:
        volts = [v / 10.0 for v in arm.bus.sync_read("Present_Input_Voltage", normalize=False).values()]
        amps = arm.bus.sync_read("Present_Current", normalize=False).values()
        return min(volts), max(volts), float(sum(abs(a) for a in amps))
    except Exception as e:  # keep logging even if one read fails
        logging.warning(f"power read failed on {arm}: {e}")
        return math.nan, math.nan, math.nan


def frame_age_ms(cam, now: float) -> float:
    with cam.frame_lock:
        ts = cam.latest_timestamp
    return math.inf if ts is None else (now - ts) * 1e3


def summarize(rows: list[dict], stall_t: float | None, cam_keys: list[str]) -> None:
    def stats(sel, key):
        vals = [r[key] for r in sel if not math.isnan(r[key])]
        return (min(vals), statistics.median(vals), max(vals)) if vals else (math.nan,) * 3

    print("\n===== summary =====")
    base = [r for r in rows if stall_t is None or r["t"] < stall_t - WINDOW_S]
    pre = [] if stall_t is None else [r for r in rows if stall_t - WINDOW_S <= r["t"] <= stall_t]
    for side in ("left", "right"):
        for label, sel in (("whole run" if stall_t is None else "before (baseline)", base), (f"last {WINDOW_S:.0f}s before stall", pre)):
            if not sel:
                continue
            vmin, vmed, _ = stats(sel, f"{side}_vmin")
            _, imed, imax = stats(sel, f"{side}_mA")
            print(f"leader {side:5s} {label:24s} V min {vmin:4.1f} / median {vmed:4.1f}   mA median {imed:6.0f} / max {imax:6.0f}")
    if stall_t is None:
        print("no camera stall during the run")
    else:
        print(f"first stall at t={stall_t:.1f}s")
    for k in cam_keys:
        ages = [r[f"age_{k}"] for r in rows if math.isfinite(r[f"age_{k}"])]
        print(f"camera {k:12s} max frame age {max(ages) if ages else math.nan:8.1f} ms")


@parser.wrap()
def main(cfg: TeleoperateConfig) -> None:
    robot = make_robot_from_config(cfg.robot)
    teleop = make_teleoperator_from_config(cfg.teleop)
    out_dir = Path(os.environ.get("DIAG_DIR", "outputs/diagnostics"))
    out_dir.mkdir(parents=True, exist_ok=True)
    out = out_dir / f"power_{datetime.now():%Y%m%d_%H%M%S}.csv"

    cam_keys = list(robot.cameras)
    arms = {"left": teleop.left_arm, "right": teleop.right_arm}
    fields = ["t", "loop_ms"] + [f"{s}_{m}" for s in arms for m in ("vmin", "vmax", "mA")] + [f"age_{k}" for k in cam_keys]
    rows: list[dict] = []
    stall_t: float | None = None
    period = 1.0 / cfg.fps

    teleop.connect()
    robot.connect()
    print(f"logging to {out}  (Ctrl+C to stop{'' if cfg.teleop_time_s is None else f', or after {cfg.teleop_time_s:.0f}s'})")
    t0 = time.perf_counter()
    last_print = 0.0
    try:
        with out.open("w", newline="") as f:
            writer = csv.DictWriter(f, fieldnames=fields)
            writer.writeheader()
            while True:
                tick = time.perf_counter()
                t = tick - t0
                robot.send_action(teleop.get_action())

                row = {"t": round(t, 3)}
                for side, arm in arms.items():
                    row[f"{side}_vmin"], row[f"{side}_vmax"], row[f"{side}_mA"] = read_power(arm)
                now = time.perf_counter()
                for k in cam_keys:
                    row[f"age_{k}"] = round(frame_age_ms(robot.cameras[k], now), 1)
                row["loop_ms"] = round((time.perf_counter() - tick) * 1e3, 1)
                writer.writerow(row)
                rows.append(row)

                stalled = [k for k in cam_keys if row[f"age_{k}"] > STALL_MS]
                if stalled and stall_t is None:
                    stall_t = t
                    f.flush()
                    print(f"\n!! t={t:.1f}s camera stall: {stalled}  "
                          f"leader V left {row['left_vmin']:.1f} right {row['right_vmin']:.1f}  -> logging {AFTER_STALL_S:.0f}s more")
                if t - last_print >= 1.0:
                    last_print = t
                    ages = " ".join(f"{k}={row[f'age_{k}']:.0f}ms" for k in cam_keys)
                    print(f"t={t:6.1f}s  V L {row['left_vmin']:.1f} R {row['right_vmin']:.1f}  "
                          f"mA L {row['left_mA']:5.0f} R {row['right_mA']:5.0f}  age {ages}  loop {row['loop_ms']:.0f}ms",
                          flush=True)

                if stall_t is not None and t - stall_t >= AFTER_STALL_S:
                    break
                if cfg.teleop_time_s is not None and t >= cfg.teleop_time_s:
                    break
                time.sleep(max(0.0, period - (time.perf_counter() - tick)))
    except KeyboardInterrupt:
        pass
    finally:
        for dev in (teleop, robot):
            try:
                dev.disconnect()
            except Exception as e:
                logging.warning(f"disconnect failed: {e}")
        summarize(rows, stall_t, cam_keys)
        print(f"CSV: {out}")


if __name__ == "__main__":
    register_third_party_plugins()
    main()
