use std::ptr;

use crate::{options::Timing, strings, video_format, vs};

pub(crate) struct PlaneApi {
    new_video_frame: vs::NewVideoFrame,
    copy_frame: Option<vs::CopyFrame>,
    free_frame: Option<vs::FreeFrame>,
    get_frame_props_ro: Option<vs::GetFramePropsRo>,
    get_frame_props_rw: Option<vs::GetFramePropsRw>,
    prop_get_int: Option<vs::PropGetInt>,
    prop_get_data: Option<vs::PropGetData>,
    prop_get_data_size: Option<vs::PropGetDataSize>,
    prop_delete_key: Option<vs::PropDeleteKey>,
    prop_set_int: Option<vs::PropSetInt>,
    get_stride: vs::GetStride,
    get_read_ptr: vs::GetReadPtr,
    get_write_ptr: vs::GetWritePtr,
}

#[derive(Clone, Copy)]
pub(crate) struct TimingProps {
    duration_num: i64,
    duration_den: i64,
    pts: Option<i64>,
}

#[derive(Clone, Copy)]
struct PlaneCopy {
    source: vs::ConstRaw,
    output: vs::Raw,
    plane: i32,
    width: usize,
    height: usize,
    pad_x: i32,
    pad_y: i32,
    bytes_per_sample: usize,
}

impl PlaneApi {
    pub(crate) unsafe fn load(vsapi: vs::ConstRaw) -> Option<Self> {
        Some(Self {
            new_video_frame: unsafe { vs::table_fn(vsapi, vs::NEW_VIDEO_FRAME) }?,
            copy_frame: unsafe { vs::table_fn(vsapi, vs::COPY_FRAME) },
            free_frame: unsafe { vs::table_fn(vsapi, vs::FREE_FRAME) },
            get_frame_props_ro: unsafe { vs::table_fn(vsapi, vs::GET_FRAME_PROPS_RO) },
            get_frame_props_rw: unsafe { vs::table_fn(vsapi, vs::GET_FRAME_PROPS_RW) },
            prop_get_int: unsafe { vs::table_fn(vsapi, vs::PROP_GET_INT) },
            prop_get_data: unsafe { vs::table_fn(vsapi, vs::PROP_GET_DATA) },
            prop_get_data_size: unsafe { vs::table_fn(vsapi, vs::PROP_GET_DATA_SIZE) },
            prop_delete_key: unsafe { vs::table_fn(vsapi, vs::PROP_DELETE_KEY) },
            prop_set_int: unsafe { vs::table_fn(vsapi, vs::PROP_SET_INT) },
            get_stride: unsafe { vs::table_fn(vsapi, vs::GET_STRIDE) }?,
            get_read_ptr: unsafe { vs::table_fn(vsapi, vs::GET_READ_PTR) }?,
            get_write_ptr: unsafe { vs::table_fn(vsapi, vs::GET_WRITE_PTR) }?,
        })
    }

    #[allow(clippy::too_many_arguments)]
    pub(crate) unsafe fn selected_copy(
        &self,
        source: vs::ConstRaw,
        timing_source: vs::ConstRaw,
        next_source: vs::ConstRaw,
        core: vs::Raw,
        input: &vs::VideoInfo,
        output: &vs::VideoInfo,
        padding: (i32, i32),
        bytes_per_sample: usize,
        position: FramePosition,
    ) -> vs::ConstRaw {
        if source.is_null() || input.format.is_null() {
            return source;
        }
        let shared = padding == (0, 0)
            && output.width == input.width
            && output.height == input.height
            && self.copy_frame.is_some();
        let frame = unsafe {
            match self.copy_frame {
                Some(copy_frame) if shared => copy_frame(source, core),
                _ => {
                    (self.new_video_frame)(input.format, output.width, output.height, source, core)
                }
            }
        };
        if frame.is_null() {
            return source;
        }
        if !shared && !unsafe { self.copy_planes(source, frame, input, padding, bytes_per_sample) }
        {
            if let Some(free_frame) = self.free_frame {
                unsafe { free_frame(frame.cast_const()) };
            }
            return source;
        }
        unsafe {
            self.copy_interpolated_timing(timing_source, next_source, frame, position);
        };
        if let Some(free_frame) = self.free_frame {
            unsafe { free_frame(source) };
        }
        frame.cast_const()
    }

    pub(crate) unsafe fn new_frame(
        &self,
        format: vs::ConstRaw,
        width: i32,
        height: i32,
        prop_src: vs::ConstRaw,
        core: vs::Raw,
    ) -> Option<vs::Raw> {
        let frame = unsafe { (self.new_video_frame)(format, width, height, prop_src, core) };
        (!frame.is_null()).then_some(frame)
    }

    pub(crate) unsafe fn free(&self, frame: vs::ConstRaw) {
        if let Some(free_frame) = self.free_frame {
            unsafe { free_frame(frame) };
        }
    }

    pub(crate) unsafe fn blend_frames(
        &self,
        source: vs::ConstRaw,
        next_source: vs::ConstRaw,
        info: &vs::VideoInfo,
        weight: i32,
        core: vs::Raw,
    ) -> Option<vs::ConstRaw> {
        let width = usize_positive(info.width)?;
        let height = usize_positive(info.height)?;
        let sample_bytes = if video_format::needs_8bit_vec_src(info) {
            2
        } else {
            1
        };
        let (chroma_x, chroma_y) = video_format::chroma_divisors(info);
        let selected = if weight <= 128 { source } else { next_source };
        let output =
            unsafe { self.new_frame(info.format, info.width, info.height, selected, core) }?;
        let blend = || -> Option<()> {
            for plane in 0..3 {
                let (width, height) = if plane == 0 {
                    (width, height)
                } else {
                    (
                        width / usize::try_from(chroma_x).ok()?,
                        height / usize::try_from(chroma_y).ok()?,
                    )
                };
                let (left, left_stride, left_len) =
                    unsafe { self.read_plane(source, plane, height) }?;
                let (right, right_stride, right_len) =
                    unsafe { self.read_plane(next_source, plane, height) }?;
                let (dest, dest_stride, dest_len) =
                    unsafe { self.write_plane(output, plane, height) }?;
                let row_len = width.checked_mul(sample_bytes)?;
                if row_len > left_stride || row_len > right_stride || row_len > dest_stride {
                    return None;
                }
                let left = unsafe { std::slice::from_raw_parts(left, left_len) };
                let right = unsafe { std::slice::from_raw_parts(right, right_len) };
                let dest = unsafe { std::slice::from_raw_parts_mut(dest, dest_len) };
                let weight = u32::try_from(weight.clamp(0, 256)).ok()?;
                for row in 0..height {
                    let left = &left[row * left_stride..row * left_stride + row_len];
                    let right = &right[row * right_stride..row * right_stride + row_len];
                    let dest = &mut dest[row * dest_stride..row * dest_stride + row_len];
                    if sample_bytes == 1 {
                        for ((dest, &left), &right) in dest.iter_mut().zip(left).zip(right) {
                            *dest = ((u32::from(left) * (256 - weight) + u32::from(right) * weight)
                                >> 8) as u8;
                        }
                    } else {
                        for ((dest, left), right) in dest
                            .as_chunks_mut::<2>()
                            .0
                            .iter_mut()
                            .zip(left.as_chunks::<2>().0)
                            .zip(right.as_chunks::<2>().0)
                        {
                            let left = u32::from(u16::from_ne_bytes([left[0], left[1]]));
                            let right = u32::from(u16::from_ne_bytes([right[0], right[1]]));
                            let value = ((left * (256 - weight) + right * weight) >> 8) as u16;
                            dest.copy_from_slice(&value.to_ne_bytes());
                        }
                    }
                }
            }
            Some(())
        };
        if blend().is_none() {
            unsafe { self.free(output.cast_const()) };
            return None;
        }
        Some(output.cast_const())
    }

    pub(crate) unsafe fn copy_interpolated_timing(
        &self,
        source: vs::ConstRaw,
        next_source: vs::ConstRaw,
        output: vs::Raw,
        position: FramePosition,
    ) {
        let mut timing = unsafe { self.read_timing(source) };
        let current = position.duration(timing);
        let next = if position.crosses_boundary() {
            position.duration(unsafe { self.read_timing(next_source) })
        } else {
            current
        };
        (timing.duration_num, timing.duration_den) = position
            .output_duration(current, next)
            .unwrap_or((position.rate.fps_den, position.rate.fps_num));
        if let Some(pts) = timing.pts {
            timing.pts = Some(pts.saturating_add(position.offset_us(current)));
        }
        unsafe { self.write_timing(output, timing) };
    }

    pub(crate) unsafe fn scene_change_next(&self, frame: vs::ConstRaw) -> bool {
        let (Some(get_props), Some(get_int)) = (self.get_frame_props_ro, self.prop_get_int) else {
            return false;
        };
        let props = unsafe { get_props(frame) };
        if props.is_null() {
            return false;
        }
        let mut err = 0;
        let value = unsafe {
            get_int(
                props,
                strings::SCENE_CHANGE_NEXT.as_ptr().cast(),
                0,
                &raw mut err,
            )
        };
        value != 0
    }

    pub(crate) unsafe fn dovi_changed(&self, left: vs::ConstRaw, right: vs::ConstRaw) -> bool {
        let left = unsafe { self.read_data(left, strings::DOVI) };
        let right = unsafe { self.read_data(right, strings::DOVI) };
        dovi_changed(&left, &right)
    }

    pub(crate) unsafe fn read_plane(
        &self,
        frame: vs::ConstRaw,
        plane: i32,
        height: usize,
    ) -> Option<(*const u8, usize, usize)> {
        let ptr = unsafe { (self.get_read_ptr)(frame, plane) };
        let stride = usize_positive(unsafe { (self.get_stride)(frame, plane) })?;
        (!ptr.is_null()).then_some((ptr, stride, stride.saturating_mul(height)))
    }

    pub(crate) unsafe fn write_plane(
        &self,
        frame: vs::Raw,
        plane: i32,
        height: usize,
    ) -> Option<(*mut u8, usize, usize)> {
        let ptr = unsafe { (self.get_write_ptr)(frame, plane) };
        let stride = usize_positive(unsafe { (self.get_stride)(frame.cast_const(), plane) })?;
        (!ptr.is_null()).then_some((ptr, stride, stride.saturating_mul(height)))
    }

    unsafe fn copy_planes(
        &self,
        source: vs::ConstRaw,
        output: vs::Raw,
        info: &vs::VideoInfo,
        padding: (i32, i32),
        bytes_per_sample: usize,
    ) -> bool {
        let (pad_x, pad_y) = padding;
        let Some(width) = usize_positive(info.width) else {
            return false;
        };
        let Some(height) = usize_positive(info.height) else {
            return false;
        };
        let (chroma_x_div, chroma_y_div) = video_format::chroma_divisors(info);
        let (Ok(chroma_x_div), Ok(chroma_y_div)) =
            (usize::try_from(chroma_x_div), usize::try_from(chroma_y_div))
        else {
            return false;
        };
        let y = unsafe {
            self.copy_plane(PlaneCopy {
                source,
                output,
                plane: 0,
                width,
                height,
                pad_x,
                pad_y,
                bytes_per_sample,
            })
        };
        let u = unsafe {
            self.copy_plane(PlaneCopy {
                source,
                output,
                plane: 1,
                width: width / chroma_x_div,
                height: height / chroma_y_div,
                pad_x: pad_x / i32::try_from(chroma_x_div).unwrap_or(1),
                pad_y: pad_y / i32::try_from(chroma_y_div).unwrap_or(1),
                bytes_per_sample,
            })
        };
        let v = unsafe {
            self.copy_plane(PlaneCopy {
                source,
                output,
                plane: 2,
                width: width / chroma_x_div,
                height: height / chroma_y_div,
                pad_x: pad_x / i32::try_from(chroma_x_div).unwrap_or(1),
                pad_y: pad_y / i32::try_from(chroma_y_div).unwrap_or(1),
                bytes_per_sample,
            })
        };
        y && u && v
    }

    unsafe fn copy_plane(&self, copy: PlaneCopy) -> bool {
        let src = unsafe { (self.get_read_ptr)(copy.source, copy.plane) };
        let dst = unsafe { (self.get_write_ptr)(copy.output, copy.plane) };
        if src.is_null() || dst.is_null() {
            return false;
        }
        let src_stride = unsafe { (self.get_stride)(copy.source, copy.plane) };
        let dst_stride = unsafe { (self.get_stride)(copy.output.cast_const(), copy.plane) };
        let (Some(src_stride), Some(dst_stride), Some(x), Some(y)) = (
            isize_positive(src_stride),
            isize_positive(dst_stride),
            isize_nonnegative(copy.pad_x),
            isize_nonnegative(copy.pad_y),
        ) else {
            return false;
        };
        let row_len = copy.width.saturating_mul(copy.bytes_per_sample);
        let dst_offset = y
            .saturating_mul(dst_stride)
            .saturating_add(x.saturating_mul(isize::try_from(copy.bytes_per_sample).unwrap_or(0)));
        for row in 0..copy.height {
            let row = isize::try_from(row).unwrap_or(isize::MAX);
            unsafe {
                ptr::copy_nonoverlapping(
                    src.offset(row.saturating_mul(src_stride)),
                    dst.offset(dst_offset.saturating_add(row.saturating_mul(dst_stride))),
                    row_len,
                );
            }
        }
        true
    }

    unsafe fn read_timing(&self, frame: vs::ConstRaw) -> TimingProps {
        let mut timing = TimingProps {
            duration_num: 0,
            duration_den: 1,
            pts: None,
        };
        let (Some(get_props), Some(get_int)) = (self.get_frame_props_ro, self.prop_get_int) else {
            return timing;
        };
        let props = unsafe { get_props(frame) };
        if props.is_null() {
            return timing;
        }
        if let (Some(num), Some(den)) = (
            unsafe { read_int(get_int, props, strings::DURATION_NUM) },
            unsafe { read_int(get_int, props, strings::DURATION_DEN) },
        ) && num >= 0
            && den >= 0
        {
            timing.duration_num = num;
            timing.duration_den = den;
        }
        timing.pts = unsafe { read_int(get_int, props, strings::PTS) };
        timing
    }

    unsafe fn read_data(&self, frame: vs::ConstRaw, key: &'static [u8]) -> Vec<u8> {
        let (Some(get_props), Some(get_data), Some(get_size)) = (
            self.get_frame_props_ro,
            self.prop_get_data,
            self.prop_get_data_size,
        ) else {
            return Vec::new();
        };
        let props = unsafe { get_props(frame) };
        if props.is_null() {
            return Vec::new();
        }
        let mut err = 0;
        let size = unsafe { get_size(props, key.as_ptr().cast(), 0, &raw mut err) };
        let Ok(size) = usize::try_from(size) else {
            return Vec::new();
        };
        let data = unsafe { get_data(props, key.as_ptr().cast(), 0, &raw mut err) };
        if data.is_null() || size == 0 {
            Vec::new()
        } else {
            unsafe { std::slice::from_raw_parts(data.cast::<u8>(), size) }.to_vec()
        }
    }

    pub(crate) unsafe fn copy(&self, frame: vs::ConstRaw, core: vs::Raw) -> Option<vs::Raw> {
        let copy = unsafe { (self.copy_frame?)(frame, core) };
        (!copy.is_null()).then_some(copy)
    }

    pub(crate) unsafe fn set_duration(&self, frame: vs::Raw, num: i64, den: i64) {
        let mut timing = unsafe { self.read_timing(frame.cast_const()) };
        timing.duration_num = num;
        timing.duration_den = den;
        unsafe { self.write_timing(frame, timing) };
    }

    unsafe fn write_timing(&self, frame: vs::Raw, timing: TimingProps) {
        let (Some(get_props), Some(set_int)) = (self.get_frame_props_rw, self.prop_set_int) else {
            return;
        };
        let props = unsafe { get_props(frame) };
        if props.is_null() {
            return;
        }
        if timing.duration_num >= 0 && timing.duration_den >= 0 {
            unsafe {
                set_int(
                    props,
                    strings::DURATION_NUM.as_ptr().cast(),
                    timing.duration_num,
                    0,
                );
                set_int(
                    props,
                    strings::DURATION_DEN.as_ptr().cast(),
                    timing.duration_den,
                    0,
                );
            }
        }
        if let Some(pts) = timing.pts {
            unsafe { set_int(props, strings::PTS.as_ptr().cast(), pts, 0) };
        } else if let Some(delete_key) = self.prop_delete_key {
            unsafe { delete_key(props, strings::PTS.as_ptr().cast()) };
        }
    }
}

fn dovi_changed(left: &[u8], right: &[u8]) -> bool {
    if left.len() != right.len() {
        return true;
    }
    if left.is_empty() {
        return false;
    }
    if left.len() != 0xA5C {
        return left != right;
    }
    dovi_section_changed(left, right, 0x54, 0x58, 0x7C)
        || dovi_section_changed(left, right, 0x3AC, 0x3B0, 0x3D4)
        || dovi_section_changed(left, right, 0x704, 0x708, 0x72C)
}

fn dovi_section_changed(
    left: &[u8],
    right: &[u8],
    count_offset: usize,
    values_offset: usize,
    flags_offset: usize,
) -> bool {
    let count = usize::from(left.get(count_offset).copied().unwrap_or(0));
    if count != usize::from(right.get(count_offset).copied().unwrap_or(0)) {
        return true;
    }
    let value_len = count.saturating_mul(4);
    range(left, values_offset, value_len) != range(right, values_offset, value_len)
        || range(left, flags_offset, count) != range(right, flags_offset, count)
}

fn range(data: &[u8], offset: usize, len: usize) -> &[u8] {
    data.get(offset..offset.saturating_add(len)).unwrap_or(&[])
}

pub(crate) struct FramePosition {
    rate: Timing,
    phase: i128,
}

impl FramePosition {
    pub(crate) fn new(rate: Timing, frame: i32, source: i32) -> Self {
        let phase = i128::from(frame) * i128::from(rate.frame_den)
            - i128::from(source) * i128::from(rate.frame_num);
        Self { rate, phase }
    }

    fn duration(&self, props: TimingProps) -> (i64, i64) {
        if props.duration_num > 0 && props.duration_den > 0 {
            return (props.duration_num, props.duration_den);
        }
        reduced(
            i128::from(self.rate.fps_den) * i128::from(self.rate.frame_num),
            i128::from(self.rate.fps_num) * i128::from(self.rate.frame_den),
        )
        .unwrap_or((self.rate.fps_den, self.rate.fps_num))
    }

    fn crosses_boundary(&self) -> bool {
        self.phase + i128::from(self.rate.frame_den) > i128::from(self.rate.frame_num)
    }

    fn output_duration(&self, current: (i64, i64), next: (i64, i64)) -> Option<(i64, i64)> {
        let period = i128::from(self.rate.frame_num);
        let step = i128::from(self.rate.frame_den);
        let (num, den) = (i128::from(current.0), i128::from(current.1));
        if current == next {
            return reduced(num * step, den * period);
        }
        let left = (period - self.phase).clamp(0, step.max(0));
        let right = step - left;
        let next_den = i128::from(next.1);
        let first = (num * next_den).checked_mul(left)?;
        let second = (i128::from(next.0) * den).checked_mul(right)?;
        reduced(
            first.checked_add(second)?,
            (den * next_den).checked_mul(period)?,
        )
    }

    fn offset_us(&self, (num, den): (i64, i64)) -> i64 {
        let scaled = self
            .phase
            .saturating_mul(i128::from(num))
            .saturating_mul(1_000_000);
        let divisor = i128::from(den) * i128::from(self.rate.frame_num);
        let offset = scaled.checked_div(divisor).unwrap_or(0);
        i64::try_from(offset.clamp(i128::from(i64::MIN), i128::from(i64::MAX))).unwrap_or(0)
    }
}

fn reduced(num: i128, den: i128) -> Option<(i64, i64)> {
    if num <= 0 || den <= 0 {
        return None;
    }
    let (mut a, mut b) = (num, den);
    while b != 0 {
        (a, b) = (b, a % b);
    }
    Some((i64::try_from(num / a).ok()?, i64::try_from(den / a).ok()?))
}

unsafe fn read_int(
    get_int: vs::PropGetInt,
    props: vs::ConstRaw,
    key: &'static [u8],
) -> Option<i64> {
    let mut err = 0;
    let value = unsafe { get_int(props, key.as_ptr().cast(), 0, &raw mut err) };
    (err == 0).then_some(value)
}

fn usize_positive(value: i32) -> Option<usize> {
    usize::try_from(value).ok().filter(|value| *value > 0)
}

fn isize_positive(value: i32) -> Option<isize> {
    isize::try_from(value).ok().filter(|value| *value > 0)
}

fn isize_nonnegative(value: i32) -> Option<isize> {
    isize::try_from(value).ok().filter(|value| *value >= 0)
}
