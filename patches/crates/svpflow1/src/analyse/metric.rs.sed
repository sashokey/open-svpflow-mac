1688i\
        vget_low_s16, vld1_u8@{crates/svpflow1/src/analyse/metric.rs:1688:60:93} @{crates/svpflow1/src/analyse/metric.rs:1689:8:32}\
        @{crates/svpflow1/src/analyse/metric.rs:1689:33:98} @{crates/svpflow2/src/reference.rs:1720}\
        vset_lane_u32, vsetq_lane@{crates/svpflow1/src/analyse/metric.rs:1690:24:74}
1688,1690d
1724i\
                let load_block = |base: *const u8, pitch: usize| {\
                    let load_row = |row| base.add(row * pitch).cast::<u32>().read_unaligned();\
                    let lanes = vdupq_n_u32(load_row(0));\
                    let lanes = vsetq_lane_u32::<1>(load_row(1), lanes);\
                    let lanes = vsetq_lane_u32::<2>(load_row(2), lanes);\
                    let lanes = vsetq_lane_u32::<3>(load_row(3), lanes);\
                    vreinterpretq_u8_u32(lanes)\
                };\
                @{crates/svpflow1/src/analyse/metric.rs:1734:16:53}load_block(s, sp), load_block(r, rp))));
1724,1737d
1811i\
                        let load_row = |base: *const u8, pitch: usize| {\
                            let row = base.add((ty + k) * pitch).cast::<u32>().read_unaligned();\
                            vreinterpret_u8_u32(vset_lane_u32::<0>(row, zero))\
                        };\
                        @{crates/svpflow1/src/analyse/metric.rs:1819:24:55}load_row(s, sp), load_row(r, rp)))
1811,1819d
$a\
\
#[cfg(all(test, target_arch = "aarch64"))]\
mod tests {\
    use super::{Shape, luma_kernel, sad_scalar, satd_scalar};\
\
    #[test]\
    fn neon_4x4_costs_accept_unaligned_rows() {\
        let shape = Shape::new(4, 4);\
        let (width, height) = (shape.width, shape.height);\
        let absolute_cost = @{crates/svpflow1/src/analyse/field.rs:262:20:45};\
        let transformed_cost = @{crates/svpflow1/src/analyse/field.rs:255:20:39}true);\
        let mut state = 73u32;\
        let mut next = || {\
            state ^= state << 13;\
            state ^= state >> 17;\
            state ^= state << 5;\
            (state >> 24) as u8\
        };\
        for pitch in [0, width - 1, width, width + 1, width + 13, 1920] {\
            for offset in 0..16 {\
                let mut src: Vec<u8> = (0..shape.area() + offset).map(|_| next()).collect();\
                let mut reference: Vec<u8> = (0..shape.span(pitch) + 15 - offset)\
                    .map(|_| next())\
                    @{crates/svpflow2/src/gpu/blend.rs:1260}\
                let src = &mut src[offset..];\
                let reference = &mut reference[15 - offset..];\
                let check = |src: &[u8], reference: &[u8]| {\
                    assert_eq!(\
        @{crates/svpflow-core/src/smooth_options.rs:202:0:24}_cost@{crates/svpflow1/src/analyse/metric.rs:81:39:62},\
                        @{crates/svpflow1/src/analyse/metric.rs:260:4:38}width, height),\
                        "SAD pitch {pitch}, offset {offset}"\
                    );\
                    assert_eq!(\
            @{crates/svpflow2/src/hdr.rs:17:0:21}ed_cost@{crates/svpflow1/src/analyse/metric.rs:81:39:62},\
                        satd_scalar(src, width, reference, pitch, width, height),\
                        "SATD pitch {pitch}, offset {offset}"\
                    );\
                };\
                check(src, reference);\
                src.fill(0);\
                reference.fill(u8::MAX);\
                check(src, reference);\
                src.fill(u8::MAX);\
                reference.fill(0);\
                check(src, reference);\
            }\
        }\
    }\
}
