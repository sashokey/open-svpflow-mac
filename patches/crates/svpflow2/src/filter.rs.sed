86d
90i\
@{crates/svpflow2/src/filter.rs:90:0:30}check_options(&@{crates/svpflow2/src/filter.rs:186:10:32}@{crates/svpflow2/src/filter.rs:146:39:59}
90d
96i\
@{crates/svpflow-capi/src/host.rs:994:4:24}\
            check_options(\
                &@{crates/svpflow2/src/filter.rs:212:8:59},\
                @{crates/svpflow-capi/src/host.rs:1343}\
                @{crates/svpflow1/src/half.rs:103}\
            )\
        }
96d
98i\
        @{crates/svpflow2/src/filter.rs:215}
104i\
    apply@{crates/svpflow-core/src/smooth_options.rs:264:16:35}data, mode);
104,110d
180i\
@{crates/svpflow2/src/core.rs:2462:4:19}limits(@{crates/svpflow2/src/filter.rs:633:4:26}@{crates/svpflow-core/src/smooth_options.rs:339:43:56}\
    @{crates/svpflow2/src/filter.rs:104}\
        @{crates/svpflow2/src/filter.rs:105}\
    }\
    @{crates/svpflow2/src/filter.rs:107}\
    @{crates/svpflow2/src/filter.rs:108}\
    @{crates/svpflow2/src/filter.rs:109}\
    @{crates/svpflow2/src/filter.rs:110}\
}\
\
@{crates/svpflow2/src/filter.rs:221}\
@{crates/svpflow-core/src/renderer.rs:3337:0:17}@{crates/svpflow1/src/analyse/mod.rs:606}\
        @{crates/svpflow2/src/core.rs:2509}\
        .validate(0)\
@{crates/svpflow2/src/gpu.rs:2009:8:30}@{crates/svpflow2/src/filter.rs:225:9:68});\
   @{crates/svpflow-host/src/context.rs:572:10:25}_options(&resul@{crates/svpflow2/src/filter.rs:83:54:73}\
}\
\
@{crates/svpflow1/src/analyse/gpu_chain.rs:129:4:16}eck_options(\
    result: &Result<(),@{crates/svpflow2/src/filter.rs:230:51:74}>,
180,182d
186i\
@{crates/svpflow2/src/peel.rs:1030:4:28}result {\
@{crates/svpflow2/src/filter.rs:187:0:18}return true,\
@{crates/svpflow2/src/filter.rs:188:0:45}@{crates/svpflow2/src/filter.rs:189:46:63},\
@{crates/svpflow2/src/filter.rs:192:0:50}@{crates/svpflow2/src/filter.rs:193:46:69},\
@{crates/svpflow2/src/filter.rs:196:0:54}@{crates/svpflow2/src/filter.rs:197:46:74},\
@{crates/svpflow2/src/filter.rs:188:0:36}RateOverflow) =>@{crates/svpflow2/src/filter.rs:708:15:29}RATE_OVERFLOW,\
    };\
    @{crates/svpflow2/src/filter.rs:1030}\
    @{crates/svpflow-core/src/params.rs:336}
186,231d
262,275d
332i\
}\
\
#[cfg(debug_assertions)]\
fn report_renderer(wanted: bool,@{crates/svpflow2/src/peel.rs:368:7:20}&@{crates/svpflow2/src/core.rs:80:27:83}) {\
@{crates/svpflow2/src/filter.rs:405:0:13} {\
        @{crates/svpflow2/src/filter.rs:406}\
            @{crates/svpflow2/src/filter.rs:407}\
                @{crates/svpflow2/src/filter.rs:408}\
            }\
        }\
        @{crates/svpflow2/src/filter.rs:411}\
            @{crates/svpflow2/src/filter.rs:412}\
            @{crates/svpflow2/src/filter.rs:413}\
                @{crates/svpflow2/src/filter.rs:414}\
            });\
        }\
        @{crates/svpflow2/src/filter.rs:417}\
    }
405i\
    #[cfg(debug_assertions)]\
    report_renderer(wanted, @{crates/svpflow2/src/core.rs:1925:20:32});
405,418d
443i\
        luma_table@{crates/svpflow2/src/gpu.rs:835:17:46}
448i\
        #[cfg(debug_assertions)]
