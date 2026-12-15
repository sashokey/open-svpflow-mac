89i\
    @{crates/svpflow2/src/core.rs:89:4:60})>>,\
    @{crates/svpflow2/src/core.rs:90:4:36}i32>,\
    pub(crate) luma_table: std::sync::OnceLock<[u8; 511]>,
89,90d
96i\
    #[cfg(debug_assertions)]
785i\
        let position = frame::FramePosition::new(timing, frame, source_frame);\
@{crates/svpflow2/src/core.rs:787:0:75}&position) };
785,787d
923i\
        let position = frame::FramePosition::new(timing, frame, source_frame);
923,924d
936i\
                &position,
936,937d
1148i\
        let position = frame::FramePosition::new(timing, frame, source_frame);\
@{crates/svpflow2/src/core.rs:787:0:75}&position) };
1148,1150d
3573i\
fn gpu_outputs<'a>(\
@{crates/svpflow-core/src/renderer.rs:3016:0:13}@{crates/svpflow2/src/light.rs:60:14:47}\
)@{crates/svpflow2/src/reference.rs:612:23:38}a@{crates/svpflow2/src/reference.rs:529:61:76}; 3]> {\
    @{crates/svpflow-wasm/src/smoother.rs:124}\
        (dst.y.data@{crates/svpflow2/src/gpu/blend.rs:929:67:83}@{crates/svpflow2/src/core.rs:3675:8:20}).ok()?),\
        (dst.u.data@{crates/svpflow2/src/gpu/blend.rs:929:67:83}@{crates/svpflow2/src/core.rs:3678:8:20}).ok()?),\
        (dst.v.data@{crates/svpflow2/src/gpu/blend.rs:929:67:83}@{crates/svpflow2/src/core.rs:3681:8:20}).ok()?),\
    ])\
}\
\
#[test]\
fn gpu_outputs_require_signed_strides_for_every_plane(@{crates/svpflow-core/src/smooth_options.rs:240:64:78}@{crates/svpflow2/src/blend.rs:64:16:33}\
    use@{crates/svpflow2/src/core.rs:3283:15:34};\
\
@{crates/svpflow-wasm/src/smoother.rs:254:8:25}@{crates/svpflow2/src/core.rs:2065:15:42}\
@{crates/svpflow-core/src/smooth.rs:1097:24:45}@{crates/svpflow-core/src/renderer.rs:1359:19:32}1], stride: 24 },\
@{crates/svpflow-core/src/smooth.rs:1101:24:45}@{crates/svpflow-core/src/renderer.rs:1359:19:32}@{crates/svpflow1/src/analyse/metric.rs:1518:30:42}12 },\
@{crates/svpflow-core/src/smooth.rs:1105:24:45}@{crates/svpflow-core/src/renderer.rs:1359:19:32}3], stride: 16 },\
    };\
@{crates/svpflow1/src/analyse/mod.rs:537:8:28}_outputs(&mut dst).ok_or("valid GPU outputs rejected")?;\
    assert_eq!(\
        planes.map(|@{crates/svpflow-capi/src/host.rs:768:20:34}| (data[0], stride)),\
        [(1, 24), (2, 12), (3, 16)]\
    );\
    for [luma, u, v] in [[usize::MAX, 1, 1], [1, usize::MAX, 1], [1, 1, usize::MAX]] {\
        (@{crates/svpflow2/src/core.rs:3675:8:20}@{crates/svpflow2/src/core.rs:3146:37:54}st.v.stride) = (luma, u, v);\
@{crates/svpflow-core/src/smooth.rs:2641:4:20}gpu_outputs(&mut dst)@{crates/svpflow-capi/src/host.rs:735:64:76}\
    }\
    @{crates/svpflow-core/src/params.rs:161}\
}\

3671i\
@{crates/svpflow-core/src/renderer.rs:1060:16:35}s) = gpu_outputs(dst) else {\
        @{crates/svpflow-capi/src/host.rs:884}\
    };\
    gpu.render_frame(crate::gpu::RenderFrame {\
        @{crates/svpflow2/src/gpu/blend.rs:912}\
        @{crates/svpflow1/src/analyse/mod.rs:249}\
        params: [\
            @{crates/svpflow2/src/core.rs:3676}\
            @{crates/svpflow2/src/core.rs:3679}\
            @{crates/svpflow2/src/core.rs:3682}\
        ],\
        motion: crate::gpu::MotionField {\
            key: @{crates/svpflow2/src/core.rs:3683:8:32}\
            grid: (grid_w, grid_h),\
            vectors: motions,\
            coverage: (coverage.a, coverage.b),\
            area: @{crates/svpflow2/src/core.rs:3688:8:42}\
            cover: None,\
        },\
        @{crates/svpflow-core/src/smooth_options.rs:647}\
        layer: None,\
        fast: (0, false),\
    })
3671,3693d
