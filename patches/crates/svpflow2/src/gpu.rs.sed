10i\
   @{crates/svpflow-host/src/opencl.rs:44:9:43},@{crates/svpflow2/src/gpu.rs:10:3:26}\
   @{crates/svpflow2/src/gpu.rs:10:26:71}
10d
28i\
    Retain@{crates/svpflow2/src/gpu.rs:28:11:35}
51i\
            Retain@{crates/svpflow2/src/gpu.rs:51:19:59}tain@{crates/svpflow2/src/gpu.rs:51:64:84}
60i\
mod render;\
#[cfg(all(test@{crates/svpflow-capi/src/host.rs:67:42:65}]\
mod render_tests;
68i\
@{crates/svpflow1/src/analyse/mod.rs:15:0:15}render::{MotionField, RenderFrame};
77i\
const CL_EXEC_STATUS_ERROR_FOR_EVENTS_IN_WAIT_LIST: ClInt = -14;\
\
#[cfg(debug_assertions)]
99i\
    #[cfg(debug_assertions)]
128i\
    host_buffers: HostBufferPool,\
@{crates/svpflow1/src/analyse/gpu.rs:855:8:20}_buffer@{crates/svpflow2/src/gpu.rs:126:7:31}DeferredBuffers>>,
142i\
\
struct DeferredBuffers {\
    @{crates/svpflow2/src/gpu.rs:146}\
    data: Box<(HostBuffers, Option<@{crates/svpflow2/src/gpu.rs:64:8:20}Uploads>)>,\
}\
\
@{crates/svpflow1/src/analyse/gpu.rs:449:0:13}Queues {\
    @{crates/svpflow2/src/gpu.rs:103}\
    @{crates/svpflow2/src/gpu.rs:104}\
}
255d
264i\
    held: HeldUploads,
264d
289i\
enum HeldUpload {\
    Vectors { _data: Vec<i16> },\
    Table { _data: Vec<u8> },\
    #[cfg(test)]\
    Probe { _owner@{crates/svpflow2/src/gpu.rs:156:8:25}()> },\
}\
\
impl From<Box<Vec<i16>>> for HeldUpload {\
    fn from(vectors: Box<Vec<i16>@{crates/svpflow1/src/analyse/mod.rs:195:60:72}\
        Self::Vectors { _data: *vectors }\
    }\
}\
\
impl From<Box<Vec<u8>>> for HeldUpload {\
    fn from(table: Box@{crates/svpflow-capi/src/lib.rs:69:29:43}@{crates/svpflow-capi/src/host.rs:220}\
        Self::Table { _data: *table }\
    }\
}\
\
@{crates/svpflow-capi/src/host.rs:263}\
struct HeldUploads {\
@{crates/svpflow-host/src/context.rs:31:0:17}HeldUpload>,\
}\
\
impl HeldUploads {\
    fn push@{crates/svpflow1/src/analyse/gpu_chain.rs:140:37:51}load: impl Into<HeldUpload>) {\
@{crates/svpflow2/src/gpu.rs:245:8:25}ies.push(upload.into());\
    }\
\
    fn clea@{crates/svpflow-core/src/params.rs:311:16:29}{\
@{crates/svpflow2/src/gpu.rs:245:8:25}ies.clear();\
    }\
}\
\
type HostBuffers = (HeldUploads, @{crates/svpflow2/src/core.rs:2989:64:82}, Vec<u8>);\
\
struct HostBufferPool {\
@{crates/svpflow-host/src/hardware.rs:559:4:16}@{crates/svpflow2/src/gpu.rs:107:14:38}HostBuffers>>,\
   @{crates/svpflow2/src/gpu/blend.rs:142:28:41},\
}\
\
impl HostBufferPool {\
@{crates/svpflow-capi/src/host.rs:106:0:12}imi@{crates/svpflow2/src/nvof.rs:287:40:59}\
        @{crates/svpflow-capi/src/host.rs:220}\
    @{crates/svpflow-host/src/hardware.rs:559:0:16}@{crates/svpflow2/src/gpu.rs:699:22:59}\
            @{crates/svpflow2/src/peel.rs:338}\
        }\
    }\
\
    fn restore@{crates/svpflow2/src/gpu/blend.rs:276:20:45}{\
@{crates/svpflow1/src/analyse/pyramid.rs:109:12:33}uffers) =@{crates/svpflow-host/src/hardware.rs:97:7:22}@{crates/svpflow2/src/gpu/blend.rs:254:44:90}\
            (unit.held,@{crates/svpflow2/src/gpu/blend.rs:886:31:50}@{crates/svpflow2/src/gpu/blend.rs:886:55:70},@{crates/svpflow2/src/gpu.rs:2171:35:53} = buffers;\
        }\
    }\
\
    fn recycle(&self, mut buffers: HostBuffers) {\
        buffers.0.clear();\
@{crates/svpflow2/src/gpu.rs:384:4:39}available.lock()\
@{crates/svpflow1/src/analyse/gpu.rs:419:16:44}self.limit\
        {\
@{crates/svpflow2/src/core.rs:210:8:30}buffers);\
        }\
    }\
\
    fn clear(&self) {\
@{crates/svpflow2/src/gpu.rs:384:4:39}available.lock() {\
            @{crates/svpflow2/src/core.rs:177}\
        }\
    }\
}\

290i\
    fn new(@{crates/svpflow2/src/gpu.rs:290:29:83}
290d
292d
301i\
            held: HeldUpload@{crates/svpflow2/src/gpu/blend.rs:902:27:40}
301d
306i\
    }\
\
    fn take_host_buffer@{crates/svpflow-core/src/params.rs:459:20:36}HostBuffers {\
        (\
@{crates/svpflow-capi/src/host.rs:1125:0:33}elf.held),\
@{crates/svpflow-capi/src/host.rs:1125:0:33}elf@{crates/svpflow2/src/gpu.rs:2169:40:54}\
@{crates/svpflow-capi/src/host.rs:1125:0:33}elf@{crates/svpflow2/src/gpu.rs:2170:40:53}\
@{crates/svpflow-capi/src/host.rs:1125:0:33}elf@{crates/svpflow2/src/gpu.rs:2171:40:54}\
        )
340i\
    queue_failed: bool,
347i\
    queue_fail@{crates/svpflow2/src/gpu.rs:345:10:44}
362i\
const UV_PAI@{crates/svpflow2/src/gpu/layer.rs:9:21:43}23;\
const CUBIC_FIELD_16@{crates/svpflow2/src/gpu/blend.rs:13:22:43}24;\
@{crates/svpflow-capi/src/host.rs:91:4:17}PARAMS_ARG: ClUint = 7;
369i\
            let deferred = self\
                .deferred_buffers\
        @{crates/svpflow2/src/light.rs:579:0:17})\
                @{crates/svpflow-core/src/renderer.rs:3321}\
            for DeferredBuffers { queue, data } in deferred@{crates/svpflow-host/src/context.rs:110:32:44}\
@{crates/svpflow2/src/gpu.rs:2042:4:32}@{crates/svpflow2/src/gpu.rs:1448:40:52}@{crates/svpflow2/src/gpu.rs:191:37:55}\
    @{crates/svpflow-capi/src/host.rs:1225:0:33}data);\
                }\
                @{crates/svpflow2/src/gpu/blend.rs:268}\
            }
453d
469i\
    }\
\
    #[cfg(test)]\
    fn test_dispatch@{crates/svpflow-core/src/params.rs:226:24:46}&mut OpenCl, String> {\
@{crates/svpflow2/src/gpu.rs:533:12:36}get@{crates/svpflow2/src/reference.rs:66:16:30}.cl@{crates/svpflow-host/src/hardware.rs:357:37:53}"shared test disp@{crates/svpflow1/src/portable.rs:246:54:67}
550i\
@{crates/svpflow2/src/gpu.rs:899:0:21}@{crates/svpflow2/src/gpu.rs:554:9:51}\
        let card =@{crates/svpflow2/src/nvof.rs:475:7:23}on_@{crates/svpflow2/src/gpu/vram.rs:59:43:60}, resources, num_units, depth, linear) }.ok()?;\
@{crates/svpflow2/src/gpu.rs:685:0:49}ard.context);\
        Some(card)\
    }\
\
@{crates/svpflow2/src/gpu.rs:1095:0:21}@{crates/svpflow2/src/gpu.rs:629:12:24}(\
        @{crates/svpflow-host/src/context.rs:540}\
        @{crates/svpflow1/src/analyse/gpu_chain.rs:214}\
        @{crates/svpflow2/src/gpu.rs:95}\
@{crates/svpflow2/src/gpu.rs:1338:0:17}@{crates/svpflow2/src/gpu.rs:1376:68:82} {\
        let Shared { context, program, .. } = *shared;\
@{crates/svpflow2/src/gpu.rs:2067:4:27}status = 0;\
        @{crates/svpflow1/src/analyse/gpu.rs:664}\
@{crates/svpflow2/src/gpu.rs:592:0:50}linear_luma@{crates/svpflow2/src/gpu/blend.rs:260:67:95}status) };\
@{crates/svpflow2/src/gpu.rs:911:8:29}status = 0;\
        @{crates/svpflow2/src/gpu.rs:635}\
@{crates/svpflow2/src/gpu.rs:636:4:88}opy_status)\
        };\
@{crates/svpflow2/src/gpu.rs:638:4:27}opy_@{crates/svpflow1/src/analyse/gpu.rs:564:11:33}\
            @{crates/svpflow-capi/src/host.rs:123}\
        @{crates/svpflow-capi/src/host.rs:207}\
            @{crates/svpflow-capi/src/lib.rs:75}\
        };\
@{crates/svpflow-capi/src/host.rs:996:4:25}_status = 0;\
@{crates/svpflow2/src/gpu.rs:564:4:86}queue_status) };\
@{crates/svpflow2/src/gpu/blend.rs:263:4:22}@{crates/svpflow1/src/analyse/gpu_chain.rs:1041:15:35}\
           @{crates/svpflow2/src/gpu.rs:1789:40:60}\
            || queue_@{crates/svpflow1/src/analyse/gpu_chain.rs:1041:15:35}\
           @{crates/svpflow2/src/gpu.rs:644:74:93}\
        {
550,573d
578i\
                @{crates/svpflow2/src/gpu.rs:649}\
                    @{crates/svpflow2/src/gpu.rs:650}\
                }\
                @{crates/svpflow2/src/gpu.rs:652}\
                    @{crates/svpflow2/src/gpu.rs:579}\
                }\
            }\
            @{crates/svpflow-core/src/metadata.rs:307}\
        }\
        Some@{crates/svpflow2/src/gpu.rs:658:54:71}\
            @{crates/svpflow1/src/analyse/gpu.rs:673}\
            @{crates/svpflow2/src/gpu.rs:660}\
            @{crates/svpflow1/src/analyse/gpu.rs:1143}\
        })\
    }\
\
@{crates/svpflow2/src/gpu.rs:1095:0:21}queues(\
        @{crates/svpflow-host/src/context.rs:540}\
        @{crates/svpflow2/src/gpu.rs:95}\
        @{crates/svpflow1/src/analyse/gpu_chain.rs:214}\
        target@{crates/svpflow-host/src/hardware.rs:382:15:29}\
       @{crates/svpflow2/src/gpu.rs:629:11:25}: usize,\
@{crates/svpflow-core/src/renderer.rs:700:0:16}DeviceQueue@{crates/svpflow-wasm/src/lib.rs:563:60:72}\
@{crates/svpflow-capi/src/host.rs:1036:4:26}shared.context;\
        @{crates/svpflow2/src/gpu.rs:559}\
        @{crates/svpflow2/src/gpu.rs:561}\
@{crates/svpflow2/src/gpu.rs:562:0:31}2];\
@{crates/svpflow2/src/gpu.rs:564:0:91}0]) };\
@{crates/svpflow2/src/gpu.rs:565:0:90}1]) };\
@{crates/svpflow2/src/gpu.rs:566:0:36}2]@{crates/svpflow1/src/analyse/gpu.rs:605:40:61}@{crates/svpflow2/src/gpu.rs:569:16:34} {\
@{crates/svpflow2/src/gpu.rs:571:0:59}@{crates/svpflow2/src/gpu.rs:571:67:82}\
                @{crates/svpflow-capi/src/host.rs:729}\
            }\
            @{crates/svpflow-capi/src/host.rs:907}
584i\
@{crates/svpflow-core/src/params.rs:109:8:32}no render units".into());
584d
586i\
@{crates/svpflow2/src/gpu.rs:624:0:34}@{crates/svpflow1/src/analyse/gpu.rs:601:32:52}@{crates/svpflow2/src/gpu.rs:629:13:25});\
@{crates/svpflow1/src/analyse/gpu.rs:602:8:29}@{crates/svpflow2/src/gpu.rs:630:21:35}\
@{crates/svpflow-core/src/renderer.rs:2243:0:22}esourc@{crates/svpflow2/src/gpu/blend.rs:461:24:40}Self::create_@{crates/svpflow2/src/gpu.rs:629:12:24}(cl, shared@{crates/svpflow2/src/gpu/vram.rs:59:52:64} @{crates/svpflow-capi/src/host.rs:253}\
                @{crates/svpflow-capi/src/host.rs:1107}\
            };\
@{crates/svpflow2/src/gpu.rs:658:0:55}resources));\
        }\
@{crates/svpflow2/src/gpu.rs:1504:4:20}_re@{crates/svpflow2/src/gpu/blend.rs:555:16:36}
586,603d
605,613d
616d
622i\
@{crates/svpflow-core/src/smooth_engine.rs:662:0:26}near-luma render unit un@{crates/svpflow1/src/analyse/gpu.rs:483:31:49};
622d
624i\
        Ok(DeviceQueues { units,@{crates/svpflow2/src/gpu.rs:624:15:32}})\
    }\
\
@{crates/svpflow1/src/analyse/gpu.rs:571:0:15}n_device(\
        @{crates/svpflow1/src/analyse/gpu.rs:310}\
        @{crates/svpflow2/src/gpu.rs:95}\
@{crates/svpflow1/src/analyse/gpu_chain.rs:214:0:17}@{crates/svpflow2/src/gpu.rs:2265:51:65},\
        @{crates/svpflow2/src/gpu.rs:546}\
        @{crates/svpflow2/src/gpu.rs:100}\
        @{crates/svpflow2/src/gpu.rs:101}\
    @{crates/svpflow-wasm/src/lib.rs:126}\
        @{crates/svpflow2/src/gpu.rs:550}\
            @{crates/svpflow2/src/gpu.rs:551}\
            @{crates/svpflow1/src/analyse/gpu.rs:832}\
            @{crates/svpflow2/src/gpu.rs:553}\
        } = shared;\
        @{crates/svpflow1/src/analyse/gpu.rs:572}\
        @{crates/svpflow1/src/analyse/field.rs:908}\
        @{crates/svpflow2/src/gpu.rs:557}
624,628d
630i\
        let DeviceQueues { units,@{crates/svpflow2/src/gpu.rs:624:15:32}@{crates/svpflow2/src/gpu.rs:554:8:20}\
            Self::create_queues@{crates/svpflow2/src/gpu.rs:665:40:54}shared,@{crates/svpflow2/src/gpu.rs:557:11:24},@{crates/svpflow2/src/gpu.rs:629:11:25})\
        }?;\
        #[cfg(debug_assertions)]
630,663d
684i\
@{crates/svpflow1/src/analyse/field.rs:1086:12:28}@{crates/svpflow2/src/gpu.rs:684:12:24}@{crates/svpflow2/src/gpu.rs:684:62:77};\
@{crates/svpflow2/src/gpu.rs:684:0:62}max_readbacks));\
        @{crates/svpflow-core/src/smooth_engine.rs:672}
684,686d
695i\
            #[cfg(debug_assertions)]
725i\
            host_buffers: HostBufferPool::new(max_readbacks),\
@{crates/svpflow1/src/analyse/gpu.rs:855:0:20}_buffer@{crates/svpflow2/src/gpu.rs:723:15:52}
730i\
                queue_fail@{crates/svpflow2/src/gpu.rs:728:22:68}
745i\
    #[cfg(debug_assertions)]
758i\
\
struct HostTransfers<'a> {\
    gpu@{crates/svpflow2/src/gpu.rs:760:7:24}\
    @{crates/svpflow2/src/gpu.rs:146}\
    events: [ClEvent; 3],\
}\
\
impl<'a> HostTransfers<'a> {\
    fn new(gpu@{crates/svpflow2/src/gpu.rs:760:7:24} queue@{crates/svpflow2/src/gpu.rs:290:56:83}\
        @{crates/svpflow-capi/src/host.rs:220}\
            @{crates/svpflow-core/src/smooth_engine.rs:856}\
            @{crates/svpflow1/src/analyse/gpu.rs:1143}\
            event@{crates/svpflow-host/src/context.rs:69:15:44}\
        }\
    }\
\
   @{crates/svpflow1/src/analyse/gpu.rs:1986:14:43}\
@{crates/svpflow-core/src/smooth.rs:101:0:25}event@{crates/svpflow2/src/gpu/blend.rs:1059:43:56}_while@{crates/svpflow2/src/gpu/blend.rs:600:20:46}@{crates/svpflow-core/src/layer.rs:414}\
        @{crates/svpflow-core/src/metadata.rs:392}\
            @{crates/svpflow-host/src/context.rs:740}\
        }\
@{crates/svpflow1/src/analyse/gpu.rs:1692:4:22}@{crates/svpflow1/src/analyse/field.rs:1789:13:26}events[..count];\
        @{crates/svpflow1/src/analyse/gpu.rs:396}\
@{crates/svpflow2/src/gpu/blend.rs:820:4:20}leted@{crates/svpflow2/src/gpu.rs:1664:17:37}count).is_ok_and(|cou@{crates/svpflow2/src/filter.rs:941:28:40}\
            gpu.note(@{crates/svpflow1/src/analyse/gpu.rs:401:24:47}count, events.as_ptr@{crates/svpflow2/src/gpu.rs:1695:46:64}\
        });\
    @{crates/svpflow1/src/super_build.rs:325:0:12}leted {\
@{crates/svpflow-capi/src/host.rs:484:0:21}gpu.settle_host_transfers(self.@{crates/svpflow2/src/gpu.rs:1446:47:59}s) };\
        }\
@{crates/svpflow1/src/analyse/gpu.rs:1994:0:21}events {\
@{crates/svpflow1/src/analyse/gpu.rs:514:0:36}Event)(@{crates/svpflow2/src/blend.rs:749:24:42}even@{crates/svpflow1/src/analyse/gpu_chain.rs:367:71:95}) };\
        }\
        completed\
    }\
}\
\
@{crates/svpflow-capi/src/host.rs:127:0:14}HostTransfers<'_> {\
    @{crates/svpflow-capi/src/host.rs:128}\
        @{crates/svpflow-capi/src/host.rs:970}\
    }\
}
780i\
@{crates/svpflow2/src/core.rs:318:12:29}ire_queue()?;
821i\
@{crates/svpflow2/src/gpu.rs:821:0:43}try_update(
821d
845i\
    fn take_pooled_images(&self,@{crates/svpflow2/src/gpu.rs:158:3:25}@{crates/svpflow2/src/gpu.rs:159:3:24}) -> Option@{crates/svpflow2/src/gpu.rs:171:37:51} {\
@{crates/svpflow1/src/analyse/gpu.rs:410:4:24}@{crates/svpflow2/src/gpu.rs:856:18:48}?;\
@{crates/svpflow2/src/core.rs:318:12:29}ire_queue()?;\
@{crates/svpflow2/src/gpu/blend.rs:455:4:46}images| images.dims == dims &&@{crates/svpflow2/src/gpu.rs:859:48:60} == luma)?;\
        @{crates/svpflow2/src/core.rs:189}\
    }\

846i\
@{crates/svpflow2/src/core.rs:318:12:29}ire_queue()?;
856i\
@{crates/svpflow2/src/gpu.rs:856:0:26}take_pooled_images@{crates/svpflow2/src/gpu.rs:859:65:88};
856,861d
1161i\
            queue_failed: self.queue_failed(),
1165i\
        self.queue_failed() ||@{crates/svpflow2/src/gpu.rs:1165:7:68}\
    }\
\
    fn require_queu@{crates/svpflow-core/src/smooth_options.rs:312:26:45}()> {\
        (!self.queue_failed@{crates/svpflow1/src/analyse/gpu.rs:612:32:47}))\
    }\
\
    fn queue_@{crates/svpflow2/src/gpu/blend.rs:220:11:34}\
        @{crates/svpflow2/src/gpu.rs:1185}\
            .queue_failed\
            @{crates/svpflow2/src/gpu.rs:1198}
1165d
1169i\
@{crates/svpflow-core/src/smooth_engine.rs:836:4:22}eue_failed() ||@{crates/svpflow2/src/gpu.rs:1169:10:31}
1169d
1183i\
@{crates/svpflow2/src/gpu.rs:1183:0:64}&& !self.queue_failed() {
1183d
1191i\
            #[cfg(debug_assertions)]
1235i\
@{crates/svpflow-core/src/smooth_engine.rs:836:4:22}eue_failed() {\
            return !mark.queue_failed;\
        }
1259i\
            #[cfg(debug_assertions)]
1271i\
        self.host_buffers.clear();
1398i\
@{crates/svpflow2/src/gpu.rs:1398:0:31}@{crates/svpflow2/src/gpu.rs:1401:24:42}0xF != 0 {
1398d
1409i\
@{crates/svpflow2/src/gpu.rs:1409:0:265}UV_PAIR@{crates/svpflow2/src/gpu.rs:1409:51:70}FIELD_16 {}\\n@{crates/svpflow2/src/gpu.rs:1409:257:279}
1409d
1422i\
@{crates/svpflow1/src/analyse/gpu_chain.rs:1028:0:30}variant & UV_PAIR_VARIANT != 0),\
@{crates/svpflow1/src/analyse/gpu_chain.rs:1028:0:30}variant & CUBIC_FIELD_16_VARIANT != 0),
1445i\
@{crates/svpflow1/src/analyse/gpu.rs:1110:0:17}tle_host_transfers@{crates/svpflow2/src/gpu.rs:1445:24:60}@{crates/svpflow2/src/gpu.rs:1826:39:52}) {\
@{crates/svpflow1/src/analyse/gpu.rs:1994:0:21}even@{crates/svpflow-host/src/alloc.rs:47:23:39}@{crates/svpflow2/src/gpu/blend.rs:600:20:46} {\
@{crates/svpflow2/src/nvof.rs:774:0:35}@{crates/svpflow2/src/gpu.rs:1042:24:38}@{crates/svpflow1/src/analyse/gpu.rs:401:28:50}event)) };\
            @{crates/svpflow2/src/gpu.rs:1225}\
                status,\
@{crates/svpflow2/src/gpu.rs:1687:0:27}| CL_EXEC_STATUS_ERROR_FOR_EVENTS_IN_WAIT_LIST\
            ) {\
                @{crates/svpflow-capi/src/host.rs:729}\
            }\
@{crates/svpflow2/src/gpu/blend.rs:969:0:61}@{crates/svpflow1/src/analyse/gpu.rs:590:23:38}\
                @{crates/svpflow-capi/src/host.rs:137}\
            }\
    @{crates/svpflow2/src/nvof.rs:822:0:22}ion_status = 1;\
@{crates/svpflow-host/src/hardware.rs:426:0:20}i@{crates/svpflow-capi/src/host.rs:1045:16:29}\
@{crates/svpflow2/src/gpu.rs:1827:4:39}@{crates/svpflow-host/src/opencl.rs:226:8:20})(\
                    *event,\
                   @{crates/svpflow-host/src/opencl.rs:44:9:43},\
@{crates/svpflow2/src/gpu.rs:1033:0:32}Int>(),\
@{crates/svpflow2/src/gpu.rs:1051:4:35}xecution_status).cast(),\
                    @{crates/svpflow-capi/src/host.rs:1297}\
                ))\
            };\
            if queried@{crates/svpflow1/src/analyse/gpu.rs:666:14:32}execution_status > 0 {\
                #[cfg(debug_assertions)]\
@{crates/svpflow2/src/reference.rs:1144:4:45}failed to synchronize an OpenCL host transfer");\
                @{crates/svpflow-host/src/vs3.rs:221}\
            }
1445,1448d
1450i\
    }\
\
   @{crates/svpflow-host/src/context.rs:675:3:21}host_queue@{crates/svpflow2/src/gpu.rs:1445:24:53}@{crates/svpflow-core/src/frame_math.rs:201}\
@{crates/svpflow-host/src/hardware.rs:413:0:26}@{crates/svpflow1/src/analyse/gpu.rs:1159:22:41}@{crates/svpflow1/src/analyse/gpu.rs:590:22:38}\
            @{crates/svpflow-host/src/context.rs:740}\
        }\
@{crates/svpflow-core/src/smooth.rs:2657:12:32}!self\
            @{crates/svpflow2/src/gpu.rs:1154}\
            .queue_failed\
            .swap(true@{crates/svpflow-host/src/lib.rs:52:24:63}\
@{crates/svpflow-core/src/smooth.rs:2659:12:29}{\
            self.host_buffers.clear();\
            #[cfg(debug_assertions)]\
@{crates/svpflow2/src/gpu.rs:1191:0:37}failed to drain an OpenCL queue, switching to@{crates/svpflow2/src/filter.rs:433:72:90}\
        }\
        @{crates/svpflow-core/src/params.rs:418}\
    }\
\
    fn defer_host_buffers(\
        @{crates/svpflow-core/src/layer.rs:683}\
        @{crates/svpflow2/src/gpu.rs:146}\
@{crates/svpflow1/src/analyse/field.rs:879:4:21}HostBuffers,\
@{crates/svpflow2/src/core.rs:353:0:22}@{crates/svpflow2/src/gpu.rs:64:8:20}Uploads>,\
    ) {\
@{crates/svpflow1/src/analyse_filter.rs:492:4:23}(buffers, blend);\
@{crates/svpflow-host/src/hardware.rs:413:0:26}cl.Retain@{crates/svpflow2/src/gpu.rs:579:31:51}@{crates/svpflow2/src/gpu.rs:1019:72:90}\
@{crates/svpflow-host/src/avs.rs:166:0:29}data);\
            @{crates/svpflow-capi/src/host.rs:137}\
        }\
@{crates/svpflow1/src/analyse/gpu.rs:1002:0:21}_buffers\
            @{crates/svpflow-capi/src/host.rs:479}\
            @{crates/svpflow-host/src/vs4.rs:498}\
            .push(DeferredBuffers {\
                @{crates/svpflow1/src/analyse/gpu.rs:1143}\
                data: @{crates/svpflow2/src/filter.rs:56:29:43},\
            });\
    }\
\
@{crates/svpflow-capi/src/host.rs:1066:0:13}_render_queue@{crates/svpflow2/src/gpu/blend.rs:276:20:45}{\
@{crates/svpflow-core/src/smooth.rs:1022:0:16}in_uploads@{crates/svpflow2/src/gpu.rs:376:36:49}unit.take_host_buffers());\
    }\
\
@{crates/svpflow-capi/src/host.rs:704:0:13}uploads@{crates/svpflow2/src/gpu.rs:1445:24:55}buffers: HostBuffers) {\
@{crates/svpflow1/src/analyse/gpu_chain.rs:359:12:38}finish_host_queue(queue) } {\
    @{crates/svpflow1/src/analyse/gpu.rs:1002:0:18}_host_buffers(queue, buffers, None);\
@{crates/svpflow2/src/core.rs:718:0:24}queue_failed() {\
            self.host_buffers.recycle(buffers);\
        }
1450,1451d
1459i\
    @{crates/svpflow-core/src/smooth_engine.rs:509:0:13}_field_16 = cfg!(all(@{crates/svpflow-host/src/context.rs:5:31:59}@{crates/svpflow2/src/reference.rs:1822:53:71}\
            && !high\
            && p@{crates/svpflow2/src/gpu/blend.rs:579:39:55}\
            && @{crates/svpflow2/src/gpu.rs:1460:24:36}\
            && p.block_w == 16\
            && p.block_h == 16\
            && p.origin_x == 0\
            && p.origin_y == 0\
@{crates/svpflow1/src/analyse/mod.rs:137:0:25}.x_ratio, 1 | 2)\
@{crates/svpflow1/src/analyse/mod.rs:137:0:25}.y_ratio, 1 | 2);\
        Self::base_variant(p, high)\
            | if cubic_field_16 {\
                CUBIC_FIELD_16_VARIANT\
            @{crates/svpflow-capi/src/host.rs:207}\
                0\
            }\
    }\
\
    fn base_@{crates/svpflow2/src/gpu.rs:1458:7:53}
1465i\
    }\
\
    fn standalone_chroma_variant(@{crates/svpflow2/src/gpu.rs:1600:8:21} @{crates/svpflow1/src/analyse/gpu.rs:2086}@{crates/svpflow2/src/gpu.rs:1458:16:53}\
        const FIELD_SAMPLING_MASK: u32 = 0xFF | (1 << 8);\
@{crates/svpflow1/src/analyse/field.rs:2087:4:25}@{crates/svpflow2/src/gpu.rs:2010:16:30}params, high);\
@{crates/svpflow-core/src/layer.rs:749:12:31}variant & !CUBIC_FIELD_16_VARIANT;\
        if (variant ^ chroma) & FIELD_SAMPLING_MASK == 0 {\
            base | (chroma & CUBIC_FIELD_16_VARIANT)\
        @{crates/svpflow-capi/src/host.rs:207}\
            base\
        }
1596i\
@{crates/svpflow2/src/blend.rs:391:0:21}fields(
1596,1597d
1600d
1602i\
@{crates/svpflow-core/src/layer.rs:688:0:23}Field<'_>,\
@{crates/svpflow2/src/reference.rs:231:0:17}ClMem; 3]> {\
        let (@{crates/svpflow2/src/gpu/blend.rs:912:62:91}= motion.grid;
1602,1609d
1611d
1618i\
                motion.key,
1618d
1621i\
                motion.vectors,
1621d
1623i\
@{crates/svpflow2/src/gpu.rs:1623:0:48}motion.cover {
1623d
1631i\
                @{crates/svpflow2/src/gpu/blend.rs:915}\
@{crates/svpflow2/src/gpu.rs:1639:0:31},\
                    @{crates/svpflow-capi/src/host.rs:766}\
                    @{crates/svpflow2/src/gpu/blend.rs:918}\
                    motion.coverage,\
                    motion.area,\
                )?;
1631d
1645i\
            @{crates/svpflow-wasm/src/smoother.rs:124}@{crates/svpflow2/src/gpu.rs:1553:18:35}, mask_mem])\
        }\
    }\
\
@{crates/svpflow-wasm/src/lib.rs:846:0:15}mage_args(images: &[ClMem]@{crates/svpflow2/src/blend.rs:164:27:54}ClUint, &ClMem)> {\
        (4..RENDER_PARAMS_ARG)\
            .chain(RENDER_PARAMS_ARG + 1..)\
            .zip(images)\
    }\
\
    fn bind_render_images@{crates/svpflow2/src/gpu/layer.rs:218:20:47}mages: &[ClMem]@{crates/svpflow1/src/analyse/gpu_chain.rs:837:71:88}\
@{crates/svpflow2/src/gpu.rs:1645:4:32}Self::render_image_args(images) {\
            @{crates/svpflow2/src/nvof.rs:676}\
                @{crates/svpflow2/src/gpu.rs:1819}\
                    @{crates/svpflow1/src/analyse/gpu.rs:673}\
                    @{crates/svpflow-core/src/smooth.rs:2890}\
                    @{crates/svpflow2/src/gpu.rs:1033}\
@{crates/svpflow-host/src/avs.rs:838:0:39}@{crates/svpflow2/src/gpu.rs:1823:36:48}\
                )\
            };\
            if resu@{crates/svpflow1/src/analyse/gpu.rs:840:14:32}\
                @{crates/svpflow-core/src/metadata.rs:307}
1645,1650d
1653i\
        @{crates/svpflow-host/src/avs.rs:508}
1653d
1713i\
@{crates/svpflow2/src/gpu.rs:1645:0:34}0, dmem), (2, s0.0), (3, s1.0)] {\
                @{crates/svpflow2/src/gpu.rs:1646}\
                    @{crates/svpflow-host/src/hardware.rs:420}\
                {\
                    @{crates/svpflow-core/src/metadata.rs:307}\
                }\
            }
1713d
1715i\
@{crates/svpflow2/src/gpu.rs:1717:0:38}\
                k,\
                RENDER_PARAMS_ARG,\
                @{crates/svpflow2/src/gpu/blend.rs:642}\
@{crates/svpflow2/src/gpu/blend.rs:643:4:33}).cast(),\
            @{crates/svpflow2/src/gpu/blend.rs:374}
1715,1718d
1975i\
    @{crates/svpflow2/src/gpu.rs:2192}\
@{crates/svpflow-core/src/params.rs:279:4:21}queue_failed() &&@{crates/svpflow2/src/gpu.rs:384:14:56}\
            @{crates/svpflow2/src/gpu.rs:2194}\
            @{crates/svpflow-capi/src/host.rs:137}\
        }\
@{crates/svpflow2/src/gpu/cover.rs:55:4:28}dst {\
            @{crates/svpflow2/src/gpu.rs:981}\
                @{crates/svpflow1/src/analyse/gpu.rs:970}
1975,2036d
2038,2194d
2364i\
#[cfg(debug_assertions)]
2428i\
#ifndef UV_PAIR\
#define UV_PAIR 0\
@{crates/svpflow-capi/include/open_svpflow.h:9}\
@{crates/svpflow2/src/gpu.rs:2398:0:14}FIELD_16\
@{crates/svpflow2/src/gpu.rs:1409:56:70}FIELD_16 0\
@{crates/svpflow-capi/include/open_svpflow.h:9}
2483i\
@{crates/svpflow2/src/gpu.rs:1409:56:70}OUTER_WEIGHT(t) (@{crates/svpflow2/src/gpu.rs:2490:16:28}((t)*(t)) * (t))\
@{crates/svpflow2/src/gpu.rs:1409:56:70}INNER_WEIGHT(t) (@{crates/svpflow2/src/gpu.rs:2491:16:35}((t)*(t)) * (2.0f - (t)))\
\
@{crates/svpflow2/src/gpu.rs:2483:0:20}tap@{crates/svpflow2/src/gpu.rs:2483:19:61}h0, float2 h1, float2 g0) {
2483,2497d
2507i\
@{crates/svpflow2/src/gpu.rs:2483}\
    @{crates/svpflow2/src/gpu.rs:2484}\
    @{crates/svpflow2/src/gpu.rs:2485}\
    @{crates/svpflow2/src/gpu.rs:2486}\
    @{crates/svpflow2/src/gpu.rs:2487}\
@{crates/svpflow2/src/gpu.rs:2490:0:16}CUBIC_OUTER_WEIGHT(r);\
@{crates/svpflow2/src/gpu.rs:2491:0:16}CUBIC_INNER_WEIGHT(f);\
@{crates/svpflow2/src/gpu.rs:2492:0:16}CUBIC_INNER_WEIGHT(r);\
@{crates/svpflow2/src/gpu.rs:2493:0:16}CUBIC_OUTER_WEIGHT(f);\
    @{crates/svpflow2/src/gpu.rs:2494}\
    @{crates/svpflow2/src/gpu.rs:2495}\
    @{crates/svpflow2/src/gpu.rs:2496}\
    @{crates/svpflow2/src/gpu.rs:2497}\
@{crates/svpflow2/src/gpu.rs:2509:0:17}tap@{crates/svpflow2/src/gpu.rs:2509:16:31}h0, h1, g0);\
}\

2514i\
\
#if CUBIC_FIELD_16\
@{crates/svpflow-capi/include/open_svpflow.h:32}\
@{crates/svpflow2/src/gpu.rs:2496:0:13}, h1, g0;\
} RenderFieldCoords;\
\
@{crates/svpflow2/src/gpu.rs:1409:56:70}FIELD_G0(f, r) (CUBIC_OUTER_WEIGHT(r) + CUBIC_INNER_WEIGHT(f))\
@{crates/svpflow2/src/gpu.rs:1409:56:70}FIELD_G1(f, r) (CUBIC_INNER_WEIGHT(r) + CUBIC_OUTER_WEIGHT(f))\
@{crates/svpflow2/src/gpu.rs:1409:56:70}FIELD_TUPLE(f, r) (float4)( \\\
    CUBIC_INNER_WEIGHT(f) / CUBIC_FIELD_G0(f, r) - 0.5f, \\\
    CUBIC_OUTER_WEIGHT(f) / CUBIC_FIELD_G1(f, r) + 1.5f, \\\
    CUBIC_FIELD_G0(f, r), 0.0f)\
@{crates/svpflow2/src/gpu.rs:1409:56:70}FIELD_STEP(n) CUBIC_FIELD_TUPLE((n)/16.0f, (16-(n))/16.0f)\
\
static __constant@{crates/svpflow2/src/gpu.rs:2483:6:20}field_steps[16] = {\
    CUBIC_FIELD_STEP(0),  CUBIC_FIELD_STEP(1),  CUBIC_FIELD_STEP(2),  CUBIC_FIELD_STEP(3),\
    CUBIC_FIELD_STEP(4),  CUBIC_FIELD_STEP(5),  CUBIC_FIELD_STEP(6),  CUBIC_FIELD_STEP(7),\
    CUBIC_FIELD_STEP(8),  CUBIC_FIELD_STEP(9),  CUBIC_FIELD_STEP(10), CUBIC_FIELD_STEP(11),\
    CUBIC_FIELD_STEP(12), CUBIC_FIELD_STEP(13), CUBIC_FIELD_STEP(14), CUBIC_FIELD_STEP(15)\
};\
\
static inline RenderFieldCoords render_field_coords(int2 pixel@{crates/svpflow2/src/gpu.rs:2597:51:71}\
    uint2@{crates/svpflow1/src/analyse/search.cl:916:14:26}onvert_uint2(pixel) * convert_uint2((in@{crates/svpflow2/src/gpu.rs:2670:47:74}) + 8u;\
@{crates/svpflow2/src/gpu.rs:2485:0:19}convert_float2(shifted >> 4) - 1.0f;\
    float4 x = cubic_field_steps[shifted.x & 15u];\
    float4 y = cubic_field_steps[shifted.y & 15u];\
    RenderFieldCoords coords = {\
@{crates/svpflow2/src/gpu.rs:2903:0:18}.x, y.x) + index, (float2)(x.y, y.y) + index, (float2)(x.z, y.z)\
    };\
@{crates/svpflow-host/src/context.rs:445:4:17}ords;\
}\
\
@{crates/svpflow2/src/gpu.rs:2483:0:14}render_@{crates/svpflow2/src/gpu.rs:2507:14:54}RenderFieldCoords coords) {\
@{crates/svpflow2/src/gpu.rs:2509:0:17}tap@{crates/svpflow2/src/gpu.rs:2509:16:31}coords.h0, coords.h1, coords.g0);\
}\
@{crates/svpflow1/src/analyse/gpu.rs:2148}\
typedef float2 RenderFieldCoords;\
\
inline RenderFieldCoords render_field_coords(int2 pixel@{crates/svpflow2/src/gpu.rs:2597:51:71}\
    @{crates/svpflow2/src/gpu.rs:2548}\
        convert_float2(pixel * (in@{crates/svpflow2/src/gpu.rs:2670:47:74} -@{crates/svpflow2/src/gpu.rs:2599:7:19}rigin_x, p->origin_y)),\
        convert_float2((int2)(p->block_w, p->block_h)));\
}\
\
@{crates/svpflow2/src/gpu.rs:2483:0:14}render_@{crates/svpflow2/src/gpu.rs:2507:14:54}RenderFieldCoords coords) {\
    retur@{crates/svpflow-wasm/smooth.wgsl:95:1:21}, coords, CUBIC);\
}\
@{crates/svpflow-capi/include/open_svpflow.h:9}
2746i\
#if UV_PAIR\
@{crates/svpflow2/src/gpu.rs:3099}\
    @{crates/svpflow2/src/gpu.rs:3100}\
@{crates/svpflow2/src/gpu.rs:3101:0:83};\
@{crates/svpflow2/src/gpu.rs:3182:0:82};\
@{crates/svpflow-capi/include/open_svpflow.h:9}\

2751i\
#if UV_PAIR\
    ,@{crates/svpflow2/src/gpu.rs:2747:3:29}_v@{crates/svpflow2/src/gpu.rs:2747:29:47}v_@{crates/svpflow1/src/analyse/chain.cl:153:86:98}offset_x_v\
@{crates/svpflow-capi/include/open_svpflow.h:9}
2902i\
    RenderFieldCoords coords = render_field_coords(@{crates/svpflow2/src/gpu.rs:4307:23:37}&p);\
@{crates/svpflow2/src/gpu.rs:2905:0:20}render_@{crates/svpflow2/src/gpu.rs:2776:24:46}coords);
2902,2905d
2907i\
@{crates/svpflow2/src/gpu.rs:2907:0:18}render_@{crates/svpflow-wasm/smooth.wgsl:144:38:58}coords);
2907d
2910i\
#if UV_PAIR\
@{crates/svpflow2/src/gpu.rs:2789:8:25}render_@{crates/svpflow-wasm/smooth.wgsl:169:14:40}coords);\
@{crates/svpflow2/src/gpu.rs:2910:0:16}_u@{crates/svpflow2/src/gpu.rs:3340:20:78}@{crates/svpflow2/src/gpu.rs:2743:56:68}@{crates/svpflow-wasm/smooth.wgsl:175}\
    Params other = p;\
    other.offset_x = offset_x_v;\
@{crates/svpflow2/src/gpu.rs:2910:0:16}_v@{crates/svpflow2/src/gpu.rs:3340:20:56}other@{crates/svpflow2/src/gpu.rs:3869:38:59}@{crates/svpflow2/src/gpu.rs:2743:56:68}@{crates/svpflow-wasm/smooth.wgsl:175}\
@{crates/svpflow2/src/gpu.rs:3044:0:42}convert_uchar(@{crates/svpflow2/src/gpu.rs:3267:24:42}_u@{crates/svpflow2/src/gpu.rs:3341:40:54});\
@{crates/svpflow2/src/gpu.rs:2891:8:23}_v@{crates/svpflow2/src/gpu.rs:3044:15:30}v@{crates/svpflow2/src/gpu.rs:3044:29:42}convert_uchar(@{crates/svpflow2/src/gpu.rs:3267:24:42}_v, &other, 0, x, y));\
@{crates/svpflow1/src/analyse/gpu.rs:2148}
2973i\
@{crates/svpflow2/src/gpu.rs:2789:4:25}render_@{crates/svpflow-wasm/smooth.wgsl:169:14:40}coords);
2973d
2987i\
@{crates/svpflow2/src/gpu.rs:2789:4:25}render_@{crates/svpflow-wasm/smooth.wgsl:169:14:40}coords);
2987d
3047i\
@{crates/svpflow-capi/include/open_svpflow.h:9}
3099i\
@{crates/svpflow-capi/include/open_svpflow.h:9}\
\
#if (BLEND@{crates/svpflow2/src/gpu.rs:2546:12:26}) || UV_PAIR
3198i\
@{crates/svpflow-capi/include/open_svpflow.h:9}\
\
@{crates/svpflow2/src/gpu.rs:3060}@{crates/svpflow2/src/gpu.rs:2546:12:26}
$a\
\
fn chroma_pair_supported(\
    @{crates/svpflow2/src/gpu.rs:100}\
    @{crates/svpflow2/src/gpu.rs:1982:9:25}\
    @{crates/svpflow2/src/gpu.rs:1985:9:25}\
    mut @{crates/svpflow2/src/gpu.rs:1988:9:25}\
@{crates/svpflow-core/src/frame_math.rs:201}\
    let v_offset = v.offset_x;\
    v.offset_x = u.offset_x;\
    depth == 8\
        && u == v\
        && y@{crates/svpflow2/src/gpu/blend.rs:579:39:55}\
        && u@{crates/svpflow2/src/gpu/blend.rs:579:39:55}\
        && y.cubic == u.cubic\
        && y.cubic_ref == u.cubic_ref\
        && y.dither == u.dither\
        && y@{crates/svpflow2/src/gpu/blend.rs:816:28:41}\
        && u@{crates/svpflow2/src/gpu/blend.rs:816:28:41}\
        && u@{crates/svpflow-wasm/smooth.wgsl:101:56:69}== 0\
        && u.x_ratio == 2\
        && u.y_ratio == 2\
        && y@{crates/svpflow2/src/peel.rs:516:23:38}\
        && y@{crates/svpflow2/src/peel.rs:516:46:62}\
        && u.width == y.width / 2\
        && u.height == y.height / 2\
        && u.@{crates/svpflow2/src/gpu.rs:2662:44:57}\
        && v_offset == u.width\
        && u.@{crates/svpflow2/src/gpu.rs:2662:14:26}y.height\
}\
\
#[cfg(test)]\
mod tests {\
@{crates/svpflow-core/src/renderer.rs:2147:0:16}@{crates/svpflow2/src/gpu/layer.rs:5:56:68}HostBufferPool@{crates/svpflow2/src/gpu/blend.rs:9:54:70}Unit, chroma_pair_supported};\
\
    #[test]\
@{crates/svpflow-capi/src/host.rs:1080:0:15}d_host_uploads_reuse_staging_allocations() {\
        let nul@{crates/svpflow2/src/gpu/layer.rs:278:26:51}\
@{crates/svpflow-core/src/threads.rs:58:0:19}HostBufferPool::new(2);\
@{crates/svpflow-core/src/smooth_engine.rs:315:4:28}Unit::new(null, null);\
        firs@{crates/svpflow2/src/gpu.rs:2169:39:52} = vec![1; 64];\
        firs@{crates/svpflow2/src/gpu.rs:2170:39:51} = vec![2; 48];\
        firs@{crates/svpflow2/src/gpu.rs:2171:39:52} = vec![3; 32];\
@{crates/svpflow-core/src/renderer.rs:748:8:24}r@{crates/svpflow1/src/analyse/gpu_chain.rs:1058:16:39}());\
        firs@{crates/svpflow2/src/gpu/cover.rs:172:15:27}super::HeldUpload::Probe {\
            _owner@{crates/svpflow2/src/gpu.rs:890:16:41}owner),\
        });\
@{crates/svpflow1/src/analyse/recalc.rs:208:4:22}al = (\
            first.@{crates/svpflow2/src/gpu.rs:1519:20:40},\
            first.@{crates/svpflow2/src/gpu.rs:1545:24:43},\
            first.@{crates/svpflow2/src/gpu.rs:1639:20:40},\
        );\
@{crates/svpflow2/src/gpu.rs:1670:0:18}ted = first.take_host_buffers();\
\
@{crates/svpflow-capi/src/lib.rs:845:4:27}Unit::new(null, null);\
        pool.restore(&mut next);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}nex@{crates/svpflow2/src/gpu.rs:2169:39:52}.capacity(), 0);\
@{crates/svpflow-core/src/smooth.rs:2348:8:28}td::sync::@{crates/svpflow-capi/src/host.rs:614:24:43}owner), 2);\
\
        pool.recycle(submitted);\
        pool.restore(&mut next);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}\
    @{crates/svpflow2/src/still.rs:46:0:16},\
            (\
                next.@{crates/svpflow2/src/gpu.rs:1519:20:40},\
                next.@{crates/svpflow2/src/gpu.rs:1545:24:43},\
                next.@{crates/svpflow2/src/gpu.rs:1639:20:40},\
            )\
        );\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}next.held.@{crates/svpflow-host/src/context.rs:350:7:25});\
@{crates/svpflow-core/src/smooth.rs:2348:8:28}td::sync::@{crates/svpflow-capi/src/host.rs:614:24:43}owner), 1);\
    }\
\
    #[test]\
    fn failed_owned_queue_drain_stays_on_cpu(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
@{crates/svpflow-host/src/hardware.rs:691:0:26}fn out_of_resources(_: super::@{crates/svpflow2/src/gpu.rs:290:58:77}super::ClInt {\
            super::@{crates/svpflow2/src/gpu.rs:1688:16:35}\
        }\
\
@{crates/svpflow2/src/gpu.rs:1366:4:22}ut gpu) =@{crates/svpflow2/src/peel.rs:525:11:38}uper@{crates/svpflow2/src/peel.rs:452:45:65}, None, 1, 8, false)? else {\
@{crates/svpflow1/src/analyse/metric.rs:79:0:21}@{crates/svpflow2/src/core.rs:3636:8:25}@{crates/svpflow-capi/include/open_svpflow.h:1:8:21}REQUIRE_TEST_GPU")@{crates/svpflow-capi/src/host.rs:754:64:76}\
            @{crates/svpflow-core/src/smooth_options.rs:246}\
        };\
\
@{crates/svpflow1/src/analyse/gpu.rs:1711:4:24}gpu.units[0]@{crates/svpflow2/src/nvof.rs:420:42:59}@{crates/svpflow-capi/src/lib.rs:101:16:29}@{crates/svpflow-core/src/params.rs:348:40:52}?.queue;\
@{crates/svpflow2/src/blend.rs:797:12:37}rk();\
@{crates/svpflow2/src/gpu.rs:2174:4:22}@{crates/svpflow1/src/analyse/gpu_chain.rs:287:17:43}gpu.test_dispatch()?.core.Finish, out_of_resources);\
@{crates/svpflow1/src/analyse_filter.rs:249:0:18}pu.finish_host_queue(queue) };\
        gpu.test_dispatch()?.core.Finish = finish;\
\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}@{crates/svpflow2/src/reference.rs:277:70:88}\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}@{crates/svpflow2/src/reference.rs:1141:58:86}\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}@{crates/svpflow2/src/blend.rs:800:68:86};\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}@{crates/svpflow2/src/reference.rs:1133:59:72}gpu.mark()));\
        @{crates/svpflow2/src/blend.rs:789}\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}@{crates/svpflow2/src/reference.rs:277:70:88}\
        @{crates/svpflow-core/src/params.rs:247}\
    }\
\
    #[test]\
    fn failed_render_queue_keeps_host_buffers_until_it_drains(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
        @{crates/svpflow-core/src/smooth_engine.rs:11}\
\
@{crates/svpflow-host/src/hardware.rs:691:0:26}fn out_of_host_memory(_: super::@{crates/svpflow2/src/gpu.rs:290:58:77}super::ClInt {\
            super::@{crates/svpflow2/src/gpu.rs:1227:69:90}\
        }\
\
@{crates/svpflow2/src/gpu.rs:1366:4:22}ut gpu) =@{crates/svpflow2/src/peel.rs:525:11:38}uper@{crates/svpflow2/src/peel.rs:452:45:65}, None, 1, 8, false)? else {\
@{crates/svpflow1/src/analyse/metric.rs:79:0:21}@{crates/svpflow2/src/core.rs:3636:8:25}@{crates/svpflow-capi/include/open_svpflow.h:1:8:21}REQUIRE_TEST_GPU")@{crates/svpflow-capi/src/host.rs:754:64:76}\
            @{crates/svpflow-core/src/smooth_options.rs:246}\
        };\
\
@{crates/svpflow-core/src/renderer.rs:748:8:24}r@{crates/svpflow-capi/src/host.rs:664:16:28}());\
@{crates/svpflow2/src/gpu.rs:2174:4:22}@{crates/svpflow1/src/analyse/gpu_chain.rs:287:17:43}gpu.test_dispatch()?.core.Finish, out_of_host_memory);\
        {\
@{crates/svpflow2/src/gpu/blend.rs:862:0:27}gpu.units[0]@{crates/svpflow2/src/nvof.rs:420:42:59}@{crates/svpflow-capi/src/lib.rs:101:16:29}@{crates/svpflow-core/src/params.rs:348:40:52}?;\
@{crates/svpflow2/src/gpu/cover.rs:172:0:27}super::HeldUpload::Probe {\
                _owner@{crates/svpflow-capi/src/host.rs:668:16:30}owner),\
            });\
            gpu.finish_render_queue(&mut unit);\
        }\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-capi/src/host.rs:614:24:43}owner), 2);\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}@{crates/svpflow2/src/reference.rs:277:70:88}\
        gpu.test_dispatch()?.core.Finish = finish;\
        drop(gpu);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-capi/src/host.rs:614:24:43}owner), 1);\
        @{crates/svpflow-core/src/params.rs:247}\
    }\
\
    #[test]\
@{crates/svpflow-wasm/src/lib.rs:846:0:15}mages_skip_the_params_argument() {\
@{crates/svpflow2/src/gpu.rs:1348:4:20}@{crates/svpflow-capi/src/host.rs:810:20:48}8];\
@{crates/svpflow-core/src/smooth.rs:202:0:23}[4, 5, 6@{crates/svpflow-core/src/smooth.rs:3394:56:74}];\
        for count in [3, 4, 7, 8] {\
@{crates/svpflow2/src/gpu/blend.rs:1225:4:25}: Vec<_> =@{crates/svpflow2/src/peel.rs:525:11:24}render_image_args(&images[..count])\
                .map(|(index, _)| index)\
                @{crates/svpflow-capi/src/host.rs:219}\
@{crates/svpflow-core/src/smooth.rs:2348:4:28}lots, expe@{crates/svpflow-host/src/alloc.rs:162:24:37});\
        }\
    }\
\
@{crates/svpflow-core/src/renderer.rs:1656:0:20}@{crates/svpflow2/src/gpu/blend.rs:244:39:63}\
        let y = @{crates/svpflow2/src/core.rs:3664:20:34}\
@{crates/svpflow2/src/core.rs:3665:0:21}: 23,\
            width: 640,\
            height: 360,\
@{crates/svpflow2/src/core.rs:3668:0:21}1,\
@{crates/svpflow2/src/core.rs:3669:0:21}1,\
            pel: 4,\
@{crates/svpflow-core/src/renderer.rs:270:0:21}16,\
@{crates/svpflow-core/src/renderer.rs:271:0:21}16,\
@{crates/svpflow-core/src/renderer.rs:272:0:22}0,\
@{crates/svpflow-core/src/renderer.rs:273:0:22}0,\
            phase: 128,\
@{crates/svpflow2/src/core.rs:3676:0:21}0,\
@{crates/svpflow2/src/core.rs:3677:0:25}1,\
            cubic: 1,\
            @{crates/svpflow2/src/core.rs:3679}\
@{crates/svpflow2/src/core.rs:3680:0:20}: 0,\
@{crates/svpflow2/src/core.rs:3681:0:20}: 0,\
@{crates/svpflow2/src/core.rs:3682:0:25}5,\
            @{crates/svpflow2/src/core.rs:3683}\
        };\
        let u = @{crates/svpflow2/src/core.rs:3664:20:34}\
            width: y.width / 2,\
            height: y@{crates/svpflow2/src/core.rs:1792:39:51}\
@{crates/svpflow2/src/core.rs:3668:0:21}2,\
@{crates/svpflow2/src/core.rs:3669:0:21}2,\
@{crates/svpflow2/src/core.rs:3677:0:25}0,\
@{crates/svpflow2/src/core.rs:3681:0:20}: y.height,\
            ..y\
        };\
        let v = @{crates/svpflow2/src/core.rs:3664:20:34}\
@{crates/svpflow2/src/core.rs:3680:0:20}: u.width,\
            ..u\
        };\
@{crates/svpflow2/src/core.rs:1345:0:17}\
    }\
\
    #[test]\
    fn cubic_@{crates/svpflow-core/src/renderer.rs:887:7:20}s_a_variant_for_sixteen_pixel_fields() {\
@{crates/svpflow-wasm/src/smoother.rs:105:0:24}@{crates/svpflow2/src/core.rs:3663:24:37});\
@{crates/svpflow1/src/analyse/gpu.rs:797:0:16}ialized = cfg!(all(@{crates/svpflow-host/src/context.rs:5:31:59}@{crates/svpflow2/src/reference.rs:1822:53:71};\
\
@{crates/svpflow-core/src/smooth.rs:1025:4:26}y, u, v] {\
@{crates/svpflow2/src/gpu/blend.rs:791:0:26}@{crates/svpflow2/src/blend.rs:797:39:51}variant(&plane, false);\
            for generic in [\
                @{crates/svpflow2/src/core.rs:3664:20:34}\
    @{crates/svpflow-core/src/renderer.rs:1671:0:25}8,\
                    ..plane\
                },\
                @{crates/svpflow2/src/core.rs:3664:20:34}\
    @{crates/svpflow-core/src/renderer.rs:1672:0:25}8,\
                    ..plane\
                },\
                @{crates/svpflow2/src/core.rs:3664:20:34}\
    @{crates/svpflow-core/src/smooth.rs:943:0:26}1,\
                    ..plane\
                },\
                @{crates/svpflow2/src/core.rs:3664:20:34}\
@{crates/svpflow1/src/analyse/field.rs:988:0:30}1,\
                    ..plane\
                },\
                @{crates/svpflow2/src/core.rs:3664:20:34}\
        @{crates/svpflow2/src/core.rs:3668:0:21}4,\
                    ..plane\
                },\
                @{crates/svpflow2/src/core.rs:3664:20:34}\
        @{crates/svpflow2/src/core.rs:3669:0:21}4,\
                    ..plane\
                },\
            ] {\
@{crates/svpflow-core/src/smooth.rs:2348:0:27}\
                    variant !=@{crates/svpflow2/src/peel.rs:525:11:24}variant(&generic, false),\
                    specialized,\
                    "{plane:?} versus {generic:?}",\
                );\
            }\
        }\
\
@{crates/svpflow-core/src/smooth.rs:1025:4:26}\
            @{crates/svpflow2/src/core.rs:3664:20:34}@{crates/svpflow-core/src/smooth_engine.rs:464:7:19}22, ..y },\
            @{crates/svpflow2/src/core.rs:3664:20:34} cubic: 0, ..y },\
        ] {\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}\
    @{crates/svpflow2/src/peel.rs:525:0:24}variant(&plane, false),\
    @{crates/svpflow2/src/peel.rs:525:0:24}variant(\
                   @{crates/svpflow2/src/gpu.rs:1601:11:25} {\
        @{crates/svpflow-core/src/smooth.rs:943:0:26}1,\
                        ..plane\
                    },\
                    @{crates/svpflow-core/src/params.rs:418}\
                ),\
            );\
        }\
\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}\
@{crates/svpflow2/src/peel.rs:525:0:24}variant(&y, true),\
@{crates/svpflow2/src/peel.rs:525:0:24}variant(&@{crates/svpflow2/src/core.rs:3664:20:34} origin_x: 1, ..y }, true),\
        );\
    }\
\
    #[test]\
    fn standalone_chroma_respects_the_shared_render_variant() {\
@{crates/svpflow-wasm/src/smoother.rs:105:0:19}_] =@{crates/svpflow-core/src/renderer.rs:1656:6:20});\
@{crates/svpflow2/src/gpu/blend.rs:791:4:26}@{crates/svpflow2/src/blend.rs:797:39:51}variant(&y, false);\
    @{crates/svpflow2/src/filter.rs:382:0:13}ic =@{crates/svpflow2/src/peel.rs:525:11:24}variant(&@{crates/svpflow2/src/core.rs:3664:20:34} block_w: 8, ..y }, false);\
        let unsupported_ratio = @{crates/svpflow2/src/core.rs:3664:20:34} x_ratio: 4, ..u };\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}\
@{crates/svpflow2/src/peel.rs:525:0:24}standalone_chroma_variant(variant, &unsupported_ratio, false),\
            generic,\
        );\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}\
@{crates/svpflow2/src/peel.rs:525:0:24}standalone_chroma_variant(generic, &u, false),\
            @{crates/svpflow2/src/gpu/blend.rs:893}\
        );\
\
        for luma in [\
            @{crates/svpflow2/src/core.rs:3664:20:34}@{crates/svpflow-core/src/smooth_engine.rs:464:7:19}22, ..y },\
            @{crates/svpflow2/src/core.rs:3664:20:34} cubic: 0, ..y },\
        ] {\
@{crates/svpflow2/src/gpu/blend.rs:791:0:26}@{crates/svpflow2/src/blend.rs:797:39:51}variant(&luma, false);\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}\
    @{crates/svpflow2/src/peel.rs:525:0:24}standalone_chroma_variant(variant, &u, false),\
                @{crates/svpflow2/src/gpu/blend.rs:893}\
            );\
        }\
    }\
\
    #[test]\
@{crates/svpflow1/src/analyse/field.rs:1707:0:14}pair_accepts_matching_eight_bit_420_planes() {\
@{crates/svpflow-wasm/src/smoother.rs:105:0:24}@{crates/svpflow2/src/core.rs:3663:24:37});\
@{crates/svpflow-core/src/smooth.rs:3044:4:21}hroma_pair_supported(8, y, u, v));\
        let y = @{crates/svpflow2/src/core.rs:3664:20:34}\
@{crates/svpflow2/src/core.rs:3677:0:25}0,\
            ..y\
        };\
@{crates/svpflow-core/src/smooth.rs:3044:4:21}hroma_pair_supported(8, y, u, v));\
    }\
\
    #[test]\
@{crates/svpflow1/src/analyse/field.rs:1707:0:14}pair_accepts_matching_dither() {\
@{crates/svpflow1/src/analyse/pyramid.rs:90:0:17}y, @{crates/svpflow-core/src/smooth.rs:1140:13:25}] =@{crates/svpflow-core/src/renderer.rs:1656:6:20});\
        y.dither = 1;\
        u.dither = 1;\
        v.dither = 1;\
@{crates/svpflow-core/src/smooth.rs:3044:4:21}hroma_pair_supported(8, y, u, v));\
    }\
\
    #[test]\
@{crates/svpflow1/src/analyse/field.rs:1707:0:14}pair_rejects_high_depth_and_other_chroma_layouts() {\
@{crates/svpflow-wasm/src/smoother.rs:105:0:24}@{crates/svpflow2/src/core.rs:3663:24:37});\
        for depth in [10, 16] {\
@{crates/svpflow-core/src/smooth.rs:3044:0:20}!chroma_pair_supported(depth, y, u, v));\
        }\
        for (@{crates/svpflow2/src/gpu.rs:2462:34:50}) in [(1, 1), (2, 1)] {\
            let u = @{crates/svpflow2/src/core.rs:3664:20:34}\
                width: y@{crates/svpflow-core/src/renderer.rs:268:30:47}\
                height: y@{crates/svpflow-core/src/renderer.rs:269:31:49}\
                x_ratio,\
                y_ratio,\
                ..u\
            };\
            let v = @{crates/svpflow2/src/core.rs:3664:20:34}\
    @{crates/svpflow2/src/core.rs:3680:0:20}: u.width,\
                ..u\
            };\
@{crates/svpflow-core/src/smooth.rs:3044:0:20}!chroma_pair_supported(8, y, u, v));\
        }\
    }\
\
    #[test]\
@{crates/svpflow1/src/analyse/field.rs:1707:0:14}pair_rejects_mismatched_chroma_parameters() {\
@{crates/svpflow-wasm/src/smoother.rs:105:0:24}@{crates/svpflow2/src/core.rs:3663:24:37});\
        for changed in [\
            @{crates/svpflow2/src/core.rs:3664:20:34}\
                width: v.width - 1,\
                ..v\
            },\
            @{crates/svpflow2/src/core.rs:3664:20:34}\
                height: v.height - 1,\
                ..v\
            },\
            @{crates/svpflow2/src/core.rs:3664:20:34}\
                phase: v.phase + 1,\
                ..v\
            },\
            @{crates/svpflow2/src/core.rs:3664:20:34}\
    @{crates/svpflow2/src/core.rs:3681:0:20}: v.offset_y + 1,\
                ..v\
            },\
            @{crates/svpflow2/src/core.rs:3664:20:34}@{crates/svpflow-core/src/smooth_engine.rs:478:7:19}1, ..v },\
            @{crates/svpflow2/src/core.rs:3664:20:34}\
    @{crates/svpflow2/src/core.rs:3682:0:25}375,\
                ..v\
            },\
        ] {\
@{crates/svpflow-core/src/smooth.rs:3044:0:20}!chroma_pair_supported(8, y, u, changed));\
        }\
    }\
\
    #[test]\
@{crates/svpflow1/src/analyse/field.rs:1707:0:14}pair_rejects_incompatible_luma_sampling_and_masks() {\
@{crates/svpflow-wasm/src/smoother.rs:105:0:24}@{crates/svpflow2/src/core.rs:3663:24:37});\
        for changed in [\
            @{crates/svpflow2/src/core.rs:3664:20:34}@{crates/svpflow-core/src/smooth_engine.rs:464:7:19}21, ..y },\
            @{crates/svpflow2/src/core.rs:3664:20:34} cubic: 0, ..y },\
            @{crates/svpflow2/src/core.rs:3664:20:34}@{crates/svpflow-core/src/smooth_engine.rs:478:7:19}1, ..y },\
            @{crates/svpflow2/src/core.rs:3664:20:34} dither: 1, ..y },\
            @{crates/svpflow2/src/core.rs:3664:20:34} has_sad: 1, ..y },\
        ] {\
@{crates/svpflow-core/src/smooth.rs:3044:0:20}!chroma_pair_supported(8, changed, u, v));\
        }\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!chroma_pair_supported(\
            8,\
            y,\
            @{crates/svpflow2/src/core.rs:3664:20:34} has_sad: 1, ..u },\
            @{crates/svpflow2/src/core.rs:3664:20:34} has_sad: 1, ..v },\
        ));\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!chroma_pair_supported(\
            8,\
            y,\
            @{crates/svpflow2/src/core.rs:3664:20:34}\
    @{crates/svpflow2/src/core.rs:3677:0:25}1,\
                ..u\
            },\
            @{crates/svpflow2/src/core.rs:3664:20:34}\
    @{crates/svpflow2/src/core.rs:3677:0:25}1,\
                ..v\
            },\
        ));\
    }\
\
    #[test]\
@{crates/svpflow1/src/analyse/field.rs:1707:0:14}pair_rejects_wrong_offsets_and_odd_luma_@{crates/svpflow2/src/core.rs:529:55:67} {\
@{crates/svpflow-wasm/src/smoother.rs:105:0:24}@{crates/svpflow2/src/core.rs:3663:24:37});\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!chroma_pair_supported(\
            8,\
            y,\
            u,\
            @{crates/svpflow2/src/core.rs:3664:20:34} offset_x: 0, ..v }\
        ));\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!chroma_pair_supported(\
            8,\
            y,\
            u,\
            @{crates/svpflow2/src/core.rs:3664:20:34}\
    @{crates/svpflow2/src/core.rs:3680:0:20}: v@{crates/svpflow2/src/gpu.rs:3389:56:68}1,\
                ..v\
            }\
        ));\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!chroma_pair_supported(\
            8,\
            y,\
            @{crates/svpflow2/src/core.rs:3664:20:34} offset_x: 1, ..u },\
            v\
        ));\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!chroma_pair_supported(\
            8,\
            @{crates/svpflow2/src/core.rs:3664:20:34}\
                width: y.width + 1,\
                ..y\
            },\
            u,\
            v\
        ));\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!chroma_pair_supported(\
            8,\
            @{crates/svpflow2/src/core.rs:3664:20:34}\
                height: y.height + 1,\
                ..y\
            },\
            u,\
            v\
        ));\
    }\
}
