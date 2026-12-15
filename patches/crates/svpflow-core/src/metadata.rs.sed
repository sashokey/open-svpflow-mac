392i\
    let samples = @{crates/svpflow-core/src/metadata.rs:399:27:65}\
        .map(|(index, vector)| (@{crates/svpflow-core/src/metadata.rs:401:20:46}, luma_at(index)));\
    thresholds.classifier().classify(samples)\
}\
\
impl SceneThresholds {\
    fn classifier(self) -> crate::scene::SceneLimits {\
        crate::scene::SceneLimits {\
            blocks: self.blocks_pct,\
            zero: self.zero,\
            m1: self.m1,\
            m2: self.m2,\
            scene: self.scene,
392,403d
405,420d
703i\
pub(crate) fn decode_vector_components(packed: u32) -> (i16, i16) {\
    let [y0, y1, x0, x1] = packed.to_le_bytes();\
    let dy = i16::from_le_bytes([y0, y1]);\
    let dx = i16::from_le_bytes([x0, x1]).wrapping_add(i16::from(dy < 0));\
    @{crates/svpflow-core/src/renderer.rs:1834}\
}\

713i\
        let (dx, dy) = decode_vector_components(raw0);
713,714d
716s~^(.{14}).{43}$~\1,~
717s~^(.{14}).{43}$~\1,~
$a\
\
#[cfg(test)]\
mod tests {\
    use super::*;\
\
    #[test]\
    fn scene_bins_match_all_threshold_boundaries() {\
        let limits = SceneThresholds {\
            blocks_pct: 50,\
            blocks13_pct: 0,\
            @{crates/svpflow-core/src/smooth_options.rs:867}\
            zero: 10,\
            m1: 20,\
            m2: 30,\
            scene: 40,\
        };\
        let shape = VectorShape { width: 2, height: 1 };\
        for (score, expected) in [(9, 3), (10, 0), (19, 0), (20, 1), (30, 2), (40, 3)] {\
            let vectors = [DecodedVector { score, ..DecodedVector::default() }; 2];\
            assert_eq!(classify_scene(&vectors, &[255; 2], shape, limits), expected);\
            let samples = [(score.cast_signed(), 255); 2];\
            assert_eq!(limits.classifier().classify(samples), expected);\
        }\
        assert_eq!(limits.classifier().classify([]), 3);\
        assert_eq!(limits.classifier().classify([(10, 0), (10, 0)]), 3);\
    }\
\
    #[test]\
    fn vector_payload_preserves_signed_low_wire_format() {\
        let data = @{crates/svpflow2/src/filter.rs:465:23:56}(40, 4, 0);\
        let vectors = [\
            (-8, -4),\
            (8, -4),\
            (0, -1),\
            (8, 4),\
            (i16::MIN, i16::MIN),\
            (i16::MIN, i16::MAX),\
            (i16::MAX, i16::MIN),\
            (i16::MAX, i16::MAX),\
            @{crates/svpflow1/src/portable.rs:122}\
            (-8, 4),\
        ]\
        .map(|(dx, dy)| DecodedVector {\
            dx,\
            dy,\
            score: 0x0012_3456,\
            luma: 0xAB,\
        });\
        let payload = encode_vector_payload(data, Some(&vectors), &vectors);\
        let expected = [\
            0xFFF7_FFFC,\
            0x0007_FFFC,\
            0xFFFF_FFFF,\
            0x0008_0004,\
            0x7FFF_8000,\
            0x8000_7FFF,\
            0x7FFE_8000,\
            0x7FFF_7FFF,\
            0,\
            0xFFF8_0004,\
        ];\
        for offset in [0x44, 0x98] {\
            for (index, packed) in expected.into_iter().enumerate() {\
                assert_eq!(read_u32_slice(&payload, offset + index * 8), Some(packed));\
                assert_eq!(\
                    read_u32_slice(&payload, offset + index * 8 + 4),\
                    Some(0xAB12_3456)\
                );\
            }\
        }\
    }\
\
    #[test]\
    fn vector_payload_roundtrips_signed_components() {\
        let data = @{crates/svpflow2/src/filter.rs:465:23:56}(40, 4, 0);\
        let expected = [\
            (-8, -4, 1, 2),\
            (8, -4, 0x0012_3456, 127),\
            (0, -1, 0x00FF_FFFF, 255),\
            (8, 4, 0, 0),\
            (i16::MIN, i16::MIN, 7, 19),\
            (i16::MIN, i16::MAX, 13, 23),\
            (i16::MAX, i16::MIN, 17, 29),\
            (i16::MAX, i16::MAX, 31, 37),\
            (0, 0, 41, 43),\
            (-8, 4, 47, 53),\
        ];\
        let previous = expected.map(|(dx, dy, score, luma)| DecodedVector {\
            dx,\
            dy,\
            score,\
            @{crates/svpflow-core/src/metadata.rs:435}\
        });\
        let current: Vec<_> = previous.iter().copied().rev().collect();\
        let payload = encode_vector_payload(data, Some(&previous), &current);\
        let decoded = decode_vectors(&payload, data.flags, data.grid, data.flags).unwrap();\
        let components = |vectors: Vec<DecodedVector>| {\
            @{crates/svpflow-wasm/src/lib.rs:597}\
                @{crates/svpflow2/src/filter.rs:909}\
                .map(|vector| (vector.dx, vector.dy, vector.score, vector.luma))\
                .collect::<Vec<_>>()\
        };\
        assert_eq!(components(decoded.previous.unwrap()), expected);\
        assert_eq!(\
            components(decoded.current.unwrap()),\
            expected.into_iter().rev().collect::<Vec<_>>()\
        );\
    }\
}
