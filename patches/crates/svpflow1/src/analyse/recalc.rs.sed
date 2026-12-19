451i\
            @{crates/svpflow2/src/blend.rs:927:0:12}umn, vx) in (@{crates/svpflow1/src/analyse/field.rs:1956:22:34}@{crates/svpflow-core/src/smooth.rs:1185:49:65}
451,452d
458i\
                    let (sad, sad_uv)@{crates/svpflow1/src/analyse/recalc.rs:467:30:45}column);
458,462d
467d
$a\
\
#[cfg(test)]\
mod tests {\
@{crates/svpflow-core/src/renderer.rs:2147:0:15}*;\
\
    #[test]\
@{crates/svpflow1/src/analyse/field.rs:2268:0:13}ment_keeps_luma_and_chroma_at_the_same_position_after_pruning(@{crates/svpflow-core/src/smooth_options.rs:244:64:78}@{crates/svpflow2/src/blend.rs:66:16:33}\
@{crates/svpflow1/src/analyse/recalc.rs:200:4:42}0, 0), 2, 256, BAD);\
@{crates/svpflow1/src/analyse/recalc.rs:279:4:29}-3, 3, 0, 0);\
@{crates/svpflow1/src/analyse/field.rs:2728:4:23}[2, 16, 16, 0, 2, 16, 16, 16];\
@{crates/svpflow1/src/analyse/pyramid.rs:462:0:33} {\
            records:@{crates/svpflow1/src/analyse/recalc.rs:285:30:44}.ok_@{crates/svpflow-wasm/webgpu.js:296:85:99}finement record")?.to_vec(),\
            slots: luma.len(),\
            ..@{crates/svpflow1/src/analyse/pyramid.rs:346:48:69}\
        };\
        for pel in [1, 2, 4] {\
            @{crates/svpflow1/src/analyse/recalc.rs:174}\
@{crates/svpflow1/src/analyse/field.rs:2087:0:25}[0; 8];\
@{crates/svpflow-core/src/smooth.rs:2348:4:30}ect(&plan, 0@{crates/svpflow1/src/analyse/recalc.rs:404:43:61}7), [-1, 0, 0, 7]);\
    @{crates/svpflow-core/src/smooth.rs:413:0:26}chroma;\
            covered[3] = 2;\
@{crates/svpflow-core/src/smooth.rs:2348:4:30}ect(&plan, 0, &luma, &covered, 7), [0, 0, 2, 7]);\
        }\
        @{crates/svpflow-core/src/params.rs:247}\
    }\
}
