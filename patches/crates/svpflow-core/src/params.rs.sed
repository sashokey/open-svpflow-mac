17i\
    Integer(i64),
25i\
            Some(Self::Integ@{crates/svpflow-core/src/params.rs:25:27:57}),
37i\
            Some(Self::Integ@{crates/svpflow-core/src/params.rs:48:27:54}
48i\
@{crates/svpflow-core/src/params.rs:25:0:23}Integ@{crates/svpflow-core/src/params.rs:25:27:46}round_integer_to_f64(*value)),
86i\
}\
\
fn round_integer_to@{crates/svpflow-core/src/frame_math.rs:163:5:30}\
    let [low0, low1, low2, low3, high0, high1, high2, high3]@{crates/svpflow1/src/half.rs:373:11:34}\
@{crates/svpflow1/src/analyse/metric.rs:223:0:15}i@{crates/svpflow1/src/half.rs:379:39:58}high0, high1, high2, high3]);\
    let low@{crates/svpflow-core/src/smooth.rs:483:18:41}low0, low1, low2, low3]);\
@{crates/svpflow-core/src/smooth.rs:2347:24:36}_base = f@{crates/svpflow-host/src/avs.rs:232:46:65}+ 1.0;\
@{crates/svpflow-core/src/metadata.rs:782:0:14}high).mul_add(word_base,@{crates/svpflow-core/src/smooth_engine.rs:76:23:35}ow))
356i\
        if let Ok(value) = text.parse::<i64>()\
            && !(negative && value == 0)\
        {\
            return Ok(Value::Integer(value));\
        }
$a\
\
#[cfg(test)]\
mod tests {\
    use super::parse;\
    use crate::smooth_options::Options;\
\
    #[test]\
    fn integer_literals_keep_all_signed_bits(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        for expected in [\
            i64::MIN,\
            -9_007_199_254_740_993,\
            9_007_199_254_740_993,\
            i64::MAX,\
        ] {\
@{crates/svpflow-core/src/layer.rs:111:8:32}parse(expected@{crates/svpflow2/src/filter.rs:1020:34:58}?;\
            assert_eq!(value.int_at(&[]), Some(expected));\
        }\
        @{crates/svpflow-core/src/params.rs:161}\
    }\
\
    #[test]\
    fn floating_options_round_large_integers_once_and_keep_signed_zero(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        for (input, expected) in [\
            ("-9223372036854775808", -9_223_372_036_854_775_808.0_f64),\
            ("-9007199254740995", -9_007_199_254_740_996.0),\
            ("-4294967297", -4_294_967_297.0),\
            ("-0", -0.0),\
            ("0", 0.0),\
            ("4294967295", 4_294_967_295.0),\
            ("9007199254740993", 9_007_199_254_740_992.0),\
            ("9223372036854775807", 9_223_372_036_854_775_808.0),\
        ] {\
@{crates/svpflow-core/src/layer.rs:111:8:32}parse(input@{crates/svpflow1/src/portable.rs:40:43:57}\
            assert_eq!(\
@{crates/svpflow-core/src/smooth_options.rs:819:0:33}]).map(f64::to_bits),\
    @{crates/svpflow-wasm/src/smoother.rs:202:0:20}ected.to_bits()),\
                "{input}"\
            );\
        }\
        @{crates/svpflow-core/src/params.rs:161}\
    }\
\
    #[test]\
    fn large_debug_flags_keep_the_requested_render_path_and_level(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
@{crates/svpflow-core/src/smooth_engine.rs:643:0:23}se(b"{debug:{flags:9007199254740993}}")?;\
@{crates/svpflow-core/src/smooth.rs:2641:4:20}!@{crates/svpflow-core/src/smooth_engine.rs:644:26:56}@{crates/svpflow-core/src/smooth_engine.rs:658:19:41});\
@{crates/svpflow-core/src/smooth_engine.rs:643:0:23}se(b"{debug:{flags:9223372036854775807}}")?;\
        assert_eq!(@{crates/svpflow-core/src/smooth_engine.rs:644:26:56}@{crates/svpflow2/src/reference.rs:707:48:60}.level, 3);\
        @{crates/svpflow-core/src/params.rs:161}\
    }\
\
    #[test]\
    fn numeric_coercions_preserve_boolean_float_and_fractional_options(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        @{crates/svpflow1/src/super_build.rs:377}\
            parse(b"{zero:0,negative:-4,ratio:-3.75,rate:2e2,overflow:9223372036854775808}")?;\
        assert_eq!(value.bool_at(&["zero"]), Some(false));\
        assert_eq!(value.bool_at(&["negative"]), Some(true));\
        assert_eq!(value.float_at(&["negative"]), Some(-4.0));\
        assert_eq!(value.int_at(&["ratio"]), Some(-3));\
        assert_eq!(value.int_at(&["rate"]), Some(200));\
        assert_eq!(value.int_at(&["overflow"]), None);\
        @{crates/svpflow-core/src/params.rs:161}\
    }\
}
