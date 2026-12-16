15i\
    single_sweep: bool,
21i\
    fn for_source(\
@{crates/svpflow1/src/analyse/params.rs:270:0:32} sp@{crates/svpflow1/src/analyse/params.rs:271:20:34}@{crates/svpflow1/src/analyse/chain.rs:13:14:27} gpu_mod@{crates/svpflow-core/src/smooth_engine.rs:716:38:56}32,\
    @{crates/svpflow-core/src/frame_math.rs:16}\
    @{crates/svpflow2/src/blend.rs:113:0:21}str, fallback| options@{crates/svpflow1/src/super_opts.rs:31:30:55}key@{crates/svpflow1/src/super_opts.rs:55:54:71}lback);\
@{crates/svpflow1/src/analyse/params.rs:278:0:18} |key: &str, fallback| options@{crates/svpflow1/src/super_opts.rs:50:22:48}key@{crates/svpflow1/src/super_opts.rs:55:54:71}lback);\
        let speed = option@{crates/svpflow1/src/analyse/mod.rs:152:23:35}Value::speed_level);\
@{crates/svpflow-core/src/smooth_options.rs:811:0:22}speed != 0;\
        let single_sweep@{crates/svpflow2/src/core.rs:880:16:29}peed, 2 | 3);\
@{crates/svpflow1/src/analyse/chain.rs:265:4:25}speed == 3 && (sp@{crates/svpflow2/src/filter.rs:652:15:28} && sp@{crates/svpflow2/src/filter.rs:653:15:29});\
@{crates/svpflow1/src/analyse/params.rs:432:0:47}"chroma_sad", !single_sweep);\
@{crates/svpflow1/src/analyse/params.rs:433:0:32}"stride_sad", @{crates/svpflow-core/src/renderer.rs:2952:12:26}single_sweep)@{crates/svpflow1/src/analyse/params.rs:433:50:74}\
@{crates/svpflow1/src/analyse/params.rs:434:0:30}@{crates/svpflow1/src/analyse/params.rs:434:32:44}, enabled);\
@{crates/svpflow1/src/analyse/params.rs:435:0:34}@{crates/svpflow1/src/analyse/params.rs:435:36:52}, enabled);\
@{crates/svpflow1/src/analyse/params.rs:436:0:26}"mirror", single_sweep@{crates/svpflow1/src/analyse/params.rs:436:44:62}\
@{crates/svpflow1/src/analyse/params.rs:437:0:39}"start_level",@{crates/svpflow2/src/light.rs:506:45:58}arse)@{crates/svpflow1/src/analyse/params.rs:437:58:98}\
        @{crates/svpflow1/src/analyse/params.rs:438}\
        @{crates/svpflow1/src/analyse/params.rs:439}\
            @{crates/svpflow1/src/analyse/params.rs:440}\
        }\
        @{crates/svpflow1/src/analyse/params.rs:442}\
            @{crates/svpflow1/src/analyse/params.rs:443}\
        }\
        @{crates/svpflow1/src/analyse/params.rs:445}\
            @{crates/svpflow1/src/analyse/params.rs:446}\
        }\
        @{crates/svpflow1/src/analyse/params.rs:448}\
            @{crates/svpflow1/src/analyse/params.rs:449}\
        }\
        @{crates/svpflow1/src/analyse/mod.rs:358}\
            @{crates/svpflow1/src/analyse/params.rs:452}\
        }\
        Self { enabled, single_sweep,@{crates/svpflow1/src/analyse/params.rs:456:11:30} stride_sad@{crates/svpflow1/src/analyse/mod.rs:347:51:65}}\
    }\

48i\
@{crates/svpflow1/src/super_build.rs:259:4:20}elf.single_sweep, @{crates/svpflow1/src/analyse/params.rs:48:12:29}) {\
            (true, _) => 1,\
@{crates/svpflow-core/src/renderer.rs:1051:16:45}2,\
@{crates/svpflow-core/src/renderer.rs:1052:16:46}4,
48,53d
235i\
            wide_search@{crates/svpflow1/src/analyse/params.rs:235:21:45}
235d
265i\
}\
\
fn wide_search_range(i@{crates/svpflow2/src/nvof.rs:412:18:34}&[&str], i64) ->@{crates/svpflow1/src/analyse/params.rs:88:30:46}i32, String> {\
@{crates/svpflow1/src/analyse/field.rs:685:4:23}@{crates/svpflow1/src/analyse/params.rs:478:22:78};\
@{crates/svpflow-capi/src/host.rs:1407:0:18}bad_range@{crates/svpflow-wasm/src/lib.rs:442:64:77}@{crates/svpflow1/src/analyse_filter.rs:223:29:50}wide search range@{crates/svpflow-core/src/params.rs:263:32:45}
431i\
@{crates/svpflow1/src/analyse/params.rs:454:0:27}::for_source(options, sp, levels, gpu_mode, vectors);\
@{crates/svpflow1/src/analyse/params.rs:460:0:28}fast == FastOpts {@{crates/svpflow1/src/analyse/params.rs:16:14:27}1, ..FastOpts::default() };
431,460d
478i\
@{crates/svpflow1/src/analyse/params.rs:235:0:23}wide_search_range(int)?,
478d
$a\
\
#[cfg(all(test@{crates/svpflow1/src/lib.rs:34:26:58}\
mod tests {\
@{crates/svpflow-core/src/renderer.rs:2147:0:13}@{crates/svpflow1/src/analyse/mod.rs:16:21:52}\
\
    #[test]\
    fn only_a_disabled_retry_allows_exact_search_to_skip_coarse_levels(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
@{crates/svpflow-wasm/src/smoother.rs:38:0:22}@{crates/svpflow1/src/analyse/params.rs:87:6:18}\
            width: 640,\
            height: 360,\
            levels: 6,\
            pel: 2,\
            gpu: 0,\
            @{crates/svpflow-capi/src/lib.rs:154}\
            @{crates/svpflow1/src/analyse/mod.rs:184}\
@{crates/svpflow1/src/analyse/params.rs:98:0:26}@{crates/svpflow-capi/src/lib.rs:501}\
@{crates/svpflow1/src/analyse/params.rs:99:0:23}@{crates/svpflow-capi/src/lib.rs:501}\
        };\
        for range in [0, 24, -24, 5, -12@{crates/svpflow-core/src/renderer.rs:2934:64:84}] {\
@{crates/svpflow2/src/core.rs:1949:8:32}format!("{{main:{{search:{{coarse:{{bad:{{range:{range}}}}}}}}}}}");\
@{crates/svpflow2/src/light.rs:332:8:33}@{crates/svpflow1/src/analyse/params.rs:2:5:19}parse(input@{crates/svpflow1/src/portable.rs:40:43:57}\
    @{crates/svpflow1/src/analyse_filter.rs:280:0:40}Some(&value), source, (1, 1))?;\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}@{crates/svpflow1/src/analyse/chain.rs:170:18:37}5), if range == 0 { 5@{crates/svpflow-core/src/smooth_options.rs:709:40:53});\
        }\
        @{crates/svpflow-core/src/params.rs:165}\
    }\
\
    #[test]\
    fn desktop_search_levels_preserve_motion_quality(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
@{crates/svpflow-core/src/renderer.rs:1059:12:30}@{crates/svpflow1/src/analyse_filter.rs:279:24:47}i@{crates/svpflow-host/src/context.rs:342:27:45}[208, 2, 0, 5, 2, 8, 0, 0]))?;\
@{crates/svpflow1/src/super_build.rs:194:4:24}sweeps, stride, first) in [(0, 4, 1, 0), (1, 2, 1, 0), (2, 1, 2, 0), (3, 1, 2, 1)] {\
@{crates/svpflow1/src/analyse/pyramid.rs:123:0:27}@{crates/svpflow1/src/analyse/params.rs:2:4:19}parse@{crates/svpflow-capi/src/lib.rs:338:28:40}fast:{level}}}@{crates/svpflow-host/src/opencl.rs:245:46:60}?;\
    @{crates/svpflow1/src/analyse/field.rs:846:0:18} =@{crates/svpflow1/src/portable.rs:230:19:45}settings), source, (1, 1))?.fast;\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}(search.gpu_sweeps(), search.stride_sad, search.@{crates/svpflow1/src/analyse/mod.rs:368:38:51} (sweeps, stride, first));\
@{crates/svpflow-core/src/smooth.rs:2348:4:29}arch@{crates/svpflow1/src/analyse/field.rs:251:29:42}, level < 2);\
        }\
@{crates/svpflow1/src/analyse/pyramid.rs:123:4:27}@{crates/svpflow1/src/analyse/params.rs:2:4:19}parse(b"{fast:3,chroma_sad:true,@{crates/svpflow1/src/analyse/chain.rs:117:15:27}0,stride_sad:1}")?;\
        let custom =@{crates/svpflow1/src/portable.rs:230:19:45}settings), source, (1, 1))?.fast;\
@{crates/svpflow-core/src/smooth.rs:3044:4:21}ustom@{crates/svpflow1/src/analyse/field.rs:1343:28:42}&& !custom@{crates/svpflow1/src/analyse/field.rs:270:30:44}custom.@{crates/svpflow1/src/analyse/chain.rs:149:16:32});\
        @{crates/svpflow-core/src/params.rs:165}\
    }\
}
