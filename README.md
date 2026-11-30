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

See [`samples/`](samples) for a complete script (title menu → new game → opening dialogue).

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
| `movie.dump(label)` | Log `[state] label \| map pos dir world steps play` for comparing runs |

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

## Reproducibility check

Add `movie.dump("label")` at fixed points of a script, run it several times with `F10`, then:

```powershell
.\tools\compare.ps1                        # last two runs
.\tools\compare.ps1 -A 0 -B 1 -IgnorePlay # first vs second, ignore play time
```

Observed so far: after a soft restart, repeated runs and fast vs normal speed give identical map, position, direction and step values. Play time (whole seconds) can cross a second a few frames apart. The first run after a cold game start differed slightly in sub-tile position, so keep `restart = true` (the default).

## How the soft restart works

The game boots only once (`SceneController.IsFirstSceneBooted`), so `LoadScene(0)` alone hangs. The plugin resets `SceneController`'s static state (scene tables, task queues, boot flag), keeps `DontDestroyOnLoad` objects, and loads the boot scene again. Not covered yet: RNG seed and system time control, and a full audit that all game data statics are reset.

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

完全なサンプル(タイトルメニュー → ニューゲーム → 冒頭の会話)は [`samples/`](samples) を参照してください。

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
| `movie.dump(label)` | 実行結果を比較するため `[state] label \| map pos dir world steps play` を出力 |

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

## 再現性の確認

スクリプトの決まった位置に `movie.dump("label")` を入れ、`F10` で数回実行してから、次を実行します。

```powershell
.\tools\compare.ps1                        # 直近2回を比較
.\tools\compare.ps1 -A 0 -B 1 -IgnorePlay # 1回目と2回目を比較(プレイ時間は無視)
```

これまでの確認結果:ソフトリスタート後は、繰り返し実行した場合も、高速と通常速度の場合も、マップ・座標・向き・歩数が一致しました。プレイ時間(整数秒)は、秒をまたぐタイミングが数フレームずれることがあります。ゲーム起動直後の1回目だけ、マス内の細かい座標がわずかにずれたため、`restart = true`(既定値)を推奨します。

## ソフトリスタートの仕組み

このゲームは起動処理を一度しか行わない(`SceneController.IsFirstSceneBooted`)ため、`LoadScene(0)` だけでは止まってしまいます。プラグインは `SceneController` の静的な状態(シーン表、タスクキュー、起動フラグ)をリセットし、`DontDestroyOnLoad` のオブジェクトを残したまま、起動シーンを読み直します。未対応:乱数シードとシステム時刻の制御、およびゲームデータの静的変数がすべてリセットされているかの完全な確認。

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
