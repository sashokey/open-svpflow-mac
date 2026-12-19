86d
90i\
@{crates/svpflow2/src/filter.rs:90:0:30}check_options(&@{crates/svpflow2/src/filter.rs:194:10:32}@{crates/svpflow2/src/filter.rs:154:39:59}
90d
96i\
@{crates/svpflow-capi/src/host.rs:994:4:24}\
            check_options(\
                &@{crates/svpflow2/src/filter.rs:220:8:59},\
                @{crates/svpflow-capi/src/host.rs:1343}\
                @{crates/svpflow1/src/half.rs:109}\
            )\
        }
96d
98i\
        @{crates/svpflow2/src/filter.rs:223}
112i\
    apply@{crates/svpflow-core/src/smooth_options.rs:268:16:35}data, mode);
112,118d
188i\
@{crates/svpflow2/src/core.rs:2474:4:19}limits(@{crates/svpflow2/src/filter.rs:652:4:26}@{crates/svpflow-core/src/smooth_options.rs:343:43:56}\
    @{crates/svpflow2/src/filter.rs:112}\
        @{crates/svpflow2/src/filter.rs:113}\
    }\
    @{crates/svpflow2/src/filter.rs:115}\
    @{crates/svpflow2/src/filter.rs:116}\
    @{crates/svpflow2/src/filter.rs:117}\
    @{crates/svpflow2/src/filter.rs:118}\
}\
\
@{crates/svpflow2/src/filter.rs:229}\
@{crates/svpflow-core/src/renderer.rs:3337:0:17}@{crates/svpflow1/src/analyse/mod.rs:600}\
        @{crates/svpflow2/src/core.rs:2521}\
        .validate(0)\
@{crates/svpflow2/src/gpu.rs:1005:12:34}@{crates/svpflow2/src/filter.rs:233:9:68});\
   @{crates/svpflow-host/src/context.rs:744:10:25}_options(&resul@{crates/svpflow2/src/filter.rs:83:54:73}\
}\
\
@{crates/svpflow1/src/analyse/gpu_chain.rs:129:4:16}eck_options(\
    result: &Result<(),@{crates/svpflow2/src/filter.rs:238:51:74}>,
188,190d
194i\
@{crates/svpflow2/src/peel.rs:1080:4:28}result {\
@{crates/svpflow2/src/filter.rs:195:0:18}return true,\
@{crates/svpflow2/src/filter.rs:196:0:45}@{crates/svpflow2/src/filter.rs:197:46:63},\
@{crates/svpflow2/src/filter.rs:200:0:50}@{crates/svpflow2/src/filter.rs:201:46:69},\
@{crates/svpflow2/src/filter.rs:204:0:54}@{crates/svpflow2/src/filter.rs:205:46:74},\
@{crates/svpflow2/src/filter.rs:196:0:36}RateOverflow) =>@{crates/svpflow2/src/filter.rs:727:15:29}RATE_OVERFLOW,\
    };\
    @{crates/svpflow2/src/filter.rs:1049}\
    @{crates/svpflow-core/src/params.rs:418}
194,239d
270,283d
340i\
}\
\
#[cfg(debug_assertions)]\
fn report_renderer(wanted: bool,@{crates/svpflow1/src/analyse/mod.rs:62:3:17}@{crates/svpflow2/src/core.rs:80:27:86}) {\
@{crates/svpflow2/src/filter.rs:424:0:13} {\
        @{crates/svpflow2/src/filter.rs:425}\
            @{crates/svpflow2/src/filter.rs:426}\
                @{crates/svpflow2/src/filter.rs:427}\
            }\
        }\
        @{crates/svpflow2/src/filter.rs:430}\
            @{crates/svpflow2/src/filter.rs:431}\
            @{crates/svpflow2/src/filter.rs:432}\
                @{crates/svpflow2/src/filter.rs:433}\
            });\
        }\
        @{crates/svpflow2/src/filter.rs:436}\
    }
424i\
    #[cfg(debug_assertions)]\
    report_renderer(wanted, @{crates/svpflow1/src/analyse_filter.rs:159:23:35});
424,437d
462i\
        luma_table@{crates/svpflow2/src/gpu.rs:884:17:46}
467i\
        #[cfg(debug_assertions)]
