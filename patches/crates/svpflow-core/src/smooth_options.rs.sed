14d
29d
37i\
    overflow: bool,\
}\
\
impl Rate {\
    @{crates/svpflow-core/src/smooth_options.rs:752}\
        let num = value.int_at(&["rate", "num"]);\
        let den = value.int_at(&["rate", "den"]);\
        let overflow = (num.is_none() && value.float_at(&["rate", "num"]).is_some())\
            || (den.is_none() && value.float_at(&["rate", "den"]).is_some());\
        @{crates/svpflow-core/src/smooth_options.rs:191}\
            @{crates/svpflow-core/src/smooth_options.rs:202}\
            num,\
            den,\
            overflow,\
        }\
    }
201i\
            rate: Rate::from_value(value),
201,205d
226d
241i\
        @{crates/svpflow-core/src/smooth_options.rs:244}\
        if self.rate.overflow || !timing.is_representable() {\
            @{crates/svpflow-core/src/smooth_options.rs:232:12:38}RateOverflow);\
        }
244d
316,319d
421i\
        self.@{crates/svpflow-core/src/smooth_options.rs:422:8:41} && valid_algo(self.algo_for_mode(0))
421,423d
458i\
        @{crates/svpflow-core/src/smooth_options.rs:459:8:46}@{crates/svpflow-core/src/smooth_options.rs:458:19:43} == 23
458,459d
468i\
        if self.scene.blend || @{crates/svpflow-core/src/smooth_options.rs:458:19:43} == 23 {
468,469d
917i\
    RateOverflow,
920s~^(.{50}).{12}$~\1)~
$a\
\
#[cfg(test)]\
mod tests {\
    use super::{Options, ValidateError};\
    @{crates/svpflow-core/src/smooth_engine.rs:15}\
\
    fn options(algo: i64, mode: i32) -> Options {\
        let value = params::parse(format!("{{algo:{algo}}}").as_bytes()).unwrap();\
        @{crates/svpflow2/src/filter.rs:1052:35:68}\
    }\
\
    #[test]\
    fn smooth_fps_rejects_unimplemented_algorithms() {\
        for mode in [0, 1] {\
            for algo in 90..=100 {\
                assert!(matches!(\
                    options(algo, mode).validate(mode),\
                    Err(ValidateError::Algo)\
                ));\
            }\
        }\
    }\
\
    #[test]\
    fn smooth_fps_accepts_all_renderable_algorithms() {\
        for mode in [0, 1] {\
            for algo in [@{crates/svpflow-wasm/webgpu.js:1:23:47}] {\
                let options = options(algo, mode);\
                assert!(options.validate(mode).is_ok());\
                assert!(options.reference_supported());\
                assert_eq!(options.algorithm(mode), algo);\
            }\
        }\
    }\
}
