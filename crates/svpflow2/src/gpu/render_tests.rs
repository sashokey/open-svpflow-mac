use super::*;
use std::ffi::{CStr, c_char};
use std::ptr::null_mut;
use std::sync::Mutex;

fn handle(id: usize) -> ClMem {
    std::ptr::without_provenance_mut(id)
}

unsafe extern "C" fn no_info(_: ClDeviceId, _: u32, _: usize, _: ClMem, _: *mut usize) -> i32 {
    -1
}

unsafe extern "C" fn create_queue(
    _: ClContext,
    _: ClDeviceId,
    _: u64,
    _: *mut i32,
) -> ClCommandQueue {
    handle(1)
}

unsafe extern "C" fn create_kernel(_: ClProgram, name: *const c_char, err: *mut i32) -> ClKernel {
    if unsafe { CStr::from_ptr(name) } == c"render_frame" {
        unsafe { *err = -46 };
        return null_mut();
    }
    handle(2)
}

unsafe extern "C" fn create_buffer(
    _: ClContext,
    _: u64,
    size: usize,
    _: ClMem,
    _: *mut i32,
) -> ClMem {
    handle(size)
}

unsafe extern "C" fn success(_: ClMem) -> i32 {
    CL_SUCCESS
}

unsafe extern "C" fn set_arg(_: ClKernel, _: u32, _: usize, _: *const c_void) -> i32 {
    CL_SUCCESS
}

unsafe extern "C" fn enqueue_kernel(
    _: ClCommandQueue,
    _: ClKernel,
    _: u32,
    _: *const usize,
    _: *const usize,
    _: *const usize,
    _: u32,
    _: *const c_void,
    event: ClMem,
) -> i32 {
    if !event.is_null() {
        unsafe { *event.cast::<ClEvent>() = handle(10) };
    }
    CL_SUCCESS
}

fn gpu() -> GpuContext {
    let mut cl = unsafe { OpenCl::load() }.unwrap();
    cl.core.GetDeviceInfo = no_info;
    cl.core.CreateCommandQueue = create_queue;
    cl.core.CreateKernel = create_kernel;
    cl.core.CreateBuffer = create_buffer;
    cl.core.Finish = success;
    cl.core.Flush = success;
    cl.core.SetKernelArg = set_arg;
    cl.core.EnqueueNDRangeKernel = enqueue_kernel;
    cl.core.ReleaseMemObject = success;
    cl.ReleaseCommandQueue = success;
    cl.RetainCommandQueue = success;
    cl.ReleaseKernel = success;
    static SHARED: Shared = Shared {
        context: null_mut(),
        program: null_mut(),
        variants: Mutex::new(Vec::new()),
    };
    let mut gpu = unsafe { GpuContext::on_device(cl, null_mut(), &SHARED, 1, 8, false) }.unwrap();
    gpu.profile.unified_memory = true;
    gpu
}

#[test]
fn blend_can_start_without_an_unrelated_render_kernel() {
    let gpu = gpu();
    let job = gpu.blend_begin(4, 4, 2, 1.0, false, false, 0).unwrap();
    gpu.blend_abort(job);
}
