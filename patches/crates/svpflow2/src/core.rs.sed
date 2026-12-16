89i\
@{crates/svpflow2/src/core.rs:89:0:60})>>,\
@{crates/svpflow2/src/core.rs:90:0:36}i32>,\
@{crates/svpflow1/src/analyse/params.rs:84:0:20}tabl@{crates/svpflow2/src/reference.rs:28:9:32}[u8; 511]>,
89,90d
96i\
    #[cfg(debug_assertions)]
785i\
@{crates/svpflow2/src/reference.rs:402:8:32}rame::FramePosition::new(timing@{crates/svpflow2/src/core.rs:318:54:75});\
@{crates/svpflow2/src/core.rs:787:0:75}&position) };
785,787d
923i\
@{crates/svpflow2/src/reference.rs:402:8:32}rame::FramePosition::new(timing@{crates/svpflow2/src/core.rs:318:54:75});
923,924d
936i\
                &position,
936,937d
1148i\
@{crates/svpflow2/src/reference.rs:402:8:32}rame::FramePosition::new(timing@{crates/svpflow2/src/core.rs:318:54:75});\
@{crates/svpflow2/src/core.rs:787:0:75}&position) };
1148,1150d
1228i\
@{crates/svpflow-capi/src/host.rs:1194:8:28}default@{crates/svpflow2/src/core.rs:1228:16:73};
1228,1229d
1231i\
@{crates/svpflow-capi/src/host.rs:1194:8:28}default@{crates/svpflow2/src/core.rs:1228:16:73};
1231,1232d
3575i\
fn gpu_outputs<'a>(\
@{crates/svpflow-core/src/renderer.rs:3016:0:13}@{crates/svpflow2/src/light.rs:60:14:47}\
)@{crates/svpflow2/src/reference.rs:658:23:38}a@{crates/svpflow2/src/reference.rs:575:61:76}; 3]> {\
    @{crates/svpflow-wasm/src/smoother.rs:124}\
        (dst.y.data@{crates/svpflow2/src/gpu/blend.rs:913:67:83}@{crates/svpflow2/src/core.rs:3677:8:20}).ok()?),\
        (dst.u.data@{crates/svpflow2/src/gpu/blend.rs:913:67:83}@{crates/svpflow2/src/core.rs:3680:8:20}).ok()?),\
        (dst.v.data@{crates/svpflow2/src/gpu/blend.rs:913:67:83}@{crates/svpflow2/src/core.rs:3683:8:20}).ok()?),\
    ])\
}\
\
#[test]\
fn gpu_outputs_require_signed_strides_for_every_plane(@{crates/svpflow-core/src/smooth_options.rs:240:64:78}@{crates/svpflow2/src/blend.rs:66:16:33}\
    use@{crates/svpflow2/src/core.rs:3285:15:34};\
\
@{crates/svpflow-wasm/src/smoother.rs:254:8:25}@{crates/svpflow2/src/core.rs:2067:15:42}\
@{crates/svpflow-core/src/smooth.rs:1097:24:45}@{crates/svpflow-core/src/layer.rs:63:16:29}1], stride: 24 },\
@{crates/svpflow-core/src/smooth.rs:1101:24:45}@{crates/svpflow-core/src/layer.rs:63:16:29}@{crates/svpflow1/src/analyse/metric.rs:1514:30:42}12 },\
@{crates/svpflow-core/src/smooth.rs:1105:24:45}@{crates/svpflow-core/src/layer.rs:63:16:29}3], stride: 16 },\
    };\
@{crates/svpflow1/src/analyse/mod.rs:535:8:28}_outputs(&mut dst).ok_or("valid GPU outputs rejected")?;\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}\
        planes.map(|@{crates/svpflow-capi/src/host.rs:812:20:34}| (data[0], stride)),\
        [(1, 24), (2, 12), (3, 16)]\
    );\
    for [luma, u, v] in [[usize::MAX, 1, 1], [1, usize::MAX, 1], [1, 1, usize::MAX]] {\
        (@{crates/svpflow2/src/core.rs:3677:8:20}@{crates/svpflow2/src/core.rs:3148:37:54}st.v.stride) = (luma, u, v);\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}gpu_outputs(&mut dst)@{crates/svpflow-capi/src/host.rs:754:64:76}\
    }\
    @{crates/svpflow-core/src/params.rs:165}\
}\

3673i\
@{crates/svpflow-core/src/renderer.rs:1060:16:35}s) = gpu_outputs(dst) else {\
        @{crates/svpflow-capi/src/host.rs:928}\
    };\
@{crates/svpflow2/src/core.rs:3673:0:21}@{crates/svpflow2/src/core.rs:3651:8:20}RenderFrame {\
        @{crates/svpflow2/src/gpu/blend.rs:896}\
        @{crates/svpflow1/src/analyse/mod.rs:255}\
@{crates/svpflow2/src/gpu/blend.rs:769:0:17}\
            @{crates/svpflow-core/src/smooth_engine.rs:548}\
            @{crates/svpflow2/src/core.rs:3681}\
            @{crates/svpflow2/src/core.rs:3684}\
        ],\
        @{crates/svpflow-core/src/renderer.rs:664}@{crates/svpflow2/src/peel.rs:356:7:21}MotionField {\
@{crates/svpflow2/src/reference.rs:1236:4:31}@{crates/svpflow2/src/core.rs:1830:64:78}\
            grid:@{crates/svpflow-core/src/smooth_engine.rs:500:7:24},\
@{crates/svpflow-core/src/smooth_options.rs:779:0:21}@{crates/svpflow-core/src/smooth_engine.rs:869}\
@{crates/svpflow-wasm/src/lib.rs:928:0:20}:@{crates/svpflow2/src/core.rs:3689:7:33}\
            area:@{crates/svpflow2/src/core.rs:3690:7:42}\
            cover: None,\
        },\
        @{crates/svpflow-core/src/smooth_options.rs:647}\
        layer: None,\
        fast:@{crates/svpflow2/src/core.rs:3694:7:19}\
    })
3673,3695d
