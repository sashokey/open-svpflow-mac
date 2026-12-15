451d
458i\
                    let (sad, sad_uv) @{crates/svpflow1/src/analyse/recalc.rs:467:31:67};
458,462d
467d
$a\
\
#[cfg(test)]\
mod tests {\
    use super::*;\
\
    #[test]\
    fn refinement_keeps_luma_and_chroma_at_the_same_position_after_pruning() {\
        let mut record = Record::new((0, 0), 2, 256, BAD);\
        record.window = (-3, 3, 0, 0);\
        let luma = [2, 16, 16, 0, 2, 16, 16, 16];\
        let mut plan = RecalcPlan {\
            records: record.pack().unwrap().to_vec(),\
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
    }\
}
