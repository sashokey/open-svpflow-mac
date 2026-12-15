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
    fn cubic_reference(samples: [u8; 6]) -> u8 {\
        let sum: u32 = samples\
            @{crates/svpflow2/src/gpu.rs:2059}\
            .zip([1, @{crates/svpflow1/src/super_build.rs:494:14:15}, @{crates/svpflow1/src/super_build.rs:495:14:16}, @{crates/svpflow1/src/super_build.rs:495:14:16}, @{crates/svpflow1/src/super_build.rs:494:14:15}, 1])\
            .map(|(sample, weight)| u32::from(sample) * weight)\
            @{crates/svpflow1/src/analyse/metric.rs:677}\
        (@{crates/svpflow1/src/super_build.rs:497:18:28} / 32) as u8\
    }\
\
    #[test]\
    fn cubic_vertical_filters_complete_groups_and_tail() {\
        for width in [0, 7, 8, 9, 15, 16, 18, 31, 32, 33] {\
            let rows: [Vec<u8>; 6] = std::array::from_fn(|row| {\
                (0..width)\
                    .map(|x| ((x * 23 + row * 47 + x * row * 29) % 256) as u8)\
                    @{crates/svpflow1/src/super_build.rs:77}\
            });\
            let expected: Vec<_> = (0..width)\
                .map(|x| cubic_reference(rows.each_ref().map(|row| row[x])))\
                @{crates/svpflow2/src/gpu/blend.rs:1275}\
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
    }\
\
    #[test]\
    fn cubic_horizontal_preserves_boundaries_and_tail() {\
        for width in [8, 10, 11, 12, 18, 19, 20, 34, 35, 36] {\
            let src: Vec<_> = (0..2 * width)\
                .map(|x| ((x * 61 + (x % 7) * 31) % 256) as u8)\
                @{crates/svpflow2/src/gpu/blend.rs:1275}\
            let average =\
                |x: usize| (u16::from(src[2 * x]) + u16::from(src[2 * x + 1])).div_ceil(2) as u8;\
            let expected: Vec<_> = (0..width)\
                .map(|x| match x {\
                    0 => average(0),\
                    x if x + 1 == width => average(x),\
                    1 => cubic_reference([average(0), src[1], src[2], src[3], src[4], src[5]]),\
                    _ => cubic_reference(src[2 * x - 2..2 * x + 4].try_into().unwrap()),\
                })\
                @{crates/svpflow2/src/gpu/blend.rs:1275}\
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
    }\
}
