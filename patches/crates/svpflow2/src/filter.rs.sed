86d
90i\
@{crates/svpflow2/src/filter.rs:90:0:30}check_options(&@{crates/svpflow2/src/filter.rs:183:10:32}@{crates/svpflow2/src/filter.rs:146:39:59}
90d
96i\
        && !unsafe {\
            check_options(\
                &@{crates/svpflow2/src/filter.rs:209:8:59},\
                @{crates/svpflow2/src/filter.rs:61}\
                @{crates/svpflow2/src/filter.rs:700}\
            )\
        }
96d
98i\
        @{crates/svpflow2/src/filter.rs:212}
177i\
@{crates/svpflow2/src/filter.rs:218}\
@{crates/svpflow-core/src/renderer.rs:3337:0:17}@{crates/svpflow1/src/analyse/mod.rs:608}\
        @{crates/svpflow2/src/core.rs:2507}\
        .validate(0)\
@{crates/svpflow2/src/gpu.rs:2016:8:30}@{crates/svpflow2/src/filter.rs:222:9:68});\
   @{crates/svpflow-host/src/context.rs:572:10:25}_options(&resul@{crates/svpflow2/src/filter.rs:83:54:73}\
}\
\
unsafe fn check_options(\
    result: &Result<(),@{crates/svpflow2/src/filter.rs:227:51:74}>,
177,179d
183i\
    let message = match result {\
        Ok(()) => return true,\
        @{crates/svpflow2/src/filter.rs:185:8:45}strings::ERR_ALGO,\
        @{crates/svpflow2/src/filter.rs:189:8:50}strings::ERR_SCENE_MODE,\
        @{crates/svpflow2/src/filter.rs:193:8:54}@{crates/svpflow2/src/filter.rs:194:46:74},\
        @{crates/svpflow2/src/filter.rs:185:8:36}RateOverflow) => strings::ERR_RATE_OVERFLOW,\
    };\
    @{crates/svpflow2/src/filter.rs:1023}\
    @{crates/svpflow2/src/filter.rs:187}
183,228d
259,272d
331i\
#[cfg(debug_assertions)]\
fn report_renderer(wanted: bool, gpu: Option<&crate::gpu::GpuContext>) {\
    match gpu {\
        @{crates/svpflow2/src/filter.rs:403}\
        @{crates/svpflow2/src/filter.rs:404}\
            @{crates/svpflow2/src/filter.rs:405}\
            @{crates/svpflow2/src/filter.rs:406}\
                @{crates/svpflow2/src/filter.rs:407}\
            @{crates/svpflow2/src/filter.rs:408}\
        @{crates/svpflow2/src/filter.rs:409}\
        @{crates/svpflow2/src/filter.rs:410}\
    }\
}\

402i\
    #[cfg(debug_assertions)]\
    report_renderer(wanted, gpu.as_ref());
402,411d
436i\
        luma_table: std::sync::OnceLock::new(),
441i\
        #[cfg(debug_assertions)]
