451i\
            @{crates/svpflow2/src/blend.rs:860:0:12}umn, vx) in (@{crates/svpflow1/src/analyse/field.rs:1956:22:34}@{crates/svpflow-core/src/smooth.rs:1185:49:65}
451,452d
458i\
                    let (sad, sad_uv)@{crates/svpflow1/src/analyse/recalc.rs:467:30:45}column);
458,462d
467d
$a\
\
#[cfg(test)]\
mod tests {\
    use super::*;\
\
    #[test]\
@{crates/svpflow1/src/analyse/field.rs:2268:0:13}ment_keeps_luma_and_chroma_at_the_same_position_after_pruning(@{crates/svpflow-core/src/smooth_options.rs:240:64:78}@{crates/svpflow2/src/blend.rs:64:16:33}\
        let mut record = Record::new((0, 0), 2, 256, BAD);\
        record.window = (-3, 3, 0, 0);\
        let luma = [2, 16, 16, 0, 2, 16, 16, 16];\
        let mut plan = RecalcPlan {\
            records:@{crates/svpflow1/src/analyse/recalc.rs:285:30:44}.ok_@{crates/svpflow-wasm/webgpu.js:296:85:99}finement record")?.to_vec(),\
            slots: luma.len(),\
            ..RecalcPlan::default()\
        };\
        for pel in [1, 2, 4] {\
            @{crates/svpflow1/src/analyse/recalc.rs:174}\
            let chroma = [0; 8];\
            assert_eq!(select(&plan, 0, &luma, &chroma, 7), [-1, 0, 0, 7]);\
            let mut covered = chroma;\
            covered[3] = 2;\
            assert_eq!(select(&plan, 0, &luma, &covered, 7), [0, 0, 2, 7]);\
        }\
        @{crates/svpflow-core/src/params.rs:161}\
    }\
}
