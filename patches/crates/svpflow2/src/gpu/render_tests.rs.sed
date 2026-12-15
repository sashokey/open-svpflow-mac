1i\
@{crates/svpflow1/src/analyse/gpu_chain.rs:1}\
    CL_OUT_OF_HOST_MEMORY, @{crates/svpflow2/src/gpu.rs:11:4:40}UNORM_INT16, ClCommandQueue,\
    ClContext, ClDeviceId, ClEvent, ClKernel, ClMem, ClProgram, GpuBuf, GpuContext, ImageSlot,\
    KernelParams, MotionField, OpenCl, Pin, RenderFrame, Shared,\
};\
@{crates/svpflow-core/src/smooth.rs:8}\
use std::ffi::{CStr, c_char, c_void};\
@{crates/svpflow1/src/analyse/gpu_chain.rs:7}\
@{crates/svpflow2/src/still.rs:1}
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
fn mock_context() -> GpuContext {\
    EVENTS.take();\
    let mut cl = unsafe { OpenCl::load() }.unwrap();\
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
    static SHARED: Shared = Shared {\
        context: null_mut(),\
        program: null_mut(),\
        variants: Mutex::new(Vec::new()),\
    };\
    let mut gpu = unsafe { GpuContext::on_device(cl, null_mut(), &SHARED, 1, 8, false) }.unwrap();\
    gpu.profile.unified_memory = true;\
    {\
        let mut unit = gpu.units[0].lock().unwrap();\
        unit.variant_kernels.push((1, handle(4)));\
        unit.motion[0] = ImageSlot {\
            mem: handle(5),\
            width: 1,\
            @{crates/svpflow1/src/analyse_filter.rs:336}\
            data_type: CL_UNORM_INT16,\
        };\
        unit.motion_key[0] = 0;\
    }\
    gpu\
}\
\
#[test]\
fn blend_can_start_without_an_unrelated_render_kernel() {\
    let gpu = mock_context();\
    let job = gpu.blend_begin(4, 4, 2, 1.0, false, false, 0).unwrap();\
    @{crates/svpflow2/src/blend.rs:313}\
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
    @{crates/svpflow1/src/half.rs:18}\
        *event.cast::<ClEvent>() = handle(10 + bytes);\
        std::ptr::write_bytes(output.cast::<u8>(), bytes as u8, bytes);\
    }\
    CL_SUCCESS\
}\
\
fn hold_upload(gpu: &GpuContext) -> Arc<()> {\
    let owner = Arc::new(());\
    gpu.units[0]\
        @{crates/svpflow2/src/gpu/blend.rs:120}\
        .unwrap()\
        @{crates/svpflow2/src/gpu/layer.rs:94}\
        .push(Box::new(Arc::clone(&owner)));\
    owner\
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
fn read_failure_settles_started_transfers_and_releases_completed_uploads() {\
    let gpu = mock_context();\
    let owner = hold_upload(&gpu);\
    assert!(render(&gpu, [&mut [0; 4], &mut [0; 2], &mut [0; 1]]).is_none());\
    assert_eq!(EVENTS.take(), [Wait(1), Release(14), Release(10)]);\
    assert_eq!(Arc::strong_count(&owner), 1);\
    assert_eq!(gpu.dst_pool.lock().unwrap().len(), 1);\
}\
\
#[test]\
fn failed_queue_drain_defers_uploads_and_discards_destinations() {\
    let mut gpu = mock_context();\
    let owner = hold_upload(&gpu);\
    gpu.cl.core.Finish = fail;\
    assert!(render(&gpu, [&mut [0; 4], &mut [0; 2], &mut [0; 1]]).is_none());\
    assert!(gpu.cpu_render());\
    assert!(gpu.dst_pool.lock().unwrap().is_empty());\
    assert_eq!(Arc::strong_count(&owner), 2);\
    gpu.cl.core.Finish = success;\
    drop(gpu);\
    assert_eq!(Arc::strong_count(&owner), 1);\
}\
\
#[test]\
fn failed_read_wait_keeps_submitted_uploads_until_the_queue_drains() {\
    let mut gpu = mock_context();\
    let owner = hold_upload(&gpu);\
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
}\
\
#[test]\
fn failed_flush_releases_the_kernel_event_without_starting_reads() {\
    let mut gpu = mock_context();\
    gpu.cl.core.Flush = fail;\
    assert!(render(&gpu, [&mut [0; 4], &mut [0; 3], &mut [0; 1]]).is_none());\
    assert_eq!(EVENTS.take(), [Release(10)]);\
    assert_eq!(gpu.dst_pool.lock().unwrap().len(), 1);\
}\
\
#[test]\
fn completed_reads_return_all_planes_and_release_events_once() {\
    let gpu = mock_context();\
    let (mut y, mut u, mut v) = ([0; 4], [0; 3], [0; 1]);\
    render(&gpu, [&mut y, &mut u, &mut v]).unwrap();\
    assert_eq!((y, u, v), ([4; 4], [3; 3], [1; 1]));\
    assert_eq!(\
        EVENTS.take(),\
        [Wait(3), Release(14), Release(13), Release(11), Release(10)]\
    );\
    assert_eq!(gpu.dst_pool.lock().unwrap().len(), 1);\
}\
\
#[test]\
fn pinned_readback_reuses_staging_and_exposes_only_complete_frames() {\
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
    let mut gpu = mock_context();\
    gpu.profile.unified_memory = false;\
    gpu.cl.core.EnqueueUnmapMemObject = unmap;\
    gpu.pins.lock().unwrap().push(Pin {\
        mem: handle(8),\
        ptr: staging.as_mut_ptr(),\
        size: staging.len(),\
    });\
    let (mut y, mut u, mut v) = ([0; 4], [0; 3], [0; 1]);\
    assert!(render(&gpu, [&mut y, &mut u[..2], &mut v]).is_none());\
    assert_eq!(y, [0; 4]);\
    assert_eq!(gpu.pins.lock().unwrap().len(), 1);\
    render(&gpu, [&mut y, &mut u, &mut v]).unwrap();\
    assert_eq!((y, u, v), ([4; 4], [3; 3], [1; 1]));\
    assert_eq!(gpu.pins.lock().unwrap().len(), 1);\
}
