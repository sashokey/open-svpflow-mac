44i\
    Integer(i64),
50i\
    @{crates/svpflow-core/src/layer.rs:23}\
@{crates/svpflow-capi/src/host.rs:160:0:12}peed@{crates/svpflow1/src/analyse/params.rs:513:21:38}u8 {\
        match@{crates/svpflow-core/src/params.rs:51:7:30} {\
            Some(1) => 1,\
            Some(2) => 2,\
            Some(3..) => 3,\
            @{crates/svpflow-host/src/vs4.rs:189}\
        }\
    }\

56i\
@{crates/svpflow-core/src/params.rs:56:0:23}Integ@{crates/svpflow-core/src/params.rs:56:27:57}),
68i\
@{crates/svpflow-core/src/params.rs:56:0:23}Integ@{crates/svpflow-core/src/params.rs:79:27:54}
79i\
@{crates/svpflow-core/src/params.rs:56:0:23}Integ@{crates/svpflow-core/src/params.rs:56:27:46}round_integer_to_f64(*value)),
104i\
    fn gpu_index@{crates/svpflow1/src/analyse/gpu.rs:637:21:47}\
        @{crates/svpflow-core/src/params.rs:29}\
            Self::@{crates/svpflow-wasm/webgpu.js:342:38:52} =>@{crates/svpflow-capi/src/host.rs:46:16:28}@{crates/svpflow-core/src/metadata.rs:782:9:28}*value).ok()?).ok(),\
           @{crates/svpflow-core/src/params.rs:113:23:45}>@{crates/svpflow-core/src/params.rs:139:46:70},\
            @{crates/svpflow-capi/src/host.rs:175}\
        }\
    }\

113i\
@{crates/svpflow-core/src/params.rs:116:0:30}item.gpu_index(@{crates/svpflow-host/src/hardware.rs:357:37:54}
113,116d
126i\
@{crates/svpflow-core/src/params.rs:56:0:23}Integer(_) | @{crates/svpflow-core/src/params.rs:126:17:84}
126d
139i\
    @{crates/svpflow-core/src/params.rs:152:0:19} => value.gpu_index()@{crates/svpflow2/src/gpu.rs:4346:8:25}ize != 0)\
@{crates/svpflow-wasm/src/smoother.rs:122:4:35}@{crates/svpflow-core/src/params.rs:143:27:67}@{crates/svpflow-core/src/params.rs:332:68:80}
139,143d
164i\
}\
\
fn round_integer_to@{crates/svpflow-core/src/frame_math.rs:163:5:30}\
    let [low0, low1, low2, low3, high0, high1, high2, high3]@{crates/svpflow1/src/half.rs:371:11:34}\
@{crates/svpflow1/src/analyse/metric.rs:223:0:15}i@{crates/svpflow1/src/half.rs:377:39:58}high0, high1, high2, high3]);\
    let low@{crates/svpflow-core/src/smooth.rs:483:18:41}low0, low1, low2, low3]);\
@{crates/svpflow-core/src/smooth.rs:2750:24:36}_base =@{crates/svpflow-core/src/params.rs:168:75:96}+ 1.0;\
@{crates/svpflow-core/src/metadata.rs:782:0:14}high).mul_add(word_base,@{crates/svpflow-core/src/smooth_engine.rs:76:23:35}ow))
442i\
@{crates/svpflow2/src/gpu.rs:369:4:22}value) =@{crates/svpflow-core/src/params.rs:449:7:21}i64>()\
            && !(@{crates/svpflow1/src/analyse/field.rs:1273:22:34}value == 0)\
        {\
@{crates/svpflow-core/src/params.rs:268:0:29}@{crates/svpflow-wasm/webgpu.js:342:38:53};\
        }
$a\
\
#[cfg(test)]\
mod tests {\
@{crates/svpflow-core/src/renderer.rs:2147:0:15}parse;\
    @{crates/svpflow-core/src/smooth_engine.rs:20:0:27}Options;\
\
    #[test]\
    fn gpu_routing_preserves_integer_ids_and_checks_explicit_ranges(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
@{crates/svpflow-core/src/smooth.rs:2232:0:19}@{crates/svpflow-capi/src/lib.rs:740:24:36};\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}parse(b"{gpuid:2}")?@{crates/svpflow-core/src/smooth_options.rs:864:28:46}@{crates/svpflow-host/src/hardware.rs:319:7:29}2));\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}parse(b"{gpuid:-1}")?@{crates/svpflow-core/src/smooth_options.rs:864:28:46} @{crates/svpflow-core/src/params.rs:130:24:43};\
@{crates/svpflow-core/src/smooth_engine.rs:643:0:23}se(b"{gpuid:[2,0.0],gpu_stripe:3}")?;\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:864:23:46}@{crates/svpflow-host/src/hardware.rs:264:7:31}Box::new([2, 0])));\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:865:20:40} 3);\
        for invalid in ["-1", "1.5", "4294967296", "true"] {\
@{crates/svpflow-core/src/layer.rs:133:8:32}parse@{crates/svpflow-capi/src/lib.rs:751:47:59}gpuid:[{invalid}],@{crates/svpflow-capi/src/lib.rs:463:32:44}invalid}}}@{crates/svpflow-host/src/opencl.rs:260:46:60}?;\
@{crates/svpflow-core/src/smooth.rs:3044:0:20}@{crates/svpflow2/src/peel.rs:467:8:29}.is_err());\
@{crates/svpflow-core/src/smooth.rs:3044:0:20}@{crates/svpflow-core/src/smooth_options.rs:865:20:38}.is_err());\
        }\
        @{crates/svpflow-core/src/params.rs:247}\
    }\
\
    #[test]\
    fn integer_literals_keep_all_signed_bits(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
        for expected in [\
    @{crates/svpflow2/src/frame.rs:520:0:16},\
            -9_007_199_254_740_993,\
            9_007_199_254_740_993,\
    @{crates/svpflow2/src/frame.rs:518:0:16},\
        ] {\
@{crates/svpflow-core/src/layer.rs:133:8:32}parse(expected@{crates/svpflow2/src/filter.rs:1046:34:58}?;\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}@{crates/svpflow-core/src/smooth_options.rs:214:24:39}]),@{crates/svpflow-core/src/smooth.rs:210:30:45});\
        }\
        @{crates/svpflow-core/src/params.rs:247}\
    }\
\
    #[test]\
    fn floating_options_round_large_integers_once_and_keep_signed_zero(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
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
@{crates/svpflow-core/src/smooth_options.rs:828:0:33}]).map(f64::to_bits),\
    @{crates/svpflow-wasm/src/smoother.rs:202:0:20}ected.to_bits()),\
                "{input}"\
            );\
        }\
        @{crates/svpflow-core/src/params.rs:247}\
    }\
\
    #[test]\
    fn large_debug_flags_keep_the_requested_render_path_and_level(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
@{crates/svpflow-core/src/smooth_engine.rs:643:0:23}se(b"{debug:{flags:9007199254740993}}")?;\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!@{crates/svpflow-core/src/smooth_engine.rs:644:26:57}@{crates/svpflow-core/src/smooth_engine.rs:658:19:41});\
@{crates/svpflow-core/src/smooth_engine.rs:643:0:23}se(b"{debug:{flags:9223372036854775807}}")?;\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_engine.rs:644:26:57}@{crates/svpflow2/src/reference.rs:798:48:60}.level, 3);\
        @{crates/svpflow-core/src/params.rs:247}\
    }\
\
    #[test]\
    fn numeric_coercions_preserve_boolean_float_and_fractional_options(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
        @{crates/svpflow1/src/super_build.rs:377}\
            parse(b"{zero:0,negative:-4,ratio:-3.75,rate:2e2,overflow:9223372036854775808}")?;\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:793:16:33}zero"]),@{crates/svpflow-core/src/params.rs:61:31:43});\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:845:21:39}egative"]), Some(true));\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:212:24:42}negative"]), Some(-4.0));\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:207:21:40}io"]), Some(-3));\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:207:21:42}]), Some(200));\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:214:24:40}overflow"]), None);\
        @{crates/svpflow-core/src/params.rs:247}\
    }\
}
