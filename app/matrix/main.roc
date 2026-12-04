app [main!] {
	pf: platform "../../platform/main.roc",
	rain: "../../rain/main.roc",
}

import pf.Stdout
import pf.Tty
import pf.Sleep
import pf.Random
import rain.Rain

# rustmatrix 風デジタルレイン（自作 TTY プラットフォーム版）
# q で終了。端末の大きさに自動で合わせる。

esc = "\u(001b)"
frame_ms = 50

main! : List(Str) => Try({}, _)
main! = |_args| {
	seed = Random.seed!({})?
	size = Tty.size!({})?

	Tty.enable_raw!({})?
	# 代替画面・カーソル非表示・画面クリア
	Stdout.write!("${esc}[?1049h${esc}[?25l${esc}[2J")?

	result = loop!(Rain.init(seed, size.rows, size.cols))

	# ループがエラーで抜けても、後片付けはしてから結果を返す
	Stdout.write!("${esc}[0m${esc}[?25h${esc}[?1049l")?
	Tty.disable_raw!({})?
	result
}

loop! = |state| {
	next = Rain.step(state)
	Stdout.write!(Rain.render(next))?
	Sleep.millis!(frame_ms)?
	key = Tty.read_key!(0)?
	if key == 'q' {
		Ok({})
	} else {
		loop!(next)
	}
}
