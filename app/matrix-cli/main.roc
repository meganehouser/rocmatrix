app [main!] {
	cli: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
	rain: "../../rain/main.roc",
	roc: "0.1.0",
}

import cli.Stdout
import cli.Sleep
import cli.OsStr
import cli.Random
import rain.Rain

# rustmatrix 風デジタルレイン（basic-cli 版）
# 終了は Ctrl-C。実行は: roc app/matrix-cli/main.roc; tput cnorm; tput rmcup

esc = "\u(001b)"
frame_ms = 50

# basic-cli には端末サイズ取得がないので固定
rows = 24
cols = 80

main! : List(OsStr) => Try({}, _)
main! = |_args| {
	seed_u32 = Random.seed_u32!()?
	seed = seed_u32.to_i64()

	Stdout.write!("${esc}[?1049h${esc}[?25l${esc}[2J")?
	loop!(Rain.init(seed, rows, cols))
}

loop! = |state| {
	next = Rain.step(state)
	Stdout.write!(Rain.render(next))?
	Sleep.millis!(frame_ms)?
	loop!(next)
}
