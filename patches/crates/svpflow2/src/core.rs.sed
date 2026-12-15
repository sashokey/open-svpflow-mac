89i\
    @{crates/svpflow2/src/core.rs:89:4:60})>>,\
    @{crates/svpflow2/src/core.rs:90:4:36}i32>,\
    pub(crate) luma_table: std::sync::OnceLock<[u8; 511]>,
89,90d
96i\
    #[cfg(debug_assertions)]
785i\
        let position = frame::FramePosition::new(timing, frame, source_frame);\
        @{crates/svpflow2/src/core.rs:787:8:75}position) };
785,787d
923i\
        let position = frame::FramePosition::new(timing, frame, source_frame);
923,924d
936i\
                position,
936,937d
1148i\
        let position = frame::FramePosition::new(timing, frame, source_frame);\
        @{crates/svpflow2/src/core.rs:787:8:75}position) };
1148,1150d
3671i\
    gpu.render_frame(crate::gpu::RenderFrame {\
        @{crates/svpflow2/src/gpu/blend.rs:912}\
        outputs: [\
            (@{crates/svpflow2/src/core.rs:3674} @{crates/svpflow2/src/core.rs:3675:8:27}),\
            (@{crates/svpflow2/src/core.rs:3677} @{crates/svpflow2/src/core.rs:3678:8:27}),\
            (@{crates/svpflow2/src/core.rs:3680} @{crates/svpflow2/src/core.rs:3681:8:27}),\
        ],\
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
