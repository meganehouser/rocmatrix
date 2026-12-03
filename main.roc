app [main!] {
	cli: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
	roc: "0.1.0",
}

import cli.Stdout
import cli.Sleep
import cli.OsStr
import cli.Random

# rustmatrix 風のデジタルレイン（骨組み）
# 終了は Ctrl-C。終了後に端末が変なら `tput cnorm; tput rmcup` か `reset` を実行。

# ---- 設定 ----

width : I64
width = 80

height : I64
height = 24

frame_ms = 50

# ---- 状態 ----

# 1列につき雨粒1つ。head が先頭の行(0始まり)、len が尾の長さ。
# chance は新しい雨粒が落ちる確率（千分率）。列ごとに起動時にランダムで決める。
Drop : { col : I64, chance : I64, head : I64, len : I64, active : Bool }

# seed は起動時に OS から1回だけもらう乱数の種
State : { seed : I64, frame : I64, drops : List(Drop) }

init_state : I64 -> State
init_state = |seed| {
	seed,
	frame: 0,
	drops: List.from_iter((0..<width).iter())
		.map(|x| { col: x, chance: spawn_chance(seed, x), head: 0, len: 0, active: Bool.False }),
}

# ---- 乱数（状態を持たないハッシュ型） ----
# (種, フレーム, 列) から決まる疑似乱数。種が毎回違うので、実行ごとに違う雨になる。
# MINSTD LCG なので I64 でもオーバーフローしない。

modulus : I64
modulus = 2147483647

lcg : I64 -> I64
lcg = |s| (s * 48271) % modulus

rand : I64, I64, I64 -> I64
rand = |seed, frame, col| {
	s = (col * 7919 + frame * 104729 + seed) % modulus
	lcg(lcg(s))
}

# 列ごとの出現確率: 5〜50‰（0.5%〜5%）。
# フレーム番号と混ざらないよう、種をずらした別系列の乱数を使う。
spawn_chance : I64, I64 -> I64
spawn_chance = |seed, col| 5 + rand(seed + 99991, 0, col) % 46

# ---- 更新（純粋関数） ----

step : State -> State
step = |state| {
	frame = state.frame + 1
	{ ..state, frame, drops: state.drops.map(|d| update_drop(d, state.seed, frame)) }
}

update_drop : Drop, I64, I64 -> Drop
update_drop = |drop, seed, frame| {
	if drop.active {
		if drop.head - drop.len >= height {
			{ ..drop, active: Bool.False }
		} else {
			{ ..drop, head: drop.head + 1 }
		}
	} else {
		r = rand(seed, frame, drop.col)
		# 列ごとの確率 chance（千分率）で新しい雨粒を落とす
		if r % 1000 < drop.chance {
			{ ..drop, head: 0, len: 4 + (r / 100) % 16, active: Bool.True }
		} else {
			drop
		}
	}
}

# ---- 描画（純粋関数で文字列を作る） ----

esc = "\u(001b)"

move_to : I64, I64 -> Str
move_to = |row, col| "${esc}[${(row + 1).to_str()};${(col + 1).to_str()}H"

bright = "${esc}[1;97m"

green = "${esc}[0;32m"

pick_char : I64 -> Str
pick_char = |r| {
	match r % 16 {
		0 => "ｱ"
		1 => "ｲ"
		2 => "ｳ"
		3 => "ｴ"
		4 => "ｵ"
		5 => "ｶ"
		6 => "ｷ"
		7 => "ｸ"
		8 => "ｹ"
		9 => "ｺ"
		10 => "0"
		11 => "1"
		12 => "7"
		13 => "Z"
		14 => ":"
		_ => "*"
	}
}

in_screen : I64 -> Bool
in_screen = |row| row >= 0 and row < height

draw_drop : Drop, I64, I64 -> Str
draw_drop = |drop, seed, frame| {
	if drop.active {
		r = rand(seed, frame + 7, drop.col)
		# 先頭: 白く光る文字
		head_str =
			if in_screen(drop.head) {
				"${move_to(drop.head, drop.col)}${bright}${pick_char(r)}"
			} else {
				""
			}
		# 1つ上: 緑に戻す
		body_str =
			if in_screen(drop.head - 1) {
				"${move_to(drop.head - 1, drop.col)}${green}${pick_char(r / 16)}"
			} else {
				""
			}
		# 尾の端: 消す
		tail = drop.head - drop.len
		erase_str =
			if in_screen(tail) {
				"${move_to(tail, drop.col)} "
			} else {
				""
			}
		"${head_str}${body_str}${erase_str}"
	} else {
		""
	}
}

render : State -> Str
render = |state| {
	parts = state.drops.map(|d| draw_drop(d, state.seed, state.frame))
	Str.join_with(parts, "")
}

# ---- 副作用はここだけ ----

main! : List(OsStr) => Try({}, _)
main! = |_args| {
	# OS の乱数源から種を1つもらう（U32 なので I64 に安全に広げられる）
	seed_u32 = Random.seed_u32!()?
	seed = seed_u32.to_i64()

	# 代替画面に切り替え・カーソル非表示・画面クリア
	Stdout.write!("${esc}[?1049h${esc}[?25l${esc}[2J")?
	loop!(init_state(seed))
}

loop! : State => Try({}, _)
loop! = |state| {
	next = step(state)
	Stdout.write!(render(next))?
	Sleep.millis!(frame_ms)?
	loop!(next)
}

# ---- テスト（roc test main.roc） ----

expect rand(42, 3, 5) == rand(42, 3, 5)

expect rand(1, 3, 5) != rand(2, 3, 5)

expect rand(0, 1, 1) >= 0 and rand(0, 1, 1) < modulus

expect {
	d = { col: 0, chance: 20, head: 5, len: 3, active: Bool.True }
	update_drop(d, 0, 1).head == 6
}

expect {
	d = { col: 0, chance: 20, head: height + 3, len: 3, active: Bool.True }
	update_drop(d, 0, 1).active == Bool.False
}

expect draw_drop({ col: 0, chance: 20, head: 0, len: 0, active: Bool.False }, 0, 0) == ""

expect {
	c = spawn_chance(123, 7)
	c >= 5 and c <= 50
}

# chance が 0 なら雨粒は始まらない
expect {
	d = { col: 0, chance: 0, head: 0, len: 0, active: Bool.False }
	update_drop(d, 0, 1).active == Bool.False
}
