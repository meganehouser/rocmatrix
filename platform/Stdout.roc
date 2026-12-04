import Host

Stdout := [].{
	## 文字列と改行を書く。
	line! : Str => Try({}, [StdoutErr(Str), ..])
	line! = |msg| {
		match Host.stdout_line!(msg) {
			Ok(v) => Ok(v)
			Err(StdoutErr(err)) => Err(StdoutErr(err))
		}
	}

	## 改行なしでそのまま書く（ANSI エスケープ用）。
	write! : Str => Try({}, [StdoutErr(Str), ..])
	write! = |msg| {
		match Host.stdout_write!(msg) {
			Ok(v) => Ok(v)
			Err(StdoutErr(err)) => Err(StdoutErr(err))
		}
	}
}
