14d
29d
37i\
    overflow: bool,\
}\
\
impl Rate {\
    @{crates/svpflow-core/src/smooth_options.rs:752}\
@{crates/svpflow-core/src/smooth_engine.rs:51:0:17}@{crates/svpflow-core/src/smooth_options.rs:203:20:51};\
@{crates/svpflow-core/src/smooth_engine.rs:52:0:17}@{crates/svpflow-core/src/smooth_options.rs:204:20:51};\
@{crates/svpflow2/src/gpu/layer.rs:502:4:20}flow = (num@{crates/svpflow2/src/blend.rs:70:23:37}value.floa@{crates/svpflow-core/src/smooth_options.rs:203:29:51}.is_some())\
            || (den@{crates/svpflow2/src/blend.rs:70:23:37}value.floa@{crates/svpflow-core/src/smooth_options.rs:204:29:51}@{crates/svpflow2/src/gpu/blend.rs:723:55:67}\
        @{crates/svpflow-capi/src/host.rs:220}\
            @{crates/svpflow-core/src/smooth_options.rs:202}\
            num,\
            den,\
            overflow,\
        }\
    }
201i\
@{crates/svpflow-core/src/smooth_options.rs:201:0:22}@{crates/svpflow-core/src/smooth_options.rs:217:31:51}
201,205d
226d
241i\
        @{crates/svpflow-core/src/smooth_options.rs:244}\
@{crates/svpflow2/src/core.rs:288:4:21}ate.overflow || !timing.is_representable() {\
@{crates/svpflow-core/src/smooth_options.rs:232:0:38}RateOverflow);\
        }
244d
316,319d
421i\
        self.@{crates/svpflow-core/src/smooth_options.rs:422:8:41} && valid_algo@{crates/svpflow-core/src/smooth_options.rs:407:32:55}
421,423d
458i\
@{crates/svpflow-core/src/smooth_options.rs:459:0:46}@{crates/svpflow-core/src/smooth_options.rs:488:8:32} == 23
458,459d
468i\
@{crates/svpflow-core/src/smooth_options.rs:469:0:31}@{crates/svpflow-core/src/smooth_options.rs:488:8:32} == 23 {
468,469d
791i\
@{crates/svpflow-core/src/smooth_options.rs:791:0:19}value.speed_level();\
@{crates/svpflow1/src/analyse/field.rs:2326:4:20}lerate@{crates/svpflow2/src/core.rs:875:14:27}fast, 2 | 3);\
@{crates/svpflow-core/src/smooth_options.rs:792:0:62}accelerated);\
@{crates/svpflow-core/src/smooth_options.rs:793:0:66}accelerated);\
        let cpu_render@{crates/svpflow-core/src/smooth_options.rs:794:20:62}accelerated);
791,794d
796i\
@{crates/svpflow-core/src/smooth_options.rs:796:0:73}@{crates/svpflow2/src/blend.rs:787:63:75}<< 2);
796d
918i\
    RateOverflow,
921i\
@{crates/svpflow-core/src/smooth_options.rs:921:0:50})
921d
$a\
\
#[cfg(test)]\
mod tests {\
@{crates/svpflow-core/src/renderer.rs:2147:0:16}Options@{crates/svpflow-core/src/smooth_options.rs:240:78:93}};\
    @{crates/svpflow-core/src/smooth_engine.rs:15}\
\
    fn options(algo: i64@{crates/svpflow-core/src/smooth_options.rs:230:25:48}Option@{crates/svpflow-wasm/src/lib.rs:563:60:72}\
@{crates/svpflow-core/src/smooth_engine.rs:643:0:34}format!("{{algo:{algo}}}@{crates/svpflow-host/src/opencl.rs:245:46:60}?;\
        Ok(@{crates/svpflow2/src/filter.rs:1059:35:69}\
    }\
\
    #[test]\
    fn @{crates/svpflow2/src/abi.rs:194:31:43}ejects_unimplemented_algorithms(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        for mode in [0, 1] {\
            for algo in 90..=100 {\
@{crates/svpflow-core/src/smooth.rs:2914:0:24}@{crates/svpflow2/src/video_format.rs:19}\
                    options(algo, mode)?@{crates/svpflow2/src/filter.rs:186:17:32},\
                   @{crates/svpflow-core/src/smooth_options.rs:232:18:43}\
                ));\
            }\
        }\
        @{crates/svpflow-core/src/params.rs:165}\
    }\
\
    #[test]\
    fn smooth_fps_accepts_all_renderable_algorithms(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        for mode in [0, 1] {\
            for algo in @{crates/svpflow-wasm/webgpu.js:1:22:48} {\
        @{crates/svpflow1/src/analyse_filter.rs:274:0:29}(algo, mode)?;\
@{crates/svpflow-core/src/smooth.rs:2914:0:24}@{crates/svpflow2/src/filter.rs:186:10:32}.is_ok());\
@{crates/svpflow-core/src/smooth.rs:2914:0:24}@{crates/svpflow-core/src/smooth_engine.rs:658:12:41});\
@{crates/svpflow-core/src/smooth.rs:2348:0:27}@{crates/svpflow2/src/core.rs:426:32:50}mode), algo);\
            }\
        }\
        @{crates/svpflow-core/src/params.rs:165}\
    }\
}\
\
#[test]\
fn desktop_render_levels_respect_individual_overrides(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
@{crates/svpflow1/src/analyse/chain.rs:188:4:25}3 {\
@{crates/svpflow1/src/analyse/pyramid.rs:123:4:27}@{crates/svpflow1/src/analyse/params.rs:2:4:19}parse@{crates/svpflow-capi/src/lib.rs:338:28:40}fast:{level}}}@{crates/svpflow-host/src/opencl.rs:245:46:60}?;\
@{crates/svpflow-core/src/renderer.rs:1562:12:30}@{crates/svpflow-core/src/smooth_engine.rs:644:23:47}settings, 0);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}render.fast(), level);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:281:13:25}cpu(), level > 1);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:281:13:25}gpu(), level > 1);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}render@{crates/svpflow2/src/blend.rs:299:38:52} level > 1);\
    }\
@{crates/svpflow1/src/analyse/pyramid.rs:123:8:27}@{crates/svpflow1/src/analyse/params.rs:2:4:19}parse(b"{fast:2,fast_cpu:false}")?;\
@{crates/svpflow-core/src/renderer.rs:1562:16:30}@{crates/svpflow-core/src/smooth_engine.rs:644:23:47}settings, 0);\
@{crates/svpflow-core/src/smooth.rs:3044:8:20}!render@{crates/svpflow-core/src/smooth.rs:1305:27:42}@{crates/svpflow-core/src/smooth_options.rs:281:13:25}gpu());\
    @{crates/svpflow-core/src/params.rs:165}\
}
