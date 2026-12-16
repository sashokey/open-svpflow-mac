9i\
@{crates/svpflow2/src/gpu/blend.rs:9:0:56}HostTransfers@{crates/svpflow2/src/gpu/blend.rs:9:54:76}\
   @{crates/svpflow2/src/gpu/blend.rs:9:76:99}
9d
85i\
\
impl Pending {\
    fn retain_submitted_frame@{crates/svpflow-wasm/src/lib.rs:215:21:33}@{crates/svpflow2/src/gpu/blend.rs:89:3:24}) {\
        @{crates/svpflow2/src/gpu/blend.rs:658}\
            @{crates/svpflow2/src/gpu/blend.rs:659}\
                self@{crates/svpflow2/src/gpu/blend.rs:660:23:52}\
            }\
        }\
    }\
}\
\
@{crates/svpflow-core/src/smooth.rs:2188:8:20}ype BlendUploads = (\
   @{crates/svpflow2/src/gpu/blend.rs:90:11:33}\
   @{crates/svpflow2/src/gpu/blend.rs:91:11:28}\
   @{crates/svpflow2/src/gpu/blend.rs:92:11:26}\
   @{crates/svpflow2/src/gpu/blend.rs:93:10:24}\
);
257i\
@{crates/svpflow-capi/src/host.rs:996:4:25}_err = 0;
257d
259,260d
263i\
@{crates/svpflow-capi/src/host.rs:997:0:20}_@{crates/svpflow2/src/gpu.rs:590:61:99}
263,266d
272i\
@{crates/svpflow2/src/gpu/blend.rs:272:0:27}@{crates/svpflow2/src/gpu/blend.rs:272:35:64}
272d
415i\
@{crates/svpflow2/src/gpu/blend.rs:821:8:42}@{crates/svpflow2/src/gpu/blend.rs:414:32:45}\
@{crates/svpflow2/src/gpu.rs:2102:4:27}keep ||@{crates/svpflow2/src/frame.rs:194:11:27}inish_host_queue@{crates/svpflow2/src/gpu/blend.rs:416:47:59} };\
        @{crates/svpflow2/src/gpu.rs:2106}\
            @{crates/svpflow2/src/gpu/blend.rs:418}\
            @{crates/svpflow-capi/src/host.rs:693}\
        @{crates/svpflow-capi/src/host.rs:207}\
            let Pending { frames, layers@{crates/svpflow-wasm/src/lib.rs:841:61:76}, .. } = pending;\
    @{crates/svpflow1/src/analyse/gpu.rs:927:0:18}_host_buffers(\
                @{crates/svpflow2/src/gpu/blend.rs:388}\
                unit.take_host_buffers(),\
@{crates/svpflow2/src/gpu/blend.rs:587:0:27}s, layers@{crates/svpflow-wasm/src/lib.rs:841:61:77}),\
            );
415,416d
418,419d
425i\
@{crates/svpflow2/src/gpu/blend.rs:421:0:28}finished &&@{crates/svpflow2/src/gpu/blend.rs:425:27:85}
425d
440i\
@{crates/svpflow-core/src/smooth_engine.rs:836:4:22}eue_failed() ||@{crates/svpflow2/src/gpu/blend.rs:440:10:42}
440d
453i\
@{crates/svpflow-core/src/smooth_engine.rs:836:4:22}eue_failed() {\
            @{crates/svpflow-core/src/metadata.rs:307}\
        }
603i\
@{crates/svpflow2/src/gpu.rs:1621:0:18}ted = @{crates/svpflow2/src/gpu/vram.rs:57:24:36}
603d
656i\
            @{crates/svpflow-host/src/avs.rs:508}\
        @{crates/svpflow-host/src/avs.rs:509}\
@{crates/svpflow-capi/src/host.rs:737:4:21}etain_submitted_frames(slots);\
        submitted?;
656d
658,662d
791i\
@{crates/svpflow2/src/gpu/blend.rs:791:0:32}base_@{crates/svpflow2/src/gpu/blend.rs:791:32:67}
791d
1254i\
@{crates/svpflow2/src/gpu/blend.rs:357:4:24}s = HostTransfers::new(self, queue);
1254d
1294i\
@{crates/svpflow2/src/gpu.rs:907:12:46}reads.events[index]).cast(),
1294,1298d
1301d
1305d
1310i\
@{crates/svpflow2/src/gpu.rs:2102:4:27}reads.wait();\
@{crates/svpflow2/src/gpu/blend.rs:1310:0:26}|| !finished {
1310,1314d
