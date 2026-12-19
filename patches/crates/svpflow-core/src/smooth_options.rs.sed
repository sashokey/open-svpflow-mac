17d
32d
40i\
    overflow: bool,\
}\
\
impl Rate {\
    @{crates/svpflow-core/src/smooth_options.rs:761}\
@{crates/svpflow-core/src/smooth_engine.rs:51:0:17}@{crates/svpflow-core/src/smooth_options.rs:207:20:51};\
@{crates/svpflow-core/src/smooth_engine.rs:52:0:17}@{crates/svpflow-core/src/smooth_options.rs:208:20:51};\
@{crates/svpflow2/src/gpu/layer.rs:502:4:20}flow = (num@{crates/svpflow2/src/blend.rs:70:23:37}value.floa@{crates/svpflow-core/src/smooth_options.rs:207:29:51}.is_some())\
            || (den@{crates/svpflow2/src/blend.rs:70:23:37}value.floa@{crates/svpflow-core/src/smooth_options.rs:208:29:51}@{crates/svpflow2/src/gpu/blend.rs:723:55:67}\
        @{crates/svpflow-capi/src/host.rs:220}\
            @{crates/svpflow-core/src/smooth_options.rs:206}\
            num,\
            den,\
            overflow,\
        }\
    }
205i\
@{crates/svpflow-core/src/smooth_options.rs:205:0:22}@{crates/svpflow-core/src/smooth_options.rs:221:31:51}
205,209d
230d
245i\
        @{crates/svpflow-core/src/smooth_options.rs:248}\
@{crates/svpflow1/src/analyse/gpu.rs:375:4:21}ate.overflow || !timing.is_representable() {\
@{crates/svpflow-core/src/smooth_options.rs:236:0:38}RateOverflow);\
        }
248d
320,323d
425i\
        self.@{crates/svpflow-core/src/smooth_options.rs:426:8:41} && valid_algo@{crates/svpflow-core/src/smooth_options.rs:411:32:55}
425,427d
466i\
@{crates/svpflow-core/src/smooth_options.rs:467:0:46}@{crates/svpflow-core/src/smooth_options.rs:496:8:32} == 23
466,467d
476i\
@{crates/svpflow-core/src/smooth_options.rs:477:0:31}@{crates/svpflow-core/src/smooth_options.rs:496:8:32} == 23 {
476,477d
800i\
@{crates/svpflow-core/src/smooth_options.rs:800:0:19}value.speed_level();\
@{crates/svpflow1/src/analyse/field.rs:2326:4:20}lerate@{crates/svpflow2/src/core.rs:878:14:27}fast, 2 | 3);\
@{crates/svpflow-core/src/smooth_options.rs:801:0:62}accelerated);\
@{crates/svpflow-core/src/smooth_options.rs:802:0:66}accelerated);\
        let cpu_render@{crates/svpflow-core/src/smooth_options.rs:803:20:62}accelerated);
800,803d
805i\
@{crates/svpflow-core/src/smooth_options.rs:805:0:73}@{crates/svpflow2/src/blend.rs:793:63:75}<< 2);
805d
928i\
    RateOverflow,
931i\
@{crates/svpflow-core/src/smooth_options.rs:931:0:50})
931d
$a\
\
#[cfg(test)]\
mod tests {\
@{crates/svpflow-core/src/renderer.rs:2147:0:16}Options@{crates/svpflow-core/src/smooth_options.rs:244:78:93}};\
    @{crates/svpflow-core/src/smooth_engine.rs:15}\
\
    fn options(algo: i64@{crates/svpflow-core/src/smooth_options.rs:201:35:58}Option@{crates/svpflow-wasm/src/lib.rs:563:60:72}\
@{crates/svpflow-core/src/smooth_engine.rs:643:0:34}format!("{{algo:{algo}}}@{crates/svpflow-host/src/opencl.rs:260:46:60}?;\
        @{crates/svpflow2/src/filter.rs:1077:57:90}\
    }\
\
    #[test]\
    fn @{crates/svpflow2/src/abi.rs:194:31:43}ejects_unimplemented_algorithms(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
        for mode in [0, 1] {\
            for algo in 90..=100 {\
@{crates/svpflow-core/src/smooth.rs:2914:0:24}@{crates/svpflow2/src/video_format.rs:19}\
                    options(algo, mode)?@{crates/svpflow2/src/filter.rs:194:17:32},\
                   @{crates/svpflow-core/src/smooth_options.rs:236:18:43}\
                ));\
            }\
        }\
        @{crates/svpflow-core/src/params.rs:247}\
    }\
\
    #[test]\
    fn smooth_fps_accepts_all_renderable_algorithms(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
        for mode in [0, 1] {\
            for algo in @{crates/svpflow-wasm/webgpu.js:1:22:48} {\
        @{crates/svpflow1/src/analyse_filter.rs:277:0:29}(algo, mode)?;\
@{crates/svpflow-core/src/smooth.rs:2914:0:24}@{crates/svpflow2/src/filter.rs:194:10:32}.is_ok());\
@{crates/svpflow-core/src/smooth.rs:2914:0:24}@{crates/svpflow-core/src/smooth_engine.rs:658:12:41});\
@{crates/svpflow-core/src/smooth.rs:2348:0:27}@{crates/svpflow2/src/core.rs:426:32:50}mode), algo);\
            }\
        }\
        @{crates/svpflow-core/src/params.rs:247}\
    }\
}\
\
#[test]\
fn desktop_render_levels_respect_individual_overrides(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
@{crates/svpflow1/src/analyse/chain.rs:188:4:25}3 {\
@{crates/svpflow1/src/analyse/pyramid.rs:123:4:24}@{crates/svpflow2/src/peel.rs:464:13:37}format!("{{fast:{level}}}@{crates/svpflow-host/src/opencl.rs:260:46:60}?;\
@{crates/svpflow-core/src/renderer.rs:1562:12:30}@{crates/svpflow-core/src/smooth_engine.rs:644:23:47}settings, 0)?;\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}render.fast(), level);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:285:13:25}cpu(), level > 1);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-core/src/smooth_options.rs:285:13:25}gpu(), level > 1);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}render@{crates/svpflow2/src/blend.rs:299:38:52} level > 1);\
    }\
@{crates/svpflow1/src/analyse/pyramid.rs:123:8:24}@{crates/svpflow2/src/peel.rs:464:13:38}"{fast:2,fast_cpu:false}")?;\
@{crates/svpflow-core/src/renderer.rs:1562:16:30}@{crates/svpflow-core/src/smooth_engine.rs:644:23:47}settings, 0)?;\
@{crates/svpflow-core/src/smooth.rs:3044:8:20}!render@{crates/svpflow-core/src/smooth.rs:1305:27:42}@{crates/svpflow-core/src/smooth_options.rs:285:13:25}gpu());\
    @{crates/svpflow-core/src/params.rs:247}\
}
