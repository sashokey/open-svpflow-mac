1i\
@{crates/svpflow1/src/analyse/gpu_chain.rs:1}\
    CL_OUT_OF_HOST_MEMORY, @{crates/svpflow2/src/gpu.rs:11:4:40}UNORM_INT16, ClCommandQueue,\
    ClContext, ClDeviceId, ClEvent, ClKernel, ClMem, ClProgram, GpuBuf, GpuContext, ImageSlot,\
    KernelParams, MotionField, OpenCl, Pin, RenderFrame, Shared,\
};\
@{crates/svpflow-core/src/smooth.rs:8}\
use std::ffi::{CStr, c_char, c_void};\
@{crates/svpflow1/src/analyse/gpu_chain.rs:7}\
@{crates/svpflow-capi/src/lib.rs:9:0:28}MutexGuard};
$a\
fn handle(id: usize) -> ClMem {\
    std::ptr::without_provenance_mut(id)\
}\
\
unsafe extern "C" fn no_info(_: ClDeviceId, _: u32, _: usize, _: ClMem, _: *mut usize) -> i32 {\
    -1\
}\
\
unsafe extern "C" fn create_queue(\
    _: ClContext,\
    _: ClDeviceId,\
    _: u64,\
    _: *mut i32,\
) -> ClCommandQueue {\
    handle(1)\
}\
\
unsafe extern "C" fn create_kernel(_: ClProgram, name: *const c_char, err: *mut i32) -> ClKernel {\
    if unsafe { CStr::from_ptr(name) } == c"render_frame" {\
        unsafe { *err = -46 };\
        return null_mut();\
    }\
    handle(2)\
}\
\
unsafe extern "C" fn create_buffer(\
    _: ClContext,\
    _: u64,\
    @{crates/svpflow-host/src/alloc.rs:11}\
    _: ClMem,\
    _: *mut i32,\
) -> ClMem {\
    handle(size)\
}\
\
unsafe extern "C" fn success(_: ClMem) -> i32 {\
    CL_SUCCESS\
}\
\
unsafe extern "C" fn set_arg(_: ClKernel, _: u32, _: usize, _: *const c_void) -> i32 {\
    CL_SUCCESS\
}\
\
unsafe extern "C" fn enqueue_kernel(\
    _: ClCommandQueue,\
    _: ClKernel,\
    _: u32,\
    _: *const usize,\
    _: *const usize,\
    _: *const usize,\
    _: u32,\
    _: *const c_void,\
    event: ClMem,\
@{crates/svpflow-host/src/context.rs:151}\
    if !event.is_null() {\
        unsafe { *event.cast::<ClEvent>() = handle(10) };\
    }\
    CL_SUCCESS\
}\
\
fn locked<T>(mutex: &Mutex<T>@{crates/svpflow-capi/src/lib.rs:213:0:12}@{crates/svpflow1/src/analyse/gpu.rs:795:47:62}T@{crates/svpflow-wasm/src/lib.rs:541:80:92}\
    mutex@{crates/svpflow2/src/nvof.rs:420:42:59}@{crates/svpflow-capi/src/lib.rs:73:16:29}@{crates/svpflow-core/src/params.rs:262:40:52}\
}\
\
static SHARED: S@{crates/svpflow1/src/analyse/gpu_chain.rs:300:13:29}\
@{crates/svpflow-capi/src/host.rs:373:0:13}@{crates/svpflow1/src/analyse/gpu_chain.rs:334}\
@{crates/svpflow1/src/analyse/gpu.rs:272:0:13}@{crates/svpflow1/src/analyse/gpu_chain.rs:334}\
    variant@{crates/svpflow1/src/analyse/gpu.rs:552:23:49}\
};\
\
fn mock_opencl(@{crates/svpflow1/src/super_filter.rs:126:0:14}enCl, String> {\
    EVENTS.take();\
    let mu@{crates/svpflow1/src/analyse/gpu.rs:485:10:40} }?;\
    cl.core.GetDeviceInfo = no_info;\
    cl.core.CreateCommandQueue = create_queue;\
    cl.core.CreateKernel = create_kernel;\
    cl.core.CreateBuffer = create_buffer;\
    cl.core.Finish = success;\
    cl.core.Flush = success;\
    cl.core.SetKernelArg = set_arg;\
    cl.core.WaitForEvents = wait;\
    cl.core.ReleaseEvent = release;\
    cl.core.EnqueueReadBuffer = read;\
    cl.core.EnqueueNDRangeKernel = enqueue_kernel;\
    cl.core.ReleaseMemObject = success;\
    cl.ReleaseCommandQueue = success;\
    cl.RetainCommandQueue = success;\
    cl.ReleaseKernel = success;\
    Ok(cl)\
}\
\
fn mock_context@{crates/svpflow-host/src/opencl.rs:232:22:35}@{crates/svpflow2/src/gpu/layer.rs:5:56:68}String> {\
@{crates/svpflow1/src/analyse/gpu.rs:485:4:17}mock_opencl()?;\
    let mu@{crates/svpflow1/src/analyse/gpu.rs:392:10:27}@{crates/svpflow2/src/blend.rs:730:39:51}on_device(cl, @{crates/svpflow1/src/analyse/gpu.rs:487:53:66}SHARED, 1, 8, false) }?;\
    gpu.profile.unified_memory = true;\
    {\
@{crates/svpflow2/src/gpu/blend.rs:878:4:27}locked(&gpu.units[0])?;\
        unit.variant_kernels.push((1, handle(4)));\
        unit.motion[0] = ImageSlot {\
            mem: handle(5),\
            width: 1,\
            @{crates/svpflow1/src/analyse_filter.rs:336}\
            data_type: CL_UNORM_INT16,\
        };\
        unit.motion_key[0] = 0;\
    }\
    Ok(gpu)\
}\
\
#[test]\
fn missing_upload_kernel_releases_the_copy_kernel_and_all_queues(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
@{crates/svpflow-host/src/opencl.rs:40:0:24} no_@{crates/svpflow2/src/gpu.rs:559:16:29}(\
        @{crates/svpflow2/src/gpu.rs:94}\
        @{crates/svpflow-capi/src/host.rs:49}\
        er@{crates/svpflow-capi/src/host.rs:1347:8:20}\
    ) -> ClKernel {\
        if @{crates/svpflow-capi/src/host.rs:1099:20:51} == c@{crates/svpflow2/src/gpu.rs:557:43:56} {\
@{crates/svpflow2/src/blend.rs:704:0:22}err = -46 };\
@{crates/svpflow2/src/gpu/layer.rs:196:0:20}ull_mut();\
        }\
@{crates/svpflow-host/src/vs4.rs:503:0:23}_@{crates/svpflow1/src/analyse/gpu.rs:1065:41:61}, err) }\
    }\
\
@{crates/svpflow-core/src/smooth_engine.rs:201:0:14} = mock_opencl()?;\
    cl.core.@{crates/svpflow-host/src/opencl.rs:64:11:26}no_@{crates/svpflow2/src/gpu.rs:559:16:29};\
    @{crates/svpflow2/src/gpu.rs:457:22:44} = release;\
   @{crates/svpflow1/src/analyse/gpu.rs:631:26:44}= release;\
@{crates/svpflow2/src/reference.rs:854:4:30}@{crates/svpflow2/src/blend.rs:730:39:51}on_device(cl, @{crates/svpflow1/src/analyse/gpu.rs:487:53:66}SHARED, 1, 8, false) };\
@{crates/svpflow1/src/analyse/metric.rs:80:8:22}sult.is_err());\
    assert_eq!(EVENTS.take(), [Release(2), Release(1), Release(1), Release(1)]);\
    @{crates/svpflow-core/src/params.rs:161}\
}\
\
#[test]\
fn blend_can_start_without_an_unrelated_render_kernel(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
@{crates/svpflow-capi/src/lib.rs:265:8:22}mock_context()?;\
@{crates/svpflow2/src/blend.rs:289:4:34}4, 4, 2, 1.0@{crates/svpflow2/src/peel.rs:634:40:56}0)\
@{crates/svpflow-wasm/src/lib.rs:364:4:20}could not start blend")?;\
    @{crates/svpflow2/src/blend.rs:313}\
    @{crates/svpflow-core/src/params.rs:161}\
}\
\
#[derive(Debug, PartialEq)]\
enum Event {\
    Wait(u32),\
    Release(usize),\
}\
\
use Event::{Release, Wait};\
\
@{crates/svpflow-core/src/smooth.rs:21}\
    static EVENTS: RefCell<Vec<Event>> = const { RefCell::new(Vec::new()) };\
}\
\
unsafe extern "C" fn wait(count: u32, _: *const ClEvent) -> i32 {\
    EVENTS.with_borrow_mut(|events| events.push(Wait(count)));\
    CL_SUCCESS\
}\
\
unsafe extern "C" fn fail_wait(count: u32, events: *const ClEvent) -> i32 {\
    if count > 1 {\
        return CL_OUT_OF_RESOURCES;\
    }\
    unsafe { wait(count, events) }\
}\
\
unsafe extern "C" fn fail(_: ClCommandQueue) -> i32 {\
    CL_OUT_OF_HOST_MEMORY\
}\
\
unsafe extern "C" fn release(event: ClEvent) -> i32 {\
    EVENTS.with_borrow_mut(|events| events.push(Release(event.addr())));\
    CL_SUCCESS\
}\
\
unsafe extern "C" fn read(\
    _: ClCommandQueue,\
    _: ClMem,\
    _: u32,\
    @{crates/svpflow1/src/analyse/gpu_stub.rs:46}\
    @{crates/svpflow-host/src/alloc.rs:24}\
    output: ClMem,\
    count: u32,\
    waits: *const c_void,\
    event: ClMem,\
@{crates/svpflow-host/src/context.rs:151}\
    if bytes == 2 {\
        return CL_OUT_OF_RESOURCES;\
    }\
    if bytes == 4\
        && (count != 1 || waits.is_null() || unsafe { *waits.cast::<ClEvent>() } != handle(10))\
    {\
        return -1;\
    }\
    let@{crates/svpflow2/src/filter.rs:1052:7:19} u8@{crates/svpflow-host/src/hardware.rs:213:24:41} @{crates/svpflow-capi/src/host.rs:249}\
        return CL_OUT_OF_RESOURCES;\
    };\
    @{crates/svpflow1/src/half.rs:18}\
        *event.cast::<ClEvent>() = handle(10 + bytes);\
@{crates/svpflow-core/src/smooth.rs:5202:24:48}bytes(output@{crates/svpflow-core/src/smooth.rs:5246:43:59}alue, bytes);\
    }\
    CL_SUCCESS\
}\
\
fn hold_upload(@{crates/svpflow2/src/blend.rs:608:8:24}@{crates/svpflow2/src/nvof.rs:415:4:20}()@{crates/svpflow-wasm/src/lib.rs:541:80:92}\
    let owner = Arc::new(());\
    locked(&gpu.units[0])?.held.push(super::HeldUpload::Probe {\
        _owner@{crates/svpflow-capi/src/host.rs:649:16:30}owner),\
    });\
    Ok(owner)\
}\
\
fn render(gpu: &GpuContext, [y, u, v]: [&mut [u8]; 3]) -> Option<()> {\
    let params = KernelParams {\
        algorithm: 1,\
        width: 1,\
        @{crates/svpflow1/src/analyse_filter.rs:336}\
        ..Default::default()\
    };\
    let src = [GpuBuf(handle(3), null_mut()); 3];\
    gpu.render_frame(RenderFrame {\
        sources: [src, src],\
        outputs: [(y, 4), (u, 1), (v, 1)],\
        params: [params; 3],\
        motion: MotionField {\
            key: 0,\
            grid: (1, 1),\
            vectors: [(&[0], &[0]); 4],\
            coverage: (&[], &[]),\
            area: None,\
            cover: None,\
        },\
        @{crates/svpflow-core/src/smooth_options.rs:647}\
        layer: None,\
        fast: (0, false),\
    })\
}\
\
#[test]\
fn read_failure_settles_started_transfers_and_releases_completed_uploads(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
@{crates/svpflow-capi/src/lib.rs:265:8:22}mock_context()?;\
@{crates/svpflow-core/src/renderer.rs:748:12:24}r = hold_upload(&gpu)?;\
    assert!(render(&gpu, [&mut [0; 4], &mut [0; 2], &mut [0; 1]]).is_none());\
    assert_eq!(EVENTS.take(), [Wait(1), Release(14), Release(10)]);\
    assert_eq!(Arc::strong_count(&owner), 1);\
    assert_eq!(locked(&gpu.dst_pool)?.len(), 1);\
    @{crates/svpflow-core/src/params.rs:161}\
}\
\
#[test]\
fn failed_queue_drain_defers_uploads_and_discards_destinations(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
@{crates/svpflow2/src/light.rs:352:0:13}pu = mock_context()?;\
@{crates/svpflow-core/src/renderer.rs:748:12:24}r = hold_upload(&gpu)?;\
    gpu.cl.core.Finish = fail;\
    assert!(render(&gpu, [&mut [0; 4], &mut [0; 2], &mut [0; 1]]).is_none());\
    assert!(gpu.cpu_render());\
@{crates/svpflow-core/src/smooth.rs:2641:8:20}locked(&gpu.dst_pool)?@{crates/svpflow2/src/gpu.rs:1936:39:52}\
    assert_eq!(Arc::strong_count(&owner), 2);\
    gpu.cl.core.Finish = success;\
    drop(gpu);\
    assert_eq!(Arc::strong_count(&owner), 1);\
    @{crates/svpflow-core/src/params.rs:161}\
}\
\
#[test]\
fn failed_read_wait_keeps_submitted_uploads_until_the_queue_drains(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
@{crates/svpflow2/src/light.rs:352:0:13}pu = mock_context()?;\
@{crates/svpflow-core/src/renderer.rs:748:12:24}r = hold_upload(&gpu)?;\
    gpu.cl.core.WaitForEvents = fail_wait;\
    gpu.cl.core.Finish = fail;\
    assert!(render(&gpu, [&mut [0; 4], &mut [0; 3], &mut [0; 1]]).is_none());\
    assert_eq!(\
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
    assert_eq!(Arc::strong_count(&owner), 2);\
    assert!(gpu.cpu_render());\
    gpu.cl.core.Finish = success;\
    drop(gpu);\
    assert_eq!(Arc::strong_count(&owner), 1);\
    @{crates/svpflow-core/src/params.rs:161}\
}\
\
#[test]\
fn failed_flush_releases_the_kernel_event_without_starting_reads(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
@{crates/svpflow2/src/light.rs:352:0:13}pu = mock_context()?;\
    gpu.cl.core.Flush = fail;\
    assert!(render(&gpu, [&mut [0; 4], &mut [0; 3], &mut [0; 1]]).is_none());\
    assert_eq!(EVENTS.take(), [Release(10)]);\
    assert_eq!(locked(&gpu.dst_pool)?.len(), 1);\
    @{crates/svpflow-core/src/params.rs:161}\
}\
\
#[test]\
fn completed_reads_return_all_planes_and_@{crates/svpflow-host/src/context.rs:406:8:21}s_once(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
@{crates/svpflow-capi/src/lib.rs:265:8:22}mock_context()?;\
    let (mut y, mut u, mut v) = ([0; 4], [0; 3], [0; 1]);\
@{crates/svpflow1/src/analyse/metric.rs:80:8:22}nder(&gpu, [&mut y, &mut u, &mut v]@{crates/svpflow2/src/gpu/vram.rs:101:40:52};\
    assert_eq!((y, u, v), ([4; 4], [3; 3], [1; 1]));\
    assert_eq!(\
        EVENTS.take(),\
        [Wait(3), Release(14), Release(13), Release(11), Release(10)]\
    );\
    assert_eq!(locked(&gpu.dst_pool)?.len(), 1);\
    @{crates/svpflow-core/src/params.rs:161}\
}\
\
#[test]\
fn pinned_readback_reuses_staging_and_exposes_only_complete_frames(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
    unsafe extern "C" fn unmap(\
        _: ClCommandQueue,\
        _: ClMem,\
        _: ClMem,\
        _: u32,\
        _: *const c_void,\
        _: ClMem,\
    @{crates/svpflow-host/src/context.rs:151}\
        CL_SUCCESS\
    }\
\
    let mut staging = [0; 8];\
@{crates/svpflow2/src/light.rs:352:0:13}pu = mock_context()?;\
    gpu.profile.unified_memory = false;\
    gpu.cl.core.EnqueueUnmapMemObject = unmap;\
    locked(&gpu.pins)?.push(Pin {\
        mem: handle(8),\
        ptr: staging.as_mut_ptr(),\
        size: staging.len(),\
    });\
    let (mut y, mut u, mut v) = ([0; 4], [0; 3], [0; 1]);\
    assert!(render(&gpu, [&mut y, &mut u[..2], &mut v]).is_none());\
    assert_eq!(y, [0; 4]);\
    assert_eq!(locked(&gpu.pins)?.len(), 1);\
@{crates/svpflow1/src/analyse/metric.rs:80:8:22}nder(&gpu, [&mut y, &mut u, &mut v]@{crates/svpflow2/src/gpu/vram.rs:101:40:52};\
    assert_eq!((y, u, v), ([4; 4], [3; 3], [1; 1]));\
    assert_eq!(locked(&gpu.pins)?.len(), 1);\
    @{crates/svpflow-core/src/params.rs:161}\
}
