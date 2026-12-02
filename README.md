# AoOni2-TAS

**English** | [日本語](#日本語)

A BepInEx 6 (IL2CPP) plugin for **Ao Oni 2** (Steam, Unity 6000.3.5f2) that plays back scripted, frame-exact input from Lua "movie" files. It is inspired by [UniTAS](https://github.com/Eddio0141/UniTAS), which supports only Mono games; this is a separate, from-scratch implementation for IL2CPP.

- Lua scripting (MoonSharp); one `movie.frame_advance()` = one game frame
- Fixed frame rate with an optional **fast mode** (as fast as the machine allows)
- **Soft restart**: return to the title flow without relaunching the game
- Full keyboard input injection (all keys, not just the first few)
- Waiting on scenes / maps / dialogue instead of fragile fixed frame counts
- State dump + compare script to check that runs are reproducible

> Status: early. Boot → title → new game → opening dialogue is scripted and verified. Not affiliated with the game's developer. This repository contains no game files.

## Requirements

- Ao Oni 2 (Steam)
- [BepInEx 6.0.0-be.788 IL2CPP (x64)](https://builds.bepinex.dev/projects/bepinex_be) installed in the game folder
- Run the game once after installing BepInEx so it generates `BepInEx\interop`

## Install

Copy these two files into `<game folder>\BepInEx\plugins\`:

- `UniTAS.Il2cpp.dll`
- `MoonSharp.Interpreter.dll`

Start the game. `BepInEx\LogOutput.log` should show `UniTAS IL2CPP plugin loaded`.

## Usage

Put Lua scripts in `<game folder>\BepInEx\config\movies\`.

| Key | Action |
|---|---|
| `PageDown` / `PageUp` | Select next / previous script (alphabetical) |
| `F10` | Play the selected script. Restarts the game first unless the script sets `restart = false` |
| `F11` | Abort the running script and restore time settings |

The selected script is stored in `BepInEx\config\unitas.il2cpp.cfg`:

```ini
[Movie]
Selected = movie.lua   # file name inside the movies folder
AutoStart = false      # play the selected script ~300 frames after startup
```

Any file name works; `movie.lua` is only the default.

## Writing a movie

```lua
MOVIE_CONFIG = { fps = 60, fast = true, restart = true }

local function wait(frames)
    for i = 1, frames do movie.frame_advance() end
end

local function press(k, frames)
    key.hold(k)
    wait(frames)
    key.release(k)
    wait(2)
end

movie.wait_scene("TitleScene")
press("Enter", 1)
```

See [`samples/`](samples) for a complete script (title menu → new game → opening dialogue) and for `walk.lua` (walk a number of tiles).

### `MOVIE_CONFIG`

| Field | Default | Meaning |
|---|---|---|
| `fps` | `60` | Game time advances `1/fps` seconds per frame (`Time.captureDeltaTime`) |
| `fast` | `true` | `true`: uncapped frame rate. `false`: real time follows `fps` |
| `restart` | `true` | `true`: soft-restart the game before playing. `false`: start from the current state |

### `movie` functions

| Function | Description |
|---|---|
| `movie.frame_advance()` | Wait one frame |
| `movie.wait_scene(name)` | Wait until the active scene is `name` (fails after 3600 frames) |
| `movie.wait_map(id [, limit])` | Wait until map `id` is loaded and not transitioning (default limit 3600 frames) |
| `movie.map()` | Current map id (`""` if none) |
| `movie.scene()` | Active scene name |
| `movie.chat_open()` | `true` while a message window is open (`MessageWindowManager.IsOpen`) |
| `movie.restart([scene \| keepTable])` | Soft restart from inside a script |
| `movie.log(text)` | Write `[script] frame N: text` to the log |
| `movie.seed(n)` | `UnityEngine.Random.InitState(n)`: fix the game's random state (see [Random numbers](#random-numbers)) |
| `movie.dump(label)` | Log `[state] label \| map pos dir world steps play kills rv fc ft ...` for comparing runs (`kills` = killer cells, `rv` = next random value, `fc` / `ft` = `Time.frameCount` / `Time.fixedTime`) |

### `key` functions

| Function | Description |
|---|---|
| `key.hold(name)` | Press a key (stays down until released) |
| `key.release(name)` | Release a key |

Names are `UnityEngine.InputSystem.Key` names (`A`–`Z`, `Space`, `LeftArrow`, …) plus aliases: `Left`, `Right`, `Up`, `Down`, `Return`, `Esc`, `Shift`, `Ctrl`, `Alt`.

### Tips

- **Wait on events, not frame counts.** Loading takes a different number of frames in fast mode, so use `wait_scene`, `wait_map` and dialogue helpers.
- Lua `if` is evaluated once and never waits. Use `wait_*` or a loop with `movie.frame_advance()`.
- Don't call `wait_map` for a map that is only reached by pressing keys: the script is paused and cannot press anything. Poll with `movie.map()` instead (see `chatUntilMap` in the sample).
- Lua comments are `--`. The sandbox has no `io`, `os` or `require`.
- Dialogue helpers (`processChat`, `processChatAll`, `chatUntilMap` in the sample) press Enter every `interval` frames while `movie.chat_open()` is true. Dialogue can have long gaps (cutscenes), so use a generous `timeout`.
- **Walk by tiles, not by frames.** Holding a direction for a fixed number of frames is fragile. Hold it until `movie.pos()` has changed the wanted number of times, then release (see `walk` in [`samples/walk.lua`](samples/walk.lua)). The script still only sends key presses, so it is plain input. The tile that has just started finishes by itself after the key is released, so wait about 20 frames before the next action.

## Reproducibility check

Add `movie.dump("label")` at fixed points of a script, run it several times with `F10`, then:

```powershell
.\tools\compare.ps1 -Ignore play,steps,fc,ft                          # last two runs in the log
.\tools\compare.ps1 -A 0 -B 1 -Ignore play,steps,fc,ft                # first vs second run
.\tools\compare.ps1 -Log a.log -LogB b.log -Ignore play,steps,fc,ft   # last run of two log files
```

`-Ignore` takes the `[state]` fields to leave out (`play`, `steps`, `fc` and `ft` always differ between runs). `-A` / `-B` pick runs (0 = first, -1 = last). BepInEx overwrites `LogOutput.log` at every game start, so copy the log first if you want to compare across a restart of the game. The script also compares the `[exec]` lines (see below) and ends with `RESULT: IDENTICAL` or the number of differences.

Observed so far: after a soft restart, repeated runs and fast vs normal speed give identical map, position, direction and step values. Play time (whole seconds) can cross a second a few frames apart. The first run after a cold game start differed slightly in sub-tile position, so keep `restart = true` (the default).

### Random numbers

The chasing Ao Oni is random: every step it asks `BlueStar.Exec` for a shortest path to the player's current cell, and when several paths are equally short the order in which directions are tried decides which one is taken. That order is drawn once per step in `BlueStar.Enumerate` (`UnityEngine.Random.RandomRangeInt(0, 100)`, `< 7` / `< 70`; `Lottery.Play` is inlined there, which is why hooks on `Lottery` never fire).

Call `movie.seed(n)` after the last map transition and before the Ao Oni starts moving. With the same seed and the same inputs, the killer then takes the same path every time:

```lua
movie.wait_map("30101007")
movie.seed(12345)        -- before the key press that triggers the Ao Oni
movie.dump("seeded")     -- rv must be the same in every run
```

The plugin logs every path decision while a movie runs (read-only Harmony postfix on `BlueStar.Exec`):

```
[exec] frame 1506: start=(10,-4) dir=Left -> target=(2,-7) cost=11 move=Left
```

Tested with seed 12345 on map 30101007 (29 killer steps): same killer moves and same `rv` values for repeated runs in one session, after a full game restart, and with `fast = true` and `fast = false`. Without a seed the path differs between runs. One thing still differs: the player's walking can start one frame earlier or later depending on the scene the game was in when the script was started (title screen vs game over screen). It is stable for each starting scene and does not change the killer's moves, but only `target` in `[exec]` and `world` in `[state]` show it. For identical results, always start from the same state, for example a freshly started game at the title screen.

## How the soft restart works

The game boots only once (`SceneController.IsFirstSceneBooted`), so `LoadScene(0)` alone hangs. The plugin resets `SceneController`'s static state (scene tables, task queues, boot flag), keeps `DontDestroyOnLoad` objects, and loads the boot scene again. Not covered yet: system time control, and a full audit that all game data statics are reset. The RNG is only reset by `movie.seed`.

## Build

Requires the .NET SDK and a game folder with BepInEx interop generated:

```powershell
git clone https://github.com/asd9176506911298/AoOni2-TAS.git
cd AoOni2-TAS
dotnet build -c Release -p:GameDir="C:\path\to\Aooni2"
```

The build copies `UniTAS.Il2cpp.dll` to `<GameDir>\BepInEx\plugins`. Game assemblies are referenced from the game folder and are not included in this repository. `Shirakami` (and `Assembly-CSharp` if needed) are publicized with `BepInEx.AssemblyPublicizer.MSBuild` to access private members.

## License

TODO: choose a license and add a `LICENSE` file.

---

<a id="日本語"></a>

# AoOni2-TAS(日本語)

[English](#aoni2-tas) | **日本語**

**青鬼2**(Steam、Unity 6000.3.5f2)向けの BepInEx 6 (IL2CPP) プラグインです。Lua の「ムービー」スクリプトから、フレーム単位で正確な入力を再生します。Mono ゲーム専用の [UniTAS](https://github.com/Eddio0141/UniTAS) に着想を得た、IL2CPP 向けの独自実装です。

- Lua スクリプト(MoonSharp)。`movie.frame_advance()` 1回 = ゲーム1フレーム
- 固定フレームレートと、任意の**高速モード**(マシンが許す限り最速)
- **ソフトリスタート**:ゲームを再起動せずにタイトルの流れへ戻る
- フル キーボード入力注入(先頭の数キーだけではなく全キー)
- 不安定な固定フレーム数ではなく、シーン/マップ/会話を待つ書き方
- 状態ダンプと比較スクリプトで再現性を確認

> 状態:開発初期です。起動 → タイトル → ニューゲーム → 冒頭の会話までをスクリプト化し、動作確認済みです。ゲームの開発元とは無関係です。このリポジトリにゲームのファイルは含まれません。

## 必要なもの

- 青鬼2(Steam)
- ゲームフォルダに導入した [BepInEx 6.0.0-be.788 IL2CPP (x64)](https://builds.bepinex.dev/projects/bepinex_be)
- BepInEx 導入後にゲームを一度起動し、`BepInEx\interop` を生成しておくこと

## インストール

次の2ファイルを `<ゲームフォルダ>\BepInEx\plugins\` にコピーします。

- `UniTAS.Il2cpp.dll`
- `MoonSharp.Interpreter.dll`

ゲームを起動し、`BepInEx\LogOutput.log` に `UniTAS IL2CPP plugin loaded` と出ていれば成功です。

## 使い方

Lua スクリプトを `<ゲームフォルダ>\BepInEx\config\movies\` に置きます。

| キー | 動作 |
|---|---|
| `PageDown` / `PageUp` | 次 / 前のスクリプトを選択(ファイル名順) |
| `F10` | 選択中のスクリプトを再生。スクリプトで `restart = false` としない限り、先にゲームをリスタートします |
| `F11` | 実行中のスクリプトを中断し、時間設定を元に戻す |

選択中のスクリプトは `BepInEx\config\unitas.il2cpp.cfg` に保存されます。

```ini
[Movie]
Selected = movie.lua   # movies フォルダ内のファイル名
AutoStart = false      # 起動後約300フレームで選択中のスクリプトを自動再生
```

ファイル名は自由です。`movie.lua` は既定値にすぎません。

## ムービーの書き方

```lua
MOVIE_CONFIG = { fps = 60, fast = true, restart = true }

local function wait(frames)
    for i = 1, frames do movie.frame_advance() end
end

local function press(k, frames)
    key.hold(k)
    wait(frames)
    key.release(k)
    wait(2)
end

movie.wait_scene("TitleScene")
press("Enter", 1)
```

完全なサンプル(タイトルメニュー → ニューゲーム → 冒頭の会話)と、マス数で歩く `walk.lua` は [`samples/`](samples) を参照してください。

### `MOVIE_CONFIG`

| 項目 | 既定値 | 意味 |
|---|---|---|
| `fps` | `60` | 1フレームでゲーム内時間が `1/fps` 秒進む(`Time.captureDeltaTime`) |
| `fast` | `true` | `true`:フレームレート無制限。`false`:実時間が `fps` に追従 |
| `restart` | `true` | `true`:再生前にソフトリスタート。`false`:現在の状態から開始 |

### `movie` 関数

| 関数 | 説明 |
|---|---|
| `movie.frame_advance()` | 1フレーム待つ |
| `movie.wait_scene(name)` | アクティブなシーンが `name` になるまで待つ(3600フレームで失敗) |
| `movie.wait_map(id [, limit])` | マップ `id` が読み込まれ、遷移が終わるまで待つ(既定の上限 3600フレーム) |
| `movie.map()` | 現在のマップ ID(無ければ `""`) |
| `movie.scene()` | アクティブなシーン名 |
| `movie.chat_open()` | メッセージウィンドウが開いている間 `true`(`MessageWindowManager.IsOpen`) |
| `movie.restart([scene \| keepTable])` | スクリプト内からソフトリスタート |
| `movie.log(text)` | ログに `[script] frame N: text` を出力 |
| `movie.seed(n)` | `UnityEngine.Random.InitState(n)`:ゲームの乱数状態を固定(「乱数」の節を参照) |
| `movie.dump(label)` | 実行結果を比較するため `[state] label \| map pos dir world steps play kills rv fc ft ...` を出力(`kills` = 青鬼のマス、`rv` = 次の乱数値、`fc` / `ft` = `Time.frameCount` / `Time.fixedTime`) |

### `key` 関数

| 関数 | 説明 |
|---|---|
| `key.hold(name)` | キーを押す(離すまで押したまま) |
| `key.release(name)` | キーを離す |

名前は `UnityEngine.InputSystem.Key` の名前(`A`〜`Z`、`Space`、`LeftArrow` など)と、別名 `Left`、`Right`、`Up`、`Down`、`Return`、`Esc`、`Shift`、`Ctrl`、`Alt` が使えます。

### ヒント

- **フレーム数ではなくイベントを待つ。** 高速モードでは読み込みにかかるフレーム数が変わるので、`wait_scene`、`wait_map`、会話ヘルパーを使ってください。
- Lua の `if` は一度評価されるだけで、待ちません。`wait_*` か、`movie.frame_advance()` を使ったループで待ちます。
- キー入力でしか到達できないマップに `wait_map` を使わないでください。スクリプトが停止し、キーを押せなくなります。代わりに `movie.map()` を繰り返し確認します(サンプルの `chatUntilMap` を参照)。
- Lua のコメントは `--` です。サンドボックスには `io`、`os`、`require` がありません。
- 会話ヘルパー(サンプルの `processChat`、`processChatAll`、`chatUntilMap`)は、`movie.chat_open()` が `true` の間 `interval` フレームごとに Enter を押します。会話の間にカットシーンなどで長い空きがあるため、`timeout` は大きめにしてください。
- **フレーム数ではなくマス数で歩く。** 方向キーを決まったフレーム数だけ押す方法は不安定です。`movie.pos()` が必要な回数だけ変わるまで押し続けてから離してください([`samples/walk.lua`](samples/walk.lua) の `walk` を参照)。スクリプトが送るのはキー入力だけなので、通常の入力のままです。離した時点で歩き始めたマスは自動で最後まで進むため、次の操作の前に約20フレーム待ってください。

## 再現性の確認

スクリプトの決まった位置に `movie.dump("label")` を入れ、`F10` で数回実行してから、次を実行します。

```powershell
.\tools\compare.ps1 -Ignore play,steps,fc,ft                          # ログ内の直近2回を比較
.\tools\compare.ps1 -A 0 -B 1 -Ignore play,steps,fc,ft                # 1回目と2回目を比較
.\tools\compare.ps1 -Log a.log -LogB b.log -Ignore play,steps,fc,ft   # 2つのログの最後の実行を比較
```

`-Ignore` は比較から外す `[state]` の項目です(`play`、`steps`、`fc`、`ft` は実行ごとに必ず変わります)。`-A` / `-B` は実行を選びます(0 = 最初、-1 = 最後)。BepInEx はゲーム起動のたびに `LogOutput.log` を上書きするため、ゲームを再起動してまたぐ比較をする場合は、先にログをコピーしてください。`[exec]` 行(後述)も比較し、最後に `RESULT: IDENTICAL` または差の数を表示します。

これまでの確認結果:ソフトリスタート後は、繰り返し実行した場合も、高速と通常速度の場合も、マップ・座標・向き・歩数が一致しました。プレイ時間(整数秒)は、秒をまたぐタイミングが数フレームずれることがあります。ゲーム起動直後の1回目だけ、マス内の細かい座標がわずかにずれたため、`restart = true`(既定値)を推奨します。

### 乱数

追ってくる青鬼にはランダム性があります。青鬼は1歩ごとに `BlueStar.Exec` でプレイヤーの現在のマスまでの最短経路を求め、最短の経路が複数ある場合は、方向を試す順番で選ばれる経路が決まります。この順番は1歩につき1回、`BlueStar.Enumerate` 内で `UnityEngine.Random.RandomRangeInt(0, 100)`(`< 7` / `< 70`)により抽選されます。ここでは `Lottery.Play` がインライン化されているため、`Lottery` へのフックは一度も呼ばれません。

最後のマップ遷移の後、青鬼が動き出す前に `movie.seed(n)` を呼んでください。シードと入力が同じなら、青鬼は毎回同じ経路を通ります。

```lua
movie.wait_map("30101007")
movie.seed(12345)        -- 青鬼が動き出すキー入力の前
movie.dump("seeded")     -- rv は毎回同じ値になるはず
```

ムービーの実行中、プラグインは経路の判断をすべてログに出力します(`BlueStar.Exec` への読み取り専用の Harmony postfix)。

```
[exec] frame 1506: start=(10,-4) dir=Left -> target=(2,-7) cost=11 move=Left
```

マップ 30101007 でシード 12345 を使って確認しました(青鬼29歩)。同じセッションでの繰り返し実行、ゲームを完全に再起動した後、`fast = true` と `fast = false` のいずれでも、青鬼の動きと `rv` の値が一致しました。シードなしでは実行ごとに経路が変わります。ひとつだけ違いが残ります。スクリプトを開始したときのゲームのシーン(タイトル画面かゲームオーバー画面か)によって、プレイヤーの歩き出しが1フレーム早い、または遅くなります。開始シーンごとには安定していて青鬼の動きは変わりませんが、`[exec]` の `target` と `[state]` の `world` に現れます。完全に同じ結果を得るには、毎回同じ状態(例:起動直後のタイトル画面)から始めてください。

## ソフトリスタートの仕組み

このゲームは起動処理を一度しか行わない(`SceneController.IsFirstSceneBooted`)ため、`LoadScene(0)` だけでは止まってしまいます。プラグインは `SceneController` の静的な状態(シーン表、タスクキュー、起動フラグ)をリセットし、`DontDestroyOnLoad` のオブジェクトを残したまま、起動シーンを読み直します。未対応:システム時刻の制御、およびゲームデータの静的変数がすべてリセットされているかの完全な確認。乱数は `movie.seed` でのみリセットされます。

## ビルド

.NET SDK と、BepInEx の interop が生成済みのゲームフォルダが必要です。

```powershell
git clone https://github.com/asd9176506911298/AoOni2-TAS.git
cd AoOni2-TAS
dotnet build -c Release -p:GameDir="C:\path\to\Aooni2"
```

ビルドすると `UniTAS.Il2cpp.dll` が `<GameDir>\BepInEx\plugins` にコピーされます。ゲームのアセンブリはゲームフォルダから参照し、このリポジトリには含みません。`Shirakami`(必要なら `Assembly-CSharp` も)は、プライベートメンバーにアクセスするため `BepInEx.AssemblyPublicizer.MSBuild` で公開化しています。

## ライセンス

TODO:ライセンスを選び、`LICENSE` ファイルを追加してください。
