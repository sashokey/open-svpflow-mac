490i\
    @{crates/svpflow1/src/analyse/metric.rs:1}\
        @{crates/svpflow1/src/super_build.rs:633}\
        target_endian = "little",\
        target_feature = "neon"\
    ))]\
    let start = cubic_neon::vertical@{crates/svpflow1/src/super_build.rs:489:35:67}\
    @{crates/svpflow1/src/super_build.rs:631}\
        target_feature = "avx2",\
        all(\
            @{crates/svpflow1/src/super_build.rs:633}\
            target_endian = "little",\
            target_feature = "neon"\
        )\
    @{crates/svpflow1/src/super_build.rs:635}
490d
551i\
    @{crates/svpflow1/src/analyse/metric.rs:1}\
        @{crates/svpflow1/src/super_build.rs:633}\
        target_endian = "little",\
        target_feature = "neon"\
    ))]\
    let start = cubic_neon::horizontal(src, out);\
    @{crates/svpflow1/src/super_build.rs:631}\
        target_feature = "avx2",\
        all(\
            @{crates/svpflow1/src/super_build.rs:633}\
            target_endian = "little",\
            target_feature = "neon"\
        )\
    @{crates/svpflow1/src/super_build.rs:635}
551d
606i\
}\
\
@{crates/svpflow1/src/analyse/metric.rs:1}\
    @{crates/svpflow1/src/super_build.rs:633}\
    target_endian = "little",\
    target_feature = "neon"\
))]\
mod cubic_neon {\
    @{crates/svpflow1/src/super_build.rs:1448}\
        uint8x8_t, uint8x8x2_t, vaddl_u8, vld1_u8, vld2_u8, vmlaq_n_u16, vrshrn_n_u16, vst1_u8,\
    };\
\
    pub(super) fn vertical@{crates/svpflow1/src/super_build.rs:502:22:67}\
        let len = out.len();\
        let rows = rows.map(|row| row[..len].as_ptr());\
        let dst = out.as_mut_ptr();\
        @{crates/svpflow1/src/super_build.rs:761}\
        while x + 8 <= len {\
            @{crates/svpflow1/src/super_build.rs:579}\
                let taps = rows.map(|row| vld1_u8(row.add(x)));\
                vst1_u8(dst.add(x), filter(taps));\
            }\
            @{crates/svpflow2/src/blend.rs:836}\
        }\
        #[cfg(test)]\
        super::tests::VERTICAL_NEON_PIXELS.set(x);\
        x\
    }\
\
    pub(super) fn horizontal@{crates/svpflow1/src/super_build.rs:572:22:61}\
        @{crates/svpflow1/src/super_build.rs:547}\
        let src = src[..2 * width].as_ptr();\
        let dst = out.as_mut_ptr();\
        let mut x = 2;\
        while x + 8 < width {\
            @{crates/svpflow1/src/super_build.rs:579}\
                let p = src.add(2 * x - 2);\
                let uint8x8x2_t(m2, m1) = vld2_u8(p);\
                let uint8x8x2_t(c0, p1) = vld2_u8(p.add(2));\
                let uint8x8x2_t(p2, p3) = vld2_u8(p.add(4));\
                vst1_u8(dst.add(x), filter([m2, m1, c0, p1, p2, p3]));\
            }\
            @{crates/svpflow2/src/blend.rs:836}\
        }\
        #[cfg(test)]\
        super::tests::HORIZONTAL_NEON_PIXELS.set(x - 2);\
        x\
    }\
\
    @{crates/svpflow1/src/super_build.rs:612}\
    #[target_feature(enable = "neon")]\
    fn filter([m2, m1, c0, p1, p2, p3]: [uint8x8_t; 6]) -> uint8x8_t {\
        let outer = vaddl_u8(m2, p3);\
        let inner = vaddl_u8(m1, p2);\
        let center = vaddl_u8(c0, p1);\
        let sum = vmlaq_n_u16(vmlaq_n_u16(outer, inner, @{crates/svpflow1/src/super_build.rs:494:14:15}), center, @{crates/svpflow1/src/super_build.rs:495:14:16});\
        vrshrn_n_u16::<@{crates/svpflow1/src/super_build.rs:497:32:33}>(sum)\
    }
$a\
\
#[cfg(test)]\
mod tests {\
    use super::{cubic_row, vertical_cubic};\
@{crates/svpflow-core/src/metadata.rs:528:0:13}num::TryFromIntError;\
\
    @{crates/svpflow1/src/analyse/metric.rs:1}\
        @{crates/svpflow1/src/super_build.rs:741}\
        target_endian = "little",\
        target_feature = "neon"\
    ))]\
    std::thread_local! {\
        pub(super) static VERTICAL_NEON_PIXELS: std::cell::Cell<usize@{crates/svpflow-capi/src/host.rs:441:39:72}0) };\
        pub(super) static HORIZONTAL_NEON_PIXELS: std::cell::Cell<usize@{crates/svpflow-capi/src/host.rs:441:39:72}0) };\
    }\
\
    fn cubic_reference(samples: [u8; 6@{crates/svpflow-core/src/params.rs:1:24:37}u8, TryFromIntError> {\
        let sum: u32 = samples\
            @{crates/svpflow2/src/gpu.rs:2059}\
            .zip([1, @{crates/svpflow1/src/super_build.rs:494:14:15}, @{crates/svpflow1/src/super_build.rs:495:14:16}, @{crates/svpflow1/src/super_build.rs:495:14:16}, @{crates/svpflow1/src/super_build.rs:494:14:15}, 1])\
            .map(|(sample, weight)| u32::from(sample) * weight)\
            @{crates/svpflow1/src/analyse/metric.rs:677}\
@{crates/svpflow-core/src/smooth_options.rs:833:4:25}@{crates/svpflow1/src/super_build.rs:497:18:28} / 32)\
    }\
\
    #[test]\
    fn cubic_@{crates/svpflow1/src/super_build.rs:361:12:27}s_complete_groups_and_tail(@{crates/svpflow-core/src/smooth_options.rs:240:64:80}TryFromIntError> {\
        for width in [0, 7, 8, 9, 15, 16, 18, 31, 32, 33] {\
@{crates/svpflow2/src/blend.rs:570:0:26}[Vec<u8>@{crates/svpflow1/src/super_build.rs:1824:28:56}_@{crates/svpflow2/src/core.rs:191:44:65}width));\
@{crates/svpflow2/src/blend.rs:467:0:22}pixels@{crates/svpflow1/src/super_build.rs:1880:23:57}\
                @{crates/svpflow-core/src/layer.rs:257}\
                    pixels.push(@{crates/svpflow-core/src/renderer.rs:1936:4:18}x * 23 + row * 47 + x * row * 29) % 256)?);\
                }\
            }\
    @{crates/svpflow-core/src/smooth.rs:202:0:23}(0..width)\
                .map(|x| cubic_reference(rows.each_ref().map(|row| row[x])))\
@{crates/svpflow-core/src/smooth_engine.rs:751:0:27}Result<Vec<_>, _>>()?;\
            let mut out = vec![0xa5; width + 2];\
            vertical_cubic(&mut out[1..=width], rows.each_ref().map(Vec::as_slice));\
            assert_eq!(&out[1..=width], expected, "width {width}");\
            assert_eq!((out[0], out[width + 1]), (0xa5, 0xa5));\
            @{crates/svpflow1/src/analyse/metric.rs:1}\
                @{crates/svpflow1/src/super_build.rs:741}\
                target_endian = "little",\
                target_feature = "neon"\
            ))]\
            assert_eq!(\
                VERTICAL_NEON_PIXELS.replace(0),\
                width / 8 * 8,\
                "vertical NEON coverage at width {width}"\
            );\
        }\
        @{crates/svpflow-core/src/params.rs:161}\
    }\
\
    #[test]\
    fn cubic_horizontal_preserves_boundaries_and_tail(@{crates/svpflow-core/src/smooth_options.rs:240:64:80}TryFromIntError> {\
        for width in [8, 10, 11, 12, 18, 19, 20, 34, 35, 36] {\
@{crates/svpflow-core/src/smooth.rs:3216:0:22}(0..2 * width)\
    @{crates/svpflow-core/src/layer.rs:109:0:21}@{crates/svpflow-core/src/renderer.rs:1936:4:18}x * 61 + (x % 7) * 31) % 256))\
@{crates/svpflow-core/src/smooth_engine.rs:751:0:27}Result<Vec<_>, _>>()?;\
    @{crates/svpflow-core/src/smooth_engine.rs:204:0:22}|x: usize| {\
@{crates/svpflow-core/src/smooth.rs:4334:4:31}@{crates/svpflow1/src/super_build.rs:564:16:31} * x@{crates/svpflow1/src/super_build.rs:564:31:50}@{crates/svpflow1/src/super_build.rs:747:46:58}\
    @{crates/svpflow-core/src/smooth_options.rs:833:0:25}pair@{crates/svpflow2/src/nvof.rs:652:53:66}\
            };\
    @{crates/svpflow-core/src/smooth.rs:202:0:23}(0..width)\
                .map(|x| match x {\
                    0 => average(0),\
                    x if x + 1 == width => average(x),\
                    1 => cubic_reference([average(0)?@{crates/svpflow1/src/analyse/gpu.rs:2150:21:45}, @{crates/svpflow1/src/analyse/gpu.rs:2151:15:29}]),\
                    _ => cubic_referenc@{crates/svpflow1/src/analyse/mod.rs:602:7:30}tap| src[2 * x - 2 + tap])),\
                })\
@{crates/svpflow-core/src/smooth_engine.rs:751:0:27}Result<Vec<_>, _>>()?;\
            let mut out = vec![0xa5; width + 2];\
            cubic_row(&src, &mut out[1..=width]);\
            assert_eq!(&out[1..=width], expected, "width {width}");\
            assert_eq!((out[0], out[width + 1]), (0xa5, 0xa5));\
            @{crates/svpflow1/src/analyse/metric.rs:1}\
                @{crates/svpflow1/src/super_build.rs:741}\
                target_endian = "little",\
                target_feature = "neon"\
            ))]\
            assert_eq!(\
                HORIZONTAL_NEON_PIXELS.replace(0),\
                (width - 3) / 8 * 8,\
                "horizontal NEON coverage at width {width}"\
            );\
        }\
        @{crates/svpflow-core/src/params.rs:161}\
    }\
}
