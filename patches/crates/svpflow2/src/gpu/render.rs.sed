1i\
use std::ptr::{null, null_mut};\
use std::sync::MutexGuard;
$a\
@{crates/svpflow1/src/analyse/gpu_chain.rs:1}\
    CL_FALSE, CL_SUCCESS, ClCommandQueue, ClEvent, ClKernel, ClMem, Cover, GpuBuf, GpuContext,\
    HostBuffers, HostTransfers, KernelParams, Layer, Pin, StillMask, UV_PAIR_VARIANT, Unit,\
    chroma_pair_supported, copy_stream, layer,\
};\
\
pub(crate) struct MotionField<'a> {\
    @{crates/svpflow2/src/gpu/cover.rs:9}\
    @{crates/svpflow-core/src/layer.rs:67}\
    pub vectors: [(&'a [u16], &'a [u16]); 4],\
    pub coverage: (&'a [u8], &'a [u8]),\
    pub area: Option<(&'a [u8], &'a [u8])>,\
    pub cover: Option<&'a Cover<'a>>,\
}\
\
pub(crate) struct RenderFrame<'a> {\
    pub sources: [[GpuBuf; 3]; 2],\
    pub outputs: [(&'a mut [u8], i32); 3],\
    pub params: [KernelParams; 3],\
    pub motion: MotionField<'a>,\
    pub still: Option<StillMask>,\
    pub layer: Option<&'a Layer>,\
    pub fast: (u8, bool),\
}\
\
struct Variants {\
    planes: [u32; 3],\
    @{crates/svpflow2/src/gpu.rs:1651}\
    paired: bool,\
}\
\
impl RenderFrame<'_> {\
    fn variants(&self, gpu: &GpuContext) -> Variants {\
        let [y, u, v] = self.params;\
        let unmasked = self.still.is_none() && self.layer.is_none();\
        let quad = self.fast.1 && gpu.depth == 8 && unmasked;\
        let fast_bits = u32::from(self.fast.0 >= 1) << 19 | u32::from(quad) << 20;\
        let high = gpu.depth > 8;\
        let base = if fast_bits == 0 {\
            GpuContext::variant(&y, high)\
        @{crates/svpflow-core/src/params.rs:8}\
            GpuContext::base_variant(&y, high)\
        };\
        let layer = if self.layer.is_some() {\
            @{crates/svpflow2/src/gpu.rs:1948}\
        @{crates/svpflow-core/src/params.rs:8}\
            0\
        };\
        let luma = base | gpu.mask_variant(self.still) | layer | fast_bits;\
        let [chroma_u, chroma_v] = if fast_bits == 0 {\
            [u, v].map(|params| GpuContext::standalone_chroma_variant(luma, &params, high))\
        @{crates/svpflow-core/src/params.rs:8}\
            [luma; 2]\
        };\
        let paired = cfg!(all(target_os = "macos", target_arch = "aarch64"))\
            && fast_bits == 0\
            && chroma_pair_supported(gpu.depth, y, u, v)\
            && self.motion.area.is_none()\
            && unmasked\
            && gpu.hold.is_null()\
            @{crates/svpflow2/src/reference.rs:1111}\
                .sources\
                @{crates/svpflow-core/src/params.rs:82}\
                .all(|src| src[1].0 == src[2].0 && src[1].1 == src[2].1);\
        Variants {\
            planes: [luma, chroma_u, chroma_v],\
            quad,\
            paired,\
        }\
    }\
\
    fn images<'a>(&self, fields: [ClMem; 3], images: &'a mut [ClMem; 8]) -> &'a [ClMem] {\
        images[..3].copy_from_slice(&fields);\
        @{crates/svpflow2/src/core.rs:2896}\
        if let Some(StillMask(mask, _)) = self.still {\
            images[count] = mask;\
            @{crates/svpflow-host/src/alloc.rs:148}\
        }\
        if let Some(layer) = self.layer {\
            @{crates/svpflow2/src/gpu/blend.rs:740}\
            let [current, next] = self.sources;\
            images[count..count + 4].copy_from_slice(&[fit, cover, current[1].0, next[1].0]);\
            @{crates/svpflow2/src/reference.rs:1694}\
        }\
        &images[..count]\
    }\
\
    fn waits(&self) -> Vec<ClEvent> {\
        let mut waits = GpuContext::source_waits(self.sources[0][0], self.sources[1][0]);\
        if let Some(StillMask(_, ready)) = self.still\
            && !ready.is_null()\
        {\
            @{crates/svpflow2/src/gpu.rs:1970}\
        }\
        @{crates/svpflow2/src/gpu.rs:1839}\
    }\
}\
\
enum Uploads<'a> {\
    Recording(MutexGuard<'a, Unit>),\
    Submitted(HostBuffers),\
    Complete,\
}\
\
struct RenderPass<'a> {\
    gpu: &'a GpuContext,\
    @{crates/svpflow2/src/gpu/layer.rs:57}\
    uploads: Uploads<'a>,\
    dst: [(ClMem, usize); 3],\
    kernel_done: ClEvent,\
    pin: Option<Pin>,\
}\
\
impl Drop for RenderPass<'_> {\
    @{crates/svpflow-core/src/threads.rs:15}\
        match &mut self.uploads {\
            Uploads::Recording(unit) => self.gpu.finish_render_queue(unit),\
            Uploads::Submitted(buffers) => {\
@{crates/svpflow1/src/analyse/gpu.rs:1024:0:26}rain_@{crates/svpflow2/src/peel.rs:184:39:52}@{crates/svpflow1/src/analyse/gpu.rs:1076}@{crates/svpflow1/src/analyse/gpu.rs:860:21:43}s));\
            }\
            Uploads::Complete => {}\
        }\
        if !self.kernel_done.is_null() {\
            @{crates/svpflow1/src/analyse/gpu.rs:1222:20:56}self.kernel_done) };\
        }\
        self.gpu.put_dst(self.dst);\
        if let Some(pin) = self.pin.take() {\
            self.gpu.put_pin(pin);\
        }\
    }\
}\
\
@{crates/svpflow2/src/gpu/cover.rs:42}\
    pub(crate) fn render_frame(&self, mut frame: RenderFrame<'_>) -> Option<()> {\
        frame.layer = frame.layer.filter(|layer| !layer.is_empty());\
        @{crates/svpflow2/src/gpu.rs:1937}\
        @{crates/svpflow2/src/gpu.rs:1938}\
        if self.queue_failed() {\
            @{crates/svpflow1/src/analyse/recalc.rs:56}\
        }\
        let variants = frame.variants(self);\
        let kernel @{crates/svpflow2/src/gpu.rs:1594:14:70}s.planes[0])?;\
        let dst = self\
            @{crates/svpflow2/src/gpu.rs:1988}\
            @{crates/svpflow2/src/gpu/blend.rs:120}\
            @{crates/svpflow2/src/core.rs:720}\
            @{crates/svpflow2/src/gpu.rs:1991}\
            .unwrap_or([(null_mut(), 0); 3]);\
        self.host_buffers.restore(&mut unit);\
        let mut pass = RenderPass {\
            @{crates/svpflow1/src/analyse/gpu.rs:784}\
            queue: unit.queue,\
            uploads: Uploads::Recording(unit),\
            @{crates/svpflow-core/src/renderer.rs:371}\
            kernel_done: null_mut(),\
            pin: None,\
        };\
        pass.enqueue(&frame, &variants, kernel)?;\
        pass.read_back(&mut frame.outputs)\
    }\
\
    fn paired_kernel(\
        @{crates/svpflow2/src/light.rs:55}\
        @{crates/svpflow2/src/gpu/cover.rs:152}\
        frame: &RenderFrame<'_>,\
        fields: &[ClMem; 3],\
        v_mem: ClMem,\
    @{crates/svpflow2/src/gpu.rs:1592}\
        let variant = Self::variant(&frame.params[1], false) | UV_PAIR_VARIANT;\
        let kernel @{crates/svpflow2/src/gpu.rs:1594:14:73}\
        self.bind_render_images(kernel, fields)?;\
        @{crates/svpflow1/src/half.rs:18}\
            if (self.cl.SetKernelArg)(kernel@{crates/svpflow2/src/gpu.rs:1964:43:80}v_mem).cast())\
                @{crates/svpflow2/src/gpu.rs:1630}\
                || !self.set_i32(kernel, 9, frame.outputs[2].1)\
                || !self.set_i32(kernel, 10, frame.params[2].offset_x)\
            {\
                @{crates/svpflow1/src/analyse/recalc.rs:56}\
            }\
        }\
        @{crates/svpflow2/src/gpu/cover.rs:75}\
    }\
}\
\
fn readback_size(@{crates/svpflow1/src/analyse/gpu.rs:1256:12:30}@{crates/svpflow1/src/analyse/gpu.rs:637:73:94}\
@{crates/svpflow-core/src/layer.rs:170:0:15}length@{crates/svpflow2/src/gpu.rs:448:40:54}try_fold(0, usize::checked_add)?;\
@{crates/svpflow2/src/frame.rs:541:0:20}size).ok()?;\
    Some(size)\
}\
\
fn check_outpu@{crates/svpflow-core/src/metadata.rs:177:37:65}tride: i32, bytes@{crates/svpflow2/src/light.rs:351:37:50}@{crates/svpflow2/src/gpu.rs:1692:66:90}\
@{crates/svpflow1/src/portable.rs:37:4:40}byt@{crates/svpflow-core/src/frame_math.rs:129:15:27}tride % bytes != 0 || stride / bytes < width {\
        @{crates/svpflow-core/src/metadata.rs:307}\
    }\
@{crates/svpflow2/src/reference.rs:788:4:20}height - 1)@{crates/svpflow2/src/core.rs:3435:36:55} / bytes)?@{crates/svpflow-core/src/renderer.rs:3026:28:46} - 1)?;\
@{crates/svpflow-core/src/metadata.rs:414:0:16}@{crates/svpflow-core/src/renderer.rs:2897:22:42}last).ok()? + 1)@{crates/svpflow2/src/core.rs:721:16:45}bytes).ok()?)?;\
    @{crates/svpflow-core/src/smooth.rs:298:21:34}length@{crates/svpflow2/src/gpu.rs:1655:37:52}\
}\
\
#[test]\
fn output_buffers_require_visible_rows_and_signed_pixel_indices() {\
    assert_eq!(check_output(4, 2, 8, 1, 12), Some(()));\
    assert_eq!(check_output(4, 2, 8, 1, 11), None);\
    assert_eq!(check_output(4, 2, 8, 2, 16), Some(()));\
    assert_eq!(check_output(4, 2, 7, 2, 16), None);\
    assert_eq!(check_output(4, 2, 3, 1, 16), None);\
    assert_eq!(check_output(0@{crates/svpflow1/src/analyse/metric.rs:768:24:36}), None);\
    assert_eq!(check_output(1, 0, 1, 1, 1), None);\
    assert_eq!(check_output(1, 2, -1, 1, 2), None);\
    assert_eq!(check_output(1, 2, i32::MAX, 1, usize::MAX), Some(()));\
    assert_eq!(check_output(2, 2, i32::MAX, 1, usize::MAX), None);\
    assert_eq!(check_output(1, 3, i32::MAX, 1, usize::MAX), None);\
}\
\
#[test]\
fn readback_size_rejects_wrapping_or_unaddressable_buffers() {\
    assert_eq!(readback_size([4, 3, 1]), Some(8));\
    assert_eq!(readback_size([usize::MAX, 1, 1]), None);\
    assert_eq!(readback_size([1, 1, usize::MAX]), None);\
    assert_eq!(readback_size([isize::MAX@{crates/svpflow-core/src/frame_math.rs:146:21:38}1, 0]), None);\
}\
\
impl RenderPass<'_> {\
    fn enqueue(\
        @{crates/svpflow1/src/analyse/gpu_stub.rs:44}\
        frame: &RenderFrame<'_>,\
@{crates/svpflow2/src/gpu.rs:2235:0:18}&Variants,\
        @{crates/svpflow2/src/gpu/blend.rs:67}\
    @{crates/svpflow2/src/reference.rs:92}\
        let Uploads::Recording(unit) = &mut self.uploads else {\
            @{crates/svpflow1/src/analyse/recalc.rs:56}\
        };\
        @{crates/svpflow1/src/analyse/gpu.rs:1172}\
        let bytes = if gpu.depth > 8 { 2 } else { 1 };\
        for (params@{crates/svpflow-capi/src/host.rs:768:18:38} frame.param@{crates/svpflow1/src/analyse/gpu_chain.rs:314:37:51}frame.outputs) {\
            check_output@{crates/svpflow1/src/analyse/gpu.rs:1699:30:60}*stride, bytes,@{crates/svpflow1/src/super_build.rs:254:62:74}?;\
        }\
        let fields = unsafe { gpu.render_fields(unit, &frame.params[0], &frame.motion) }?;\
        let mut storage = [null_mut(); 8];\
        let images = frame.images(fields, &mut storage);\
        gpu.bind_render_images(kernel, images)?;\
        for (slot, (data, _)) in self.dst.iter_mut().zip(&frame.outputs) {\
            unsafe { gpu.ensure_buffer(slot, data.len()) }?;\
        }\
        let paired = if variants.paired {\
            gpu.paired_kernel(unit, frame, &fields, self.dst[2].0)\
        @{crates/svpflow-core/src/params.rs:8}\
            @{crates/svpflow1/src/analyse/gpu_stub.rs:25}\
        };\
        let last = if paired.is_some() { 1 } else { 2 };\
        let waits = frame.waits();\
        let mut active = kernel;\
        for i in 0..=last {\
            if let Some(pair) = paired.filter(|_| i == 1) {\
                active = pair;\
            } else if i > 0 && variants.planes[i] != variants.planes[i - 1] {\
                active = gpu@{crates/svpflow2/src/gpu.rs:1594:20:70}s.planes[i])?;\
                gpu.bind_render_images(active, images)?;\
            }\
            @{crates/svpflow1/src/half.rs:18}\
                gpu.enqueue_plane(\
                    self.queue,\
                    active,\
                    self.dst[i].0,\
                    frame.outputs[i].1 / bytes,\
                    frame.params[i],\
                    frame.sources[0][i],\
                    frame.sources[1][i],\
                    if i == 0 { &waits } else { &[] },\
                    if i == last {\
                        &raw mut self.kernel_done\
                    @{crates/svpflow-core/src/params.rs:8}\
                        @{crates/svpflow1/src/analyse/gpu_chain.rs:192}\
                    },\
                    variants.quad,\
                )\
            }?;\
        }\
        (unsafe { gpu.note((gpu.cl.Flush)(self.queue)) } == CL_SUCCESS).then_some(())\
    }\
\
    fn read_back(mut self, outputs: &mut [(&mut [u8], i32); 3]) -> Option<()> {\
        let Uploads::Recording(unit) = &mut self.uploads else {\
            @{crates/svpflow1/src/analyse/recalc.rs:56}\
        };\
@{crates/svpflow1/src/analyse/gpu.rs:1288:4:23}readback_size(outpu@{crates/svpflow2/src/peel.rs:335:23:41}|(data, _)@{crates/svpflow-host/src/context.rs:318:13:25}@{crates/svpflow1/src/analyse/gpu.rs:588}\
        self.pin = unsafe { self.gpu.take_pin(unit.xfer, size) };\
        let mut reads = HostTransfers::new(self.gpu, unit.xfer);\
        @{crates/svpflow1/src/super_build.rs:59}\
        for (index, (output, _)) in outputs.iter_mut().enumerate() {\
            let target = match &self.pin {\
                Some(pin) => unsafe { pin.ptr.add(offset) },\
                @{crates/svpflow2/src/gpu.rs:2064}\
            };\
            @{crates/svpflow2/src/gpu.rs:2066}\
            @{crates/svpflow2/src/gpu/cover.rs:105}\
                self.gpu.note(@{crates/svpflow1/src/analyse/gpu_chain.rs:807:16:48}\
                    unit.xfer,\
                    self.dst[index].0,\
                    @{crates/svpflow2/src/gpu/cover.rs:109}\
                    0,\
                    @{crates/svpflow2/src/gpu.rs:2077}\
                    @{crates/svpflow2/src/gpu.rs:2078}\
                    u32::from(index == 0),\
                    if index == 0 {\
                        (&raw const self.kernel_done).cast()\
                    @{crates/svpflow-core/src/params.rs:8}\
                        null()\
                    },\
                    (&raw mut reads.events[index]).cast(),\
                ))\
            };\
            @{crates/svpflow2/src/gpu/cover.rs:130}\
                @{crates/svpflow1/src/analyse/recalc.rs:56}\
            }\
        }\
        self.uploads = Uploads::Submitted(unit.take_host_buffers());\
        reads.wait().then_some(())?;\
        if let Uploads::Submitted(held) = std::mem::replace(&mut self.uploads, Uploads::Complete)\
            && !self.gpu.queue_failed()\
        {\
            self.gpu.host_buffers.recycle(held);\
        }\
        if let Some(pin) = &self.pin {\
            @{crates/svpflow2/src/gpu.rs:2114}\
            for (output, _) in outputs {\
                @{crates/svpflow1/src/half.rs:18}\
                    @{crates/svpflow2/src/gpu.rs:2116}\
                    @{crates/svpflow2/src/gpu.rs:2117}\
                }\
            }\
        }\
        @{crates/svpflow2/src/reference.rs:127}\
    }\
}
