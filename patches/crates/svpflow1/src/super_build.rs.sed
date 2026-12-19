490i\
    @{crates/svpflow1/src/analyse/metric.rs:1}\
        @{crates/svpflow1/src/super_build.rs:633}\
        target_endian = "little",\
       @{crates/svpflow1/src/analyse/metric.rs:3:32:51}neon"\
    ))]\
@{crates/svpflow1/src/super_build.rs:550:0:22}neon::vertical@{crates/svpflow1/src/super_build.rs:966:48:80}\
    @{crates/svpflow-core/src/metadata.rs:598}\
       @{crates/svpflow-core/src/metadata.rs:599:31:55},\
        all(\
            @{crates/svpflow1/src/super_build.rs:633}\
            target_endian = "little",\
           @{crates/svpflow1/src/analyse/metric.rs:3:32:51}neon"\
        )\
    @{crates/svpflow-core/src/metadata.rs:601}
490d
551i\
    @{crates/svpflow1/src/analyse/metric.rs:1}\
        @{crates/svpflow1/src/super_build.rs:633}\
        target_endian = "little",\
       @{crates/svpflow1/src/analyse/metric.rs:3:32:51}neon"\
    ))]\
@{crates/svpflow1/src/super_build.rs:550:0:22}neon::@{crates/svpflow1/src/super_build.rs:1786:7:19}rc, out);\
    @{crates/svpflow-core/src/metadata.rs:598}\
       @{crates/svpflow-core/src/metadata.rs:599:31:55},\
        all(\
            @{crates/svpflow1/src/super_build.rs:633}\
            target_endian = "little",\
           @{crates/svpflow1/src/analyse/metric.rs:3:32:51}neon"\
        )\
    @{crates/svpflow-core/src/metadata.rs:601}
551d
606i\
}\
\
@{crates/svpflow1/src/analyse/metric.rs:1}\
    @{crates/svpflow1/src/super_build.rs:633}\
    target_endian = "little",\
   @{crates/svpflow1/src/analyse/metric.rs:3:32:51}neon"\
))]\
mod cubic_neon {\
    @{crates/svpflow-core/src/smooth.rs:5346}\
        @{crates/svpflow-core/src/smooth.rs:5604:87:99}int8x8x2_t, vaddl_u8@{crates/svpflow1/src/analyse/metric.rs:1688:35:49}2@{crates/svpflow1/src/super_build.rs:1449:38:51}u16, vrshrn_n_u16, vst1_u8,\
    };\
\
@{crates/svpflow-core/src/renderer.rs:2168:0:18}vertical@{crates/svpflow1/src/super_build.rs:502:22:67}\
@{crates/svpflow-core/src/smooth.rs:2631:12:30}out.len();\
@{crates/svpflow-core/src/smooth.rs:984:4:23}@{crates/svpflow1/src/super_build.rs:520:16:31}row[..len].as_ptr());\
@{crates/svpflow-core/src/smooth_engine.rs:569:4:26}@{crates/svpflow2/src/nvof.rs:837:48:61}\
        @{crates/svpflow-core/src/renderer.rs:3103}\
    @{crates/svpflow2/src/blend.rs:883:0:19}len {\
            @{crates/svpflow-capi/src/host.rs:907}\
@{crates/svpflow1/src/super_build.rs:1852:4:28}@{crates/svpflow1/src/super_build.rs:487:32:50}vld1_u8(row.add(x)));\
    @{crates/svpflow2/src/blend.rs:901:0:25}dd(x), filter(taps));\
            }\
            @{crates/svpflow2/src/blend.rs:903}\
        }\
        #[cfg(test)]\
        super::tests::VERTICAL_NEON_PIXELS.set(x);\
        x\
    }\
\
@{crates/svpflow-core/src/renderer.rs:2168:0:18}horizontal@{crates/svpflow1/src/super_build.rs:572:22:61}\
        @{crates/svpflow1/src/super_build.rs:547}\
@{crates/svpflow-core/src/metadata.rs:509:8:29}@{crates/svpflow1/src/analyse/metric.rs:574:29:43}as_ptr();\
@{crates/svpflow-core/src/smooth_engine.rs:569:4:26}@{crates/svpflow2/src/nvof.rs:837:48:61}\
@{crates/svpflow1/src/analyse/metric.rs:1657:4:24}2;\
@{crates/svpflow1/src/analyse/metric.rs:1753:12:30}8 < width {\
            @{crates/svpflow-capi/src/host.rs:907}\
        @{crates/svpflow-core/src/renderer.rs:264:0:17}rc.add(2 * x - 2);\
                let uint8x8x2_t(m2, m1) = vld2_u8(p);\
                let uint8x8x2_t(c0, p1) = vld2_u8(p.add(2));\
                let uint8x8x2_t(p2, p3) = vld2_u8(p.add(4));\
    @{crates/svpflow2/src/blend.rs:901:0:25}dd(x), filter(@{crates/svpflow1/src/super_build.rs:1901:71:96});\
            }\
            @{crates/svpflow2/src/blend.rs:903}\
        }\
        #[cfg(test)]\
        super::tests::HORIZONTAL_NEON_PIXELS.set(x - 2);\
        x\
    }\
\
    @{crates/svpflow-core/src/smooth.rs:533}\
@{crates/svpflow-core/src/renderer.rs:2152:0:31}neon")]\
    fn filter(@{crates/svpflow1/src/super_build.rs:487:8:32}: [uint8x8_t; 6]) -> uint8x8_t {\
        let outer = vaddl_u8(m2, p3);\
@{crates/svpflow-core/src/smooth.rs:4165:12:32}vaddl_u8(m1, p2);\
@{crates/svpflow1/src/super_build.rs:346:0:21}vaddl_u8(c0, p1);\
@{crates/svpflow-core/src/smooth.rs:3051:12:30}vmlaq_n_u16(vmlaq_n_u16@{crates/svpflow-core/src/smooth_engine.rs:45:12:25}, 5), center, 10);\
        vrshrn_n_u16::<5>(sum)\
    }
$a\
\
#[cfg(test)]\
mod tests {\
@{crates/svpflow-core/src/renderer.rs:2147:0:16}cubic_row,@{crates/svpflow1/src/super_build.rs:489:15:30}};\
@{crates/svpflow-core/src/metadata.rs:528:0:13}num::TryFromIntError;\
\
    @{crates/svpflow1/src/analyse/metric.rs:1}\
        @{crates/svpflow1/src/super_build.rs:633}\
        target_endian = "little",\
       @{crates/svpflow1/src/analyse/metric.rs:3:32:51}neon"\
    ))]\
@{crates/svpflow-host/src/hardware.rs:685:0:15}_local! {\
@{crates/svpflow-core/src/smooth.rs:2182:0:20}tatic VERTICAL_NEON_PIXELS@{crates/svpflow-host/src/vs4.rs:434:19:37}usize@{crates/svpflow-capi/src/host.rs:454:39:72}0) };\
@{crates/svpflow-core/src/smooth.rs:2182:0:20}tatic HORIZONTAL_NEON_PIXELS@{crates/svpflow-host/src/vs4.rs:434:19:37}usize@{crates/svpflow-capi/src/host.rs:454:39:72}0) };\
    }\
\
    fn cubic_reference(samples: [u8; 6@{crates/svpflow-core/src/params.rs:1:24:37}u8, TryFromIntError> {\
@{crates/svpflow1/src/analyse/field.rs:1391:8:31}samples\
            @{crates/svpflow-core/src/layer.rs:346}\
            .zip([@{crates/svpflow1/src/super_build.rs:969:22:40}])\
@{crates/svpflow2/src/gpu.rs:1893:0:20}ample, weight)| u32@{crates/svpflow-wasm/src/lib.rs:408:27:50})\
            @{crates/svpflow-capi/src/host.rs:616}\
    @{crates/svpflow-core/src/renderer.rs:1936:0:18}sum + 16) / 32)\
    }\
\
    #[test]\
    fn cubic_@{crates/svpflow1/src/super_build.rs:361:12:27}s_complete_groups_and_tail(@{crates/svpflow-core/src/smooth_options.rs:244:64:80}TryFromIntError> {\
        for width in [0@{crates/svpflow1/src/half.rs:167:22:34}5, 16, 18, 31, 32, 33] {\
@{crates/svpflow2/src/blend.rs:634:0:26}[Vec<u8>@{crates/svpflow1/src/super_build.rs:1824:28:56}_@{crates/svpflow2/src/core.rs:191:44:65}width));\
@{crates/svpflow2/src/blend.rs:513:0:22}pixels@{crates/svpflow1/src/super_build.rs:1880:23:57}\
                @{crates/svpflow-core/src/layer.rs:279}\
                    pixels.push(@{crates/svpflow-core/src/renderer.rs:1936:4:18}x * 23 + row * 47 + x * row * 29) % 256)?);\
                }\
            }\
    @{crates/svpflow-core/src/smooth.rs:202:0:23}(0..width)\
    @{crates/svpflow-core/src/layer.rs:131:0:21}cubic_reference(row@{crates/svpflow2/src/peel.rs:334:24:41}|row| row[x])))\
@{crates/svpflow-core/src/smooth_engine.rs:751:0:27}Result<Vec<_>, _>>()?;\
    @{crates/svpflow-wasm/src/lib.rs:479:0:28}xa5; width + 2];\
@{crates/svpflow1/src/super_build.rs:453:0:27}&mut out[1..=width], row@{crates/svpflow-core/src/smooth_engine.rs:892:23:54});\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}&out[1..=width], expected, "width {width}");\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}(out[0], out[width + 1]), (0xa5, 0xa5));\
            @{crates/svpflow1/src/analyse/metric.rs:1}\
                @{crates/svpflow1/src/super_build.rs:633}\
                target_endian = "little",\
               @{crates/svpflow1/src/analyse/metric.rs:3:32:51}neon"\
            ))]\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}\
                VERTICAL_NEON_PIXELS.replace(0),\
                width / 8 * 8,\
                "vertical NEON coverage at width {width}"\
            );\
        }\
        @{crates/svpflow-core/src/params.rs:247}\
    }\
\
    #[test]\
    fn cubic_horizontal_preserves_boundaries_and_tail(@{crates/svpflow-core/src/smooth_options.rs:244:64:80}TryFromIntError> {\
        for width in [8@{crates/svpflow-core/src/smooth.rs:3394:62:77}8, 19, 20, 34, 35, 36] {\
@{crates/svpflow-core/src/smooth.rs:3619:0:22}(0..2 * width)\
    @{crates/svpflow-core/src/layer.rs:131:0:21}@{crates/svpflow-core/src/renderer.rs:1936:4:18}x * 61 + (x % 7) * 31) % 256))\
@{crates/svpflow-core/src/smooth_engine.rs:751:0:27}Result<Vec<_>, _>>()?;\
    @{crates/svpflow-core/src/smooth_engine.rs:204:0:22}|x: usize| {\
@{crates/svpflow-core/src/smooth.rs:4737:4:31}@{crates/svpflow1/src/super_build.rs:564:16:31} * x@{crates/svpflow1/src/super_build.rs:564:31:50}@{crates/svpflow1/src/super_build.rs:747:46:58}\
            @{crates/svpflow-core/src/metadata.rs:769:0:17}pair@{crates/svpflow2/src/nvof.rs:652:53:66}\
            };\
    @{crates/svpflow-core/src/smooth.rs:202:0:23}(0..width)\
    @{crates/svpflow-core/src/layer.rs:131:0:21}match x {\
                    0 => average(0),\
                    x if x + 1 == width => average(x),\
                    1 => cubic_reference([average(0)?@{crates/svpflow1/src/analyse/gpu.rs:2241:21:45}, @{crates/svpflow1/src/analyse/gpu.rs:2242:15:29}]),\
                    _ => cubic_referenc@{crates/svpflow1/src/analyse/mod.rs:594:7:30}tap| src[2 * x - 2 + tap])),\
                })\
@{crates/svpflow-core/src/smooth_engine.rs:751:0:27}Result<Vec<_>, _>>()?;\
    @{crates/svpflow-wasm/src/lib.rs:479:0:28}xa5; width + 2];\
    @{crates/svpflow1/src/super_build.rs:477:0:19}src, &mut out@{crates/svpflow1/src/super_build.rs:1624:35:48}\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}&out[1..=width], expected, "width {width}");\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}(out[0], out[width + 1]), (0xa5, 0xa5));\
            @{crates/svpflow1/src/analyse/metric.rs:1}\
                @{crates/svpflow1/src/super_build.rs:633}\
                target_endian = "little",\
               @{crates/svpflow1/src/analyse/metric.rs:3:32:51}neon"\
            ))]\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}\
                HORIZONTAL_NEON_PIXELS.replace(0),\
                (width - 3) / 8 * 8,\
                "horizontal NEON coverage at width {width}"\
            );\
        }\
        @{crates/svpflow-core/src/params.rs:247}\
    }\
}
