9i\
   @{crates/svpflow-host/src/opencl.rs:30:9:43},@{crates/svpflow2/src/gpu.rs:9:3:26}\
   @{crates/svpflow2/src/gpu.rs:9:26:71}
9d
27i\
    Retain@{crates/svpflow2/src/gpu.rs:27:11:35}
50i\
            Retain@{crates/svpflow2/src/gpu.rs:50:19:59}tain@{crates/svpflow2/src/gpu.rs:50:64:84}
59i\
mod render;\
#[cfg(all(test@{crates/svpflow-capi/src/host.rs:67:42:65}]\
mod render_tests;
67i\
@{crates/svpflow1/src/analyse/mod.rs:15:0:15}render::{MotionField, RenderFrame};
76i\
const CL_EXEC_STATUS_ERROR_FOR_EVENTS_IN_WAIT_LIST: ClInt = -14;\
\
#[cfg(debug_assertions)]
98i\
    #[cfg(debug_assertions)]
127i\
    host_buffers: HostBufferPool,\
@{crates/svpflow1/src/analyse/gpu.rs:780:8:20}_buffer@{crates/svpflow2/src/gpu.rs:125:7:31}DeferredBuffers>>,
141i\
\
struct DeferredBuffers {\
    @{crates/svpflow2/src/gpu.rs:145}\
    data: Box<(HostBuffers, Option<@{crates/svpflow2/src/gpu.rs:63:8:20}Uploads>)>,\
}\
\
@{crates/svpflow-host/src/hardware.rs:19:4:17}Queues {\
    @{crates/svpflow2/src/gpu.rs:102}\
    @{crates/svpflow2/src/gpu.rs:103}\
}
247d
256i\
    held: HeldUploads,
256d
281i\
enum HeldUpload {\
    Vectors { _data: Vec<i16> },\
    Table { _data: Vec<u8> },\
    #[cfg(test)]\
    Probe { _owner@{crates/svpflow2/src/gpu.rs:155:8:25}()> },\
}\
\
impl From<Box<Vec<i16>>> for HeldUpload {\
    fn from(vectors: Box<Vec<i16>@{crates/svpflow1/src/analyse/mod.rs:201:60:72}\
        Self::Vectors { _data: *vectors }\
    }\
}\
\
impl From<Box<Vec<u8>>> for HeldUpload {\
    fn from(table: Box@{crates/svpflow-capi/src/lib.rs:46:29:43}@{crates/svpflow-capi/src/host.rs:220}\
        Self::Table { _data: *table }\
    }\
}\
\
@{crates/svpflow-capi/src/host.rs:263}\
struct HeldUploads {\
@{crates/svpflow-capi/src/host.rs:363:0:13}Vec<HeldUpload>,\
}\
\
impl HeldUploads {\
    fn push@{crates/svpflow1/src/analyse/gpu_chain.rs:140:37:51}load: impl Into<HeldUpload>) {\
@{crates/svpflow2/src/gpu.rs:237:8:25}ies.push(upload.into());\
    }\
\
    fn clea@{crates/svpflow-core/src/params.rs:229:16:29}{\
@{crates/svpflow2/src/gpu.rs:237:8:25}ies.clear();\
    }\
}\
\
type HostBuffers = (HeldUploads, @{crates/svpflow2/src/core.rs:2977:64:82}, Vec<u8>);\
\
struct HostBufferPool {\
    availabl@{crates/svpflow2/src/gpu.rs:106:14:38}HostBuffers>>,\
   @{crates/svpflow2/src/gpu/blend.rs:142:28:41},\
}\
\
impl HostBufferPool {\
@{crates/svpflow-capi/src/host.rs:106:0:12}imi@{crates/svpflow2/src/nvof.rs:287:40:59}\
        @{crates/svpflow-capi/src/host.rs:220}\
            availabl@{crates/svpflow2/src/filter.rs:441:20:57}\
            @{crates/svpflow2/src/peel.rs:335}\
        }\
    }\
\
    fn restore@{crates/svpflow2/src/gpu/blend.rs:276:20:45}{\
@{crates/svpflow1/src/analyse/pyramid.rs:109:12:33}uffers) = self.available@{crates/svpflow2/src/gpu/blend.rs:254:44:90}\
            (unit.held,@{crates/svpflow2/src/gpu/blend.rs:886:31:50}@{crates/svpflow2/src/gpu/blend.rs:886:55:70},@{crates/svpflow2/src/gpu.rs:2099:35:53} = buffers;\
        }\
    }\
\
    fn recycle(&self, mut buffers: HostBuffers) {\
        buffers.0.clear();\
@{crates/svpflow2/src/gpu.rs:376:4:39}available.lock()\
@{crates/svpflow2/src/gpu.rs:195:0:33}limit\
        {\
@{crates/svpflow2/src/core.rs:210:8:30}buffers);\
        }\
    }\
\
    fn clear(&self) {\
@{crates/svpflow2/src/gpu.rs:376:4:39}available.lock() {\
            @{crates/svpflow2/src/core.rs:177}\
        }\
    }\
}\

282i\
    fn new(@{crates/svpflow2/src/gpu.rs:282:29:83}
282d
284d
293i\
            held: HeldUpload@{crates/svpflow2/src/gpu/blend.rs:902:27:40}
293d
298i\
    }\
\
    fn take_host_buffer@{crates/svpflow-core/src/params.rs:377:20:36}HostBuffers {\
        (\
@{crates/svpflow-capi/src/host.rs:1125:0:33}elf.held),\
@{crates/svpflow-capi/src/host.rs:1125:0:33}elf@{crates/svpflow2/src/gpu.rs:2097:40:54}\
@{crates/svpflow-capi/src/host.rs:1125:0:33}elf@{crates/svpflow2/src/gpu.rs:2098:40:53}\
@{crates/svpflow-capi/src/host.rs:1125:0:33}elf@{crates/svpflow2/src/gpu.rs:2099:40:54}\
        )
332i\
    queue_failed: bool,
339i\
    queue_fail@{crates/svpflow2/src/gpu.rs:337:10:44}
354i\
const UV_PAI@{crates/svpflow2/src/gpu/layer.rs:9:21:43}23;\
const CUBIC_FIELD_16@{crates/svpflow2/src/gpu/blend.rs:13:22:43}24;\
@{crates/svpflow-capi/src/host.rs:91:4:17}PARAMS_ARG: ClUint = 7;
361i\
            let deferred = self\
                .deferred_buffers\
        @{crates/svpflow2/src/light.rs:579:0:17})\
                @{crates/svpflow-core/src/renderer.rs:3321}\
            for DeferredBuffers { queue, data } in deferred@{crates/svpflow-host/src/context.rs:86:32:44}\
@{crates/svpflow2/src/gpu.rs:1970:4:32}Fini@{crates/svpflow2/src/gpu.rs:1809:41:67}\
    @{crates/svpflow-capi/src/host.rs:1225:0:33}data);\
                }\
                @{crates/svpflow2/src/gpu/blend.rs:268}\
            }
445d
461i\
    }\
\
    #[cfg(test)]\
    fn test_dispatch@{crates/svpflow-core/src/params.rs:144:24:46}&mut OpenCl, String> {\
@{crates/svpflow2/src/reference.rs:1170:4:28}get@{crates/svpflow1/src/analyse/gpu.rs:942:12:26}.cl)@{crates/svpflow-wasm/src/lib.rs:565:12:28}shared test disp@{crates/svpflow1/src/portable.rs:246:54:67}
492i\
@{crates/svpflow-core/src/renderer.rs:2243:0:22}esources@{crates/svpflow2/src/gpu.rs:496:13:56} @{crates/svpflow-capi/src/host.rs:253}
492,497d
500i\
@{crates/svpflow1/src/analyse/gpu.rs:537:0:23}@{crates/svpflow-capi/src/host.rs:907}\
                Self::on_device(@{crates/svpflow1/src/analyse/gpu.rs:538:20:47} device, resources, num_units@{crates/svpflow2/src/gpu.rs:464:37:52})\
            };\
@{crates/svpflow2/src/gpu.rs:391:4:28}rd) = card {\
                @{crates/svpflow1/src/analyse/gpu.rs:557}\
                @{crates/svpflow2/src/gpu.rs:684}\
                    @{crates/svpflow-capi/src/host.rs:1107}
500,518d
520i\
            }\
        }\
        @{crates/svpflow2/src/gpu.rs:688}\
    }\
\
@{crates/svpflow2/src/gpu.rs:1046:0:21}@{crates/svpflow2/src/gpu.rs:575:16:28}(\
        @{crates/svpflow-host/src/context.rs:360}\
        @{crates/svpflow1/src/analyse/gpu_chain.rs:214}\
        @{crates/svpflow2/src/gpu.rs:94}\
@{crates/svpflow2/src/gpu.rs:1289:0:17}@{crates/svpflow2/src/gpu.rs:1327:68:82} {\
        let Shared { context, program, .. } = *shared;\
@{crates/svpflow2/src/gpu.rs:1995:4:27}status = 0;\
        @{crates/svpflow1/src/analyse/gpu.rs:589}\
@{crates/svpflow2/src/gpu.rs:538:4:54}linear_luma@{crates/svpflow2/src/gpu/blend.rs:260:67:95}status) };\
@{crates/svpflow2/src/gpu.rs:861:8:29}status = 0;\
        @{crates/svpflow2/src/gpu.rs:581}\
@{crates/svpflow2/src/gpu.rs:582:8:92}opy_status)\
        };\
@{crates/svpflow2/src/gpu.rs:584:8:31}opy_@{crates/svpflow1/src/analyse/gpu.rs:488:11:33}\
            @{crates/svpflow-capi/src/host.rs:123}\
        @{crates/svpflow-capi/src/host.rs:207}\
            @{crates/svpflow-capi/src/lib.rs:52}\
        };\
@{crates/svpflow-capi/src/host.rs:996:4:25}_status = 0;\
@{crates/svpflow1/src/analyse/gpu.rs:526:8:90}queue_status) };\
@{crates/svpflow2/src/gpu/blend.rs:263:4:22}@{crates/svpflow1/src/analyse/gpu_chain.rs:1041:15:35}\
           @{crates/svpflow2/src/gpu.rs:1740:40:60}\
            || queue_@{crates/svpflow1/src/analyse/gpu_chain.rs:1041:15:35}\
           @{crates/svpflow2/src/gpu.rs:590:78:97}\
        {\
            @{crates/svpflow-capi/src/host.rs:907}\
                @{crates/svpflow2/src/gpu.rs:404}\
                    @{crates/svpflow2/src/gpu.rs:522}\
                }\
                @{crates/svpflow2/src/gpu.rs:595}\
                    @{crates/svpflow2/src/gpu.rs:596}\
                }\
                @{crates/svpflow2/src/gpu.rs:598}\
                    @{crates/svpflow2/src/gpu.rs:525}\
                }\
            }\
            @{crates/svpflow-core/src/metadata.rs:307}\
        }\
        Some@{crates/svpflow2/src/gpu.rs:570:64:81}\
            @{crates/svpflow1/src/analyse/gpu.rs:598}\
            @{crates/svpflow2/src/gpu.rs:606}\
            @{crates/svpflow1/src/analyse/gpu.rs:1068}\
        })\
    }\
\
@{crates/svpflow2/src/gpu.rs:1046:0:21}queues(\
        @{crates/svpflow-host/src/context.rs:360}\
        @{crates/svpflow2/src/gpu.rs:94}\
        @{crates/svpflow1/src/analyse/gpu_chain.rs:214}\
        target@{crates/svpflow-host/src/hardware.rs:108:15:29}\
       @{crates/svpflow2/src/gpu.rs:575:15:29}: usize,\
@{crates/svpflow-core/src/renderer.rs:700:0:16}DeviceQueue@{crates/svpflow-wasm/src/lib.rs:563:60:72}\
@{crates/svpflow1/src/analyse/gpu.rs:500:4:27}hared.context;\
        @{crates/svpflow2/src/gpu.rs:504}\
        @{crates/svpflow2/src/gpu.rs:505}\
@{crates/svpflow2/src/gpu.rs:507:4:35}2];\
@{crates/svpflow1/src/analyse/gpu.rs:526:4:93}s[0]) };\
@{crates/svpflow2/src/gpu.rs:511:4:94}1]) };\
@{crates/svpflow2/src/gpu.rs:512:4:40}2]@{crates/svpflow1/src/analyse/gpu.rs:527:36:57}@{crates/svpflow2/src/gpu.rs:515:20:38} {\
@{crates/svpflow2/src/gpu.rs:517:4:63}@{crates/svpflow2/src/gpu.rs:517:71:86}\
                @{crates/svpflow-capi/src/host.rs:729}\
            }\
            @{crates/svpflow-capi/src/host.rs:907}\
                @{crates/svpflow2/src/gpu.rs:524}\
                    @{crates/svpflow2/src/gpu.rs:525}\
                }\
            }\
        }\
        @{crates/svpflow1/src/analyse/gpu.rs:534}\
@{crates/svpflow-core/src/smooth_engine.rs:641:0:24}no render units".into());\
        }\
@{crates/svpflow2/src/gpu.rs:570:4:38}@{crates/svpflow1/src/analyse/gpu.rs:524:28:48}@{crates/svpflow-host/src/hardware.rs:243:12:24});\
@{crates/svpflow1/src/analyse/gpu.rs:525:4:25}@{crates/svpflow-host/src/hardware.rs:243:12:24} {\
@{crates/svpflow-core/src/renderer.rs:2243:0:22}esourc@{crates/svpflow2/src/gpu/blend.rs:461:24:40}Self::create_@{crates/svpflow2/src/gpu.rs:575:16:28}(cl, shared@{crates/svpflow2/src/gpu/vram.rs:59:52:64} @{crates/svpflow-capi/src/host.rs:253}\
                @{crates/svpflow-capi/src/host.rs:1107}\
            };\
@{crates/svpflow2/src/gpu.rs:604:4:59}resources));\
        }\
@{crates/svpflow1/src/analyse/gpu.rs:1201:4:20}_re@{crates/svpflow2/src/gpu/blend.rs:555:16:36}\
            @{crates/svpflow-capi/src/host.rs:907}\
                @{crates/svpflow2/src/gpu.rs:560}\
                    @{crates/svpflow2/src/gpu.rs:561}\
                        @{crates/svpflow2/src/gpu.rs:563}\
                        @{crates/svpflow2/src/gpu.rs:564}
520,525d
529i\
@{crates/svpflow-core/src/smooth_engine.rs:662:0:26}near-luma render unit unavailable".into());\
        }\
        Ok(DeviceQueues { units,@{crates/svpflow2/src/gpu.rs:570:19:36}})\
    }\
\
@{crates/svpflow2/src/gpu.rs:479:0:15}n_device(\
        @{crates/svpflow1/src/analyse/gpu.rs:309}\
        @{crates/svpflow2/src/gpu.rs:94}\
@{crates/svpflow1/src/analyse/gpu_chain.rs:214:0:17}@{crates/svpflow2/src/gpu.rs:2193:51:65},\
        num@{crates/svpflow-host/src/hardware.rs:108:15:29}\
        @{crates/svpflow2/src/gpu.rs:99}\
        @{crates/svpflow2/src/gpu.rs:100}\
    @{crates/svpflow-wasm/src/lib.rs:126}\
        let &Shared {\
            @{crates/svpflow2/src/gpu.rs:493}\
            @{crates/svpflow1/src/analyse/gpu.rs:757}\
            @{crates/svpflow2/src/gpu.rs:495}\
        } = shared;\
        @{crates/svpflow1/src/analyse/gpu.rs:520}\
        @{crates/svpflow1/src/analyse/field.rs:908}\
        @{crates/svpflow2/src/gpu.rs:502}\
        @{crates/svpflow2/src/gpu.rs:575}\
        let DeviceQueues { units,@{crates/svpflow2/src/gpu.rs:570:19:36}} = unsafe {\
            Self::create_queues@{crates/svpflow2/src/gpu.rs:614:48:62}shared,@{crates/svpflow2/src/gpu.rs:502:15:28},@{crates/svpflow2/src/gpu.rs:575:15:29})\
        }?;\
        #[cfg(debug_assertions)]\
        @{crates/svpflow2/src/gpu.rs:610}\
        @{crates/svpflow2/src/gpu.rs:611}\
        @{crates/svpflow2/src/gpu.rs:612}\
        @{crates/svpflow2/src/gpu.rs:613}\
        @{crates/svpflow2/src/gpu.rs:614}\
        @{crates/svpflow2/src/gpu.rs:615}\
        @{crates/svpflow2/src/gpu.rs:616}\
        @{crates/svpflow2/src/gpu.rs:617}\
            @{crates/svpflow2/src/gpu.rs:536}\
            @{crates/svpflow2/src/gpu.rs:619}\
                @{crates/svpflow2/src/gpu.rs:620}\
            };\
            @{crates/svpflow2/src/gpu.rs:622}\
                @{crates/svpflow2/src/gpu.rs:623}\
                @{crates/svpflow-capi/src/host.rs:933}\
            @{crates/svpflow-capi/src/host.rs:207}\
                @{crates/svpflow-core/src/params.rs:336}
529,530d
532i\
        };\
        @{crates/svpflow2/src/gpu.rs:629}\
@{crates/svpflow1/src/analyse/field.rs:1086:12:28}@{crates/svpflow2/src/gpu.rs:630:16:28}@{crates/svpflow2/src/gpu.rs:630:66:81};\
@{crates/svpflow2/src/gpu.rs:630:4:66}max_readbacks));\
        @{crates/svpflow-core/src/smooth_engine.rs:672}\
            cl,\
            @{crates/svpflow2/src/gpu.rs:493}\
            @{crates/svpflow-host/src/hardware.rs:380}\
            @{crates/svpflow2/src/gpu.rs:635}\
            @{crates/svpflow1/src/analyse/gpu.rs:757}\
            @{crates/svpflow2/src/gpu.rs:637}\
            @{crates/svpflow2/src/core.rs:3026}\
            @{crates/svpflow2/src/gpu.rs:639}\
            #[cfg(debug_assertions)]\
            @{crates/svpflow2/src/gpu.rs:640}\
            @{crates/svpflow1/src/analyse/gpu.rs:555}\
            @{crates/svpflow2/src/gpu.rs:642}\
            @{crates/svpflow2/src/gpu.rs:643}\
            @{crates/svpflow2/src/gpu.rs:644}\
            @{crates/svpflow2/src/gpu.rs:645}\
            @{crates/svpflow2/src/gpu.rs:646}\
            @{crates/svpflow2/src/gpu.rs:647}\
            @{crates/svpflow2/src/gpu.rs:648}\
            @{crates/svpflow2/src/gpu.rs:649}\
            @{crates/svpflow2/src/gpu.rs:650}\
            @{crates/svpflow2/src/gpu.rs:651}\
            @{crates/svpflow2/src/gpu.rs:652}\
            @{crates/svpflow2/src/gpu.rs:653}\
            @{crates/svpflow2/src/gpu.rs:654}\
            @{crates/svpflow2/src/gpu.rs:655}\
                @{crates/svpflow2/src/gpu.rs:656}\
                @{crates/svpflow2/src/gpu.rs:657}\
                @{crates/svpflow2/src/gpu.rs:658}\
                @{crates/svpflow2/src/gpu.rs:659}\
            }),\
            @{crates/svpflow2/src/gpu.rs:661}\
            @{crates/svpflow2/src/gpu.rs:662}\
            @{crates/svpflow2/src/gpu.rs:663}\
            @{crates/svpflow2/src/gpu.rs:664}\
            @{crates/svpflow2/src/gpu.rs:665}\
            @{crates/svpflow2/src/gpu.rs:666}\
            @{crates/svpflow2/src/gpu.rs:667}\
            @{crates/svpflow2/src/gpu.rs:668}\
            @{crates/svpflow2/src/gpu.rs:669}\
            host_buffers: HostBufferPool::new(max_readbacks),\
@{crates/svpflow1/src/analyse/gpu.rs:780:0:20}_buffer@{crates/svpflow2/src/gpu.rs:2228:15:52}\
            @{crates/svpflow2/src/gpu.rs:670}\
                @{crates/svpflow2/src/gpu.rs:671}\
                @{crates/svpflow2/src/gpu.rs:672}\
                @{crates/svpflow2/src/gpu.rs:673}\
                @{crates/svpflow2/src/gpu.rs:674}\
                queue_fail@{crates/svpflow2/src/gpu.rs:673:26:72}\
                @{crates/svpflow2/src/gpu.rs:675}\
                    @{crates/svpflow2/src/gpu.rs:676}\
                    @{crates/svpflow2/src/gpu.rs:677}\
                    @{crates/svpflow2/src/gpu.rs:678}
532,659d
661i\
            },\
            @{crates/svpflow2/src/gpu.rs:681}\
            @{crates/svpflow2/src/gpu.rs:682}\
        })
661,688d
695i\
    #[cfg(debug_assertions)]
709i\
\
struct HostTransfers<'a> {\
    gpu@{crates/svpflow2/src/gpu.rs:711:7:24}\
    @{crates/svpflow2/src/gpu.rs:145}\
    events: [ClEvent; 3],\
}\
\
impl<'a> HostTransfers<'a> {\
    fn new(gpu@{crates/svpflow2/src/gpu.rs:711:7:24} queue@{crates/svpflow2/src/gpu.rs:282:56:83}\
        @{crates/svpflow-capi/src/host.rs:220}\
            @{crates/svpflow-core/src/smooth_engine.rs:856}\
            @{crates/svpflow1/src/analyse/gpu.rs:1068}\
            event@{crates/svpflow-host/src/context.rs:46:15:44}\
        }\
    }\
\
   @{crates/svpflow1/src/analyse/gpu.rs:1898:14:43}\
@{crates/svpflow-core/src/smooth.rs:101:0:25}event@{crates/svpflow2/src/gpu/blend.rs:1059:43:56}_while@{crates/svpflow2/src/gpu/blend.rs:600:20:46}@{crates/svpflow-core/src/layer.rs:414}\
        @{crates/svpflow-core/src/metadata.rs:392}\
            @{crates/svpflow-host/src/context.rs:568}\
        }\
@{crates/svpflow1/src/analyse/gpu.rs:1604:4:22}@{crates/svpflow1/src/analyse/field.rs:1789:13:26}events[..count];\
        @{crates/svpflow1/src/analyse/gpu.rs:1164}\
@{crates/svpflow2/src/gpu/blend.rs:820:4:20}leted@{crates/svpflow2/src/gpu.rs:1615:17:37}count).is_ok_and(|cou@{crates/svpflow2/src/filter.rs:922:28:40}\
            gpu.note(@{crates/svpflow1/src/analyse/gpu.rs:394:16:39}count, events.as_ptr@{crates/svpflow2/src/gpu.rs:1646:46:64}\
        });\
    @{crates/svpflow1/src/super_build.rs:325:0:12}leted {\
@{crates/svpflow-capi/src/host.rs:484:0:21}gpu.settle_host_transfers(self.@{crates/svpflow2/src/gpu.rs:1397:47:59}s) };\
        }\
@{crates/svpflow1/src/analyse/gpu.rs:1906:0:21}events {\
@{crates/svpflow1/src/analyse/gpu.rs:454:0:36}Event)(@{crates/svpflow2/src/blend.rs:745:24:42}even@{crates/svpflow1/src/analyse/gpu_chain.rs:367:71:95}) };\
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
731i\
@{crates/svpflow2/src/core.rs:318:12:29}ire_queue()?;
772i\
@{crates/svpflow2/src/gpu.rs:772:0:43}try_update(
772d
797i\
@{crates/svpflow2/src/core.rs:318:12:29}ire_queue()?;
808i\
@{crates/svpflow2/src/core.rs:318:8:29}ire_queue()?;
941i\
@{crates/svpflow1/src/analyse/gpu.rs:1623:4:24}@{crates/svpflow2/src/gpu.rs:972:40:55};\
@{crates/svpflow2/src/gpu.rs:941:0:21}s = HostTransfers::new(self, queue);
941d
943i\
@{crates/svpflow2/src/gpu.rs:2047:0:25}plane, (x, y)@{crates/svpflow-core/src/smooth.rs:1859:28:40}\
                @{crates/svpflow-core/src/layer.rs:346}\
                .zip([(0, 0), (0, height), (@{crates/svpflow2/src/gpu.rs:857:51:68}height)])\
                @{crates/svpflow-core/src/renderer.rs:2871}\
            {\
                @{crates/svpflow-host/src/hardware.rs:420}\
@{crates/svpflow2/src/gpu.rs:2010:0:38}_at(@{crates/svpflow2/src/gpu.rs:944:48:68}, x, y,@{crates/svpflow2/src/gpu.rs:952:19:34}s.events[index])\
                }\
                @{crates/svpflow1/src/analyse/gpu.rs:1541}\
                {\
                    entry.pool_cap = 0;\
                    @{crates/svpflow-core/src/metadata.rs:307}\
                }
943,953d
971i\
                    entry.pool_cap = 0;
971,973d
978i\
                    @{crates/svpflow1/src/analyse/gpu.rs:1068}
978d
988i\
    @{crates/svpflow1/src/analyse/gpu_chain.rs:117:0:24}note(@{crates/svpflow2/src/gpu/blend.rs:1305:16:38}@{crates/svpflow2/src/gpu.rs:963}
988d
990i\
                    entry.pool_cap = 0;
990,992d
996i\
        }\
@{crates/svpflow2/src/gpu.rs:971:12:29}s.wait() {\
            entry.pool_cap = 0;\
            @{crates/svpflow-core/src/metadata.rs:307}
996,1003d
1112i\
            queue_failed: self.queue_failed(),
1116i\
        self.queue_failed() ||@{crates/svpflow2/src/gpu.rs:1116:7:68}\
    }\
\
    fn require_queu@{crates/svpflow-core/src/smooth_options.rs:308:26:45}()> {\
        (!self.queue_failed()@{crates/svpflow2/src/gpu.rs:1646:64:79}\
    }\
\
    fn queue_@{crates/svpflow2/src/gpu/blend.rs:220:11:34}\
        @{crates/svpflow2/src/gpu.rs:1136}\
            .queue_failed\
            @{crates/svpflow2/src/gpu.rs:1149}
1116d
1120i\
@{crates/svpflow-core/src/smooth_engine.rs:836:4:22}eue_failed() ||@{crates/svpflow2/src/gpu.rs:1120:10:31}
1120d
1134i\
@{crates/svpflow2/src/gpu.rs:1134:0:64}&& !self.queue_failed() {
1134d
1142i\
            #[cfg(debug_assertions)]
1186i\
@{crates/svpflow-core/src/smooth_engine.rs:836:4:22}eue_failed() {\
            return !mark.queue_failed;\
        }
1210i\
            #[cfg(debug_assertions)]
1222i\
        self.host_buffers.clear();
1349i\
@{crates/svpflow2/src/gpu.rs:1349:0:31}@{crates/svpflow2/src/gpu.rs:1352:24:42}0xF != 0 {
1349d
1360i\
@{crates/svpflow2/src/gpu.rs:1360:0:265}UV_PAIR@{crates/svpflow2/src/gpu.rs:1360:51:70}FIELD_16 {}\\n@{crates/svpflow2/src/gpu.rs:1360:257:279}
1360d
1373i\
@{crates/svpflow1/src/analyse/gpu_chain.rs:1028:0:30}variant & UV_PAIR_VARIANT != 0),\
@{crates/svpflow1/src/analyse/gpu_chain.rs:1028:0:30}variant & CUBIC_FIELD_16_VARIANT != 0),
1396i\
@{crates/svpflow1/src/analyse/gpu.rs:1035:0:17}tle_host_transfers@{crates/svpflow2/src/gpu.rs:1396:24:60}@{crates/svpflow2/src/gpu.rs:1777:39:52}) {\
@{crates/svpflow1/src/analyse/gpu.rs:1906:0:21}even@{crates/svpflow-host/src/alloc.rs:47:23:39}@{crates/svpflow2/src/gpu/blend.rs:600:20:46} {\
@{crates/svpflow2/src/nvof.rs:774:0:35}@{crates/svpflow2/src/gpu/blend.rs:1015:16:30}@{crates/svpflow1/src/analyse/gpu.rs:394:20:42}event)) };\
            @{crates/svpflow2/src/gpu.rs:1176}\
                status,\
@{crates/svpflow2/src/gpu.rs:1638:0:27}| CL_EXEC_STATUS_ERROR_FOR_EVENTS_IN_WAIT_LIST\
            ) {\
                @{crates/svpflow-capi/src/host.rs:729}\
            }\
@{crates/svpflow2/src/gpu/blend.rs:969:0:61}@{crates/svpflow1/src/analyse/gpu.rs:511:23:38}\
                @{crates/svpflow-capi/src/host.rs:137}\
            }\
    @{crates/svpflow2/src/nvof.rs:822:0:22}ion_status = 1;\
@{crates/svpflow-host/src/hardware.rs:152:0:20}i@{crates/svpflow-capi/src/host.rs:1045:16:29}\
@{crates/svpflow2/src/gpu.rs:1778:4:39}@{crates/svpflow-host/src/opencl.rs:211:8:20})(\
                    *event,\
                   @{crates/svpflow-host/src/opencl.rs:30:9:43},\
@{crates/svpflow2/src/gpu.rs:961:0:32}Int>(),\
@{crates/svpflow2/src/gpu.rs:986:0:31}xecution_status).cast(),\
                    @{crates/svpflow-capi/src/host.rs:1297}\
                ))\
            };\
            if queried@{crates/svpflow2/src/gpu.rs:590:64:82}execution_status > 0 {\
                #[cfg(debug_assertions)]\
@{crates/svpflow2/src/reference.rs:1097:4:45}failed to synchronize an OpenCL host transfer");\
                @{crates/svpflow-host/src/vs3.rs:221}\
            }
1396,1399d
1401i\
    }\
\
   @{crates/svpflow-host/src/context.rs:495:3:21}host_queue@{crates/svpflow2/src/gpu.rs:1396:24:53}@{crates/svpflow-core/src/frame_math.rs:201}\
@{crates/svpflow-host/src/hardware.rs:139:0:26}@{crates/svpflow1/src/analyse/gpu.rs:1084:22:41}@{crates/svpflow1/src/analyse/gpu.rs:511:22:38}\
            @{crates/svpflow-host/src/context.rs:568}\
        }\
@{crates/svpflow-core/src/smooth.rs:2657:12:32}!self\
            @{crates/svpflow2/src/gpu.rs:1105}\
            .queue_failed\
            .swap(true@{crates/svpflow-host/src/lib.rs:52:24:63}\
@{crates/svpflow-core/src/smooth.rs:2659:12:29}{\
            self.host_buffers.clear();\
            #[cfg(debug_assertions)]\
@{crates/svpflow2/src/gpu.rs:1142:0:37}failed to drain an OpenCL queue, switching to@{crates/svpflow2/src/filter.rs:414:72:90}\
        }\
        @{crates/svpflow-core/src/params.rs:336}\
    }\
\
    fn defer_host_buffers(\
        @{crates/svpflow-core/src/layer.rs:683}\
        @{crates/svpflow2/src/gpu.rs:145}\
@{crates/svpflow1/src/analyse/field.rs:879:4:21}HostBuffers,\
@{crates/svpflow2/src/core.rs:353:0:22}@{crates/svpflow2/src/gpu.rs:63:8:20}Uploads>,\
    ) {\
@{crates/svpflow1/src/analyse_filter.rs:477:4:23}(buffers, blend);\
@{crates/svpflow-host/src/hardware.rs:139:0:26}cl.Retain@{crates/svpflow2/src/gpu.rs:599:39:59}@{crates/svpflow-host/src/context.rs:201:79:97}\
@{crates/svpflow-host/src/avs.rs:166:0:29}data);\
            @{crates/svpflow-capi/src/host.rs:137}\
        }\
@{crates/svpflow1/src/analyse/gpu.rs:927:0:21}_buffers\
            @{crates/svpflow-capi/src/host.rs:479}\
            @{crates/svpflow-host/src/vs4.rs:498}\
            .push(DeferredBuffers {\
                @{crates/svpflow1/src/analyse/gpu.rs:1068}\
                data: @{crates/svpflow2/src/filter.rs:56:29:43},\
            });\
    }\
\
@{crates/svpflow-capi/src/host.rs:1066:0:13}_render_queue@{crates/svpflow2/src/gpu/blend.rs:276:20:45}{\
@{crates/svpflow-core/src/smooth.rs:1022:0:16}in_uploads@{crates/svpflow2/src/gpu.rs:368:36:49}unit.take_host_buffers());\
    }\
\
@{crates/svpflow-capi/src/host.rs:704:0:13}uploads@{crates/svpflow2/src/gpu.rs:1396:24:55}buffers: HostBuffers) {\
@{crates/svpflow1/src/analyse/gpu_chain.rs:359:12:38}finish_host_queue(queue) } {\
    @{crates/svpflow1/src/analyse/gpu.rs:927:0:18}_host_buffers(queue, buffers, None);\
@{crates/svpflow2/src/core.rs:715:0:24}queue_failed() {\
            self.host_buffers.recycle(buffers);\
        }
1401,1402d
1410i\
    @{crates/svpflow-core/src/smooth_engine.rs:509:0:13}_field_16 = cfg!(all(@{crates/svpflow-host/src/context.rs:5:31:59}@{crates/svpflow2/src/reference.rs:1775:53:71}\
            && !high\
            && p@{crates/svpflow2/src/gpu/blend.rs:579:39:55}\
            && @{crates/svpflow2/src/gpu.rs:1411:24:36}\
            && p.block_w == 16\
            && p.block_h == 16\
            && p.origin_x == 0\
            && p.origin_y == 0\
@{crates/svpflow1/src/analyse/mod.rs:140:0:25}.x_ratio, 1 | 2)\
@{crates/svpflow1/src/analyse/mod.rs:140:0:25}.y_ratio, 1 | 2);\
        Self::base_variant(p, high)\
            | if cubic_field_16 {\
                CUBIC_FIELD_16_VARIANT\
            @{crates/svpflow-capi/src/host.rs:207}\
                0\
            }\
    }\
\
    fn base_@{crates/svpflow2/src/gpu.rs:1409:7:53}
1416i\
    }\
\
    fn standalone_chroma_variant(@{crates/svpflow2/src/gpu.rs:1551:8:21} @{crates/svpflow1/src/analyse/gpu.rs:1987}@{crates/svpflow2/src/gpu.rs:1409:16:53}\
        const FIELD_SAMPLING_MASK: u32 = 0xFF | (1 << 8);\
@{crates/svpflow1/src/analyse/field.rs:2087:4:25}@{crates/svpflow2/src/gpu.rs:1938:16:30}params, high);\
@{crates/svpflow-core/src/layer.rs:749:12:31}variant & !CUBIC_FIELD_16_VARIANT;\
        if (variant ^ chroma) & FIELD_SAMPLING_MASK == 0 {\
            base | (chroma & CUBIC_FIELD_16_VARIANT)\
        @{crates/svpflow-capi/src/host.rs:207}\
            base\
        }
1547i\
@{crates/svpflow2/src/blend.rs:387:0:21}fields(
1547,1548d
1551d
1553i\
@{crates/svpflow-core/src/layer.rs:688:0:23}Field<'_>,\
@{crates/svpflow2/src/reference.rs:192:0:17}ClMem; 3]> {\
        let (@{crates/svpflow2/src/gpu/blend.rs:912:62:91}= motion.grid;
1553,1560d
1562d
1569i\
                motion.key,
1569d
1572i\
                motion.vectors,
1572d
1574i\
@{crates/svpflow2/src/gpu.rs:1574:0:48}motion.cover {
1574d
1582i\
                @{crates/svpflow2/src/gpu/blend.rs:915}\
@{crates/svpflow2/src/gpu.rs:1590:0:31},\
                    @{crates/svpflow-capi/src/host.rs:766}\
                    @{crates/svpflow2/src/gpu/blend.rs:918}\
                    motion.coverage,\
                    motion.area,\
                )?;
1582d
1596i\
            @{crates/svpflow-wasm/src/smoother.rs:124}@{crates/svpflow2/src/gpu.rs:1504:18:35}, mask_mem])\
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
@{crates/svpflow2/src/gpu.rs:1596:4:32}Self::render_image_args(images) {\
            @{crates/svpflow2/src/nvof.rs:676}\
                @{crates/svpflow2/src/gpu.rs:1770}\
                    @{crates/svpflow1/src/analyse/gpu.rs:598}\
                    @{crates/svpflow-core/src/smooth.rs:2890}\
                    @{crates/svpflow2/src/gpu.rs:961}\
@{crates/svpflow-host/src/avs.rs:838:0:39}@{crates/svpflow2/src/gpu.rs:1774:36:48}\
                )\
            };\
            if resu@{crates/svpflow1/src/analyse/gpu.rs:765:14:32}\
                @{crates/svpflow-core/src/metadata.rs:307}
1596,1601d
1604i\
        @{crates/svpflow-host/src/avs.rs:508}
1604d
1664i\
@{crates/svpflow2/src/gpu.rs:1596:0:34}0, dmem), (2, s0.0), (3, s1.0)] {\
                @{crates/svpflow2/src/gpu.rs:1597}\
                    @{crates/svpflow-host/src/hardware.rs:146}\
                {\
                    @{crates/svpflow-core/src/metadata.rs:307}\
                }\
            }
1664d
1666i\
            @{crates/svpflow2/src/gpu.rs:958}\
                k,\
                RENDER_PARAMS_ARG,\
                @{crates/svpflow2/src/gpu/blend.rs:642}\
@{crates/svpflow2/src/gpu/blend.rs:643:4:33}).cast(),\
            @{crates/svpflow2/src/gpu.rs:963}
1666,1669d
1904i\
    @{crates/svpflow2/src/gpu.rs:2120}\
@{crates/svpflow-core/src/params.rs:197:4:21}queue_failed() &&@{crates/svpflow2/src/gpu.rs:376:14:56}\
            @{crates/svpflow2/src/gpu.rs:2122}\
            @{crates/svpflow-capi/src/host.rs:137}\
        }\
@{crates/svpflow2/src/gpu/cover.rs:55:4:28}dst {\
            @{crates/svpflow2/src/gpu.rs:931}\
                @{crates/svpflow1/src/analyse/gpu.rs:895}
1904,1964d
1966,2122d
2290i\
#[cfg(debug_assertions)]
2354i\
#ifndef UV_PAIR\
#define UV_PAIR 0\
@{crates/svpflow-capi/include/open_svpflow.h:9}\
@{crates/svpflow2/src/gpu.rs:2324:0:14}FIELD_16\
@{crates/svpflow2/src/gpu.rs:1360:56:70}FIELD_16 0\
@{crates/svpflow-capi/include/open_svpflow.h:9}
2409i\
@{crates/svpflow2/src/gpu.rs:1360:56:70}OUTER_WEIGHT(t) (@{crates/svpflow2/src/gpu.rs:2416:16:28}((t)*(t)) * (t))\
@{crates/svpflow2/src/gpu.rs:1360:56:70}INNER_WEIGHT(t) (@{crates/svpflow2/src/gpu.rs:2417:16:35}((t)*(t)) * (2.0f - (t)))\
\
@{crates/svpflow2/src/gpu.rs:2409:0:20}tap@{crates/svpflow2/src/gpu.rs:2409:19:61}h0, float2 h1, float2 g0) {
2409,2423d
2433i\
@{crates/svpflow2/src/gpu.rs:2409}\
    @{crates/svpflow2/src/gpu.rs:2410}\
    @{crates/svpflow2/src/gpu.rs:2411}\
    @{crates/svpflow2/src/gpu.rs:2412}\
    @{crates/svpflow2/src/gpu.rs:2413}\
@{crates/svpflow2/src/gpu.rs:2416:0:16}CUBIC_OUTER_WEIGHT(r);\
@{crates/svpflow2/src/gpu.rs:2417:0:16}CUBIC_INNER_WEIGHT(f);\
@{crates/svpflow2/src/gpu.rs:2418:0:16}CUBIC_INNER_WEIGHT(r);\
@{crates/svpflow2/src/gpu.rs:2419:0:16}CUBIC_OUTER_WEIGHT(f);\
    @{crates/svpflow2/src/gpu.rs:2420}\
    @{crates/svpflow2/src/gpu.rs:2421}\
    @{crates/svpflow2/src/gpu.rs:2422}\
    @{crates/svpflow2/src/gpu.rs:2423}\
@{crates/svpflow2/src/gpu.rs:2435:0:17}tap@{crates/svpflow2/src/gpu.rs:2435:16:31}h0, h1, g0);\
}\

2440i\
\
#if CUBIC_FIELD_16\
@{crates/svpflow-capi/include/open_svpflow.h:24}\
@{crates/svpflow2/src/gpu.rs:2422:0:13}, h1, g0;\
} RenderFieldCoords;\
\
@{crates/svpflow2/src/gpu.rs:1360:56:70}FIELD_G0(f, r) (CUBIC_OUTER_WEIGHT(r) + CUBIC_INNER_WEIGHT(f))\
@{crates/svpflow2/src/gpu.rs:1360:56:70}FIELD_G1(f, r) (CUBIC_INNER_WEIGHT(r) + CUBIC_OUTER_WEIGHT(f))\
@{crates/svpflow2/src/gpu.rs:1360:56:70}FIELD_TUPLE(f, r) (float4)( \\\
    CUBIC_INNER_WEIGHT(f) / CUBIC_FIELD_G0(f, r) - 0.5f, \\\
    CUBIC_OUTER_WEIGHT(f) / CUBIC_FIELD_G1(f, r) + 1.5f, \\\
    CUBIC_FIELD_G0(f, r), 0.0f)\
@{crates/svpflow2/src/gpu.rs:1360:56:70}FIELD_STEP(n) CUBIC_FIELD_TUPLE((n)/16.0f, (16-(n))/16.0f)\
\
static __constant@{crates/svpflow2/src/gpu.rs:2409:6:20}field_steps[16] = {\
    CUBIC_FIELD_STEP(0),  CUBIC_FIELD_STEP(1),  CUBIC_FIELD_STEP(2),  CUBIC_FIELD_STEP(3),\
    CUBIC_FIELD_STEP(4),  CUBIC_FIELD_STEP(5),  CUBIC_FIELD_STEP(6),  CUBIC_FIELD_STEP(7),\
    CUBIC_FIELD_STEP(8),  CUBIC_FIELD_STEP(9),  CUBIC_FIELD_STEP(10), CUBIC_FIELD_STEP(11),\
    CUBIC_FIELD_STEP(12), CUBIC_FIELD_STEP(13), CUBIC_FIELD_STEP(14), CUBIC_FIELD_STEP(15)\
};\
\
static inline RenderFieldCoords render_field_coords(int2 pixel@{crates/svpflow2/src/gpu.rs:2523:51:71}\
    uint2@{crates/svpflow1/src/analyse/search.cl:916:14:26}onvert_uint2(pixel) * convert_uint2((in@{crates/svpflow2/src/gpu.rs:2596:47:74}) + 8u;\
@{crates/svpflow2/src/gpu.rs:2411:0:19}convert_float2(shifted >> 4) - 1.0f;\
    float4 x = cubic_field_steps[shifted.x & 15u];\
    float4 y = cubic_field_steps[shifted.y & 15u];\
    RenderFieldCoords coords = {\
@{crates/svpflow2/src/gpu.rs:2829:0:18}.x, y.x) + index, (float2)(x.y, y.y) + index, (float2)(x.z, y.z)\
    };\
@{crates/svpflow-host/src/context.rs:255:8:21}ords;\
}\
\
@{crates/svpflow2/src/gpu.rs:2409:0:14}render_@{crates/svpflow2/src/gpu.rs:2433:14:54}RenderFieldCoords coords) {\
@{crates/svpflow2/src/gpu.rs:2435:0:17}tap@{crates/svpflow2/src/gpu.rs:2435:16:31}coords.h0, coords.h1, coords.g0);\
}\
@{crates/svpflow1/src/analyse/gpu.rs:2049}\
typedef float2 RenderFieldCoords;\
\
inline RenderFieldCoords render_field_coords(int2 pixel@{crates/svpflow2/src/gpu.rs:2523:51:71}\
    @{crates/svpflow2/src/gpu.rs:2474}\
        convert_float2(pixel * (in@{crates/svpflow2/src/gpu.rs:2596:47:74} -@{crates/svpflow2/src/gpu.rs:2525:7:19}rigin_x, p->origin_y)),\
        convert_float2((int2)(p->block_w, p->block_h)));\
}\
\
@{crates/svpflow2/src/gpu.rs:2409:0:14}render_@{crates/svpflow2/src/gpu.rs:2433:14:54}RenderFieldCoords coords) {\
    retur@{crates/svpflow-wasm/smooth.wgsl:95:1:21}, coords, CUBIC);\
}\
@{crates/svpflow-capi/include/open_svpflow.h:9}
2672i\
#if UV_PAIR\
@{crates/svpflow2/src/gpu.rs:3025}\
    @{crates/svpflow2/src/gpu.rs:3026}\
@{crates/svpflow2/src/gpu.rs:3027:0:83};\
@{crates/svpflow2/src/gpu.rs:3108:0:82};\
@{crates/svpflow-capi/include/open_svpflow.h:9}\

2677i\
#if UV_PAIR\
    ,@{crates/svpflow2/src/gpu.rs:2673:3:29}_v@{crates/svpflow2/src/gpu.rs:2673:29:47}v_@{crates/svpflow1/src/analyse/chain.cl:153:86:98}offset_x_v\
@{crates/svpflow-capi/include/open_svpflow.h:9}
2828i\
    RenderFieldCoords coords = render_field_coords(@{crates/svpflow2/src/gpu.rs:4233:23:37}&p);\
@{crates/svpflow2/src/gpu.rs:2831:0:20}render_@{crates/svpflow2/src/gpu.rs:2702:24:46}coords);
2828,2831d
2833i\
@{crates/svpflow2/src/gpu.rs:2833:0:18}render_@{crates/svpflow-wasm/smooth.wgsl:144:38:58}coords);
2833d
2836i\
#if UV_PAIR\
@{crates/svpflow2/src/gpu.rs:2715:8:25}render_@{crates/svpflow-wasm/smooth.wgsl:169:14:40}coords);\
@{crates/svpflow2/src/gpu.rs:2836:0:16}_u@{crates/svpflow2/src/gpu.rs:3266:20:78}@{crates/svpflow2/src/gpu.rs:2669:56:68}@{crates/svpflow-wasm/smooth.wgsl:175}\
    Params other = p;\
    other.offset_x = offset_x_v;\
@{crates/svpflow2/src/gpu.rs:2836:0:16}_v@{crates/svpflow2/src/gpu.rs:3266:20:56}other@{crates/svpflow2/src/gpu.rs:3795:38:59}@{crates/svpflow2/src/gpu.rs:2669:56:68}@{crates/svpflow-wasm/smooth.wgsl:175}\
@{crates/svpflow2/src/gpu.rs:2970:0:42}convert_uchar(@{crates/svpflow2/src/gpu.rs:3193:24:42}_u@{crates/svpflow2/src/gpu.rs:3267:40:54});\
@{crates/svpflow2/src/gpu.rs:2817:8:23}_v@{crates/svpflow2/src/gpu.rs:2970:15:30}v@{crates/svpflow2/src/gpu.rs:2970:29:42}convert_uchar(@{crates/svpflow2/src/gpu.rs:3193:24:42}_v, &other, 0, x, y));\
@{crates/svpflow1/src/analyse/gpu.rs:2049}
2899i\
@{crates/svpflow2/src/gpu.rs:2715:4:25}render_@{crates/svpflow-wasm/smooth.wgsl:169:14:40}coords);
2899d
2913i\
@{crates/svpflow2/src/gpu.rs:2715:4:25}render_@{crates/svpflow-wasm/smooth.wgsl:169:14:40}coords);
2913d
2973i\
@{crates/svpflow-capi/include/open_svpflow.h:9}
3025i\
@{crates/svpflow-capi/include/open_svpflow.h:9}\
\
#if (BLEND@{crates/svpflow2/src/gpu.rs:2472:12:26}) || UV_PAIR
3124i\
@{crates/svpflow-capi/include/open_svpflow.h:9}\
\
@{crates/svpflow2/src/gpu.rs:2986}@{crates/svpflow2/src/gpu.rs:2472:12:26}
$a\
\
fn chroma_pair_supported(\
    @{crates/svpflow2/src/gpu.rs:99}\
    @{crates/svpflow2/src/gpu.rs:1911:9:25}\
    @{crates/svpflow2/src/gpu.rs:1914:9:25}\
    mut @{crates/svpflow2/src/gpu.rs:1917:9:25}\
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
        && y@{crates/svpflow2/src/peel.rs:465:23:38}\
        && y@{crates/svpflow2/src/peel.rs:465:46:62}\
        && u.width == y.width / 2\
        && u.height == y.height / 2\
        && u.@{crates/svpflow2/src/gpu.rs:2588:44:57}\
        && v_offset == u.width\
        && u.@{crates/svpflow2/src/gpu.rs:2588:14:26}y.height\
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
        firs@{crates/svpflow2/src/gpu.rs:2097:39:52} = vec![1; 64];\
        firs@{crates/svpflow2/src/gpu.rs:2098:39:51} = vec![2; 48];\
        firs@{crates/svpflow2/src/gpu.rs:2099:39:52} = vec![3; 32];\
@{crates/svpflow-core/src/renderer.rs:748:8:24}r@{crates/svpflow1/src/analyse/gpu_chain.rs:1058:16:39}());\
        firs@{crates/svpflow2/src/gpu/cover.rs:172:15:27}super::HeldUpload::Probe {\
            _owner@{crates/svpflow2/src/gpu.rs:841:16:41}owner),\
        });\
@{crates/svpflow1/src/analyse/recalc.rs:208:4:22}al = (\
            first.@{crates/svpflow2/src/gpu.rs:1470:20:40},\
            first.@{crates/svpflow2/src/gpu.rs:1496:24:43},\
            first.@{crates/svpflow2/src/gpu.rs:1590:20:40},\
        );\
@{crates/svpflow2/src/gpu.rs:1621:0:18}ted = first.take_host_buffers();\
\
@{crates/svpflow-capi/src/lib.rs:612:4:27}Unit::new(null, null);\
        pool.restore(&mut next);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}nex@{crates/svpflow2/src/gpu.rs:2097:39:52}.capacity(), 0);\
@{crates/svpflow-core/src/smooth.rs:2348:8:28}td::sync::@{crates/svpflow-capi/src/host.rs:614:24:43}owner), 2);\
\
        pool.recycle(submitted);\
        pool.restore(&mut next);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}\
    @{crates/svpflow2/src/still.rs:46:0:16},\
            (\
                next.@{crates/svpflow2/src/gpu.rs:1470:20:40},\
                next.@{crates/svpflow2/src/gpu.rs:1496:24:43},\
                next.@{crates/svpflow2/src/gpu.rs:1590:20:40},\
            )\
        );\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}next.held.entri@{crates/svpflow2/src/blend.rs:552:16:29});\
@{crates/svpflow-core/src/smooth.rs:2348:8:28}td::sync::@{crates/svpflow-capi/src/host.rs:614:24:43}owner), 1);\
    }\
\
    #[test]\
    fn failed_owned_queue_drain_stays_on_cpu(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
@{crates/svpflow-host/src/hardware.rs:304:0:26}fn out_of_resources(_: super::@{crates/svpflow2/src/gpu.rs:282:58:77}super::ClInt {\
            super::@{crates/svpflow2/src/gpu.rs:1639:16:35}\
        }\
\
@{crates/svpflow2/src/gpu.rs:1317:4:22}ut gpu) =@{crates/svpflow2/src/peel.rs:468:20:37}0, 1, 8, false) else {\
@{crates/svpflow1/src/analyse/metric.rs:79:0:21}@{crates/svpflow2/src/core.rs:3623:8:25}@{crates/svpflow-capi/include/open_svpflow.h:1:8:21}REQUIRE_TEST_GPU")@{crates/svpflow-capi/src/host.rs:754:64:76}\
            @{crates/svpflow-core/src/smooth_options.rs:242}\
        };\
\
@{crates/svpflow1/src/analyse/gpu.rs:1623:4:24}gpu.units[0]@{crates/svpflow2/src/nvof.rs:420:42:59}@{crates/svpflow-capi/src/lib.rs:74:16:29}@{crates/svpflow-core/src/params.rs:266:40:52}?.queue;\
@{crates/svpflow2/src/blend.rs:791:12:37}rk();\
@{crates/svpflow2/src/gpu.rs:2102:4:22}@{crates/svpflow1/src/analyse/gpu_chain.rs:287:17:43}gpu.test_dispatch()?.core.Finish, out_of_resources);\
@{crates/svpflow1/src/analyse_filter.rs:246:0:18}pu.finish_host_queue(queue) };\
        gpu.test_dispatch()?.core.Finish = finish;\
\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}@{crates/svpflow2/src/reference.rs:237:74:92}\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}@{crates/svpflow2/src/reference.rs:1094:58:86}\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}@{crates/svpflow2/src/blend.rs:794:68:86};\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}@{crates/svpflow2/src/reference.rs:1086:59:72}gpu.mark()));\
        @{crates/svpflow2/src/blend.rs:783}\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}@{crates/svpflow2/src/reference.rs:237:74:92}\
        @{crates/svpflow-core/src/params.rs:165}\
    }\
\
    #[test]\
    fn failed_render_queue_keeps_host_buffers_until_it_drains(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        @{crates/svpflow-core/src/smooth_engine.rs:11}\
\
@{crates/svpflow-host/src/hardware.rs:304:0:26}fn out_of_host_memory(_: super::@{crates/svpflow2/src/gpu.rs:282:58:77}super::ClInt {\
            super::@{crates/svpflow2/src/gpu.rs:1178:69:90}\
        }\
\
@{crates/svpflow2/src/gpu.rs:1317:4:22}ut gpu) =@{crates/svpflow2/src/peel.rs:468:20:37}0, 1, 8, false) else {\
@{crates/svpflow1/src/analyse/metric.rs:79:0:21}@{crates/svpflow2/src/core.rs:3623:8:25}@{crates/svpflow-capi/include/open_svpflow.h:1:8:21}REQUIRE_TEST_GPU")@{crates/svpflow-capi/src/host.rs:754:64:76}\
            @{crates/svpflow-core/src/smooth_options.rs:242}\
        };\
\
@{crates/svpflow-core/src/renderer.rs:748:8:24}r@{crates/svpflow-capi/src/host.rs:664:16:28}());\
@{crates/svpflow2/src/gpu.rs:2102:4:22}@{crates/svpflow1/src/analyse/gpu_chain.rs:287:17:43}gpu.test_dispatch()?.core.Finish, out_of_host_memory);\
        {\
@{crates/svpflow2/src/gpu/blend.rs:862:0:27}gpu.units[0]@{crates/svpflow2/src/nvof.rs:420:42:59}@{crates/svpflow-capi/src/lib.rs:74:16:29}@{crates/svpflow-core/src/params.rs:266:40:52}?;\
@{crates/svpflow2/src/gpu/cover.rs:172:0:27}super::HeldUpload::Probe {\
                _owner@{crates/svpflow-capi/src/host.rs:668:16:30}owner),\
            });\
            gpu.finish_render_queue(&mut unit);\
        }\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-capi/src/host.rs:614:24:43}owner), 2);\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}@{crates/svpflow2/src/reference.rs:237:74:92}\
        gpu.test_dispatch()?.core.Finish = finish;\
        drop(gpu);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}@{crates/svpflow-capi/src/host.rs:614:24:43}owner), 1);\
        @{crates/svpflow-core/src/params.rs:165}\
    }\
\
    #[test]\
@{crates/svpflow-wasm/src/lib.rs:846:0:15}mages_skip_the_params_argument() {\
@{crates/svpflow2/src/gpu.rs:1299:4:20}@{crates/svpflow-capi/src/host.rs:810:20:48}8];\
@{crates/svpflow-core/src/smooth.rs:202:0:23}[4, 5, 6@{crates/svpflow-core/src/smooth.rs:3394:56:74}];\
        for count in [3, 4, 7, 8] {\
@{crates/svpflow2/src/gpu/blend.rs:1225:4:25}: Vec<_> =@{crates/svpflow2/src/peel.rs:468:20:33}render_image_args(&images[..count])\
                .map(|(index, _)| index)\
                @{crates/svpflow-capi/src/host.rs:219}\
@{crates/svpflow-core/src/smooth.rs:2348:4:28}lots, expe@{crates/svpflow-host/src/alloc.rs:162:24:37});\
        }\
    }\
\
@{crates/svpflow-core/src/renderer.rs:1656:0:20}@{crates/svpflow2/src/gpu/blend.rs:244:39:63}\
        let y = @{crates/svpflow2/src/core.rs:3651:20:34}\
@{crates/svpflow2/src/core.rs:3652:0:21}: 23,\
            width: 640,\
            height: 360,\
@{crates/svpflow2/src/core.rs:3655:0:21}1,\
@{crates/svpflow2/src/core.rs:3656:0:21}1,\
            pel: 4,\
@{crates/svpflow-core/src/renderer.rs:270:0:21}16,\
@{crates/svpflow-core/src/renderer.rs:271:0:21}16,\
@{crates/svpflow-core/src/renderer.rs:272:0:22}0,\
@{crates/svpflow-core/src/renderer.rs:273:0:22}0,\
            phase: 128,\
@{crates/svpflow2/src/core.rs:3663:0:21}0,\
@{crates/svpflow2/src/core.rs:3664:0:25}1,\
            cubic: 1,\
            @{crates/svpflow2/src/core.rs:3666}\
@{crates/svpflow2/src/core.rs:3667:0:20}: 0,\
@{crates/svpflow2/src/core.rs:3668:0:20}: 0,\
@{crates/svpflow2/src/core.rs:3669:0:25}5,\
            @{crates/svpflow2/src/core.rs:3670}\
        };\
        let u = @{crates/svpflow2/src/core.rs:3651:20:34}\
            width: y.width / 2,\
            height: y@{crates/svpflow2/src/core.rs:1781:39:51}\
@{crates/svpflow2/src/core.rs:3655:0:21}2,\
@{crates/svpflow2/src/core.rs:3656:0:21}2,\
@{crates/svpflow2/src/core.rs:3664:0:25}0,\
@{crates/svpflow2/src/core.rs:3668:0:20}: y.height,\
            ..y\
        };\
        let v = @{crates/svpflow2/src/core.rs:3651:20:34}\
@{crates/svpflow2/src/core.rs:3667:0:20}: u.width,\
            ..u\
        };\
@{crates/svpflow2/src/core.rs:1336:0:17}\
    }\
\
    #[test]\
    fn cubic_@{crates/svpflow-core/src/renderer.rs:887:7:20}s_a_variant_for_sixteen_pixel_fields() {\
@{crates/svpflow-wasm/src/smoother.rs:105:0:24}@{crates/svpflow2/src/core.rs:3650:24:37});\
@{crates/svpflow1/src/analyse/gpu.rs:722:0:16}ialized = cfg!(all(@{crates/svpflow-host/src/context.rs:5:31:59}@{crates/svpflow2/src/reference.rs:1775:53:71};\
\
@{crates/svpflow-core/src/smooth.rs:1025:4:26}y, u, v] {\
@{crates/svpflow2/src/gpu/blend.rs:791:0:26}@{crates/svpflow2/src/blend.rs:791:39:51}variant(&plane, false);\
            for generic in [\
                @{crates/svpflow2/src/core.rs:3651:20:34}\
    @{crates/svpflow-core/src/renderer.rs:1671:0:25}8,\
                    ..plane\
                },\
                @{crates/svpflow2/src/core.rs:3651:20:34}\
    @{crates/svpflow-core/src/renderer.rs:1672:0:25}8,\
                    ..plane\
                },\
                @{crates/svpflow2/src/core.rs:3651:20:34}\
    @{crates/svpflow-core/src/smooth.rs:943:0:26}1,\
                    ..plane\
                },\
                @{crates/svpflow2/src/core.rs:3651:20:34}\
@{crates/svpflow1/src/analyse/field.rs:988:0:30}1,\
                    ..plane\
                },\
                @{crates/svpflow2/src/core.rs:3651:20:34}\
        @{crates/svpflow2/src/core.rs:3655:0:21}4,\
                    ..plane\
                },\
                @{crates/svpflow2/src/core.rs:3651:20:34}\
        @{crates/svpflow2/src/core.rs:3656:0:21}4,\
                    ..plane\
                },\
            ] {\
@{crates/svpflow-core/src/smooth.rs:2348:0:27}\
                    variant !=@{crates/svpflow2/src/peel.rs:468:20:33}variant(&generic, false),\
                    specialized,\
                    "{plane:?} versus {generic:?}",\
                );\
            }\
        }\
\
@{crates/svpflow-core/src/smooth.rs:1025:4:26}\
            @{crates/svpflow2/src/core.rs:3651:20:34}@{crates/svpflow-core/src/smooth_engine.rs:464:7:19}22, ..y },\
            @{crates/svpflow2/src/core.rs:3651:20:34} cubic: 0, ..y },\
        ] {\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}\
               @{crates/svpflow2/src/peel.rs:468:20:33}variant(&plane, false),\
               @{crates/svpflow2/src/peel.rs:468:20:33}variant(\
                   @{crates/svpflow2/src/gpu.rs:1552:11:25} {\
        @{crates/svpflow-core/src/smooth.rs:943:0:26}1,\
                        ..plane\
                    },\
                    @{crates/svpflow-core/src/params.rs:336}\
                ),\
            );\
        }\
\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}\
           @{crates/svpflow2/src/peel.rs:468:20:33}variant(&y, true),\
           @{crates/svpflow2/src/peel.rs:468:20:33}variant(&@{crates/svpflow2/src/core.rs:3651:20:34} origin_x: 1, ..y }, true),\
        );\
    }\
\
    #[test]\
    fn standalone_chroma_respects_the_shared_render_variant() {\
@{crates/svpflow-wasm/src/smoother.rs:105:0:19}_] =@{crates/svpflow-core/src/renderer.rs:1656:6:20});\
@{crates/svpflow2/src/gpu/blend.rs:791:4:26}@{crates/svpflow2/src/blend.rs:791:39:51}variant(&y, false);\
    @{crates/svpflow2/src/filter.rs:374:0:13}ic =@{crates/svpflow2/src/peel.rs:468:20:33}variant(&@{crates/svpflow2/src/core.rs:3651:20:34} block_w: 8, ..y }, false);\
        let unsupported_ratio = @{crates/svpflow2/src/core.rs:3651:20:34} x_ratio: 4, ..u };\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}\
           @{crates/svpflow2/src/peel.rs:468:20:33}standalone_chroma_variant(variant, &unsupported_ratio, false),\
            generic,\
        );\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}\
           @{crates/svpflow2/src/peel.rs:468:20:33}standalone_chroma_variant(generic, &u, false),\
            @{crates/svpflow2/src/gpu/blend.rs:893}\
        );\
\
        for luma in [\
            @{crates/svpflow2/src/core.rs:3651:20:34}@{crates/svpflow-core/src/smooth_engine.rs:464:7:19}22, ..y },\
            @{crates/svpflow2/src/core.rs:3651:20:34} cubic: 0, ..y },\
        ] {\
@{crates/svpflow2/src/gpu/blend.rs:791:0:26}@{crates/svpflow2/src/blend.rs:791:39:51}variant(&luma, false);\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}\
               @{crates/svpflow2/src/peel.rs:468:20:33}standalone_chroma_variant(variant, &u, false),\
                @{crates/svpflow2/src/gpu/blend.rs:893}\
            );\
        }\
    }\
\
    #[test]\
@{crates/svpflow1/src/analyse/field.rs:1707:0:14}pair_accepts_matching_eight_bit_420_planes() {\
@{crates/svpflow-wasm/src/smoother.rs:105:0:24}@{crates/svpflow2/src/core.rs:3650:24:37});\
@{crates/svpflow-core/src/smooth.rs:3044:4:21}hroma_pair_supported(8, y, u, v));\
        let y = @{crates/svpflow2/src/core.rs:3651:20:34}\
@{crates/svpflow2/src/core.rs:3664:0:25}0,\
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
@{crates/svpflow-wasm/src/smoother.rs:105:0:24}@{crates/svpflow2/src/core.rs:3650:24:37});\
        for depth in [10, 16] {\
@{crates/svpflow-core/src/smooth.rs:3044:0:20}!chroma_pair_supported(depth, y, u, v));\
        }\
        for (@{crates/svpflow2/src/gpu.rs:2388:34:50}) in [(1, 1), (2, 1)] {\
            let u = @{crates/svpflow2/src/core.rs:3651:20:34}\
                width: y@{crates/svpflow-core/src/renderer.rs:268:30:47}\
                height: y@{crates/svpflow-core/src/renderer.rs:269:31:49}\
                x_ratio,\
                y_ratio,\
                ..u\
            };\
            let v = @{crates/svpflow2/src/core.rs:3651:20:34}\
    @{crates/svpflow2/src/core.rs:3667:0:20}: u.width,\
                ..u\
            };\
@{crates/svpflow-core/src/smooth.rs:3044:0:20}!chroma_pair_supported(8, y, u, v));\
        }\
    }\
\
    #[test]\
@{crates/svpflow1/src/analyse/field.rs:1707:0:14}pair_rejects_mismatched_chroma_parameters() {\
@{crates/svpflow-wasm/src/smoother.rs:105:0:24}@{crates/svpflow2/src/core.rs:3650:24:37});\
        for changed in [\
            @{crates/svpflow2/src/core.rs:3651:20:34}\
                width: v.width - 1,\
                ..v\
            },\
            @{crates/svpflow2/src/core.rs:3651:20:34}\
                height: v.height - 1,\
                ..v\
            },\
            @{crates/svpflow2/src/core.rs:3651:20:34}\
                phase: v.phase + 1,\
                ..v\
            },\
            @{crates/svpflow2/src/core.rs:3651:20:34}\
    @{crates/svpflow2/src/core.rs:3668:0:20}: v.offset_y + 1,\
                ..v\
            },\
            @{crates/svpflow2/src/core.rs:3651:20:34}@{crates/svpflow-core/src/smooth_engine.rs:478:7:19}1, ..v },\
            @{crates/svpflow2/src/core.rs:3651:20:34}\
    @{crates/svpflow2/src/core.rs:3669:0:25}375,\
                ..v\
            },\
        ] {\
@{crates/svpflow-core/src/smooth.rs:3044:0:20}!chroma_pair_supported(8, y, u, changed));\
        }\
    }\
\
    #[test]\
@{crates/svpflow1/src/analyse/field.rs:1707:0:14}pair_rejects_incompatible_luma_sampling_and_masks() {\
@{crates/svpflow-wasm/src/smoother.rs:105:0:24}@{crates/svpflow2/src/core.rs:3650:24:37});\
        for changed in [\
            @{crates/svpflow2/src/core.rs:3651:20:34}@{crates/svpflow-core/src/smooth_engine.rs:464:7:19}21, ..y },\
            @{crates/svpflow2/src/core.rs:3651:20:34} cubic: 0, ..y },\
            @{crates/svpflow2/src/core.rs:3651:20:34}@{crates/svpflow-core/src/smooth_engine.rs:478:7:19}1, ..y },\
            @{crates/svpflow2/src/core.rs:3651:20:34} dither: 1, ..y },\
            @{crates/svpflow2/src/core.rs:3651:20:34} has_sad: 1, ..y },\
        ] {\
@{crates/svpflow-core/src/smooth.rs:3044:0:20}!chroma_pair_supported(8, changed, u, v));\
        }\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!chroma_pair_supported(\
            8,\
            y,\
            @{crates/svpflow2/src/core.rs:3651:20:34} has_sad: 1, ..u },\
            @{crates/svpflow2/src/core.rs:3651:20:34} has_sad: 1, ..v },\
        ));\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!chroma_pair_supported(\
            8,\
            y,\
            @{crates/svpflow2/src/core.rs:3651:20:34}\
    @{crates/svpflow2/src/core.rs:3664:0:25}1,\
                ..u\
            },\
            @{crates/svpflow2/src/core.rs:3651:20:34}\
    @{crates/svpflow2/src/core.rs:3664:0:25}1,\
                ..v\
            },\
        ));\
    }\
\
    #[test]\
@{crates/svpflow1/src/analyse/field.rs:1707:0:14}pair_rejects_wrong_offsets_and_odd_luma_@{crates/svpflow2/src/core.rs:528:55:67} {\
@{crates/svpflow-wasm/src/smoother.rs:105:0:24}@{crates/svpflow2/src/core.rs:3650:24:37});\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!chroma_pair_supported(\
            8,\
            y,\
            u,\
            @{crates/svpflow2/src/core.rs:3651:20:34} offset_x: 0, ..v }\
        ));\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!chroma_pair_supported(\
            8,\
            y,\
            u,\
            @{crates/svpflow2/src/core.rs:3651:20:34}\
    @{crates/svpflow2/src/core.rs:3667:0:20}: v@{crates/svpflow2/src/gpu.rs:3315:56:68}1,\
                ..v\
            }\
        ));\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!chroma_pair_supported(\
            8,\
            y,\
            @{crates/svpflow2/src/core.rs:3651:20:34} offset_x: 1, ..u },\
            v\
        ));\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!chroma_pair_supported(\
            8,\
            @{crates/svpflow2/src/core.rs:3651:20:34}\
                width: y.width + 1,\
                ..y\
            },\
            u,\
            v\
        ));\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}!chroma_pair_supported(\
            8,\
            @{crates/svpflow2/src/core.rs:3651:20:34}\
                height: y.height + 1,\
                ..y\
            },\
            u,\
            v\
        ));\
    }\
}
