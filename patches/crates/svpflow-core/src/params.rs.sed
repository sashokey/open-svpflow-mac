17i\
    Integer(i64),
23i\
    @{crates/svpflow-core/src/layer.rs:23}\
@{crates/svpflow-capi/src/host.rs:160:0:12}peed@{crates/svpflow1/src/analyse/params.rs:497:21:38}u8 {\
        match@{crates/svpflow-core/src/params.rs:24:7:30} {\
            Some(1) => 1,\
            Some(2) => 2,\
            Some(3..) => 3,\
            @{crates/svpflow-host/src/vs4.rs:189}\
        }\
    }\

29i\
@{crates/svpflow-core/src/params.rs:29:0:23}Integ@{crates/svpflow-core/src/params.rs:29:27:57}),
41i\
@{crates/svpflow-core/src/params.rs:29:0:23}Integ@{crates/svpflow-core/src/params.rs:52:27:54}
52i\
@{crates/svpflow-core/src/params.rs:29:0:23}Integ@{crates/svpflow-core/src/params.rs:29:27:46}round_integer_to_f64(*value)),
90i\
}\
\
fn round_integer_to@{crates/svpflow-core/src/frame_math.rs:163:5:30}\
    let [low0, low1, low2, low3, high0, high1, high2, high3]@{crates/svpflow1/src/half.rs:364:11:34}\
@{crates/svpflow1/src/analyse/metric.rs:223:0:15}i@{crates/svpflow1/src/half.rs:370:39:58}high0, high1, high2, high3]);\
    let low@{crates/svpflow-core/src/smooth.rs:483:18:41}low0, low1, low2, low3]);\
@{crates/svpflow-core/src/smooth.rs:2750:24:36}_base = f@{crates/svpflow-host/src/avs.rs:232:46:65}+ 1.0;\
@{crates/svpflow-core/src/metadata.rs:782:0:14}high).mul_add(word_base,@{crates/svpflow-core/src/smooth_engine.rs:76:23:35}ow))
360i\
@{crates/svpflow2/src/gpu.rs:361:4:22}value) =@{crates/svpflow-core/src/params.rs:367:7:21}i64>()\
            && !(@{crates/svpflow1/src/analyse/field.rs:1273:22:34}value == 0)\
        {\
@{crates/svpflow-core/src/params.rs:186:0:29}@{crates/svpflow-wasm/webgpu.js:342:38:53};\
        }
$a\
\
#[cfg(test)]\
mod tests {\
@{crates/svpflow-core/src/renderer.rs:2147:0:15}parse;\
    @{crates/svpflow-core/src/smooth_engine.rs:20:0:27}Options;\
\
    #[test]\
    fn integer_literals_keep_all_signed_bits(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        for expected in [\
    @{crates/svpflow2/src/frame.rs:520:0:16},\
            -9_007_199_254_740_993,\
            9_007_199_254_740_993,\
    @{crates/svpflow2/src/frame.rs:518:0:16},\
        ] {\
@{crates/svpflow-core/src/layer.rs:133:8:32}parse(expected@{crates/svpflow2/src/filter.rs:1027:34:58}?;\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}@{crates/svpflow-core/src/smooth_options.rs:210:24:39}]),@{crates/svpflow-core/src/smooth.rs:210:30:45});\
        }\
        @{crates/svpflow-core/src/params.rs:165}\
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
@{crates/svpflow-core/src/layer.rs:133:8:32}parse(input@{crates/svpflow1/src/portable.rs:40:43:57}\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}\
@{crates/svpflow-core/src/smooth_options.rs:819:0:33}]).map(f64::to_bits),\
    @{crates/svpflow-wasm/src/smoother.rs:202:0:20}ected.to_bits()),\
                "{input}"\
            );\
        }\
        @{crates/svpflow-core/src/params.rs:165}\
    }\
\
    #[test]\
    fn large_debug_flags_keep_the_requested_render_path_and_level(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
@{crates/svpflow-core/src/smooth_engine.rs:643:0:23}se(b"{debug:{flags:9007199254740993}}")?;\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!@{crates/svpflow-core/src/smooth_engine.rs:644:26:56}@{crates/svpflow-core/src/smooth_engine.rs:658:19:41});\
@{crates/svpflow-core/src/smooth_engine.rs:643:0:23}se(b"{debug:{flags:9223372036854775807}}")?;\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_engine.rs:644:26:56}@{crates/svpflow2/src/reference.rs:753:48:60}.level, 3);\
        @{crates/svpflow-core/src/params.rs:165}\
    }\
\
    #[test]\
    fn numeric_coercions_preserve_boolean_float_and_fractional_options(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        @{crates/svpflow1/src/super_build.rs:377}\
            parse(b"{zero:0,negative:-4,ratio:-3.75,rate:2e2,overflow:9223372036854775808}")?;\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:784:16:33}zero"]),@{crates/svpflow-core/src/params.rs:34:31:43});\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:836:21:39}egative"]), Some(true));\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:208:24:42}negative"]), Some(-4.0));\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:203:21:40}io"]), Some(-3));\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:203:21:42}]), Some(200));\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:210:24:40}overflow"]), None);\
        @{crates/svpflow-core/src/params.rs:165}\
    }\
}
