1688i\
@{crates/svpflow1/src/analyse/metric.rs:1688:0:27}u8@{crates/svpflow1/src/analyse/metric.rs:1688:60:93}@{crates/svpflow1/src/analyse/metric.rs:1689:7:32}\
       @{crates/svpflow1/src/analyse/metric.rs:1689:32:98} @{crates/svpflow2/src/reference.rs:1767}\
        vset_lane_u32, vsetq_lane@{crates/svpflow1/src/analyse/metric.rs:1690:24:74}
1688,1690d
1724i\
@{crates/svpflow-core/src/smooth.rs:2588:0:24}_block = |base@{crates/svpflow1/src/analyse/metric.rs:538:19:46}{\
    @{crates/svpflow-core/src/smooth.rs:2588:0:24}_row = |row| base@{crates/svpflow1/src/analyse/metric.rs:540:44:69}u@{crates/svpflow1/src/analyse/metric.rs:540:70:92};\
@{crates/svpflow-core/src/smooth.rs:2689:4:36}@{crates/svpflow1/src/analyse/metric.rs:1750:31:43}load_row(0));\
@{crates/svpflow-core/src/smooth.rs:2689:4:36}vset@{crates/svpflow1/src/analyse/metric.rs:1727:24:40}load_row(1), lanes);\
@{crates/svpflow-core/src/smooth.rs:2689:4:36}vset@{crates/svpflow1/src/analyse/metric.rs:1728:24:40}load_row(2), lanes);\
@{crates/svpflow-core/src/smooth.rs:2689:4:36}vset@{crates/svpflow1/src/analyse/metric.rs:1729:24:40}load_row(3), lanes);\
@{crates/svpflow1/src/analyse/metric.rs:1735:0:41}lanes)\
                };\
@{crates/svpflow1/src/analyse/metric.rs:1734:0:53}load_block(s, sp), load_block(r, rp))));
1724,1737d
1811i\
        @{crates/svpflow-core/src/smooth.rs:2588:0:24}_row = |base@{crates/svpflow1/src/analyse/metric.rs:538:19:46}{\
@{crates/svpflow2/src/blend.rs:469:4:42}@{crates/svpflow1/src/analyse/metric.rs:788:48:63}k)@{crates/svpflow1/src/analyse/metric.rs:540:52:69}u@{crates/svpflow1/src/analyse/metric.rs:540:70:92};\
@{crates/svpflow-core/src/smooth.rs:5416:4:44}_u8_u32(vset@{crates/svpflow1/src/analyse/metric.rs:1730:25:41}ow, zero))\
                        };\
@{crates/svpflow1/src/analyse/metric.rs:1819:0:55}load_row(s, sp), load_row(r, rp)))
1811,1819d
$a\
\
#[cfg(all(test@{crates/svpflow1/src/super_build.rs:1019:40:67}]\
mod tests {\
@{crates/svpflow-core/src/smooth.rs:5357:4:21}hape,@{crates/svpflow1/src/analyse/metric.rs:46:13:25}, sad_scalar, satd_scalar};\
\
    #[test]\
    fn neon_4x4_costs_accept_unaligned_rows() {\
@{crates/svpflow1/src/analyse/field.rs:250:0:31}4, 4);\
    @{crates/svpflow-core/src/smooth_engine.rs:287:0:33}@{crates/svpflow1/src/analyse/metric.rs:310:55:76}\
        let absolute_cost = @{crates/svpflow1/src/analyse/field.rs:262:20:45};\
        let transformed_cost = @{crates/svpflow1/src/analyse/field.rs:255:20:39}true);\
@{crates/svpflow-capi/src/host.rs:978:4:28}73u32;\
@{crates/svpflow-capi/src/lib.rs:845:4:27}@{crates/svpflow-wasm/src/lib.rs:956}\
            state ^= state << 13;\
            state ^= state >> 17;\
            state ^= state << 5;\
            (state@{crates/svpflow-core/src/smooth.rs:489:24:37}\
        };\
        for pitch in [0, width - 1, @{crates/svpflow-core/src/layer.rs:488:20:33}+ 1, width + 13, 1920] {\
    @{crates/svpflow2/src/gpu.rs:1381:0:25}16 {\
@{crates/svpflow-core/src/smooth.rs:2942:4:29}rc@{crates/svpflow-core/src/renderer.rs:3236:11:27}@{crates/svpflow1/src/analyse/field.rs:2393:40:53}+ offset).map(|_| next@{crates/svpflow1/src/analyse/gpu.rs:488:70:84}\
    @{crates/svpflow2/src/peel.rs:531:0:29}@{crates/svpflow-core/src/renderer.rs:3236:11:27}shape.span(pitch) + 15 - offset)\
    @{crates/svpflow2/src/reference.rs:216:0:25}next())\
                    @{crates/svpflow-capi/src/host.rs:219}\
@{crates/svpflow-core/src/metadata.rs:509:0:26}&mut src[offset..];\
@{crates/svpflow1/src/analyse/recalc.rs:362:0:29} = &@{crates/svpflow2/src/peel.rs:531:16:29}[15 - offset..];\
        @{crates/svpflow-core/src/smooth.rs:151:0:20}@{crates/svpflow1/src/analyse/metric.rs:992:15:44}| {\
    @{crates/svpflow-core/src/smooth.rs:2348:0:27}\
        @{crates/svpflow-core/src/smooth_options.rs:206:0:24}_cost@{crates/svpflow1/src/analyse/metric.rs:81:39:62},\
                    @{crates/svpflow1/src/analyse/metric.rs:260:0:38}@{crates/svpflow2/src/blend.rs:359:15:30}\
                        "SAD pitch {pitch}, offset {offset}"\
                    );\
    @{crates/svpflow-core/src/smooth.rs:2348:0:27}\
            @{crates/svpflow2/src/hdr.rs:17:0:21}ed_cost@{crates/svpflow1/src/analyse/metric.rs:81:39:62},\
            @{crates/svpflow1/src/analyse/metric.rs:689:0:24}src, width@{crates/svpflow1/src/analyse/metric.rs:566:24:44}@{crates/svpflow2/src/blend.rs:359:15:30}\
                        "SATD pitch {pitch}, offset {offset}"\
                    );\
                };\
                check@{crates/svpflow1/src/analyse/gpu_chain.rs:866:8:24};\
                src.fill(0);\
@{crates/svpflow1/src/analyse/metric.rs:425:4:30}fill(u8::MAX);\
                check@{crates/svpflow1/src/analyse/gpu_chain.rs:866:8:24};\
                src.fill(u8::MAX);\
@{crates/svpflow1/src/analyse/metric.rs:425:4:30}fill(0);\
                check@{crates/svpflow1/src/analyse/gpu_chain.rs:866:8:24};\
            }\
        }\
    }\
}
