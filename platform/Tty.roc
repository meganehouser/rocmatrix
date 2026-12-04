import Host

## 端末の制御。
Tty := [].{
	## 入力を1文字ずつ・エコーなしで受け取るモードにする。
	## Ctrl-C (ISIG) と出力の改行変換 (OPOST) は残すので、\n はそのまま使える。
	enable_raw! : {} => Try({}, [TtyErr(Str), ..])
	enable_raw! = |_| {
		match Host.tty_enable_raw!({}) {
			Ok(v) => Ok(v)
			Err(TtyErr(msg)) => Err(TtyErr(msg))
		}
	}

	## enable_raw! の前の状態に戻す。
	disable_raw! : {} => Try({}, [TtyErr(Str), ..])
	disable_raw! = |_| {
		match Host.tty_disable_raw!({}) {
			Ok(v) => Ok(v)
			Err(TtyErr(msg)) => Err(TtyErr(msg))
		}
	}

	## 端末の大きさ（文字数）。
	size! : {} => Try({ cols : I64, rows : I64 }, [TtyErr(Str), ..])
	size! = |_| {
		match Host.tty_size!({}) {
			Ok(v) => Ok(v)
			Err(TtyErr(msg)) => Err(TtyErr(msg))
		}
	}

	## 最大 timeout_ms ミリ秒だけキー入力を待つ。
	## 押されたらそのバイト値 (0〜255)、押されなければ -1。0 を渡すと待たずに戻る。
	read_key! : I64 => Try(I64, [TtyErr(Str), ..])
	read_key! = |timeout_ms| {
		match Host.tty_read_key!(timeout_ms) {
			Ok(v) => Ok(v)
			Err(TtyErr(msg)) => Err(TtyErr(msg))
		}
	}
}
