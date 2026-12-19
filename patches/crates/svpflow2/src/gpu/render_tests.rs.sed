1i\
@{crates/svpflow-core/src/renderer.rs:2147}\
   @{crates/svpflow2/src/gpu.rs:11:56:79}@{crates/svpflow2/src/gpu.rs:12:3:40}UNORM_INT16@{crates/svpflow2/src/gpu/cover.rs:4:39:56}\
    ClContext@{crates/svpflow2/src/gpu/vram.rs:3:22:38}Event@{crates/svpflow2/src/gpu/cover.rs:4:55:76}Program, GpuBuf@{crates/svpflow2/src/gpu/layer.rs:5:54:78}\
   @{crates/svpflow2/src/gpu/blend.rs:9:55:70}MotionField, OpenCl, Pin, RenderFrame, Shared,\
};\
@{crates/svpflow-core/src/renderer.rs:3423}\
@{crates/svpflow-capi/src/host.rs:5:0:21}@{crates/svpflow-host/src/opencl.rs:1:16:32}\
@{crates/svpflow1/src/analyse/gpu_chain.rs:7}\
@{crates/svpflow-capi/src/lib.rs:9:0:28}MutexGuard};
$a\
fn handle(i@{crates/svpflow-host/src/lib.rs:64:37:50}ClMem {\
@{crates/svpflow-core/src/smooth.rs:5605:28:43}ithout_provenance_mut(id)\
}\
\
@{crates/svpflow-capi/src/lib.rs:326:0:21}no_info(_@{crates/svpflow2/src/gpu.rs:2264:36:50}_: u32@{crates/svpflow1/src/analyse/gpu_stub.rs:64:37:52}ClMem, _:@{crates/svpflow-host/src/opencl.rs:56:60:76}i32 {\
    -1\
}\
\
@{crates/svpflow-capi/src/lib.rs:326:0:21}create_queue(\
    _: ClContext,\
    _@{crates/svpflow2/src/gpu.rs:545:14:27}\
    _: u64,\
    _: *mut i32,\
) ->@{crates/svpflow2/src/gpu.rs:71:4:20}{\
    handle(1)\
}\
\
@{crates/svpflow-capi/src/lib.rs:326:0:21}create_kernel(_: ClProgram,@{crates/svpflow-capi/src/host.rs:53:11:32} er@{crates/svpflow-host/src/vs4.rs:476:88:104}ClKernel {\
    if @{crates/svpflow-capi/src/host.rs:1181:20:51} ==@{crates/svpflow2/src/gpu/blend.rs:260:52:68} {\
@{crates/svpflow-capi/src/host.rs:1438:0:21} = -46 };\
@{crates/svpflow2/src/gpu/layer.rs:189:4:20}ull_mut();\
    }\
    handle(2)\
}\
\
@{crates/svpflow-capi/src/lib.rs:326:0:21}@{crates/svpflow2/src/gpu/layer.rs:483:40:54}\
    _: ClContext,\
    _: u64,\
    @{crates/svpflow-core/src/threads.rs:48}\
    _: ClMem,\
    _: *mut i32,\
) -> ClMem {\
    handle(size)\
}\
\
@{crates/svpflow-capi/src/lib.rs:326:0:22}uccess(_: ClMem) -> i32 {\
@{crates/svpflow1/src/analyse/gpu_chain.rs:3:0:14}\
}\
\
@{crates/svpflow-capi/src/lib.rs:326:0:22}et_arg(_@{crates/svpflow2/src/gpu.rs:1454:30:42}_: u32@{crates/svpflow1/src/analyse/gpu_stub.rs:64:37:51}@{crates/svpflow-host/src/opencl.rs:156:69:88}i32 {\
@{crates/svpflow1/src/analyse/gpu_chain.rs:3:0:14}\
}\
\
@{crates/svpflow-capi/src/lib.rs:326:0:21}enqueue_kernel(\
    _@{crates/svpflow2/src/gpu.rs:257:8:25}\
    _: ClKernel,\
    _: u32,\
@{crates/svpflow-capi/src/host.rs:1164:0:14}@{crates/svpflow-host/src/opencl.rs:85}\
@{crates/svpflow-capi/src/host.rs:1164:0:14}@{crates/svpflow-host/src/opencl.rs:85}\
@{crates/svpflow-capi/src/host.rs:1164:0:14}@{crates/svpflow-host/src/opencl.rs:85}\
    _: u32,\
@{crates/svpflow-capi/src/host.rs:1164:0:16}void,\
    event: ClMem,\
@{crates/svpflow-capi/src/host.rs:1489}\
    @{crates/svpflow-host/src/context.rs:216}\
@{crates/svpflow-capi/src/host.rs:1438:0:19}vent.cast::<ClEvent>() = handle(10) };\
    }\
@{crates/svpflow1/src/analyse/gpu_chain.rs:3:0:14}\
}\
\
fn locked<T>(mutex: &Mutex<T>@{crates/svpflow-capi/src/lib.rs:479:0:12}@{crates/svpflow1/src/analyse/gpu.rs:862:47:62}@{crates/svpflow-host/src/hardware.rs:255:19:32}\
    mutex@{crates/svpflow2/src/nvof.rs:420:42:59}@{crates/svpflow-capi/src/lib.rs:101:16:29}@{crates/svpflow-core/src/params.rs:348:40:52}\
}\
\
static SHARED: S@{crates/svpflow1/src/analyse/gpu_chain.rs:300:13:29}\
@{crates/svpflow-capi/src/host.rs:384:0:13}@{crates/svpflow1/src/analyse/gpu_chain.rs:334}\
@{crates/svpflow1/src/analyse/gpu.rs:272:0:13}@{crates/svpflow1/src/analyse/gpu_chain.rs:334}\
    variant@{crates/svpflow2/src/still.rs:91:12:38}\
};\
\
fn mock_opencl(@{crates/svpflow-host/src/hardware.rs:255:0:14}enCl, String> {\
    EVENTS.take();\
@{crates/svpflow-core/src/smooth_engine.rs:201:0:14} =@{crates/svpflow2/src/gpu.rs:481:22:48}?;\
    cl.core.@{crates/svpflow-host/src/opencl.rs:55:11:26} no_info;\
    cl.core.@{crates/svpflow-host/src/opencl.rs:65:11:32}create_queue;\
    cl.core.@{crates/svpflow-host/src/opencl.rs:78:11:26}create_kernel;\
    cl.core.@{crates/svpflow2/src/nvof.rs:202:7:21}@{crates/svpflow2/src/gpu.rs:1131:13:27};\
    cl.core.Finish = success;\
    cl.core.Flush = success;\
    cl.core.@{crates/svpflow-host/src/opencl.rs:156:11:26}set_arg;\
    cl.core.@{crates/svpflow-host/src/opencl.rs:169:11:27}wait;\
    @{crates/svpflow2/src/gpu.rs:2295:22:37}Event = release;\
    cl.core.@{crates/svpflow-host/src/opencl.rs:105:11:31}read;\
    cl.core.@{crates/svpflow-host/src/opencl.rs:157:11:34}enqueue_kernel;\
    cl.core@{crates/svpflow-host/src/context.rs:566:24:41} = success;\
    @{crates/svpflow2/src/gpu.rs:466:22:44} = success;\
    cl.Retain@{crates/svpflow2/src/gpu.rs:71:7:22}success;\
   @{crates/svpflow1/src/analyse/gpu.rs:698:26:44}= success;\
    Ok(cl)\
}\
\
fn mock_context(@{crates/svpflow-core/src/params.rs:104:30:45}Context, String> {\
@{crates/svpflow2/src/gpu.rs:481:4:18}ock_opencl()?;\
@{crates/svpflow2/src/light.rs:352:0:13}pu@{crates/svpflow1/src/analyse/gpu.rs:572:19:34}Context::on_devi@{crates/svpflow-core/src/threads.rs:149:22:34}cl), @{crates/svpflow-host/src/hardware.rs:413:55:68}SHARED, 1, 8, false) }?;\
    gpu.profile.@{crates/svpflow-host/src/hardware.rs:530:8:25}true;\
    {\
@{crates/svpflow2/src/gpu/blend.rs:862:4:27}locked(&gpu.units[0])?;\
       @{crates/svpflow2/src/gpu.rs:1611:40:61}.push((1, handle(4)));\
        unit.motion[0]@{crates/svpflow2/src/gpu.rs:1346:21:33} {\
            mem: handle(5),\
@{crates/svpflow-core/src/metadata.rs:161:4:24},\
            @{crates/svpflow1/src/analyse_filter.rs:349}\
            @{crates/svpflow2/src/gpu.rs:1737:20:43}16,\
        };\
        unit.motion_key[0] = 0;\
    }\
    Ok(gpu)\
}\
\
#[test]\
fn missing_upload_kernel_releases_the_copy_kernel_and_all_queues(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
@{crates/svpflow-host/src/opencl.rs:54:0:24} no_@{crates/svpflow2/src/gpu.rs:600:15:28}(\
        @{crates/svpflow2/src/gpu.rs:97}\
        @{crates/svpflow-capi/src/host.rs:53}\
        er@{crates/svpflow-capi/src/host.rs:1430:8:20}\
    ) -> ClKernel {\
        if @{crates/svpflow-capi/src/host.rs:1181:20:51} == c@{crates/svpflow2/src/gpu.rs:586:39:52} {\
@{crates/svpflow2/src/blend.rs:769:0:22}err = -46 };\
@{crates/svpflow2/src/gpu/layer.rs:189:0:20}ull_mut();\
        }\
@{crates/svpflow-host/src/vs4.rs:503:0:23}_@{crates/svpflow1/src/analyse/gpu.rs:1132:41:61}, err) }\
    }\
\
@{crates/svpflow-core/src/smooth_engine.rs:201:0:14} = mock_opencl()?;\
    cl.core.@{crates/svpflow-host/src/opencl.rs:78:11:26}no_@{crates/svpflow2/src/gpu.rs:600:15:28};\
    @{crates/svpflow2/src/gpu.rs:466:22:44} = release;\
   @{crates/svpflow1/src/analyse/gpu.rs:698:26:44}= release;\
@{crates/svpflow2/src/reference.rs:945:4:30}@{crates/svpflow2/src/peel.rs:525:12:25}n_devi@{crates/svpflow-core/src/threads.rs:149:22:34}cl), @{crates/svpflow-host/src/hardware.rs:413:55:68}SHARED, 1, 8, false) };\
@{crates/svpflow1/src/analyse/metric.rs:80:8:22}sult.is_err());\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}EVENTS.take(), [Release(2), Release(1), Release(1), Release(1)]);\
    @{crates/svpflow-core/src/params.rs:247}\
}\
\
#[test]\
fn blend_can_start_without_an_unrelated_render_kernel(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
@{crates/svpflow-capi/src/lib.rs:533:8:22}mock_context()?;\
@{crates/svpflow2/src/blend.rs:292:4:34}4, 4, 2, 1.0, false@{crates/svpflow2/src/light.rs:426:46:61}\
@{crates/svpflow-wasm/src/lib.rs:364:4:20}could not start blend")?;\
    @{crates/svpflow2/src/blend.rs:316}\
    @{crates/svpflow-core/src/params.rs:247}\
}\
\
@{crates/svpflow2/src/nvof.rs:39:0:16}PartialEq)]\
enum Event {\
    Wait(u32),\
    Release(usize),\
}\
\
use Event::{Release, Wait};\
\
@{crates/svpflow-capi/src/host.rs:453}\
@{crates/svpflow-capi/src/lib.rs:65:0:12}VENTS: RefCell<Vec<Event>> =@{crates/svpflow-core/src/renderer.rs:1869:11:33}Vec::new()) };\
}\
\
@{crates/svpflow-capi/src/lib.rs:326:0:21}wait(@{crates/svpflow-wasm/webgpu.js:212:8:20}_: *const@{crates/svpflow2/src/gpu.rs:1445:61:74}i32 {\
    EVENTS.with_borrow_mut(|events| events.push(Wait(count)));\
@{crates/svpflow1/src/analyse/gpu_chain.rs:3:0:14}\
}\
\
@{crates/svpflow-capi/src/lib.rs:326:0:21}fail_wait(@{crates/svpflow-wasm/webgpu.js:212:8:20}events: *const@{crates/svpflow2/src/gpu.rs:1445:61:74}i32 {\
@{crates/svpflow-core/src/layer.rs:592:8:23}1 {\
        return@{crates/svpflow2/src/gpu.rs:1688:15:35};\
    }\
@{crates/svpflow-capi/src/host.rs:484:8:21}wait(count, events) }\
}\
\
@{crates/svpflow-capi/src/lib.rs:326:0:21}fail(_@{crates/svpflow2/src/gpu.rs:290:56:77}i32 {\
   @{crates/svpflow2/src/gpu.rs:11:56:78}\
}\
\
@{crates/svpflow-capi/src/lib.rs:331:0:23}lease(@{crates/svpflow2/src/gpu.rs:1445:55:74}i32 {\
    EVENTS.with_borrow_mut(|events| events.push(Release(event.addr())));\
@{crates/svpflow1/src/analyse/gpu_chain.rs:3:0:14}\
}\
\
@{crates/svpflow-capi/src/lib.rs:331:0:23}ad(\
    _@{crates/svpflow2/src/gpu.rs:257:8:25}\
    _: ClMem,\
    _: u32,\
    @{crates/svpflow1/src/analyse/gpu_stub.rs:47}\
    @{crates/svpflow-capi/src/host.rs:357}\
    output: ClMem,\
@{crates/svpflow-capi/src/host.rs:298:0:12}32,\
    @{crates/svpflow2/src/gpu.rs:1903}@{crates/svpflow-host/src/hardware.rs:709:20:36}\
    event: ClMem,\
@{crates/svpflow-capi/src/host.rs:1489}\
@{crates/svpflow1/src/analyse/gpu_chain.rs:1005:12:25}== 2 {\
        return@{crates/svpflow2/src/gpu.rs:1688:15:35};\
    }\
@{crates/svpflow1/src/analyse/gpu_chain.rs:1005:12:25}== 4\
        && (count != 1 || waits@{crates/svpflow-host/src/vs4.rs:345:14:37}*waits.cast::<ClEvent>() } != handle(10))\
    {\
        return -1;\
    }\
    let Ok(value) = u8@{crates/svpflow-host/src/hardware.rs:725:24:41} @{crates/svpflow-capi/src/host.rs:253}\
        return@{crates/svpflow2/src/gpu.rs:1688:15:35};\
    };\
    @{crates/svpflow-capi/src/host.rs:907}\
        *event.cast::<ClEvent>() = handle(10 + bytes);\
@{crates/svpflow-core/src/smooth.rs:5605:24:48}bytes(output@{crates/svpflow-core/src/smooth.rs:5649:43:59}alue, bytes);\
    }\
@{crates/svpflow1/src/analyse/gpu_chain.rs:3:0:14}\
}\
\
fn hold_upload(@{crates/svpflow2/src/blend.rs:672:8:24}@{crates/svpflow2/src/nvof.rs:415:4:20}()@{crates/svpflow-host/src/hardware.rs:288:32:44}\
@{crates/svpflow-core/src/renderer.rs:748:12:24}r@{crates/svpflow-capi/src/host.rs:664:16:28}());\
    locked(&gpu.units[0])?.held.push(super::HeldUpload::Probe {\
        _owner@{crates/svpflow-capi/src/host.rs:668:16:30}owner),\
    });\
    Ok(owner)\
}\
\
fn render(@{crates/svpflow2/src/blend.rs:672:8:25} [y, u, v]@{crates/svpflow-wasm/src/smoother.rs:240:22:38}@{crates/svpflow1/src/analyse/gpu_chain.rs:837:71:88}\
@{crates/svpflow-core/src/renderer.rs:481:8:25}@{crates/svpflow2/src/core.rs:3664:20:34}\
@{crates/svpflow-core/src/smooth_engine.rs:515:0:19}1,\
@{crates/svpflow-core/src/metadata.rs:161:8:24},\
        @{crates/svpflow1/src/analyse_filter.rs:349}\
        ..@{crates/svpflow1/src/analyse/field.rs:884:22:40}\
    };\
@{crates/svpflow-core/src/metadata.rs:788:0:14}[GpuBuf(handle(3)@{crates/svpflow1/src/analyse/gpu_chain.rs:947:53:66}; 3];\
@{crates/svpflow2/src/core.rs:3686:0:21}RenderFrame {\
@{crates/svpflow2/src/gpu/blend.rs:896:8:29}, src],\
@{crates/svpflow1/src/analyse/pyramid.rs:84:0:18}(y, 4), (u, 1), (v, 1)],\
@{crates/svpflow2/src/gpu/blend.rs:769:0:17}params; 3],\
@{crates/svpflow-core/src/renderer.rs:891:0:22}Field {\
@{crates/svpflow2/src/reference.rs:655:0:22}: 0,\
            key: 0,\
            grid: (1, 1),\
@{crates/svpflow2/src/gpu/layer.rs:107:0:22}(&[0], &[0]); 4],\
    @{crates/svpflow2/src/gpu.rs:1561:0:21}], &[]),\
            area: None,\
            cover: None,\
        },\
        @{crates/svpflow-core/src/smooth_options.rs:655}\
        layer: None,\
        fast:@{crates/svpflow2/src/core.rs:3708:7:19}\
    })\
}\
\
#[test]\
fn read_failure_settles_started_transfers_and_releases_completed_uploads(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
@{crates/svpflow-capi/src/lib.rs:533:8:22}mock_context()?;\
@{crates/svpflow-core/src/renderer.rs:748:12:24}r = hold_upload(&gpu)?;\
@{crates/svpflow1/src/analyse/metric.rs:80:8:22}nder(&gpu, [&mut [0; 4], &mut [0; 2], &mut [0; 1]])@{crates/svpflow-capi/src/host.rs:754:64:76}\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}EVENTS.take(), [Wait(1), Release(14), Release(10)]);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}@{crates/svpflow-capi/src/host.rs:614:24:43}owner), 1);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}locked(&gpu.dst_pool)?.len(), 1);\
    @{crates/svpflow-core/src/params.rs:247}\
}\
\
#[test]\
fn failed_queue_drain_defers_uploads_and_discards_destinations(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
@{crates/svpflow2/src/light.rs:352:0:13}pu = mock_context()?;\
@{crates/svpflow-core/src/renderer.rs:748:12:24}r = hold_upload(&gpu)?;\
    gpu.test_dispatch()?.core.Finish = fail;\
@{crates/svpflow1/src/analyse/metric.rs:80:8:22}nder(&gpu, [&mut [0; 4], &mut [0; 2], &mut [0; 1]])@{crates/svpflow-capi/src/host.rs:754:64:76}\
@{crates/svpflow-core/src/smooth.rs:3044:8:20}@{crates/svpflow2/src/reference.rs:277:70:88}\
@{crates/svpflow-core/src/smooth.rs:3044:8:20}locked(&gpu.dst_pool)?@{crates/svpflow2/src/gpu.rs:2001:39:52}\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}@{crates/svpflow-capi/src/host.rs:614:24:43}owner), 2);\
    gpu.test_dispatch()?.core.Finish = success;\
    drop(gpu);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}@{crates/svpflow-capi/src/host.rs:614:24:43}owner), 1);\
    @{crates/svpflow-core/src/params.rs:247}\
}\
\
#[test]\
fn failed_read_wait_keeps_submitted_uploads_until_the_queue_drains(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
@{crates/svpflow2/src/light.rs:352:0:13}pu = mock_context()?;\
@{crates/svpflow-core/src/renderer.rs:748:12:24}r = hold_upload(&gpu)?;\
    gpu.test_dispatch()?.core.@{crates/svpflow-host/src/opencl.rs:169:11:27}fail_wait;\
    gpu.test_dispatch()?.core.Finish = fail;\
@{crates/svpflow1/src/analyse/metric.rs:80:8:22}nder(&gpu, [&mut [0; 4], &mut [0; 3], &mut [0; 1]])@{crates/svpflow-capi/src/host.rs:754:64:76}\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}\
        EVENTS.take(),\
        [\
            Wait(1),\
            Wait(1),\
            Wait(1),\
            Release(14),\
            Release(13),\
            Release(11),\
            Release(10)\
        ]\
    );\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}@{crates/svpflow-capi/src/host.rs:614:24:43}owner), 2);\
@{crates/svpflow-core/src/smooth.rs:3044:8:20}@{crates/svpflow2/src/reference.rs:277:70:88}\
    gpu.test_dispatch()?.core.Finish = success;\
    drop(gpu);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}@{crates/svpflow-capi/src/host.rs:614:24:43}owner), 1);\
    @{crates/svpflow-core/src/params.rs:247}\
}\
\
#[test]\
fn failed_flush_releases_the_kernel_event_without_starting_reads(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
@{crates/svpflow2/src/light.rs:352:0:13}pu = mock_context()?;\
    gpu.test_dispatch()?.core.Flush = fail;\
@{crates/svpflow1/src/analyse/metric.rs:80:8:22}nder(&gpu, [&mut [0; 4], &mut [0; 3], &mut [0; 1]])@{crates/svpflow-capi/src/host.rs:754:64:76}\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}EVENTS.take(), [Release(10)]);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}locked(&gpu.dst_pool)?.len(), 1);\
    @{crates/svpflow-core/src/params.rs:247}\
}\
\
#[test]\
fn completed_reads_return_all_planes_and_@{crates/svpflow-host/src/context.rs:587:8:21}s_once(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
@{crates/svpflow-capi/src/lib.rs:533:8:22}mock_context()?;\
@{crates/svpflow-capi/src/host.rs:60:0:13}y, @{crates/svpflow-core/src/smooth.rs:1140:13:30}@{crates/svpflow-core/src/renderer.rs:1036:63:75}3], [0; 1]);\
@{crates/svpflow1/src/analyse/metric.rs:80:8:22}nder(&gpu, [&mut y, &mut u, &mut v]@{crates/svpflow2/src/gpu/vram.rs:101:40:52};\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}(y, u, v), ([4; 4], [3; 3], [1; 1]));\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}\
        EVENTS.take(),\
        [Wait(3), Release(14), Release(13), Release(11), Release(10)]\
    );\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}locked(&gpu.dst_pool)?.len(), 1);\
    @{crates/svpflow-core/src/params.rs:247}\
}\
\
#[test]\
fn pinned_readback_reuses_staging_and_exposes_only_complete_frames(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
@{crates/svpflow-host/src/opencl.rs:54:0:24} unmap(\
        _@{crates/svpflow2/src/gpu.rs:257:8:25}\
        _: ClMem,\
        _: ClMem,\
        _: u32,\
    @{crates/svpflow-capi/src/host.rs:1164:0:16}void,\
        _: ClMem,\
    @{crates/svpflow-capi/src/host.rs:1489}\
@{crates/svpflow2/src/gpu.rs:1687:8:26}\
    }\
\
@{crates/svpflow1/src/analyse/params.rs:387:4:20}ing = [0; 8];\
@{crates/svpflow2/src/light.rs:352:0:13}pu = mock_context()?;\
    gpu.profile.@{crates/svpflow-host/src/hardware.rs:530:8:25}false;\
    gpu.test_dispatch()?.core@{crates/svpflow1/src/analyse/gpu.rs:930:28:50} = unmap;\
    locked(&gpu.pins)?.push(Pin {\
        mem: handle(8),\
        ptr: staging@{crates/svpflow1/src/analyse/metric.rs:1578:48:62}\
@{crates/svpflow2/src/peel.rs:952:12:29}ging.len(),\
    });\
@{crates/svpflow-capi/src/host.rs:60:0:13}y, @{crates/svpflow-core/src/smooth.rs:1140:13:30}@{crates/svpflow-core/src/renderer.rs:1036:63:75}3], [0; 1]);\
@{crates/svpflow1/src/analyse/metric.rs:80:8:22}nder(&gpu, [&mut y, &mut u[..2], &mut v])@{crates/svpflow-capi/src/host.rs:754:64:76}\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}y, [0; 4]);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}locked(&gpu.pins)?.len(), 1);\
@{crates/svpflow1/src/analyse/metric.rs:80:8:22}nder(&gpu, [&mut y, &mut u, &mut v]@{crates/svpflow2/src/gpu/vram.rs:101:40:52};\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}(y, u, v), ([4; 4], [3; 3], [1; 1]));\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}locked(&gpu.pins)?.len(), 1);\
    @{crates/svpflow-core/src/params.rs:247}\
}
