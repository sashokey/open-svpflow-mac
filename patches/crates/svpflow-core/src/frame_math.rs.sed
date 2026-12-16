1i\
const RATE_OVERFLOW@{crates/svpflow2/src/blend.rs:20:8:20} = (0, 0);\

17i\
@{crates/svpflow-core/src/frame_math.rs:17:0:16} = normalize(@{crates/svpflow-core/src/frame_math.rs:17:23:41},@{crates/svpflow-core/src/frame_math.rs:18:22:41});\
@{crates/svpflow-core/src/frame_math.rs:19:0:16}, ratio@{crates/svpflow-core/src/frame_math.rs:19:29:46}\
            (rate, multiply_rates(rate, (source_@{crates/svpflow2/src/peel.rs:557:38:53}_fps_num)))\
@{crates/svpflow-core/src/smooth_options.rs:372:0:25}fps_num =@{crates/svpflow-wasm/src/smoother.rs:34:36:51}ps_den == 0 {\
            ((0, 1), (0, 1))
17,20d
22i\
            (multiply_rates(rate, (source_@{crates/svpflow-core/src/smooth_options.rs:356:27:42}_fps_den)), rate)
22,25d
27,30d
32i\
@{crates/svpflow-capi/src/lib.rs:567:0:21}fps.0,\
@{crates/svpflow-capi/src/lib.rs:568:0:21}fps.1,\
@{crates/svpflow-core/src/frame_math.rs:34:0:21}: ratio.0,\
@{crates/svpflow-core/src/frame_math.rs:35:0:21}: ratio.1,
32,35d
37i\
    }\
\
@{crates/svpflow1/src/analyse/field.rs:483:0:19}s_representable@{crates/svpflow1/src/analyse/gpu.rs:104:16:32}\
       @{crates/svpflow2/src/vs.rs:11:20:33} != 0 &&@{crates/svpflow-core/src/frame_math.rs:133:80:96}!= 0
43i\
@{crates/svpflow-core/src/frame_math.rs:55:0:38} * @{crates/svpflow-core/src/frame_math.rs:55:54:80};\
@{crates/svpflow2/src/light.rs:506:4:25}@{crates/svpflow-core/src/frame_math.rs:65:17:44};\
@{crates/svpflow-core/src/smooth.rs:524:0:19}@{crates/svpflow-core/src/frame_math.rs:44:8:26} divisor /@{crates/svpflow-core/src/smooth.rs:897:71:87}\
@{crates/svpflow-core/src/frame_math.rs:61:0:22}(scaled + bias) / divisor)
43,48d
132i\
@{crates/svpflow-core/src/renderer.rs:3125:4:21}vals@{crates/svpflow-core/src/frame_math.rs:55:18:37}s) - 1;\
@{crates/svpflow-core/src/frame_math.rs:43:0:22}ntervals *@{crates/svpflow-core/src/frame_math.rs:65:17:44} / @{crates/svpflow-core/src/frame_math.rs:55:54:80};\
@{crates/svpflow-core/src/frame_math.rs:61:0:22}scaled + 1)
132,134d
142i\
fn multiply_rates@{crates/svpflow-core/src/layer.rs:29:12:35}, (factor_num, factor_@{crates/svpflow-core/src/layer.rs:29:19:40}@{crates/svpflow-core/src/frame_math.rs:142:36:48}\
@{crates/svpflow2/src/core.rs:520:12:30}), Some(d)) = (num@{crates/svpflow-core/src/renderer.rs:2914:16:29}factor_num), d@{crates/svpflow-wasm/src/lib.rs:776:14:29}factor_den)) {\
@{crates/svpflow2/src/gpu/layer.rs:189:4:20}ormalize(n, d);\
    }\
    let (factor_num, factor@{crates/svpflow-core/src/frame_math.rs:27:29:47}factor_num, factor_den);\
    let (num, factor@{crates/svpflow-core/src/frame_math.rs:27:29:47}num, factor_den);\
    let (factor_num, @{crates/svpflow-core/src/frame_math.rs:27:30:47}factor_num, den);\
@{crates/svpflow2/src/gpu.rs:1526:4:16}um@{crates/svpflow-core/src/renderer.rs:2914:16:29}factor_num), d@{crates/svpflow-wasm/src/lib.rs:776:14:29}factor_den)) {\
        (Some(n), Some(d)) => (n, d),\
        _ => RATE_OVERFLOW,\
    }\
}\

146i\
    let Ok(divisor)@{crates/svpflow2/src/blend.rs:165:18:35}@{crates/svpflow-core/src/frame_math.rs:146:14:57}@{crates/svpflow-core/src/renderer.rs:3243}\
@{crates/svpflow-core/src/layer.rs:533:4:20}1, 1);\
    };\
    (n@{crates/svpflow2/src/blend.rs:943:30:42}, den / divisor)
146,150d
178,185d
$a\
\
#[cfg(test)]\
mod tests {\
@{crates/svpflow-core/src/renderer.rs:2147:0:15}Timing;\
    @{crates/svpflow-core/src/smooth_engine.rs:15}\
    @{crates/svpflow-core/src/smooth_engine.rs:20:0:37}@{crates/svpflow-core/src/smooth_engine.rs:20:54:66}\
\
   @{crates/svpflow-core/src/smooth_engine.rs:690:7:25}@{crates/svpflow-core/src/params.rs:1:13:25}@{crates/svpflow-core/src/frame_math.rs:128:33:51}Result<i32, String> {\
        @{crates/svpflow-wasm/src/smoother.rs:38}\
@{crates/svpflow-capi/src/lib.rs:567:0:21}1,\
@{crates/svpflow-capi/src/lib.rs:568:0:21}1,\
            width: 640,\
            height: 360,\
        };\
@{crates/svpflow-core/src/smooth_engine.rs:644:0:47}@{crates/svpflow1/src/portable.rs:40:22:36}input)?, 0);\
@{crates/svpflow-core/src/smooth_engine.rs:648:0:40}&source);\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}@{crates/svpflow-core/src/smooth_engine.rs:645:11:34}ok());\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}@{crates/svpflow2/src/filter.rs:225:15:43}source).is_ok());\
        Ok(@{crates/svpflow2/src/core.rs:1054:30:47}ource)@{crates/svpflow2/src/core.rs:853:32:51}frames))\
    }\
\
    #[test]\
    fn maximum_rate_includes_the_last_frame_before_clamping() {\
@{crates/svpflow2/src/core.rs:1949:12:32}b"{rate:{num:9223372036854775807,den:1}}";\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-wasm/src/lib.rs:197:22:36}input, 2), Ok(i32::MAX));\
    }\
\
    #[test]\
    fn minimum_rate_numerator_can_be_divided_by_negative_one() {\
@{crates/svpflow2/src/core.rs:1949:12:32}b"{rate:{num:-9223372036854775808,den:-1}}";\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-wasm/src/lib.rs:197:22:36}input, 2), Ok(i32::MAX));\
    }\
\
    #[test]\
    fn large_rate_factors_preserve_the_quotient_before_clamping() {\
@{crates/svpflow2/src/core.rs:1949:12:32}b"{rate:{num:9223372036854775807,den:9223372036854775806}}";\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-wasm/src/lib.rs:197:22:36}input, 3), Ok(3));\
    }\
\
    #[test]\
    fn large_relative_rate_preserves_source_indices_and_phase() {\
@{crates/svpflow2/src/core.rs:1054:4:25}@{crates/svpflow-core/src/smooth_options.rs:356:8:20}\
            1,\
            1,\
            @{crates/svpflow-capi/src/lib.rs:501}\
            8_000_000_000_000_000_001,\
            4_000_000_000_000_000_000,\
        );\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_engine.rs:691:13:38}4), 7);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow2/src/core.rs:2375:8:28}5, false), 2);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow2/src/core.rs:2375:8:28}5, true), 2);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow2/src/core.rs:2375:8:28}6, true), 3);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow2/src/core.rs:2390:8:25}5,@{crates/svpflow2/src/core.rs:2375:7:28}5, false)), 128);\
    }\
\
    #[test]\
    fn reducible_rate_products_are_reduced_before_narrowing() {\
    @{crates/svpflow1/src/analyse/field.rs:1544:0:19}@{crates/svpflow-core/src/smooth_options.rs:356:8:20}\
            24,\
            1,\
            @{crates/svpflow-capi/src/lib.rs:501}\
            8_000_000_000_000_000_000,\
            4_000_000_000_000_000_000,\
        );\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}(relative.fps_num, relative.fps_den), (48, 1));\
        let absolute =@{crates/svpflow-core/src/smooth_options.rs:356:7:20}\
            6_000_000_000_000_000_000,\
            3_000_000_000_000_000_000,\
            @{crates/svpflow-core/src/renderer.rs:395}\
            4,\
            1,\
        );\
        for timing in [absolute, relative] {\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}@{crates/svpflow-core/src/smooth_engine.rs:691:13:38}4), 7);\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}@{crates/svpflow2/src/core.rs:2375:8:28}5, false), 2);\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}@{crates/svpflow2/src/core.rs:2375:8:28}5, true), 3);\
        }\
    }\
\
    #[test]\
@{crates/svpflow-wasm/src/lib.rs:1166:0:14}lookup_clamps_only_the_final_index() {\
@{crates/svpflow2/src/core.rs:1054:4:25}@{crates/svpflow-core/src/smooth_options.rs:356:8:20}1, 1, false, 1, i64::MAX);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow2/src/core.rs:2375:8:28}2, false@{crates/svpflow1/src/analyse/field.rs:2585:83:96}\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow2/src/core.rs:2375:8:28}-2, false)@{crates/svpflow-core/src/renderer.rs:2934:84:96}\
@{crates/svpflow1/src/analyse/field.rs:1205:4:27}@{crates/svpflow-core/src/smooth_options.rs:356:8:20}1, 1, false, -1, i64::MIN);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}negative@{crates/svpflow2/src/core.rs:292:24:38}1, false@{crates/svpflow1/src/analyse/field.rs:2585:83:96}\
    }\
\
    #[test]\
    fn equal_minimum_factors_cancel_before_multiplication() {\
@{crates/svpflow2/src/core.rs:1054:4:25}@{crates/svpflow-core/src/smooth_options.rs:356:8:20}24, 1, false, i64::MIN, i64::MIN);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}(@{crates/svpflow2/src/core.rs:851:23:37},@{crates/svpflow2/src/core.rs:852:22:37}), (24, 1));\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:606:16:33}, @{crates/svpflow2/src/core.rs:785:56:73}, (1, 1));\
    }\
\
    #[test]\
    fn unrepresent@{crates/svpflow2/src/nvof.rs:154:6:18}rate_or_frame_ratio_is_rejected(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        @{crates/svpflow-wasm/src/smoother.rs:38}\
@{crates/svpflow-capi/src/lib.rs:567:0:21}24,\
@{crates/svpflow-capi/src/lib.rs:568:0:21}1,\
@{crates/svpflow-core/src/metadata.rs:161:4:24}92,\
@{crates/svpflow1/src/analyse_filter.rs:336:0:21}28,\
        };\
        for input in [\
            "{rate:{num:9223372036854775808,den:1}}",\
            "{rate:{num:1,den:9223372036854775808}}",\
            "{rate:{num:9223372036854775807,den:1}}",\
            "{rate:{num:1,den:9223372036854775807,abs:true},scene:{mode:0}}",\
        ] {\
            le@{crates/svpflow-core/src/smooth_engine.rs:644:14:47}@{crates/svpflow1/src/portable.rs:40:22:36}@{crates/svpflow-capi/src/lib.rs:421}@{crates/svpflow1/src/portable.rs:40:43:56}, 0);\
@{crates/svpflow-core/src/smooth.rs:3044:0:20}@{crates/svpflow2/src/filter.rs:225:15:43}@{crates/svpflow-core/src/smooth_engine.rs:645:70:86}, "{input}");\
@{crates/svpflow-core/src/smooth.rs:3044:0:20}@{crates/svpflow2/src/filter.rs:212:8:32}1, &@{crates/svpflow-core/src/smooth_engine.rs:645:70:86}, "{input}");\
            let@{crates/svpflow-capi/src/lib.rs:106:7:20} crat@{crates/svpflow-wasm/src/lib.rs:18:15:33}@{crates/svpflow-wasm/src/smoother.rs:45:20:32}@{crates/svpflow-capi/src/lib.rs:421}@{crates/svpflow-wasm/src/smoother.rs:45:39:51}[]) else {\
        @{crates/svpflow2/src/gpu.rs:2248:0:28}Accepted an unrepresentable rate for {input}"));\
            };\
@{crates/svpflow-core/src/smooth.rs:3044:0:20}error.contains("64-bit"), "{error}");\
        }\
        @{crates/svpflow-core/src/params.rs:165}\
    }\
}
