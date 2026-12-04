import Host

Random := [].{
	## OS の乱数源から種をもらう。値は 0 以上 2147483647 未満の I64。
	## （アプリ側で型変換しなくて済むよう、ホスト側で範囲を絞っている）
	seed! : {} => Try(I64, [RandomErr(Str), ..])
	seed! = |_| {
		match Host.random_seed!({}) {
			Ok(v) => Ok(v)
			Err(RandomErr(msg)) => Err(RandomErr(msg))
		}
	}
}
