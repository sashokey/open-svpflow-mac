9i\
    CL_DEVICE_TYPE_GPU, @{crates/svpflow-host/src/opencl.rs:30:10:43}@{crates/svpflow2/src/gpu.rs:9:22:46}\
    @{crates/svpflow2/src/gpu.rs:9:47:91}
9d
27i\
    Retain@{crates/svpflow2/src/gpu.rs:27:11:35}
50i\
            Retain@{crates/svpflow2/src/gpu.rs:50:19:59}tainCommandQueue\\0")? },
59i\
mod render;\
#[cfg(all(test, target_os = "macos"))]\
mod render_tests;
67i\
pub(crate) use render::{MotionField, RenderFrame};
76i\
const CL_EXEC_STATUS_ERROR_FOR_EVENTS_IN_WAIT_LIST: ClInt = -14;\
\
#[cfg(debug_assertions)]
96i\
    #[cfg(debug_assertions)]
126i\
    host_buffers: HostBufferPool,\
    deferred_buffer@{crates/svpflow2/src/gpu.rs:123:14:38}DeferredBuffers>>,
129i\
}\
\
struct DeferredBuffers {\
    @{crates/svpflow2/src/gpu.rs:144}\
    data: Box<(HostBuffers, Option<@{crates/svpflow2/src/gpu.rs:63:8:20}Uploads>)>,
140i\
\
struct DeviceQueues {\
    @{crates/svpflow2/src/gpu.rs:100}\
    @{crates/svpflow2/src/gpu.rs:102}\
}
246d
255i\
    held: HeldUploads,
255d
280i\
enum HeldUpload {\
    Vectors { _data: Vec<i16> },\
    Table { _data: Vec<u8> },\
    #[cfg(test)]\
    Probe { _owner@{crates/svpflow2/src/gpu.rs:154:8:25}()> },\
}\
\
impl From<Box<Vec<i16>>> for HeldUpload {\
    fn from(vectors: Box<Vec<i16>@{crates/svpflow1/src/analyse/mod.rs:195:60:72}\
        Self::Vectors { _data: *vectors }\
    }\
}\
\
impl From<Box<Vec<u8>>> for HeldUpload {\
    fn from(table: Box@{crates/svpflow-capi/src/lib.rs:45:29:43}@{crates/svpflow-capi/src/host.rs:216}\
        Self::Table { _data: *table }\
    }\
}\
\
@{crates/svpflow-capi/src/host.rs:259}\
struct HeldUploads {\
   @{crates/svpflow2/src/blend.rs:399:11:25}HeldUpload>,\
}\
\
impl HeldUploads {\
    fn push@{crates/svpflow1/src/analyse/gpu_chain.rs:140:37:51}load: impl Into<HeldUpload>) {\
@{crates/svpflow2/src/gpu.rs:236:8:25}ies.push(upload.into());\
    }\
\
    fn clea@{crates/svpflow-core/src/params.rs:225:16:29}{\
@{crates/svpflow2/src/gpu.rs:236:8:25}ies.clear();\
    }\
}\
\
type HostBuffers = (HeldUploads, @{crates/svpflow2/src/core.rs:2975:64:82}, Vec<u8>);\
\
struct HostBufferPool {\
    available: std::sync::Mutex<Vec<HostBuffers>>,\
    limit: usize,\
}\
\
impl HostBufferPool {\
    fn new(limit: usize) -> Self {\
        @{crates/svpflow2/src/gpu.rs:282}\
            availabl@{crates/svpflow2/src/filter.rs:429:17:54}\
            @{crates/svpflow2/src/peel.rs:339}\
        }\
    }\
\
    fn restore(&self, unit: &mut Unit) {\
        if let Some(buffers) = self.available@{crates/svpflow2/src/gpu/blend.rs:254:44:90}\
            (unit.held, unit.packed_base, unit.packed_ext, unit.packed_mask) = buffers;\
        }\
    }\
\
    fn recycle(&self, mut buffers: HostBuffers) {\
        buffers.0.clear();\
        if let Ok(mut pool) = self.available.lock()\
            && pool.len() < self.limit\
        {\
            pool.push(buffers);\
        }\
    }\
\
    fn clear(&self) {\
        if let Ok(mut pool) = self.available.lock() {\
            @{crates/svpflow2/src/core.rs:180}\
        }\
    }\
}\

281s~^(.{11}).{18}(.{54})$~\1\2~
283d
292i\
            held: HeldUpload@{crates/svpflow2/src/gpu/blend.rs:918:27:40}
292d
297i\
    }\
\
    fn take_host_buffers(&mut self) -> HostBuffers {\
        (\
            std::mem::take(&mut self.held),\
            std::mem::take(&mut self.packed_base),\
            std::mem::take(&mut self.packed_ext),\
            std::mem::take(&mut self.packed_mask),\
        )
331i\
    queue_failed: bool,
338i\
    queue_fail@{crates/svpflow2/src/gpu.rs:336:10:44}
353i\
const UV_PAIR_VARIANT: u32 = 1 << 23;\
const CUBIC_FIELD_16_VARIANT: u32 = 1 << 24;\
const RENDER_PARAMS_ARG: ClUint = 7;
360i\
            let deferred = self\
                .deferred_buffers\
                .get_mut()\
                @{crates/svpflow2/src/gpu.rs:1225}\
            for DeferredBuffers { queue, data } in deferred.drain(..) {\
                if (self.cl.Finish)(queue) != CL_SUCCESS {\
                    std::mem::forget(data);\
                }\
                @{crates/svpflow2/src/gpu/blend.rs:268}\
            }
444d
517i\
            if let Some(shared) = @{crates/svpflow2/src/gpu.rs:521:18:55} {\
                return unsafe { Self::on_device(cl, device, shared, num_units, depth, linear) };\
            }\
        }\
        @{crates/svpflow2/src/gpu.rs:711}\
    }\
\
@{crates/svpflow2/src/gpu.rs:1078:0:21}@{crates/svpflow2/src/gpu.rs:600:16:28}(\
        @{crates/svpflow-host/src/context.rs:360}\
        @{crates/svpflow1/src/analyse/gpu_chain.rs:214}\
        @{crates/svpflow2/src/gpu.rs:92}\
@{crates/svpflow2/src/gpu.rs:1321:0:17}@{crates/svpflow2/src/gpu.rs:1359:68:82} {\
        let Shared { context, program, .. } = *shared;\
@{crates/svpflow2/src/gpu.rs:2002:4:27}status = 0;\
        @{crates/svpflow1/src/analyse/gpu.rs:597}\
@{crates/svpflow2/src/gpu.rs:563:4:54}linear_luma@{crates/svpflow2/src/gpu/blend.rs:260:67:95}status) };\
@{crates/svpflow2/src/gpu.rs:893:8:29}status = 0;\
        @{crates/svpflow2/src/gpu.rs:606}\
@{crates/svpflow2/src/gpu.rs:607:8:92}opy_status)\
        };\
@{crates/svpflow2/src/gpu.rs:609:8:31}opy_@{crates/svpflow1/src/analyse/gpu.rs:477:11:33}\
            @{crates/svpflow-capi/src/host.rs:119}\
        @{crates/svpflow2/src/gpu.rs:1416}\
            @{crates/svpflow2/src/gpu.rs:567}\
        };\
@{crates/svpflow-capi/src/host.rs:513:0:21}_status = 0;\
@{crates/svpflow1/src/analyse/gpu.rs:535:8:90}queue_status) };\
@{crates/svpflow2/src/gpu/blend.rs:263:4:22}@{crates/svpflow1/src/analyse/gpu_chain.rs:1038:15:35}\
           @{crates/svpflow2/src/gpu.rs:1747:40:60}\
            || queue_@{crates/svpflow1/src/analyse/gpu_chain.rs:1038:15:35}\
           @{crates/svpflow2/src/gpu.rs:615:78:97}\
        {\
            @{crates/svpflow2/src/gpu.rs:545}\
                @{crates/svpflow2/src/gpu.rs:403}\
                    @{crates/svpflow2/src/gpu.rs:547}\
                }\
                @{crates/svpflow2/src/gpu.rs:620}\
                    @{crates/svpflow2/src/gpu.rs:621}\
                }\
                @{crates/svpflow2/src/gpu.rs:623}\
                    @{crates/svpflow2/src/gpu.rs:550}\
                }\
            }\
            @{crates/svpflow2/src/gpu.rs:823}\
        }\
        Some@{crates/svpflow2/src/gpu.rs:595:64:81}\
            @{crates/svpflow1/src/analyse/gpu.rs:606}\
            @{crates/svpflow2/src/gpu.rs:631}\
            @{crates/svpflow2/src/gpu.rs:632}\
        })\
    }\
\
@{crates/svpflow2/src/gpu.rs:1078:0:21}queues(\
        @{crates/svpflow-host/src/context.rs:360}\
        @{crates/svpflow2/src/gpu.rs:92}\
        @{crates/svpflow1/src/analyse/gpu_chain.rs:214}\
        target@{crates/svpflow-host/src/hardware.rs:22:15:29}\
       @{crates/svpflow2/src/gpu.rs:600:15:29}: usize,\
@{crates/svpflow-core/src/renderer.rs:700:0:16}DeviceQueue@{crates/svpflow-wasm/src/lib.rs:563:60:72}\
@{crates/svpflow1/src/analyse/gpu.rs:509:4:27}hared.context;\
        @{crates/svpflow2/src/gpu.rs:529}\
        @{crates/svpflow2/src/gpu.rs:530}\
            let mut errs = [0; 2];\
            @{crates/svpflow1/src/analyse/gpu.rs:535:16:93}s[0]) };\
            @{crates/svpflow2/src/gpu.rs:536:16:94}1]) };\
            if errs == [CL_SUCCESS; 2] && !queue.is_null() && !xfer.is_null() {\
                @{crates/svpflow2/src/gpu.rs:542:20:63}queue, xfer)));
517,522d
524i\
            }\
            @{crates/svpflow2/src/gpu.rs:545}\
                @{crates/svpflow2/src/gpu.rs:549}\
                    @{crates/svpflow2/src/gpu.rs:550}\
                }\
            }\
        }\
        @{crates/svpflow2/src/gpu.rs:554}\
            @{crates/svpflow2/src/gpu.rs:555}\
        }\
@{crates/svpflow2/src/gpu.rs:595:4:38}@{crates/svpflow1/src/analyse/gpu.rs:533:28:48}@{crates/svpflow-host/src/hardware.rs:119:12:24});\
@{crates/svpflow1/src/analyse/gpu.rs:534:4:25}@{crates/svpflow-host/src/hardware.rs:119:12:24} {\
@{crates/svpflow-core/src/renderer.rs:2243:0:22}esourc@{crates/svpflow2/src/gpu/blend.rs:460:24:40}Self::create_@{crates/svpflow2/src/gpu.rs:600:16:28}(cl, shared@{crates/svpflow2/src/gpu/vram.rs:59:52:64} @{crates/svpflow-capi/src/host.rs:249}\
                @{crates/svpflow2/src/gpu.rs:627}
525i\
@{crates/svpflow2/src/gpu.rs:629:4:59}resources));\
        }\
@{crates/svpflow1/src/analyse/gpu.rs:1209:4:20}_re@{crates/svpflow2/src/gpu/blend.rs:554:16:36}\
            @{crates/svpflow2/src/gpu.rs:545}\
                @{crates/svpflow2/src/gpu.rs:585}\
                    @{crates/svpflow2/src/gpu.rs:586}\
                        @{crates/svpflow2/src/gpu.rs:588}\
                        @{crates/svpflow2/src/gpu.rs:589}
525,550d
554i\
            @{crates/svpflow2/src/gpu.rs:593}\
        }\
        Ok(DeviceQueues { units,@{crates/svpflow2/src/gpu.rs:595:19:36}})\
    }\
\
    unsafe fn on_device(\
        @{crates/svpflow2/src/gpu.rs:90}\
        @{crates/svpflow2/src/gpu.rs:92}\
        shared: &'static Shared,\
        @{crates/svpflow2/src/gpu.rs:471}\
        @{crates/svpflow2/src/gpu.rs:472}\
        @{crates/svpflow2/src/gpu.rs:473}\
    @{crates/svpflow2/src/gpu.rs:474}\
        let &Shared {\
            @{crates/svpflow2/src/gpu.rs:518}\
            @{crates/svpflow2/src/gpu.rs:519}\
            @{crates/svpflow2/src/gpu.rs:520}\
        } = shared;\
        @{crates/svpflow2/src/gpu.rs:525}\
        @{crates/svpflow2/src/gpu.rs:526}\
        @{crates/svpflow2/src/gpu.rs:527}\
        @{crates/svpflow2/src/gpu.rs:600}\
        let DeviceQueues { units,@{crates/svpflow2/src/gpu.rs:595:19:36}} = unsafe {\
            Self::create_queues@{crates/svpflow2/src/gpu.rs:639:48:62}shared,@{crates/svpflow2/src/gpu.rs:527:15:28},@{crates/svpflow2/src/gpu.rs:600:15:29})\
        }?;\
        #[cfg(debug_assertions)]\
        @{crates/svpflow2/src/gpu.rs:635}\
        @{crates/svpflow2/src/gpu.rs:636}\
        @{crates/svpflow2/src/gpu.rs:637}\
        @{crates/svpflow2/src/gpu.rs:638}\
        @{crates/svpflow2/src/gpu.rs:639}\
        @{crates/svpflow2/src/gpu.rs:640}\
        @{crates/svpflow2/src/gpu.rs:641}\
        @{crates/svpflow2/src/gpu.rs:642}\
            @{crates/svpflow2/src/gpu.rs:561}\
            @{crates/svpflow2/src/gpu.rs:644}\
                @{crates/svpflow2/src/gpu.rs:645}\
            };\
            @{crates/svpflow2/src/gpu.rs:647}\
                @{crates/svpflow2/src/gpu.rs:648}\
                @{crates/svpflow2/src/gpu.rs:649}\
            @{crates/svpflow2/src/gpu.rs:566}\
                @{crates/svpflow2/src/gpu.rs:651}
554,555d
557i\
        };\
        @{crates/svpflow2/src/gpu.rs:654}\
        let max_readbacks = 2 * units.len();\
        @{crates/svpflow2/src/gpu.rs:655:12:66}max_readbacks));\
        @{crates/svpflow2/src/gpu.rs:41}\
            cl,\
            @{crates/svpflow2/src/gpu.rs:518}\
            @{crates/svpflow2/src/gpu.rs:659}\
            @{crates/svpflow2/src/gpu.rs:660}\
            @{crates/svpflow2/src/gpu.rs:519}\
            @{crates/svpflow2/src/gpu.rs:662}\
            @{crates/svpflow2/src/gpu.rs:663}\
            @{crates/svpflow2/src/gpu.rs:664}\
            #[cfg(debug_assertions)]\
            @{crates/svpflow2/src/gpu.rs:665}\
            @{crates/svpflow2/src/gpu.rs:666}\
            @{crates/svpflow2/src/gpu.rs:667}\
            @{crates/svpflow2/src/gpu.rs:668}\
            @{crates/svpflow2/src/gpu.rs:669}\
            @{crates/svpflow2/src/gpu.rs:670}\
            @{crates/svpflow2/src/gpu.rs:671}\
            @{crates/svpflow2/src/gpu.rs:672}\
            @{crates/svpflow2/src/gpu.rs:673}\
            @{crates/svpflow2/src/gpu.rs:674}\
            @{crates/svpflow2/src/gpu.rs:675}\
            @{crates/svpflow2/src/gpu.rs:676}\
            @{crates/svpflow2/src/gpu.rs:677}\
            @{crates/svpflow2/src/gpu.rs:678}\
            @{crates/svpflow2/src/gpu.rs:679}\
            @{crates/svpflow2/src/gpu.rs:680}\
            @{crates/svpflow2/src/gpu.rs:681}\
                @{crates/svpflow2/src/gpu.rs:682}\
                @{crates/svpflow2/src/gpu.rs:683}\
                @{crates/svpflow2/src/gpu.rs:684}\
                @{crates/svpflow2/src/gpu.rs:685}\
            }),\
            @{crates/svpflow2/src/gpu.rs:687}\
            @{crates/svpflow2/src/gpu.rs:688}\
            @{crates/svpflow2/src/gpu.rs:689}\
            @{crates/svpflow2/src/gpu.rs:690}\
            @{crates/svpflow2/src/gpu.rs:691}\
            @{crates/svpflow2/src/gpu.rs:692}\
            @{crates/svpflow2/src/gpu.rs:693}\
            @{crates/svpflow2/src/gpu.rs:694}\
            @{crates/svpflow2/src/gpu.rs:695}\
            host_buffers: HostBufferPool::new(max_readbacks),\
            deferred_buffer@{crates/svpflow2/src/filter.rs:435:20:57}\
            @{crates/svpflow2/src/gpu.rs:696}\
                @{crates/svpflow2/src/gpu.rs:697}\
                @{crates/svpflow2/src/gpu.rs:698}\
                @{crates/svpflow2/src/gpu.rs:699}\
                @{crates/svpflow2/src/gpu.rs:700}\
                queue_fail@{crates/svpflow2/src/gpu.rs:699:26:72}\
                @{crates/svpflow2/src/gpu.rs:701}\
                    @{crates/svpflow2/src/gpu.rs:702}\
                    @{crates/svpflow2/src/gpu.rs:703}\
                    @{crates/svpflow2/src/gpu.rs:704}
557,685d
687i\
            },\
            @{crates/svpflow2/src/gpu.rs:707}\
            @{crates/svpflow2/src/gpu.rs:708}\
        })
687,711d
718i\
    #[cfg(debug_assertions)]
742i\
struct HostTransfers<'a> {\
    gpu: &'a GpuContext,\
    @{crates/svpflow2/src/gpu.rs:319}\
    events: [ClEvent; 3],\
}\
\
impl<'a> HostTransfers<'a> {\
    fn new(gpu: &'a GpuContext, queue: ClCommandQueue) -> Self {\
        @{crates/svpflow2/src/gpu.rs:282}\
            @{crates/svpflow2/src/peel.rs:848}\
            @{crates/svpflow2/src/gpu.rs:632}\
            events: [std::ptr::null_mut(); 3],\
        }\
    }\
\
    fn wait(&mut self) -> bool {\
        let count = self.events.iter().take_while(|event| !event.is_null()).count();\
        @{crates/svpflow-core/src/metadata.rs:392}\
            @{crates/svpflow2/src/gpu.rs:1227}\
        }\
        let events = &mut self.events[..count];\
        @{crates/svpflow1/src/analyse/gpu.rs:1172}\
@{crates/svpflow2/src/gpu/blend.rs:836:4:20}leted =@{crates/svpflow2/src/gpu.rs:1677:15:33}count).is_ok_and(|cou@{crates/svpflow2/src/filter.rs:915:28:40}\
            gpu.note(@{crates/svpflow1/src/analyse/gpu.rs:395:16:39}count, events.as_ptr()@{crates/svpflow2/src/gpu.rs:940:32:48}\
        });\
    @{crates/svpflow1/src/super_build.rs:325:0:12}leted {\
            unsafe { gpu.settle_host_transfers(self.queue, events) };\
        }\
        for event in events {\
            unsafe { (gpu.cl.ReleaseEvent)(std::mem::replace(event, std::ptr::null_mut())) };\
        }\
        completed\
    }\
}\
\
impl Drop for HostTransfers<'_> {\
    @{crates/svpflow2/src/gpu.rs:747}\
        @{crates/svpflow-capi/src/host.rs:926}\
    }\
}\

763i\
        if self.queue_failed() {\
            @{crates/svpflow2/src/gpu.rs:823}\
        }
804s~^(.{43}).{5}(.{8})$~\1try\2~
829i\
        if self.queue_failed() {\
            @{crates/svpflow2/src/gpu.rs:823}\
        }
840i\
            if self.queue_failed() {\
                @{crates/svpflow2/src/gpu.rs:823}\
            }
973i\
        let queue = resources.queue;\
        let mut writes = HostTransfers::new(self, queue);
973d
975i\
            for (index, (plane, (x, y))) in planes\
                @{crates/svpflow2/src/gpu.rs:2059}\
                .zip([(0, 0), (0, height), (planes[1].width, height)])\
                @{crates/svpflow2/src/gpu.rs:2060}\
            {\
                @{crates/svpflow2/src/gpu.rs:488}\
                    self.enqueue_plane_at(queue, packed, plane, x, y, &raw mut writes.events[index])\
                }\
                @{crates/svpflow2/src/core.rs:1142}\
                {\
                    entry.pool_cap = 0;\
                    @{crates/svpflow2/src/gpu.rs:1006}\
                }
975,985d
1003i\
                    entry.pool_cap = 0;
1003,1005d
1010s~^(.{20}).{10}(.{6})$~\1\2~
1020s~^(.{23})(.{16}).{10}(.{5})(.{15})$~\1self.note(\2\3)\4~
1022i\
                    entry.pool_cap = 0;
1022,1024d
1028i\
        }\
        if !writes.wait() {\
            entry.pool_cap = 0;\
            @{crates/svpflow2/src/gpu.rs:1025}
1028,1035d
1144i\
            queue_failed: self.queue_failed(),
1148i\
        self.queue_failed() || @{crates/svpflow2/src/gpu.rs:1148:8:68}\
    }\
\
    fn queue_failed(&self) -> bool {\
        @{crates/svpflow2/src/gpu.rs:1168}\
            .queue_failed\
            @{crates/svpflow2/src/gpu.rs:1181}
1148d
1152s~^(.{10})(.{21})$~\1 self.queue_failed() ||\2~
1166i\
        @{crates/svpflow2/src/gpu.rs:1166:8:64}&& !self.queue_failed() {
1166d
1174i\
            #[cfg(debug_assertions)]
1218i\
        if self.queue_failed() {\
            return !mark.queue_failed;\
        }
1242i\
            #[cfg(debug_assertions)]
1254i\
        self.host_buffers.clear();
1381s~^(.{31})(.{13})(.{7})$~\1(\2) \& 0xF\3~
1392i\
                    @{crates/svpflow2/src/gpu.rs:1392:20:265}UV_PAIR {}\\n#define CUBIC_FIELD_16 {}\\n#define DEPTH {}\\n{}",
1392d
1405i\
                    u32::from(variant & UV_PAIR_VARIANT != 0),\
                    u32::from(variant & CUBIC_FIELD_16_VARIANT != 0),
1428i\
    unsafe fn settle_host_transfers@{crates/svpflow2/src/gpu.rs:1428:24:60}s: &[ClEvent]) {\
        for event in events.iter().filter(|event| !event.is_null()) {\
            let status = @{crates/svpflow2/src/gpu.rs:1431:12:40}WaitForEvents)(1, event)) };\
            @{crates/svpflow2/src/gpu.rs:1208}\
                status,\
                CL_SUCCESS | CL_EXEC_STATUS_ERROR_FOR_EVENTS_IN_WAIT_LIST\
            ) {\
                @{crates/svpflow2/src/gpu.rs:543}\
            }\
            @{crates/svpflow2/src/gpu/blend.rs:985:12:61}== CL_SUCCESS {\
                @{crates/svpflow2/src/gpu.rs:1160}\
            }\
            let mut execution_status = 1;\
            let queried = unsafe {\
                self.note((self.cl.GetEventInfo)(\
                    *event,\
                    @{crates/svpflow-host/src/opencl.rs:30:10:43},\
                    size_of::<ClInt>(),\
                    (&raw mut execution_status).cast(),\
                    @{crates/svpflow2/src/gpu.rs:1309}\
                ))\
            };\
            if queried != CL_SUCCESS || execution_status > 0 {\
                #[cfg(debug_assertions)]\
                eprintln!("open-svpflow: failed to synchronize an OpenCL host transfer");\
                @{crates/svpflow-host/src/vs3.rs:220}\
            }
1428,1431d
1433i\
    }\
\
    unsafe fn finish_host_queue@{crates/svpflow2/src/gpu.rs:1428:24:53}@{crates/svpflow1/src/analyse/gpu.rs:977}\
        if unsafe { (self.cl.Finish)(queue) } == CL_SUCCESS {\
            @{crates/svpflow2/src/gpu.rs:1227}\
        }\
        let first = !self\
            @{crates/svpflow2/src/gpu.rs:1222}\
            .queue_failed\
            .swap@{crates/svpflow2/src/gpu.rs:1241:22:58}AcqRel);\
        if first {\
            self.host_buffers.clear();\
            #[cfg(debug_assertions)]\
            eprintln!("open-svpflow: failed to drain an OpenCL queue, switching to the CPU render");\
        }\
        @{crates/svpflow2/src/gpu.rs:651}\
    }\
\
    fn defer_host_buffers(\
        @{crates/svpflow-core/src/layer.rs:647}\
        @{crates/svpflow2/src/gpu.rs:144}\
@{crates/svpflow1/src/analyse/field.rs:879:4:21}HostBuffers,\
@{crates/svpflow2/src/core.rs:353:0:22}@{crates/svpflow2/src/gpu.rs:63:8:20}Uploads>,\
    ) {\
@{crates/svpflow1/src/analyse_filter.rs:477:4:23}(buffers, blend);\
        if unsafe { (self.cl.RetainCommandQueue)(queue) } != CL_SUCCESS {\
            std::mem::forget(data);\
            @{crates/svpflow2/src/gpu.rs:1160}\
        }\
        self.deferred_buffers\
            @{crates/svpflow2/src/gpu.rs:1279}\
            @{crates/svpflow2/src/gpu.rs:736}\
            .push(DeferredBuffers {\
                @{crates/svpflow2/src/gpu.rs:1470}\
                data: Box::new(data),\
            });\
    }\
\
    fn finish_render_queue(&self, unit: &mut Unit) {\
        self.drain_uploads(unit.queue, unit.take_host_buffers());\
    }\
\
    fn drain_uploads@{crates/svpflow2/src/gpu.rs:1428:24:55}buffers: HostBuffers) {\
        if !unsafe { self.finish_host_queue(queue) } {\
    @{crates/svpflow1/src/analyse/gpu.rs:935:0:18}_host_buffers(queue, buffers, None);\
        } else if !self.queue_failed() {\
            self.host_buffers.recycle(buffers);\
        }
1433,1434d
1442i\
        let cubic_field_16 = cfg!(all(target_os = "macos", target_arch = "aarch64"))\
            && !high\
            && p.algorithm == 23\
            && p.cubic != 0\
            && p.block_w == 16\
            && p.block_h == 16\
            && p.origin_x == 0\
            && p.origin_y == 0\
            && matches!(p.x_ratio, 1 | 2)\
            && matches!(p.y_ratio, 1 | 2);\
        Self::base_variant(p, high)\
            | if cubic_field_16 {\
                CUBIC_FIELD_16_VARIANT\
            @{crates/svpflow2/src/gpu.rs:1416}\
                0\
            }\
    }\
\
    fn base_@{crates/svpflow2/src/gpu.rs:1441:7:53}
1448i\
    }\
\
    fn standalone_chroma_variant(variant: u32, params@{crates/svpflow2/src/gpu.rs:1441:16:53}\
        const FIELD_SAMPLING_MASK: u32 = 0xFF | (1 << 8);\
        let chroma = Self::variant(params, high);\
        let base = variant & !CUBIC_FIELD_16_VARIANT;\
        if (variant ^ chroma) & FIELD_SAMPLING_MASK == 0 {\
            base | (chroma & CUBIC_FIELD_16_VARIANT)\
        @{crates/svpflow2/src/gpu.rs:1416}\
            base\
        }
1579i\
    unsafe fn render_fields(
1579,1580d
1583d
1585i\
        motion: &MotionField<'_>,\
    ) -> Option<[ClMem; 3]> {\
        let (motion_width, motion_height) = motion.grid;
1585,1592d
1594d
1601s~^(.{22}).{1}(.{4})$~\1.\2~
1604s~^(.{22}).{2}$~\1.vectors,~
1606s~^(.{48})(.{7})$~\1motion.\2~
1614i\
                @{crates/svpflow2/src/gpu/blend.rs:931}\
                    packed_mask,\
                    @{crates/svpflow2/src/gpu.rs:1516}\
                    @{crates/svpflow2/src/gpu/blend.rs:934}\
                    motion.coverage,\
                    motion.area,\
                )?;
1614d
1628i\
            Some([base_mem, ext_mem, mask_mem])\
        }\
    }\
\
    fn render_image_args(images: &[ClMem]) -> impl Iterator<Item = (ClUint, &ClMem)> {\
        (4..RENDER_PARAMS_ARG)\
            .chain(RENDER_PARAMS_ARG + 1..)\
            .zip(images)\
    }\
\
    fn bind_render_images(&self, kernel: ClKernel, images: &[ClMem]) -> Option<()> {\
        for (index, mem) in Self::render_image_args(images) {\
            @{crates/svpflow2/src/nvof.rs:676}\
                @{crates/svpflow2/src/gpu.rs:1777}\
                    @{crates/svpflow2/src/gpu.rs:1778}\
                    @{crates/svpflow2/src/gpu.rs:1779}\
                    @{crates/svpflow2/src/gpu.rs:1780}\
                    std::ptr::from_ref(mem).cast(),\
                )\
            };\
            if result != CL_SUCCESS {\
                @{crates/svpflow2/src/gpu.rs:1632}
1628,1633d
1636s~^(.{13}).{2}$~\1())~
1654i\
            for (index, mem) in [(0, dmem), (2, s0.0), (3, s1.0)] {\
                @{crates/svpflow2/src/gpu.rs:1629}\
                    @{crates/svpflow2/src/gpu.rs:1659}\
                {\
                    @{crates/svpflow2/src/gpu.rs:1661}\
                }\
            }
1654d
1656i\
            @{crates/svpflow2/src/gpu.rs:990}\
                k,\
                RENDER_PARAMS_ARG,\
                @{crates/svpflow2/src/gpu/blend.rs:641}\
                (&raw const p).cast(),\
            @{crates/svpflow2/src/gpu.rs:1001}
1656,1659d
1911i\
    @{crates/svpflow2/src/gpu.rs:2127}\
        if !self.queue_failed() && @{crates/svpflow2/src/gpu.rs:375:15:56}\
            @{crates/svpflow2/src/gpu.rs:2129}\
            @{crates/svpflow2/src/gpu.rs:1160}\
        }\
        for (mem, _) in dst {\
            @{crates/svpflow2/src/gpu.rs:963}\
                @{crates/svpflow1/src/analyse/gpu.rs:903}
1911,1971d
1973,2129d
2297i\
#[cfg(debug_assertions)]
2361i\
#ifndef UV_PAIR\
#define UV_PAIR 0\
@{crates/svpflow2/src/gpu.rs:2360}\
#ifndef CUBIC_FIELD_16\
#define CUBIC_FIELD_16 0\
@{crates/svpflow2/src/gpu.rs:2360}
2416i\
#define CUBIC_OUTER_WEIGHT(t) (@{crates/svpflow2/src/gpu.rs:2423:16:28}((t)@{crates/svpflow2/src/gpu.rs:2421:18:19}(t)) @{crates/svpflow2/src/gpu.rs:2421:18:19} (t))\
#define CUBIC_INNER_WEIGHT(t) (@{crates/svpflow2/src/gpu.rs:2424:16:35}((t)@{crates/svpflow2/src/gpu.rs:2421:18:19}(t)) @{crates/svpflow2/src/gpu.rs:2421:18:19} @{crates/svpflow2/src/gpu.rs:2424:40:48}(t)))\
\
inline float4 cubic_tap@{crates/svpflow2/src/gpu.rs:2416:19:61}h0, float2 h1, float2 g0) {
2416,2430d
2440i\
@{crates/svpflow2/src/gpu.rs:2416}\
    @{crates/svpflow2/src/gpu.rs:2417}\
    @{crates/svpflow2/src/gpu.rs:2418}\
    @{crates/svpflow2/src/gpu.rs:2419}\
    @{crates/svpflow2/src/gpu.rs:2420}\
    @{crates/svpflow2/src/gpu.rs:2423:4:16}CUBIC_OUTER_WEIGHT(r);\
    @{crates/svpflow2/src/gpu.rs:2424:4:16}CUBIC_INNER_WEIGHT(f);\
    @{crates/svpflow2/src/gpu.rs:2425:4:16}CUBIC_INNER_WEIGHT(r);\
    @{crates/svpflow2/src/gpu.rs:2426:4:16}CUBIC_OUTER_WEIGHT(f);\
    @{crates/svpflow2/src/gpu.rs:2427}\
    @{crates/svpflow2/src/gpu.rs:2428}\
    @{crates/svpflow2/src/gpu.rs:2429}\
    @{crates/svpflow2/src/gpu.rs:2430}\
    return cubic_tap_sample(image, h0, h1, g0);\
}\

2447i\
\
#if CUBIC_FIELD_16\
@{crates/svpflow2/src/gpu.rs:2394}\
    float2 h0, h1, g0;\
} RenderFieldCoords;\
\
#define CUBIC_FIELD_G0(f, r) (CUBIC_OUTER_WEIGHT(r) + CUBIC_INNER_WEIGHT(f))\
#define CUBIC_FIELD_G1(f, r) (CUBIC_INNER_WEIGHT(r) + CUBIC_OUTER_WEIGHT(f))\
#define CUBIC_FIELD_TUPLE(f, r) (float4)( \\\
    CUBIC_INNER_WEIGHT(f) / CUBIC_FIELD_G0(f, r)@{crates/svpflow2/src/gpu.rs:2429:25:32}, \\\
    CUBIC_OUTER_WEIGHT(f) / CUBIC_FIELD_G1(f, r)@{crates/svpflow2/src/gpu.rs:2430:25:32}, \\\
    CUBIC_FIELD_G0(f, r), 0.0f)\
#define CUBIC_FIELD_STEP(n) CUBIC_FIELD_TUPLE((n)/16.0f, (16-(n))/16.0f)\
\
static __constant float4 cubic_field_steps[16] = {\
    CUBIC_FIELD_STEP(0),  CUBIC_FIELD_STEP(1),  CUBIC_FIELD_STEP(2),  CUBIC_FIELD_STEP(3),\
    CUBIC_FIELD_STEP(4),  CUBIC_FIELD_STEP(5),  CUBIC_FIELD_STEP(6),  CUBIC_FIELD_STEP(7),\
    CUBIC_FIELD_STEP(8),  CUBIC_FIELD_STEP(9),  CUBIC_FIELD_STEP(10), CUBIC_FIELD_STEP(11),\
    CUBIC_FIELD_STEP(12), CUBIC_FIELD_STEP(13), CUBIC_FIELD_STEP(14), CUBIC_FIELD_STEP(15)\
};\
\
static inline RenderFieldCoords render_field_coords(int2 pixel, const Params *p) {\
    uint2 shifted = convert_uint2(pixel) * convert_uint2((int2)(p->x_ratio, p->y_ratio)) + 8u;\
    float2 index = convert_float2(shifted >> 4) - 1.0f;\
    float4 x = cubic_field_steps[shifted.x & 15u];\
    float4 y = cubic_field_steps[shifted.y & 15u];\
    RenderFieldCoords coords = {\
        (float2)(x.x, y.x) + index, (float2)(x.y, y.y) + index, (float2)(x.z, y.z)\
    };\
    return coords;\
}\
\
inline float4 render_@{crates/svpflow2/src/gpu.rs:2440:14:54}RenderFieldCoords coords) {\
    return cubic_tap_sample(image, coords.h0, coords.h1, coords.g0);\
}\
@{crates/svpflow2/src/gpu.rs:2443}\
typedef float2 RenderFieldCoords;\
\
inline RenderFieldCoords render_field_coords(int2 pixel, const Params *p) {\
    @{crates/svpflow2/src/gpu.rs:2481}\
        convert_float2(pixel * (int2)(p->@{crates/svpflow2/src/gpu.rs:2844:21:28}, p->@{crates/svpflow2/src/gpu.rs:2844:45:52}) - (int2)(p->@{crates/svpflow2/src/gpu.rs:2844:31:39}, p->@{crates/svpflow2/src/gpu.rs:2844:55:63})),\
        convert_float2((int2)(p->@{crates/svpflow2/src/gpu.rs:2845:19:26}, p->@{crates/svpflow2/src/gpu.rs:2845:30:37})));\
}\
\
inline float4 render_@{crates/svpflow2/src/gpu.rs:2440:14:54}RenderFieldCoords coords) {\
    return field_sample(image, coords, CUBIC);\
}\
@{crates/svpflow2/src/gpu.rs:2445}
2687i\
#if UV_PAIR\
@{crates/svpflow2/src/gpu.rs:3029}\
    @{crates/svpflow2/src/gpu.rs:3030}\
    @{crates/svpflow2/src/gpu.rs:3031:4:83};\
@{crates/svpflow2/src/gpu.rs:3119:0:82};\
@{crates/svpflow2/src/gpu.rs:2681}\

2692i\
#if UV_PAIR\
    , @{crates/svpflow2/src/gpu.rs:2688:4:29}_v, int destination_v_stride, int offset_x_v\
@{crates/svpflow2/src/gpu.rs:2694}
2843i\
    RenderFieldCoords coords = render_field_coords((int2)(x, y), &p);\
    float4 vector = render_field_sample(vectors, coords);
2843,2846d
2848s~^(.{18})(.{20}).{23}$~\1render_\2coords);~
2851i\
#if UV_PAIR\
    float4 ext = render_field_sample(vectors_ext, coords);\
    float result_u @{crates/svpflow2/src/gpu.rs:3277:21:78}0.0f, 0.0f, time);\
    Params other = p;\
    other.offset_x = offset_x_v;\
    float result_v @{crates/svpflow2/src/gpu.rs:3277:21:56}other, vector, mask, ext, 0.0f, 0.0f, time);\
    @{crates/svpflow2/src/gpu.rs:2985:4:42}convert_uchar(@{crates/svpflow2/src/gpu.rs:3278:22:40}_u@{crates/svpflow2/src/gpu.rs:3278:40:54});\
    destination_v[y*destination_v_stride+x@{crates/svpflow2/src/gpu.rs:2985:38:42}convert_uchar(@{crates/svpflow2/src/gpu.rs:3278:22:40}_v, &other@{crates/svpflow2/src/gpu.rs:3278:44:54});\
@{crates/svpflow2/src/gpu.rs:2839}
2914s~^(.{21})(.{26}).{23}$~\1render_\2coords);~
2928s~^(.{21})(.{26}).{23}$~\1render_\2coords);~
2988i\
@{crates/svpflow2/src/gpu.rs:2987}
3029i\
@{crates/svpflow2/src/gpu.rs:3026}\
\
#if (BLEND && DEPTH == 8) || UV_PAIR
3135i\
@{crates/svpflow2/src/gpu.rs:3131}\
\
@{crates/svpflow2/src/gpu.rs:2990}
$a\
\
fn chroma_pair_supported(\
    @{crates/svpflow2/src/gpu.rs:472}\
    y: KernelParams,\
    u: KernelParams,\
    mut v: KernelParams,\
@{crates/svpflow2/src/core.rs:3594}\
    let v_offset = v.offset_x;\
    v.offset_x = u.offset_x;\
    depth == 8\
        && u == v\
        && y.algorithm == 23\
        && u.algorithm == 23\
        && y.cubic == u.cubic\
        && y.cubic_ref == u.cubic_ref\
        && y.dither == u.dither\
        && y.has_sad == 0\
        && u.has_sad == 0\
        && u.linear_luma == 0\
        && u.x_ratio == 2\
        && u.y_ratio == 2\
        && y.width % 2 == 0\
        && y.height % 2 == 0\
        && u.width == y.width / 2\
        && u.height == y.height / 2\
        && u.offset_x == 0\
        && v_offset == u.width\
        && u.offset_y == y.height\
}\
\
#[cfg(test)]\
mod tests {\
    use super::{GpuContext, HostBufferPool, KernelParams, Unit, chroma_pair_supported};\
\
    #[test]\
    fn completed_host_uploads_reuse_staging_allocations() {\
        let null = std::ptr::null_mut();\
        let pool = HostBufferPool::new(2);\
        let mut first = Unit::new(null, null);\
        first.packed_base = vec![1; 64];\
        first.packed_ext = vec![2; 48];\
        first.packed_mask = vec![3; 32];\
        let owner = std::sync::Arc::new(());\
        firs@{crates/svpflow2/src/gpu/cover.rs:172:15:27}super::HeldUpload::Probe {\
            _owner@{crates/svpflow2/src/gpu.rs:873:16:41}owner),\
        });\
        let original = (\
            first.packed_base.as_ptr(),\
            first.packed_ext.as_ptr(),\
            first.packed_mask.as_ptr(),\
        );\
        let submitted = first.take_host_buffers();\
\
        let mut next = Unit::new(null, null);\
        pool.restore(&mut next);\
        assert_eq!(next.packed_base.capacity(), 0);\
        assert_eq!(std::sync::Arc::strong_count(&owner), 2);\
\
        pool.recycle(submitted);\
        pool.restore(&mut next);\
        assert_eq!(\
            original,\
            (\
                next.packed_base.as_ptr(),\
                next.packed_ext.as_ptr(),\
                next.packed_mask.as_ptr(),\
            )\
        );\
@{crates/svpflow-core/src/smooth.rs:2641:4:20}next.held.entri@{crates/svpflow2/src/blend.rs:496:16:29});\
        assert_eq!(std::sync::Arc::strong_count(&owner), 1);\
    }\
\
    #[test]\
    fn failed_owned_queue_drain_stays_on_cpu(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        unsafe extern "C" fn out_of_resources(_: super::ClCommandQueue) -> super::ClInt {\
            super::CL_OUT_OF_RESOURCES\
        }\
\
        let Some(mut gpu) = GpuContext::new(0, 1, 8, false) else {\
            assert!(std::env::var_os("OPEN_SVPFLOW_REQUIRE_TEST_GPU").is_none());\
            @{crates/svpflow-core/src/smooth_options.rs:242}\
        };\
\
@{crates/svpflow1/src/analyse/gpu.rs:1631:4:24}gpu.units[0]@{crates/svpflow2/src/nvof.rs:420:42:59}@{crates/svpflow-capi/src/lib.rs:73:16:29}@{crates/svpflow-core/src/params.rs:262:40:52}?.queue;\
        let mark = gpu.mark();\
        let finish = std::mem::replace(&mut gpu.cl.core.Finish, out_of_resources);\
        unsafe { gpu.finish_host_queue(queue) };\
        gpu.cl.core.Finish = finish;\
\
        assert!(gpu.cpu_render());\
        assert!(!gpu.exhausted_since(mark));\
        assert!(gpu.recover(mark));\
        assert!(!gpu.recover(gpu.mark()));\
        @{crates/svpflow2/src/reference.rs:1039}\
        assert!(gpu.cpu_render());\
        @{crates/svpflow-core/src/params.rs:161}\
    }\
\
    #[test]\
    fn failed_render_queue_keeps_host_buffers_until_it_drains(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        @{crates/svpflow-core/src/smooth_engine.rs:11}\
\
        unsafe extern "C" fn out_of_host_memory(_: super::ClCommandQueue) -> super::ClInt {\
            super::CL_OUT_OF_HOST_MEMORY\
        }\
\
        let Some(mut gpu) = GpuContext::new(0, 1, 8, false) else {\
            assert!(std::env::var_os("OPEN_SVPFLOW_REQUIRE_TEST_GPU").is_none());\
            @{crates/svpflow-core/src/smooth_options.rs:242}\
        };\
\
@{crates/svpflow-core/src/renderer.rs:748:8:24}r@{crates/svpflow-capi/src/host.rs:645:16:28}());\
        let finish = std::mem::replace(&mut gpu.cl.core.Finish, out_of_host_memory);\
        {\
@{crates/svpflow2/src/gpu/blend.rs:878:0:27}gpu.units[0]@{crates/svpflow2/src/nvof.rs:420:42:59}@{crates/svpflow-capi/src/lib.rs:73:16:29}@{crates/svpflow-core/src/params.rs:262:40:52}?;\
@{crates/svpflow2/src/gpu/cover.rs:172:0:27}super::HeldUpload::Probe {\
                _owner@{crates/svpflow-capi/src/host.rs:649:16:30}owner),\
            });\
            gpu.finish_render_queue(&mut unit);\
        }\
        assert_eq!(@{crates/svpflow-capi/src/host.rs:595:24:43}owner), 2);\
        assert!(gpu.cpu_render());\
        gpu.cl.core.Finish = finish;\
        drop(gpu);\
        assert_eq!(@{crates/svpflow-capi/src/host.rs:595:24:43}owner), 1);\
        @{crates/svpflow-core/src/params.rs:161}\
    }\
\
    #[test]\
    fn render_images_skip_the_params_argument() {\
        let images = [std::ptr::null_mut(); 8];\
        let expected = [4, 5, 6, 8, 9, 10, 11, 12];\
        for count in [3, 4, 7, 8] {\
            let slots: Vec<_> = GpuContext::render_image_args(&images[..count])\
                .map(|(index, _)| index)\
                @{crates/svpflow2/src/gpu/blend.rs:1275}\
            assert_eq!(slots, expected[..count]);\
        }\
    }\
\
    fn plane_params() -> [KernelParams; 3] {\
        let y = KernelParams {\
            algorithm: 23,\
            width: 640,\
            height: 360,\
            x_ratio: 1,\
            y_ratio: 1,\
            pel: 4,\
            block_w: 16,\
            block_h: 16,\
            origin_x: 0,\
            origin_y: 0,\
            phase: 128,\
            has_sad: 0,\
            linear_luma: 1,\
            cubic: 1,\
            @{crates/svpflow2/src/core.rs:3664}\
            offset_x: 0,\
            offset_y: 0,\
            sad_blend: 0.5,\
            @{crates/svpflow2/src/core.rs:3668}\
        };\
        let u = KernelParams {\
            width: y.width / 2,\
            height: y.height / 2,\
            x_ratio: 2,\
            y_ratio: 2,\
            linear_luma: 0,\
            offset_y: y.height,\
            ..y\
        };\
        let v = KernelParams {\
            offset_x: u.width,\
            ..u\
        };\
        [y, u, v]\
    }\
\
    #[test]\
    fn cubic_render_selects_a_variant_for_sixteen_pixel_fields() {\
        let [y, u, v] = plane_params();\
        let specialized = cfg!(all(target_os = "macos", target_arch = "aarch64"));\
\
        for plane in [y, u, v] {\
            let variant = GpuContext::variant(&plane, false);\
            for generic in [\
                KernelParams {\
                    block_w: 8,\
                    ..plane\
                },\
                KernelParams {\
                    block_h: 8,\
                    ..plane\
                },\
                KernelParams {\
                    origin_x: 1,\
                    ..plane\
                },\
                KernelParams {\
                    origin_y: 1,\
                    ..plane\
                },\
                KernelParams {\
                    x_ratio: 4,\
                    ..plane\
                },\
                KernelParams {\
                    y_ratio: 4,\
                    ..plane\
                },\
            ] {\
                assert_eq!(\
                    variant != GpuContext::variant(&generic, false),\
                    specialized,\
                    "{plane:?} versus {generic:?}",\
                );\
            }\
        }\
\
        for plane in [\
            KernelParams { algorithm: 22, ..y },\
            KernelParams { cubic: 0, ..y },\
        ] {\
            assert_eq!(\
                GpuContext::variant(&plane, false),\
                GpuContext::variant(\
                    &KernelParams {\
                        origin_x: 1,\
                        ..plane\
                    },\
                    @{crates/svpflow2/src/gpu.rs:651}\
                ),\
            );\
        }\
\
        assert_eq!(\
            GpuContext::variant(&y, true),\
            GpuContext::variant(&KernelParams { origin_x: 1, ..y }, true),\
        );\
    }\
\
    #[test]\
    fn standalone_chroma_respects_the_shared_render_variant() {\
        let [y, u, _] = plane_params();\
        let variant = GpuContext::variant(&y, false);\
        let generic = GpuContext::variant(&KernelParams { block_w: 8, ..y }, false);\
        let unsupported_ratio = KernelParams { x_ratio: 4, ..u };\
        assert_eq!(\
            GpuContext::standalone_chroma_variant(variant, &unsupported_ratio, false),\
            generic,\
        );\
        assert_eq!(\
            GpuContext::standalone_chroma_variant(generic, &u, false),\
            @{crates/svpflow2/src/gpu/blend.rs:909}\
        );\
\
        for luma in [\
            KernelParams { algorithm: 22, ..y },\
            KernelParams { cubic: 0, ..y },\
        ] {\
            let variant = GpuContext::variant(&luma, false);\
            assert_eq!(\
                GpuContext::standalone_chroma_variant(variant, &u, false),\
                @{crates/svpflow2/src/gpu/blend.rs:909}\
            );\
        }\
    }\
\
    #[test]\
    fn chroma_pair_accepts_matching_eight_bit_420_planes() {\
        let [y, u, v] = plane_params();\
        assert!(chroma_pair_supported(8, y, u, v));\
        let y = KernelParams {\
            linear_luma: 0,\
            ..y\
        };\
        assert!(chroma_pair_supported(8, y, u, v));\
    }\
\
    #[test]\
    fn chroma_pair_accepts_matching_dither() {\
        let [mut y, mut u, mut v] = plane_params();\
        y.dither = 1;\
        u.dither = 1;\
        v.dither = 1;\
        assert!(chroma_pair_supported(8, y, u, v));\
    }\
\
    #[test]\
    fn chroma_pair_rejects_high_depth_and_other_chroma_layouts() {\
        let [y, u, v] = plane_params();\
        for depth in [10, 16] {\
            assert!(!chroma_pair_supported(depth, y, u, v));\
        }\
        for (x_ratio, y_ratio) in [(1, 1), (2, 1)] {\
            let u = KernelParams {\
                width: y.width / x_ratio,\
                height: y.height / y_ratio,\
                x_ratio,\
                y_ratio,\
                ..u\
            };\
            let v = KernelParams {\
                offset_x: u.width,\
                ..u\
            };\
            assert!(!chroma_pair_supported(8, y, u, v));\
        }\
    }\
\
    #[test]\
    fn chroma_pair_rejects_mismatched_chroma_parameters() {\
        let [y, u, v] = plane_params();\
        for changed in [\
            KernelParams {\
                width: v.width - 1,\
                ..v\
            },\
            KernelParams {\
                height: v.height - 1,\
                ..v\
            },\
            KernelParams {\
                phase: v.phase + 1,\
                ..v\
            },\
            KernelParams {\
                offset_y: v.offset_y + 1,\
                ..v\
            },\
            KernelParams { cubic_ref: 1, ..v },\
            KernelParams {\
                sad_blend: 0.375,\
                ..v\
            },\
        ] {\
            assert!(!chroma_pair_supported(8, y, u, changed));\
        }\
    }\
\
    #[test]\
    fn chroma_pair_rejects_incompatible_luma_sampling_and_masks() {\
        let [y, u, v] = plane_params();\
        for changed in [\
            KernelParams { algorithm: 21, ..y },\
            KernelParams { cubic: 0, ..y },\
            KernelParams { cubic_ref: 1, ..y },\
            KernelParams { dither: 1, ..y },\
            KernelParams { has_sad: 1, ..y },\
        ] {\
            assert!(!chroma_pair_supported(8, changed, u, v));\
        }\
        assert!(!chroma_pair_supported(\
            8,\
            y,\
            KernelParams { has_sad: 1, ..u },\
            KernelParams { has_sad: 1, ..v },\
        ));\
        assert!(!chroma_pair_supported(\
            8,\
            y,\
            KernelParams {\
                linear_luma: 1,\
                ..u\
            },\
            KernelParams {\
                linear_luma: 1,\
                ..v\
            },\
        ));\
    }\
\
    #[test]\
    fn chroma_pair_rejects_wrong_offsets_and_odd_luma_dimensions() {\
        let [y, u, v] = plane_params();\
        assert!(!chroma_pair_supported(\
            8,\
            y,\
            u,\
            KernelParams { offset_x: 0, ..v }\
        ));\
        assert!(!chroma_pair_supported(\
            8,\
            y,\
            u,\
            KernelParams {\
                offset_x: v.offset_x + 1,\
                ..v\
            }\
        ));\
        assert!(!chroma_pair_supported(\
            8,\
            y,\
            KernelParams { offset_x: 1, ..u },\
            v\
        ));\
        assert!(!chroma_pair_supported(\
            8,\
            KernelParams {\
                width: y.width + 1,\
                ..y\
            },\
            u,\
            v\
        ));\
        assert!(!chroma_pair_supported(\
            8,\
            KernelParams {\
                height: y.height + 1,\
                ..y\
            },\
            u,\
            v\
        ));\
    }\
}
