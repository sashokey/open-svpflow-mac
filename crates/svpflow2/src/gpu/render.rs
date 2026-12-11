use std::ptr::{null, null_mut};
use std::sync::MutexGuard;

use super::{
    CL_FALSE, CL_SUCCESS, ClCommandQueue, ClEvent, ClKernel, ClMem, Cover, GpuBuf, GpuContext,
    HostBuffers, HostTransfers, KernelParams, Layer, Pin, StillMask, UV_PAIR_VARIANT, Unit,
    chroma_pair_supported, copy_stream, layer,
};

pub(crate) struct MotionField<'a> {
    pub key: i64,
    pub grid: (usize, usize),
    pub vectors: [(&'a [u16], &'a [u16]); 4],
    pub coverage: (&'a [u8], &'a [u8]),
    pub area: Option<(&'a [u8], &'a [u8])>,
    pub cover: Option<&'a Cover<'a>>,
}

pub(crate) struct RenderFrame<'a> {
    pub sources: [[GpuBuf; 3]; 2],
    pub outputs: [(&'a mut [u8], i32); 3],
    pub params: [KernelParams; 3],
    pub motion: MotionField<'a>,
    pub still: Option<StillMask>,
    pub layer: Option<&'a Layer>,
    pub fast: (u8, bool),
}

struct Variants {
    planes: [u32; 3],
    quad: bool,
    paired: bool,
}

impl RenderFrame<'_> {
    fn variants(&self, gpu: &GpuContext) -> Variants {
        let [y, u, v] = self.params;
        let unmasked = self.still.is_none() && self.layer.is_none();
        let quad = self.fast.1 && gpu.depth == 8 && unmasked;
        let fast_bits = u32::from(self.fast.0 >= 1) << 19 | u32::from(quad) << 20;
        let high = gpu.depth > 8;
        let base = if fast_bits == 0 {
            GpuContext::variant(&y, high)
        } else {
            GpuContext::base_variant(&y, high)
        };
        let layer = if self.layer.is_some() {
            layer::LAYER_VARIANT
        } else {
            0
        };
        let luma = base | gpu.mask_variant(self.still) | layer | fast_bits;
        let [chroma_u, chroma_v] = if fast_bits == 0 {
            [u, v].map(|params| GpuContext::standalone_chroma_variant(luma, &params, high))
        } else {
            [luma; 2]
        };
        let paired = cfg!(all(target_os = "macos", target_arch = "aarch64"))
            && fast_bits == 0
            && chroma_pair_supported(gpu.depth, y, u, v)
            && self.motion.area.is_none()
            && unmasked
            && gpu.hold.is_null()
            && self
                .sources
                .iter()
                .all(|src| src[1].0 == src[2].0 && src[1].1 == src[2].1);
        Variants {
            planes: [luma, chroma_u, chroma_v],
            quad,
            paired,
        }
    }

    fn images<'a>(&self, fields: [ClMem; 3], images: &'a mut [ClMem; 8]) -> &'a [ClMem] {
        images[..3].copy_from_slice(&fields);
        let mut count = 3;
        if let Some(StillMask(mask, _)) = self.still {
            images[count] = mask;
            count += 1;
        }
        if let Some(layer) = self.layer {
            let [fit, cover] = layer.images();
            let [current, next] = self.sources;
            images[count..count + 4].copy_from_slice(&[fit, cover, current[1].0, next[1].0]);
            count += 4;
        }
        &images[..count]
    }

    fn waits(&self) -> Vec<ClEvent> {
        let mut waits = GpuContext::source_waits(self.sources[0][0], self.sources[1][0]);
        if let Some(StillMask(_, ready)) = self.still
            && !ready.is_null()
        {
            waits.push(ready);
        }
        waits
    }
}

enum Uploads<'a> {
    Recording(MutexGuard<'a, Unit>),
    Submitted(HostBuffers),
    Complete,
}

struct RenderPass<'a> {
    gpu: &'a GpuContext,
    queue: ClCommandQueue,
    uploads: Uploads<'a>,
    dst: [(ClMem, usize); 3],
    kernel_done: ClEvent,
    pin: Option<Pin>,
}

impl Drop for RenderPass<'_> {
    fn drop(&mut self) {
        match &mut self.uploads {
            Uploads::Recording(unit) => self.gpu.finish_render_queue(unit),
            Uploads::Submitted(buffers) => {
                self.gpu.drain_uploads(self.queue, std::mem::take(buffers))
            }
            Uploads::Complete => {}
        }
        if !self.kernel_done.is_null() {
            unsafe { (self.gpu.cl.ReleaseEvent)(self.kernel_done) };
        }
        self.gpu.put_dst(self.dst);
        if let Some(pin) = self.pin.take() {
            self.gpu.put_pin(pin);
        }
    }
}

impl GpuContext {
    pub(crate) fn render_frame(&self, mut frame: RenderFrame<'_>) -> Option<()> {
        frame.layer = frame.layer.filter(|layer| !layer.is_empty());
        let _readback = self.readbacks.take()?;
        let mut unit = self.acquire();
        if self.queue_failed() {
            return None;
        }
        let variants = frame.variants(self);
        let kernel = self.variant_kernel(&mut unit.variant_kernels, variants.planes[0])?;
        let dst = self
            .dst_pool
            .lock()
            .ok()?
            .pop()
            .unwrap_or([(null_mut(), 0); 3]);
        self.host_buffers.restore(&mut unit);
        let mut pass = RenderPass {
            gpu: self,
            queue: unit.queue,
            uploads: Uploads::Recording(unit),
            dst,
            kernel_done: null_mut(),
            pin: None,
        };
        pass.enqueue(&frame, variants, kernel)?;
        pass.read_back(&mut frame.outputs)
    }

    fn paired_kernel(
        &self,
        unit: &mut Unit,
        frame: &RenderFrame<'_>,
        fields: &[ClMem; 3],
        v_mem: ClMem,
    ) -> Option<ClKernel> {
        let variant = Self::variant(&frame.params[1], false) | UV_PAIR_VARIANT;
        let kernel = self.variant_kernel(&mut unit.variant_kernels, variant)?;
        self.bind_render_images(kernel, fields)?;
        unsafe {
            if (self.cl.SetKernelArg)(kernel, 8, size_of::<ClMem>(), (&raw const v_mem).cast())
                != CL_SUCCESS
                || !self.set_i32(kernel, 9, frame.outputs[2].1)
                || !self.set_i32(kernel, 10, frame.params[2].offset_x)
            {
                return None;
            }
        }
        Some(kernel)
    }
}

impl RenderPass<'_> {
    fn enqueue(
        &mut self,
        frame: &RenderFrame<'_>,
        variants: Variants,
        kernel: ClKernel,
    ) -> Option<()> {
        let Uploads::Recording(unit) = &mut self.uploads else {
            return None;
        };
        let gpu = self.gpu;
        let fields = unsafe { gpu.render_fields(unit, &frame.params[0], &frame.motion) }?;
        let mut storage = [null_mut(); 8];
        let images = frame.images(fields, &mut storage);
        gpu.bind_render_images(kernel, images)?;
        for (slot, (data, _)) in self.dst.iter_mut().zip(&frame.outputs) {
            unsafe { gpu.ensure_buffer(slot, data.len()) }?;
        }
        let paired = if variants.paired {
            gpu.paired_kernel(unit, frame, &fields, self.dst[2].0)
        } else {
            None
        };
        let last = if paired.is_some() { 1 } else { 2 };
        let bytes = if gpu.depth > 8 { 2 } else { 1 };
        let waits = frame.waits();
        let mut active = kernel;
        for i in 0..=last {
            if let Some(pair) = paired.filter(|_| i == 1) {
                active = pair;
            } else if i > 0 && variants.planes[i] != variants.planes[i - 1] {
                active = gpu.variant_kernel(&mut unit.variant_kernels, variants.planes[i])?;
                gpu.bind_render_images(active, images)?;
            }
            unsafe {
                gpu.enqueue_plane(
                    self.queue,
                    active,
                    self.dst[i].0,
                    frame.outputs[i].1 / bytes,
                    frame.params[i],
                    frame.sources[0][i],
                    frame.sources[1][i],
                    if i == 0 { &waits } else { &[] },
                    if i == last {
                        &raw mut self.kernel_done
                    } else {
                        null_mut()
                    },
                    variants.quad,
                )
            }?;
        }
        (unsafe { gpu.note((gpu.cl.Flush)(self.queue)) } == CL_SUCCESS).then_some(())
    }

    fn read_back(mut self, outputs: &mut [(&mut [u8], i32); 3]) -> Option<()> {
        let Uploads::Recording(unit) = &mut self.uploads else {
            return None;
        };
        let size = outputs.iter().map(|(data, _)| data.len()).sum();
        self.pin = unsafe { self.gpu.take_pin(unit.xfer, size) };
        let mut reads = HostTransfers::new(self.gpu, unit.xfer);
        let mut offset = 0;
        for (index, (output, _)) in outputs.iter_mut().enumerate() {
            let target = match &self.pin {
                Some(pin) => unsafe { pin.ptr.add(offset) },
                None => output.as_mut_ptr(),
            };
            offset += output.len();
            let status = unsafe {
                self.gpu.note((self.gpu.cl.EnqueueReadBuffer)(
                    unit.xfer,
                    self.dst[index].0,
                    CL_FALSE,
                    0,
                    output.len(),
                    target.cast(),
                    u32::from(index == 0),
                    if index == 0 {
                        (&raw const self.kernel_done).cast()
                    } else {
                        null()
                    },
                    (&raw mut reads.events[index]).cast(),
                ))
            };
            if status != CL_SUCCESS {
                return None;
            }
        }
        self.uploads = Uploads::Submitted(unit.take_host_buffers());
        reads.wait().then_some(())?;
        if let Uploads::Submitted(held) = std::mem::replace(&mut self.uploads, Uploads::Complete)
            && !self.gpu.queue_failed()
        {
            self.gpu.host_buffers.recycle(held);
        }
        if let Some(pin) = &self.pin {
            let mut at = pin.ptr.cast_const();
            for (output, _) in outputs {
                unsafe {
                    copy_stream(at, output.as_mut_ptr(), output.len());
                    at = at.add(output.len());
                }
            }
        }
        Some(())
    }
}
