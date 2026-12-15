1i\
const RATE_OVERFLOW: (i64, i64) = (0, 0);\

17i\
        let rate = normalize(non_zero(rate_num), non_zero(rate_den));\
        let (fps, ratio) = if absolute {\
            (rate, multiply_rates(rate, (source_fps_den, source_fps_num)))\
        } else if source_fps_num == 0 || source_fps_den == 0 {\
            ((0, 1), (0, 1))
17,20d
22i\
            (multiply_rates(rate, (source_fps_num, source_fps_den)), rate)
22,25d
27,30d
32s~^(.{19}).{1}$~\1: fps.0,~
33s~^(.{19}).{1}$~\1: fps.1,~
34s~^(.{21}).{1}$~\1: ratio.0,~
35s~^(.{21}).{1}$~\1: ratio.1,~
37i\
    }\
\
    pub(crate) fn is_representable(self) -> bool {\
        self.fps_den != 0 && self.frame_den != 0
43i\
        @{crates/svpflow-core/src/frame_math.rs:55:8:38} * @{crates/svpflow-core/src/frame_math.rs:55:54:80};\
        let divisor = @{crates/svpflow-core/src/frame_math.rs:56:60:86};\
        let bias = if round_nearest { divisor / 2 } else { 0 };\
        clamp_i32_128((scaled + bias) / divisor)
43,48d
132i\
        let intervals = i128::from(frames) - 1;\
        let scaled = intervals * @{crates/svpflow-core/src/frame_math.rs:56:60:86} / @{crates/svpflow-core/src/frame_math.rs:55:54:80};\
        clamp_i32_128(scaled + 1)
132,134d
142i\
fn multiply_rates((num, den): (i64, i64), (factor_num, factor_den): (i64, i64)) -> (i64, i64) {\
    if let (Some(n), Some(d)) = (num.checked_mul(factor_num), den.checked_mul(factor_den)) {\
        return normalize(n, d);\
    }\
    let (factor_num, factor_den) = normalize(factor_num, factor_den);\
    let (num, factor_den) = normalize(num, factor_den);\
    let (factor_num, den) = normalize(factor_num, den);\
    match (num.checked_mul(factor_num), den.checked_mul(factor_den)) {\
        (Some(n), Some(d)) => (n, d),\
        _ => RATE_OVERFLOW,\
    }\
}\

146i\
    let Ok(divisor) = i64::try_from(@{crates/svpflow-core/src/frame_math.rs:146:14:57}@{crates/svpflow2/src/frame.rs:350}\
        return (1, 1);\
    };\
    (num / divisor, den / divisor)
146,150d
180s~^(.{12})(.{9}).{2}(.{10})$~\1_128\2128\3~
188i\
#[cfg(test)]\
mod tests {\
    use super::Timing;\
    @{crates/svpflow-core/src/smooth_engine.rs:15}\
    @{crates/svpflow-core/src/smooth_engine.rs:20:0:37}SourceInfo};\
\
   @{crates/svpflow-core/src/smooth_engine.rs:690:7:25}@{crates/svpflow-core/src/params.rs:1:13:25}@{crates/svpflow-core/src/frame_math.rs:128:33:51}Result<i32, String> {\
        @{crates/svpflow-wasm/src/smoother.rs:38}\
            fps_num: 1,\
            fps_den: 1,\
            width: 640,\
            height: 360,\
        };\
@{crates/svpflow-core/src/smooth_engine.rs:644:0:47}@{crates/svpflow1/src/portable.rs:40:22:36}input)?, 0);\
        @{crates/svpflow-core/src/smooth_engine.rs:648:8:40}&source);\
        assert!(options.validate(0).is_ok());\
        assert!(options.validate_timing(0, &source).is_ok());\
        Ok(@{crates/svpflow2/src/core.rs:1054:30:47}ource)@{crates/svpflow2/src/core.rs:853:32:51}frames))\
    }\
\
    #[test]\
    fn maximum_rate_includes_the_last_frame_before_clamping() {\
        let input = b"{rate:{num:9223372036854775807,den:1}}";\
        assert_eq!(@{crates/svpflow-wasm/src/lib.rs:197:22:36}input, 2), Ok(i32::MAX));\
    }\
\
    #[test]\
    fn minimum_rate_numerator_can_be_divided_by_negative_one() {\
        let input = b"{rate:{num:-9223372036854775808,den:-1}}";\
        assert_eq!(@{crates/svpflow-wasm/src/lib.rs:197:22:36}input, 2), Ok(i32::MAX));\
    }\
\
    #[test]\
    fn large_rate_factors_preserve_the_quotient_before_clamping() {\
        let input = b"{rate:{num:9223372036854775807,den:9223372036854775806}}";\
        assert_eq!(@{crates/svpflow-wasm/src/lib.rs:197:22:36}input, 3), Ok(3));\
    }\
\
    #[test]\
    fn large_relative_rate_preserves_source_indices_and_phase() {\
        let timing = Timing::new(\
            1,\
            1,\
            @{crates/svpflow-core/src/smooth_engine.rs:296}\
            8_000_000_000_000_000_001,\
            4_000_000_000_000_000_000,\
        );\
        assert_eq!(timing.scale_frame_count(4), 7);\
        assert_eq!(timing.source_frame(5, false), 2);\
        assert_eq!(timing.source_frame(5, true), 2);\
        assert_eq!(timing.source_frame(6, true), 3);\
        assert_eq!(timing.phase_256(5, timing.source_frame(5, false)), 128);\
    }\
\
    #[test]\
    fn reducible_rate_products_are_reduced_before_narrowing() {\
        let relative = Timing::new(\
            24,\
            1,\
            @{crates/svpflow-core/src/smooth_engine.rs:296}\
            8_000_000_000_000_000_000,\
            4_000_000_000_000_000_000,\
        );\
        assert_eq!((relative.fps_num, relative.fps_den), (48, 1));\
        let absolute = Timing::new(\
            6_000_000_000_000_000_000,\
            3_000_000_000_000_000_000,\
            @{crates/svpflow-core/src/smooth_engine.rs:305}\
            4,\
            1,\
        );\
        for timing in [absolute, relative] {\
            assert_eq!(timing.scale_frame_count(4), 7);\
            assert_eq!(timing.source_frame(5, false), 2);\
            assert_eq!(timing.source_frame(5, true), 3);\
        }\
    }\
\
    #[test]\
    fn source_lookup_clamps_only_the_final_index() {\
        let timing = Timing::new(1, 1, false, 1, i64::MAX);\
        assert_eq!(timing.source_frame(2, false), i32::MAX);\
        assert_eq!(timing.source_frame(-2, false), i32::MIN);\
        let negative = Timing::new(1, 1, false, -1, i64::MIN);\
        assert_eq!(negative.source_frame(1, false), i32::MAX);\
    }\
\
    #[test]\
    fn equal_minimum_factors_cancel_before_multiplication() {\
        let timing = Timing::new(24, 1, false, i64::MIN, i64::MIN);\
        assert_eq!((timing.fps_num, timing.fps_den), (24, 1));\
        assert_eq!((timing.frame_num, timing.frame_den), (1, 1));\
    }\
\
    #[test]\
    fn unrepresent@{crates/svpflow2/src/nvof.rs:154:6:18}rate_or_frame_ratio_is_rejected(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        @{crates/svpflow-wasm/src/smoother.rs:38}\
            fps_num: 24,\
            fps_den: 1,\
            width: 192,\
            height: 128,\
        };\
        for input in [\
            "{rate:{num:9223372036854775808,den:1}}",\
            "{rate:{num:1,den:9223372036854775808}}",\
            "{rate:{num:9223372036854775807,den:1}}",\
            "{rate:{num:1,den:9223372036854775807,abs:true},scene:{mode:0}}",\
        ] {\
            le@{crates/svpflow-core/src/smooth_engine.rs:644:14:47}@{crates/svpflow1/src/portable.rs:40:22:36}@{crates/svpflow-capi/src/lib.rs:349}@{crates/svpflow1/src/portable.rs:40:43:56}, 0);\
            assert!(options.validate_timing(0, &source).is_err(), "{input}");\
            assert!(options.validate_timing(1, &source).is_err(), "{input}");\
            let@{crates/svpflow-capi/src/lib.rs:105:7:20} crat@{crates/svpflow-wasm/src/lib.rs:18:15:33}@{crates/svpflow-wasm/src/smoother.rs:45:20:32}@{crates/svpflow-capi/src/lib.rs:349}@{crates/svpflow-wasm/src/smoother.rs:45:39:51}[]) else {\
        @{crates/svpflow2/src/gpu.rs:2255:0:28}Accepted an unrepresentable rate for {input}"));\
            };\
            assert!(error.contains("64-bit"), "{error}");\
        }\
        @{crates/svpflow-core/src/params.rs:161}\
    }
188,193d
