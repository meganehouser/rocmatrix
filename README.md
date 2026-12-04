# roc-tty（rustmatrix 用の小さな TUI プラットフォーム）

roc-platform-template-zig に「端末を直接いじる機能」を足すための差分一式です。
テンプレートを clone して、ここのファイルを上書き・追記してください。

## 追加する機能

| Roc 側 | 中身（Zig） |
|---|---|
| `Stdout.write!` | 改行なしで書く（ANSI エスケープ用） |
| `Tty.enable_raw!` / `Tty.disable_raw!` | termios で行バッファとエコーを切る／戻す |
| `Tty.size!` | ioctl(TIOCGWINSZ) で行数・列数を取る |
| `Tty.read_key!(ms)` | poll で最大 ms ミリ秒待ってキーを1バイト読む。なければ -1 |
| `Sleep.millis!` | nanosleep |
| `Random.seed!` | getrandom で OS の乱数から種を取る |

## ファイルの置き場所

```
platform/Host.roc       → 上書き（テンプレートの 3 関数 + 追加 7 関数）
platform/Stdout.roc     → 上書き（line! に write! を追加）
platform/Tty.roc        → 新規
platform/Sleep.roc      → 新規
platform/Random.roc     → 新規
src/host_additions.zig  → 中身を src/host.zig の末尾に貼る（このファイル自体は置かない）
app/matrix/main.roc     → 新規（テンプレートの examples/ はそのまま残す）
rain/main.roc           → 新規（package ヘッダーだけ）
rain/Rain.roc           → 新規（雨の計算と描画。純粋関数のみ）
app/matrix-cli/main.roc → 新規（basic-cli 版。同じ rain パッケージを使う）
```

## platform/main.roc の変更（2か所）

`exposes` にモジュールを足す:

```roc
exposes [Random, Sleep, Stderr, Stdin, Stdout, Tty]
```

`hosted` に対応表を足す（テンプレートに合わせて名前順に並べておく）:

```roc
hosted {
    "roc_random_seed": Host.random_seed!,
    "roc_sleep_millis": Host.sleep_millis!,
    "roc_stderr_line": Host.stderr_line!,
    "roc_stdin_line": Host.stdin_line!,
    "roc_stdout_line": Host.stdout_line!,
    "roc_stdout_write": Host.stdout_write!,
    "roc_tty_disable_raw": Host.tty_disable_raw!,
    "roc_tty_enable_raw": Host.tty_enable_raw!,
    "roc_tty_read_key": Host.tty_read_key!,
    "roc_tty_size": Host.tty_size!,
}
```

## rain パッケージ

雨の計算と描画は `rain/` にローカルパッケージとして切り出してあり、
2つのアプリがどちらも `rain: "../../rain/main.roc"` で同じコードを使う。

- `app/matrix/`     … 自作 TTY プラットフォーム版（q で終了、端末サイズ自動）
- `app/matrix-cli/` … basic-cli 版（Ctrl-C で終了、80×24 固定）

公開 API は `Rain.init(seed, rows, cols)` / `Rain.step(state)` / `Rain.render(state)` の3つ。
テストは `roc test rain/Rain.roc`。

basic-cli 版は TTY プラットフォームのビルドなしで動くので、
パッケージの切り出しがうまくいったかはまずこちらで確かめるとよい:
`roc app/matrix-cli/main.roc; tput cnorm; tput rmcup`

## 手順

1. テンプレートを clone し、README どおりに一度ビルドが通ることを確認する
2. 上のファイルを配置し、platform/main.roc を編集する
3. グルーを作り直す:
   `roc glue <path-to-roc>/src/glue/src/ZigGlue.roc ./src/ ./platform/main.roc`
4. 生成された `src/roc_platform_abi.zig` を開き、`HostTty_sizeResult` などの型名と
   フィールド名が host_additions.zig の想定と合っているか確認する
5. host_additions.zig の中身を host.zig に貼り、`@export` の 7 行を既存の comptime ブロックに追加する
6. `zig build native -Doptimize=ReleaseSafe`
7. `roc app/matrix/main.roc` — q で終了

## 未検証の点（まずここを疑う）

- **rain パッケージ**: `Rain := [].{ ... }` の中で関数どうしを `rand(...)` のように
  そのまま呼べるか（だめなら `Rain.rand(...)` に）、ブロック外の `expect` から
  非公開の関数（`Rain.rand` など）を呼べるか、`roc test` がどのファイル指定で expect を拾うか

この一式は手元でビルドしていません。特に次の点はバージョン次第で調整が要りそうです。

- **Roc 側**: `Host := [].{ ... }` に関数本体まで書く書き方（テンプレートの Stdout.roc を見て合わせる）、
  `'q'` を I64 と比べる部分
- **グルー**: 生成される型名・フィールド名（`.ok` / `.err` / `.cols` / `.rows`）
- **Zig 0.16**: `std.posix.tcgetattr` / `poll` / `nanosleep` / `getrandom` の場所や名前。
  0.16 で I/O まわりが大きく変わっているので、見つからなければ `std.Io` 側の同等品を探す
- **stdin の二重読み**: テンプレートの HostEnv は stdin をバッファ付きで読む。
  同じアプリで `Stdin.line!` と `Tty.read_key!` を混ぜて使わないこと
