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
# scripts/config.sh のポートと、使う構成の設定ファイル（config_top.sh / config_wrist.sh）のカメラ番号を自分の環境に合わせる
uv run lerobot-find-port
uv run lerobot-find-cameras opencv

scripts/1_teleoperate.sh      # 動作確認。30 Hz で制御（初回接続時に OMX の工場出荷キャリブレーションを書き込む）
scripts/2_record.sh           # 30 fps で収集（遠隔操作が滑らか）→ local/<データセット名>_30fps
scripts/2b_subsample.sh       # 6 フレームに 1 つを残して 5 fps のデータセットを作る → local/<データセット名>
scripts/3_train.sh            # 5 fps のデータセットで ACT を学習（chunk_size=10 ≈ 2 秒）
scripts/4_rollout.sh          # 推論（記録なし）。方策は 5 Hz、ロボットへの指令は 30 Hz に線形補間
scripts/4_rollout.sh eval     # 推論しながら評価エピソードを記録
```

### 収集するデータセットを選ぶ

データセット名などは、設定ファイルを編集せずに環境変数で指定する。

```bash
DATASET=pick_cup TASK="Pick up the cup" NUM_EPISODES=20 scripts/2_record.sh
DATASET=pick_cup TASK="Pick up the cup" scripts/2_record.sh --resume=true   # 同じデータセットにエピソードを追加
DATASET=pick_cup scripts/2b_subsample.sh
DATASET=pick_cup scripts/3_train.sh
DATASET=pick_cup scripts/4_rollout.sh
```

| 環境変数 | 既定値 | 使うスクリプト |
|---|---|---|
| `DATASET` | `duo_omx_task` | 収集・変換・学習・推論（同じ値を指定する） |
| `TASK` | `Pick up the object with both arms` | 収集・推論 |
| `NUM_EPISODES` / `EPISODE_TIME_S` / `RESET_TIME_S` | 50 / 30 / 10 | 収集 |

名前の末尾にはカメラ構成（`_top` / `_wrist`）が付く。データはすべて `~/.cache/huggingface/lerobot/local/` に保存し、Hugging Face Hub には上げない。同じ名前のデータセットが既にあるときは、`--resume=true` を付けない限り収集を始めない。

### カメラ構成を選ぶ

カメラ構成は 2 種類あり、`CONFIG` で切り替える（共通の設定は `scripts/config.sh`）。

| 設定ファイル | カメラ | 名前（`DATASET` が既定のとき） |
|---|---|---|
| `scripts/config_top.sh`（既定） | 俯瞰のみ（`top`） | `duo_omx_task_top` |
| `scripts/config_wrist.sh` | 俯瞰と左右の手先（`top`, `left_wrist`, `right_wrist`） | `duo_omx_task_wrist` |

```bash
scripts/2_record.sh                                  # 俯瞰のみ
CONFIG=scripts/config_wrist.sh scripts/2_record.sh   # 手先カメラあり
```

カメラ番号（`TOP_CAM_INDEX` など）は、設定ファイルごとに定義してある。macOS では接続中のカメラの組み合わせで番号が変わるため、`config_top.sh` は手先カメラを外した状態、`config_wrist.sh` は 3 台とも接続した状態の番号にしてある。配線を変えたら `uv run lerobot-find-cameras opencv` で確認すること。

データセットと方策は、作ったときのカメラ構成でしか使えない。そのため名前を分けてある。収集・変換・学習・推論は、同じ `CONFIG` で通して実行すること。

学習時と推論時の前処理を揃える仕組み:
- 画像は、収集時と同じ `ROBOT_ARGS`（カメラ名、解像度、`image_downscale`）で robot を作るので、推論時も 160x120 になる。
- 正規化（state/action）とテンソル変換は、checkpoint に保存された `policy_preprocessor` / `policy_postprocessor` を `lerobot-rollout` が読み込む。
- `--fps` をデータセットと同じ 5 にするので、ACT の 1 ステップがデータセットの 1 フレームに対応する。ロボットへの指令は `--interpolation_multiplier=6` で 30 Hz に補間する。

制御の周期（`CONTROL_FPS=30`）とデータの周期（`FPS=5`）を分けている理由:
`lerobot-record` では、データセットの fps がそのまま制御の周期になるため、5 fps で収集すると遠隔操作がガクガクする。そこで 30 fps で収集し、あとから `scripts/subsample_dataset.py` で 5 fps に間引く。この変換だけは公式ツールにないので自作したが、使っているのは LeRobotDataset の公開 API だけである。
