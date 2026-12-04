## デジタルレインの計算と描画。副作用はなく、プラットフォームにも依存しない。
##
## アプリから使うのは次の3つだけ:
##   Rain.init(seed, rows, cols)  初期状態を作る
##   Rain.step(state)             1フレーム進める
##   Rain.render(state)           そのフレームで書く ANSI 文字列を作る
##
Rain := [].{
	# ---- 型 ----
	# 注釈が要る: 注釈がないと drops の型が「map を持つ何か」のまま残り、
	# step（Drop -> Drop）と render（Drop -> Str）の2つの map 呼び出しが衝突する。

	Drop : { col : I64, chance : I64, head : I64, len : I64, active : Bool }

	State : { seed : I64, frame : I64, rows : I64, drops : List(Drop) }

	# ---- 公開 API ----

	init : I64, I64, I64 -> State
	init = |seed, rows, cols| {
		seed,
		frame: 0,
		rows,
		drops: List.from_iter((0..<cols).iter())
			.map(|x| { col: x, chance: spawn_chance(seed, x), head: 0, len: 0, active: Bool.False }),
	}

	step : State -> State
	step = |state| {
		frame = state.frame + 1
		{ ..state, frame, drops: state.drops.map(|d| update_drop(d, state.seed, state.rows, frame)) }
	}

	render : State -> Str
	render = |state| {
		parts = state.drops.map(|d| draw_drop(d, state.seed, state.rows, state.frame))
		Str.join_with(parts, "")
	}

	# ---- 乱数 ----

	modulus : I64
	modulus = 2147483647

	lcg : I64 -> I64
	lcg = |s| (s * 48271) % modulus

	rand : I64, I64, I64 -> I64
	rand = |seed, frame, col| {
		s = (col * 7919 + frame * 104729 + seed) % modulus
		lcg(lcg(s))
	}

	## 列ごとの出現確率: 5〜50‰
	spawn_chance : I64, I64 -> I64
	spawn_chance = |seed, col| 5 + rand(seed + 99991, 0, col) % 46

	# ---- 更新 ----

	update_drop : Drop, I64, I64, I64 -> Drop
	update_drop = |drop, seed, rows, frame| {
		if drop.active {
			if drop.head - drop.len >= rows {
				{ ..drop, active: Bool.False }
			} else {
				{ ..drop, head: drop.head + 1 }
			}
		} else {
			r = rand(seed, frame, drop.col)
			if r % 1000 < drop.chance {
				{ ..drop, head: 0, len: 4 + (r / 1000) % 16, active: Bool.True }
			} else {
				drop
			}
		}
	}

	# ---- 描画 ----

	esc : Str
	esc = "\u(001b)"

	move_to : I64, I64 -> Str
	move_to = |row, col| "${esc}[${(row + 1).to_str()};${(col + 1).to_str()}H"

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

	draw_drop : Drop, I64, I64, I64 -> Str
	draw_drop = |drop, seed, rows, frame| {
		in_screen = |row| row >= 0 and row < rows
		bright = "${esc}[1;97m"
		green = "${esc}[0;32m"
		if drop.active {
			r = rand(seed, frame + 7, drop.col)
			head_str =
				if in_screen(drop.head) {
					"${move_to(drop.head, drop.col)}${bright}${pick_char(r)}"
				} else {
					""
				}
			body_str =
				if in_screen(drop.head - 1) {
					"${move_to(drop.head - 1, drop.col)}${green}${pick_char(r / 16)}"
				} else {
					""
				}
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
}

# ---- テスト（roc test rain/Rain.roc） ----

expect Rain.rand(42, 3, 5) == Rain.rand(42, 3, 5)

expect Rain.rand(1, 3, 5) != Rain.rand(2, 3, 5)

expect {
	c = Rain.spawn_chance(123, 7)
	c >= 5 and c <= 50
}

expect {
	d = { col: 0, chance: 20, head: 30, len: 3, active: Bool.True }
	Rain.update_drop(d, 0, 24, 1).active == Bool.False
}

expect {
	d = { col: 0, chance: 20, head: 5, len: 3, active: Bool.True }
	Rain.update_drop(d, 0, 24, 1).head == 6
}

expect {
	d = { col: 0, chance: 0, head: 0, len: 0, active: Bool.False }
	Rain.update_drop(d, 0, 24, 1).active == Bool.False
}

expect Rain.init(1, 24, 80).drops.len() == 80

expect Rain.render(Rain.init(1, 24, 80)) == ""
