3s~^(.{12})(.{27})$~\1options::Timing, \2~
14i\
    prop_delete_key: Option<vs::PropDeleteKey>,
24s~^(.{9})(.{3}).{1}$~\1Option<\2>,~
50i\
            prop_delete_key@{crates/svpflow2/src/frame.rs:47:24:64}DELETE_KEY) },
68i\
@{crates/svpflow1/src/analyse/recalc.rs:715:8:24}: &FramePosition,
68,69d
97s~^(.{77}).{13}(.{3}).{2}$~\1posi\2n);~
205i\
@{crates/svpflow1/src/analyse/recalc.rs:715:8:24}: &FramePosition,
205,206d
209i\
        let current = position.duration(timing);\
        let next = if position.crosses_boundary() {\
            position.duration(@{crates/svpflow2/src/frame.rs:211:23:63})\
        @{crates/svpflow2/src/frame.rs:216}\
            current\
        };\
        @{crates/svpflow2/src/frame.rs:210:42:84} = position\
            .output_duration(current, next)\
            .unwrap_or((position.rate.fps_den, position.rate.fps_num));\
        if let Some(pts) = timing.pts {\
            timing.pts = Some(pts.saturating_add(position.offset_us(current)));
209,224d
374s~^(.{17}).{2}$~\1None,~
392i\
        timing.pts @{crates/svpflow2/src/frame.rs:392:25:76};
392,394d
435s~^(.{50})(.*)$~\1mut \2~
443i\
        if timing.duration_num.max(timing.duration_den) > i64::from(i32::MAX)\
            && let Some(data_size) = self.prop_get_data_size\
        {\
            @{crates/svpflow2/src/blend.rs:95}\
            let size = unsafe { data_size(props, c"_MP_IMAGE".as_ptr(), 0, &raw mut error) };\
            if error == 0 && size > 0 {\
                timing.fit_mpv_duration();\
            }\
        }
459i\
        if let Some(pts) = timing.pts {\
            unsafe { @{crates/svpflow2/src/frame.rs:460:12:57}pts, 0) };\
        } else if let Some(delete_key) = self.prop_delete_key {\
            unsafe { delete_key@{crates/svpflow2/src/frame.rs:460:19:55}) };
459,460d
500i\
impl TimingProps {\
    fn fit_mpv_duration(&mut self) {\
        let num = i128::from(self.duration_num);\
        let den = i128::from(self.duration_den);\
        if num <= 0 || den <= 0 {\
            @{crates/svpflow2/src/frame.rs:437}\
        }\
        let limit = i128::from(i32::MAX);\
        let timescale = (limit * den / num).clamp(1, 1_000_000_000);\
        let ticks = ((num * timescale + den / 2) / den).clamp(1, limit);\
        if let Some(duration) = reduced(ticks, timescale) {\
            (self.duration_num, self.duration_den) = duration;\
        }\
    }\
}\
\
pub(crate) struct FramePosition {\
    rate: Timing,\
    phase: i128,\
}\
\
impl FramePosition {\
    pub(crate) fn new(rate: Timing, frame: i32, source: i32) -> Self {\
        let phase = i128::from(frame) * i128::from(rate.frame_den)\
            - i128::from(source) * i128::from(rate.frame_num);\
        Self { rate, phase }\
    }\
\
    fn duration(&self, props: TimingProps) -> (i64, i64) {\
        if props.duration_num > 0 && props.duration_den > 0 {\
            return (props.duration_num, props.duration_den);\
        }\
        reduced(\
            i128::from(self.rate.fps_den) * i128::from(self.rate.frame_num),\
            i128::from(self.rate.fps_num) * i128::from(self.rate.frame_den),\
        )\
        .unwrap_or((self.rate.fps_den, self.rate.fps_num))\
    }\
\
    fn crosses_boundary(&self) -> bool {\
        self.phase + i128::from(self.rate.frame_den) > i128::from(self.rate.frame_num)\
    }\
\
    fn output_duration(&self, current: (i64, i64), next: (i64, i64)) -> Option<(i64, i64)> {\
        let period = i128::from(self.rate.frame_num);\
        let step = i128::from(self.rate.frame_den);\
        let (num, den) = (i128::from(current.0), i128::from(current.1));\
        if current == next {\
            return reduced(num * step, den * period);\
        }\
        let left = (period - self.phase).clamp(0, step.max(0));\
        let right = step - left;\
        let next_den = i128::from(next.1);\
        let first = (num * next_den).checked_mul(left)?;\
        let second = (i128::from(next.0) * den).checked_mul(right)?;\
        reduced(\
            first.checked_add(second)?,\
            (den * next_den).checked_mul(period)?,\
        )\
    }\
\
    fn offset_us(&self, (num, den): (i64, i64)) -> i64 {\
        let scaled = self\
            .phase\
            .saturating_mul(i128::from(num))\
            .saturating_mul(1_000_000);\
        let divisor = i128::from(den) * i128::from(self.rate.frame_num);\
        let offset = scaled.checked_div(divisor).unwrap_or(0);\
        i64::try_from(offset.clamp(i128::from(i64::MIN), i128::from(i64::MAX))).unwrap_or(0)
500,504d
508i\
fn reduced(num: i128, den: i128) -> Option<(i64, i64)> {\
    if num <= 0 || den <= 0 {\
        @{crates/svpflow2/src/frame.rs:195}
508,522d
524i\
    @{crates/svpflow-host/src/avs.rs:225}\
    @{crates/svpflow-host/src/avs.rs:226}\
        @{crates/svpflow-host/src/avs.rs:227}\
    }\
    Some((i64::try_from(num / a).ok()?, i64::try_from(den / a).ok()?))
