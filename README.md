# seminar_2026_duo_arm

ROBOTIS OMX を 2 台ずつ（leader×2 / follower×2）使い、LeRobot 0.7.1 の公式 CLI で双腕 teleoperation、データ収集、ACT の学習、推論を行う。

## 構成

- `plugins/lerobot_robot_bi_omx/`: LeRobot のサードパーティプラグイン。lerobot 本体は変更していない。
  - `bi_omx_follower`（Robot）: `OmxFollower` を 2 台束ねる。カメラ画像は `get_observation` の中で `image_downscale`（既定 4。幅と高さをそれぞれ 1/4）に縮小する。
  - `bi_omx_leader`（Teleoperator）: `OmxLeader` を 2 台束ねる。
  - 配布名が `lerobot_robot_` で始まるため、`lerobot-record` などの公式 CLI が起動時に自動で読み込む（`register_third_party_plugins`）。
- `scripts/`: 公式 CLI だけを呼ぶシェルスクリプト。設定は `scripts/config.sh` にまとめてある。

## 使い方

```bash
uv sync
# scripts/config.sh のポートとカメラ番号（TOP_CAM_INDEX, LEFT_WRIST_CAM_INDEX, RIGHT_WRIST_CAM_INDEX）を自分の環境に合わせる
uv run lerobot-find-port
uv run lerobot-find-cameras opencv

scripts/1_teleoperate.sh      # 動作確認（初回接続時に OMX の工場出荷キャリブレーションを書き込む）
scripts/2_record.sh           # 5 fps で収集。カメラ 3 台（俯瞰 top、手先 left_wrist / right_wrist）を 640x480 → 160x120 に縮小
scripts/3_train.sh            # ACT（chunk_size=10 ≈ 5 fps で 2 秒）
scripts/4_rollout.sh          # 推論（記録なし）
scripts/4_rollout.sh eval     # 推論しながら評価エピソードを記録
```

学習時と推論時の前処理を揃える仕組み:
- 画像は、収集時と同じ `ROBOT_ARGS`（カメラ名、解像度、`image_downscale`）で robot を作るので、推論時も 160x120 になる。
- 正規化（state/action）とテンソル変換は、checkpoint に保存された `policy_preprocessor` / `policy_postprocessor` を `lerobot-rollout` が読み込む。
- `--fps` をデータセットと同じ 5 にするので、ACT の 1 ステップがデータセットの 1 フレームに対応する。
