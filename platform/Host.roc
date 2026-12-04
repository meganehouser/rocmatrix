## ホスト（Zig）が実装する関数の一覧。アプリは直接使わず、Stdout / Tty / Sleep / Random を使う。
## 上の3つはテンプレートにもともとあるもの。下の7つが追加分。
Host := [].{
	stderr_line! : Str => Try({}, [StderrErr(Str)])
	stdin_line! : {} => Try(Str, [StdinErr(Str)])
	stdout_line! : Str => Try({}, [StdoutErr(Str)])

	# --- 追加 ---
	random_seed! : {} => Try(I64, [RandomErr(Str)])
	sleep_millis! : I64 => Try({}, [SleepErr(Str)])
	stdout_write! : Str => Try({}, [StdoutErr(Str)])
	tty_disable_raw! : {} => Try({}, [TtyErr(Str)])
	tty_enable_raw! : {} => Try({}, [TtyErr(Str)])
	tty_read_key! : I64 => Try(I64, [TtyErr(Str)])
	tty_size! : {} => Try({ cols : I64, rows : I64 }, [TtyErr(Str)])
}
