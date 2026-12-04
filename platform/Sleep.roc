import Host

Sleep := [].{
	## 指定したミリ秒だけ止まる。
	millis! : I64 => Try({}, [SleepErr(Str), ..])
	millis! = |ms| {
		match Host.sleep_millis!(ms) {
			Ok(v) => Ok(v)
			Err(SleepErr(msg)) => Err(SleepErr(msg))
		}
	}
}
