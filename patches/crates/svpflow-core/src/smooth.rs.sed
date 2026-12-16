10i\
use crate::metadata::{VectorData, decode_vector_components};\
pub use crate::scene::SceneLimits;
10d
121,128d
273i\
        self.classify_luma(backward, limits, luma.iter().copied())\
    }\
\
    @{crates/svpflow-core/src/layer.rs:23}\
    pub fn quality_from_table(&self@{crates/svpflow-core/src/smooth.rs:272:40:64}table: &[u8; 511]) -> i32 {\
        let luma = @{crates/svpflow-core/src/smooth.rs:187:22:42}@{crates/svpflow-core/src/smooth.rs:233}.map(|(back, fwd)| {\
            @{crates/svpflow-core/src/smooth.rs:236:19:72}\
        });\
        self.classify_luma(false, limits, luma)\
    }\
\
    fn classify_luma(\
        @{crates/svpflow-core/src/smooth.rs:339}\
        @{crates/svpflow-core/src/smooth.rs:446}\
        @{crates/svpflow-core/src/smooth_engine.rs:157}\
        luma: impl Iterator<Item = u8>,\
    @{crates/svpflow-core/src/smooth_engine.rs:222}\
        let scores = @{crates/svpflow-core/src/smooth.rs:278:31:57}map(|vector| vector.sad);\
        limits.classify(scores.zip(luma).take(self.shape.blocks()))
273,299d
485i\
        let (x, y) = decode_vector_components(packed);
486s~^(.{13}).{31}$~\1,~
487s~^(.{13}).{23}$~\1,~
$a\
\
#[cfg(test)]\
mod tests {\
    use super::*;\
    use crate::metadata::{DecodedVector, encode_vector_payload};\
\
    #[test]\
    fn field_updates_from_signed_vector_payload() {\
        let data = @{crates/svpflow2/src/filter.rs:472:23:56}(40, 4, 0);\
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
            @{crates/svpflow2/src/peel.rs:609}\
        });\
        let current: Vec<_> = previous.iter().copied().rev().collect();\
        let payload = encode_vector_payload(data, Some(&previous), &current);\
        @{crates/svpflow2/src/peel.rs:130:4:59}&data));\
        assert!(field.update(&payload));\
        let mut vectors = Vec::new();\
        field.cover_vectors(&mut vectors);\
        assert_eq!(\
            @{crates/svpflow-core/src/smooth.rs:1245}\
            [\
                -8, -4, 8, -4, 0, -1, 8, 4, i16::MIN, i16::MIN, i16::MIN, i16::MAX,\
                i16::MAX, i16::MIN, i16::MAX, i16::MAX, 0, 0, -8, 4, -8, 4, 0, 0,\
                i16::MAX, i16::MAX, i16::MAX, i16::MIN, i16::MIN, i16::MAX, i16::MIN,\
                i16::MIN, 8, 4, 0, -1, 8, -4, -8, -4,\
            ]\
        );\
        let extras = |set: &[BlockVector]| {\
            @{crates/svpflow-core/src/smooth.rs:152}\
                .map(|vector| (vector.sad, vector.luma))\
                .collect::<Vec<_>>()\
        };\
        let expected_extras = [\
            @{crates/svpflow1/src/analyse/field.rs:1651}\
            (0x0012_3456, 127),\
            (0x00FF_FFFF, 255),\
            @{crates/svpflow1/src/portable.rs:122}\
            (7, 19),\
            (13, 23),\
            (17, 29),\
            (31, 37),\
            (41, 43),\
            (47, 53),\
        ];\
        assert_eq!(extras(&field.backward), expected_extras);\
        assert_eq!(\
            extras(&field.forward),\
            expected_extras.into_iter().rev().collect::<Vec<_>>()\
        );\
    }\
}
