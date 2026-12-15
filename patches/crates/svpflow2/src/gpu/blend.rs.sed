9i\
    @{crates/svpflow2/src/gpu/blend.rs:9:4:56}HostTransfers, KernelParams, Layer,\
    StillMask, SuperEntry,
9d
85i\
\
impl Pending {\
    fn retain_submitted_frames(&mut self, slots: Vec<FuseSlot>) {\
        @{crates/svpflow2/src/gpu/blend.rs:674}\
            @{crates/svpflow2/src/gpu/blend.rs:675}\
                self@{crates/svpflow2/src/gpu/blend.rs:676:23:52}\
            }\
        }\
    }\
}\
\
@{crates/svpflow-core/src/smooth.rs:2149:8:20}ype BlendUploads = (\
   @{crates/svpflow2/src/gpu/blend.rs:90:11:33}\
   @{crates/svpflow2/src/gpu/blend.rs:91:11:28}\
   @{crates/svpflow2/src/gpu/blend.rs:92:11:26}\
   @{crates/svpflow2/src/gpu/blend.rs:93:10:24}\
);
257s~^(.{11}).{17}(.{14}).{1}(.{3}).{7}$~\1\2\30;~
259,260d
263i\
            if @{crates/svpflow2/src/gpu/blend.rs:263:43:67}|| queue.is_null() {
263,266d
272s~^(.{27}).{8}(.{29})$~\1\2~
415i\
        let pending = job.pending.into_inner();\
        let finished = keep || unsafe { self.finish_host_queue(unit.queue) };\
        @{crates/svpflow2/src/gpu.rs:2113}\
            @{crates/svpflow2/src/gpu/blend.rs:418}\
            @{crates/svpflow2/src/gpu/blend.rs:548}\
        @{crates/svpflow2/src/gpu/blend.rs:397}\
            let Pending { frames, layers, motion, masks, .. } = pending;\
            self.defer_host_buffers(\
                @{crates/svpflow2/src/gpu/blend.rs:388}\
                unit.take_host_buffers(),\
@{crates/svpflow2/src/gpu/blend.rs:586:0:27}s, layers@{crates/svpflow-wasm/src/lib.rs:841:61:77}),\
            );
415,416d
418,419d
425s~^(.{27})(.{58})$~\1 finished \&\&\2~
440s~^(.{10})(.{50})$~\1 self.queue_failed() ||\2~
452i\
        if self.queue_failed() {\
            @{crates/svpflow2/src/gpu/blend.rs:462}\
        }
602s~^(.{7})(.{9})$~\1 let submitted = (||\2~
672i\
            @{crates/svpflow2/src/gpu/blend.rs:680}\
        @{crates/svpflow1/src/analyse/mod.rs:583}
672,673d
674i\
        pending.retain_submitted_frames(slots);
674,678d
679i\
        submitted?;\
        @{crates/svpflow2/src/gpu/blend.rs:673}
807s~^(.{32})(.{26})$~\1base_\2~
1269i\
        let mut reads = HostTransfers::new(self, queue);
1269d
1309i\
                        (&raw mut reads.events[index]).cast(),
1309,1313d
1316d
1320d
1325i\
        let finished = reads.wait();\
        if read.is_none() || !finished {
1325,1329d
