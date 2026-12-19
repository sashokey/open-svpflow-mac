89i\
@{crates/svpflow2/src/core.rs:89:0:60})>>,\
@{crates/svpflow2/src/core.rs:90:0:36}i32>,\
@{crates/svpflow1/src/analyse/params.rs:84:0:20}@{crates/svpflow-core/src/renderer.rs:2173}@{crates/svpflow-core/src/renderer.rs:3317:16:38}[u8; 511]>,
89,90d
96i\
    #[cfg(debug_assertions)]
788i\
@{crates/svpflow2/src/reference.rs:442:8:32}rame::FramePosition::new(timing@{crates/svpflow2/src/core.rs:318:54:75});\
@{crates/svpflow2/src/core.rs:790:0:75}&position) };
788,790d
926i\
@{crates/svpflow2/src/reference.rs:442:8:32}rame::FramePosition::new(timing@{crates/svpflow2/src/core.rs:318:54:75});
926,927d
939i\
                &position,
939,940d
1157i\
@{crates/svpflow2/src/reference.rs:442:8:32}rame::FramePosition::new(timing@{crates/svpflow2/src/core.rs:318:54:75});\
@{crates/svpflow2/src/core.rs:790:0:75}&position) };
1157,1159d
1237i\
@{crates/svpflow-capi/src/host.rs:1194:8:28}default@{crates/svpflow2/src/core.rs:1237:16:73};
1237,1238d
1240i\
@{crates/svpflow-capi/src/host.rs:1194:8:28}default@{crates/svpflow2/src/core.rs:1237:16:73};
1240,1241d
3587i\
fn gpu_outputs<'a>(\
@{crates/svpflow-core/src/renderer.rs:3016:0:13}@{crates/svpflow2/src/light.rs:60:14:47}\
)@{crates/svpflow2/src/reference.rs:703:23:38}a@{crates/svpflow2/src/reference.rs:619:61:76}; 3]> {\
    @{crates/svpflow-wasm/src/smoother.rs:124}\
        (dst.y.data@{crates/svpflow2/src/gpu/blend.rs:913:67:83}@{crates/svpflow2/src/core.rs:3690:8:20}).ok()?),\
        (dst.u.data@{crates/svpflow2/src/gpu/blend.rs:913:67:83}@{crates/svpflow2/src/core.rs:3693:8:20}).ok()?),\
        (dst.v.data@{crates/svpflow2/src/gpu/blend.rs:913:67:83}@{crates/svpflow2/src/core.rs:3696:8:20}).ok()?),\
    ])\
}\
\
#[test]\
fn gpu_outputs_require_signed_strides_for_every_plane(@{crates/svpflow-core/src/smooth_options.rs:244:64:78}@{crates/svpflow2/src/blend.rs:66:16:33}\
    use@{crates/svpflow2/src/core.rs:3297:15:34};\
\
@{crates/svpflow-wasm/src/smoother.rs:254:8:25}@{crates/svpflow2/src/core.rs:2079:15:42}\
@{crates/svpflow-core/src/smooth.rs:1097:24:45}@{crates/svpflow-core/src/layer.rs:63:16:29}1], stride: 24 },\
@{crates/svpflow-core/src/smooth.rs:1101:24:45}@{crates/svpflow-core/src/layer.rs:63:16:29}@{crates/svpflow1/src/analyse/metric.rs:1514:30:42}12 },\
@{crates/svpflow-core/src/smooth.rs:1105:24:45}@{crates/svpflow-core/src/layer.rs:63:16:29}3], stride: 16 },\
    };\
@{crates/svpflow1/src/analyse/mod.rs:528:8:28}_outputs(&mut dst).ok_or("valid GPU outputs rejected")?;\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}\
        planes.map(|@{crates/svpflow-capi/src/host.rs:812:20:34}| (data[0], stride)),\
        [(1, 24), (2, 12), (3, 16)]\
    );\
    for [luma, u, v] in [[usize::MAX, 1, 1], [1, usize::MAX, 1], [1, 1, usize::MAX]] {\
        (@{crates/svpflow2/src/core.rs:3690:8:20}@{crates/svpflow2/src/core.rs:3160:37:54}st.v.stride) = (luma, u, v);\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}gpu_outputs(&mut dst)@{crates/svpflow-capi/src/host.rs:754:64:76}\
    }\
    @{crates/svpflow-core/src/params.rs:247}\
}\

3686i\
@{crates/svpflow-core/src/renderer.rs:1060:16:35}s) = gpu_outputs(dst) else {\
        @{crates/svpflow-capi/src/host.rs:928}\
    };\
@{crates/svpflow2/src/core.rs:3686:0:21}@{crates/svpflow2/src/core.rs:3664:8:20}RenderFrame {\
        @{crates/svpflow2/src/gpu/blend.rs:896}\
        @{crates/svpflow1/src/analyse/mod.rs:249}\
@{crates/svpflow2/src/gpu/blend.rs:769:0:17}\
            @{crates/svpflow-core/src/smooth_engine.rs:548}\
            @{crates/svpflow2/src/core.rs:3694}\
            @{crates/svpflow2/src/core.rs:3697}\
        ],\
        @{crates/svpflow-core/src/renderer.rs:664}@{crates/svpflow2/src/peel.rs:359:7:21}MotionField {\
            @{crates/svpflow2/src/core.rs:1953}\
            key:@{crates/svpflow2/src/core.rs:3699:7:37}\
            grid:@{crates/svpflow-core/src/smooth_engine.rs:500:7:24},\
@{crates/svpflow-core/src/smooth_options.rs:788:0:21}@{crates/svpflow-core/src/smooth_engine.rs:869}\
@{crates/svpflow-wasm/src/lib.rs:928:0:20}:@{crates/svpflow2/src/core.rs:3703:7:33}\
            area:@{crates/svpflow2/src/core.rs:3704:7:42}\
            cover: None,\
        },\
        @{crates/svpflow-core/src/smooth_options.rs:655}\
        layer: None,\
        fast:@{crates/svpflow2/src/core.rs:3708:7:19}\
    })
3686,3709d
