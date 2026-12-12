const RATE_OVERFLOW: (i64, i64) = (0, 0);

#[derive(Clone, Copy)]
pub struct Timing {
    pub fps_num: i64,
    pub fps_den: i64,
    pub frame_num: i64,
    pub frame_den: i64,
}

impl Timing {
    pub fn new(
        source_fps_num: i64,
        source_fps_den: i64,
        absolute: bool,
        rate_num: i64,
        rate_den: i64,
    ) -> Self {
        let rate = normalize(non_zero(rate_num), non_zero(rate_den));
        let (fps, ratio) = if absolute {
            (rate, multiply_rates(rate, (source_fps_den, source_fps_num)))
        } else if source_fps_num == 0 || source_fps_den == 0 {
            ((0, 1), (0, 1))
        } else {
            (multiply_rates(rate, (source_fps_num, source_fps_den)), rate)
        };
        Self {
            fps_num: fps.0,
            fps_den: fps.1,
            frame_num: ratio.0,
            frame_den: ratio.1,
        }
    }

    pub(crate) fn is_representable(self) -> bool {
        self.fps_den != 0 && self.frame_den != 0
    }

    pub fn source_frame(self, frame: i32, round_nearest: bool) -> i32 {
        if self.frame_num == 0 {
            return frame;
        }
        let scaled = i128::from(frame) * i128::from(self.frame_den);
        let divisor = i128::from(self.frame_num);
        let bias = if round_nearest { divisor / 2 } else { 0 };
        clamp_i32_128((scaled + bias) / divisor)
    }

    pub fn phase_256(self, frame: i32, source_frame: i32) -> i32 {
        if self.frame_num <= 0 {
            return 0;
        }
        let scaled = i128::from(frame).saturating_mul(i128::from(self.frame_den));
        let whole = i128::from(source_frame).saturating_mul(i128::from(self.frame_num));
        let remainder = scaled.saturating_sub(whole);
        if remainder <= 0 {
            return 0;
        }
        clamp_i32_128(
            remainder
                .saturating_mul(512)
                .saturating_add(i128::from(self.frame_num))
                / i128::from(self.frame_num).saturating_mul(2),
        )
    }

    pub fn raw_phase_256(self, frame: i32, source_frame: i32) -> f64 {
        (f64::from(frame) * as_f64(self.frame_den) / as_f64(self.frame_num)
            - f64::from(source_frame))
            * 256.0
    }

    pub fn output_phase_256(self, frame: i32) -> i32 {
        if self.frame_num <= 0 {
            return 0;
        }
        let scaled = i128::from(frame).saturating_mul(i128::from(self.frame_den));
        let remainder = scaled.rem_euclid(i128::from(self.frame_num));
        clamp_i32_128(
            remainder
                .saturating_mul(512)
                .saturating_add(i128::from(self.frame_num))
                / i128::from(self.frame_num).saturating_mul(2),
        )
    }

    pub fn scene_phase_256(self, raw: f64, mode: i64) -> i32 {
        let step = as_f64(self.frame_den) * 256.0 / as_f64(self.frame_num);
        if !raw.is_finite() || !step.is_finite() || step <= 0.0 {
            return 0;
        }
        let left_floor = (raw / step).floor();
        let left_rem = raw - left_floor * step;
        let left_floor = trunc_i32(left_floor);
        let left = if mode > 1 {
            if trunc_i32(left_rem) > 0 {
                left_floor
            } else {
                left_floor.saturating_sub(1).max(0)
            }
        } else {
            left_floor + i32::from(trunc_i32(left_rem) >= trunc_i32((left_rem - step).abs()))
        };
        let right_floor = ((256.0 - raw - 0.001) / step).floor();
        let right_rem = 256.0 - (right_floor * step + raw);
        let right = trunc_i32(right_floor)
            + i32::from(if mode > 1 {
                (right_rem - step).abs() < 0.1
            } else {
                trunc_i32(right_rem) > trunc_i32((right_rem - step).abs())
            });
        let total = left.saturating_add(right);
        if total == 0 {
            return 0;
        }
        let phase = left.saturating_mul(256) / total;
        if (mode & !2) == 0 {
            phase
        } else if left > right {
            256 - (right.saturating_mul(256) / total) / 2
        } else {
            phase / 2
        }
    }

    pub fn scale_frame_count(self, frames: i32) -> i32 {
        if frames <= 0 || self.frame_den == 0 {
            return frames;
        }
        let intervals = i128::from(frames) - 1;
        let scaled = intervals * i128::from(self.frame_num) / i128::from(self.frame_den);
        clamp_i32_128(scaled + 1)
    }
}

fn non_zero(value: i64) -> i64 {
    if value == 0 { 1 } else { value }
}

fn multiply_rates((num, den): (i64, i64), (factor_num, factor_den): (i64, i64)) -> (i64, i64) {
    if let (Some(n), Some(d)) = (num.checked_mul(factor_num), den.checked_mul(factor_den)) {
        return normalize(n, d);
    }
    let (factor_num, factor_den) = normalize(factor_num, factor_den);
    let (num, factor_den) = normalize(num, factor_den);
    let (factor_num, den) = normalize(factor_num, den);
    match (num.checked_mul(factor_num), den.checked_mul(factor_den)) {
        (Some(n), Some(d)) => (n, d),
        _ => RATE_OVERFLOW,
    }
}

fn normalize(num: i64, den: i64) -> (i64, i64) {
    if num == 0 || den == 0 {
        return (0, 1);
    }
    let Ok(divisor) = i64::try_from(gcd(num.unsigned_abs(), den.unsigned_abs())) else {
        return (1, 1);
    };
    (num / divisor, den / divisor)
}

pub(crate) fn gcd(mut left: u64, mut right: u64) -> u64 {
    while right != 0 {
        let next = left % right;
        left = right;
        right = next;
    }
    left
}

#[allow(clippy::cast_precision_loss)]
fn as_f64(value: i64) -> f64 {
    value as f64
}

#[allow(clippy::cast_possible_truncation)]
fn trunc_i32(value: f64) -> i32 {
    if value.is_nan() {
        0
    } else if value >= f64::from(i32::MAX) {
        i32::MAX
    } else if value <= f64::from(i32::MIN) {
        i32::MIN
    } else {
        value.trunc() as i32
    }
}

fn clamp_i32_128(value: i128) -> i32 {
    i32::try_from(value).unwrap_or(if value.is_negative() {
        i32::MIN
    } else {
        i32::MAX
    })
}

#[cfg(test)]
mod tests {
    use super::Timing;
    use crate::params;
    use crate::smooth_options::{Options, SourceInfo};

    fn output_frames(input: &[u8], frames: i32) -> i32 {
        let source = SourceInfo {
            fps_num: 1,
            fps_den: 1,
            width: 640,
            height: 360,
        };
        let mut options = Options::from_value(&params::parse(input).unwrap(), 0);
        options.normalize_scene_mode(0, &source);
        assert!(options.validate(0).is_ok());
        assert!(options.validate_timing(0, &source).is_ok());
        options.timing(&source).scale_frame_count(frames)
    }

    #[test]
    fn maximum_rate_includes_the_last_frame_before_clamping() {
        let input = b"{rate:{num:9223372036854775807,den:1}}";
        assert_eq!(output_frames(input, 2), i32::MAX);
    }

    #[test]
    fn minimum_rate_numerator_can_be_divided_by_negative_one() {
        let input = b"{rate:{num:-9223372036854775808,den:-1}}";
        assert_eq!(output_frames(input, 2), i32::MAX);
    }

    #[test]
    fn large_rate_factors_preserve_the_quotient_before_clamping() {
        let input = b"{rate:{num:9223372036854775807,den:9223372036854775806}}";
        assert_eq!(output_frames(input, 3), 3);
    }

    #[test]
    fn large_relative_rate_preserves_source_indices_and_phase() {
        let timing = Timing::new(
            1,
            1,
            false,
            8_000_000_000_000_000_001,
            4_000_000_000_000_000_000,
        );
        assert_eq!(timing.scale_frame_count(4), 7);
        assert_eq!(timing.source_frame(5, false), 2);
        assert_eq!(timing.source_frame(5, true), 2);
        assert_eq!(timing.source_frame(6, true), 3);
        assert_eq!(timing.phase_256(5, timing.source_frame(5, false)), 128);
    }

    #[test]
    fn reducible_rate_products_are_reduced_before_narrowing() {
        let relative = Timing::new(
            24,
            1,
            false,
            8_000_000_000_000_000_000,
            4_000_000_000_000_000_000,
        );
        assert_eq!((relative.fps_num, relative.fps_den), (48, 1));
        let absolute = Timing::new(
            6_000_000_000_000_000_000,
            3_000_000_000_000_000_000,
            true,
            4,
            1,
        );
        for timing in [absolute, relative] {
            assert_eq!(timing.scale_frame_count(4), 7);
            assert_eq!(timing.source_frame(5, false), 2);
            assert_eq!(timing.source_frame(5, true), 3);
        }
    }

    #[test]
    fn source_lookup_clamps_only_the_final_index() {
        let timing = Timing::new(1, 1, false, 1, i64::MAX);
        assert_eq!(timing.source_frame(2, false), i32::MAX);
        assert_eq!(timing.source_frame(-2, false), i32::MIN);
        let negative = Timing::new(1, 1, false, -1, i64::MIN);
        assert_eq!(negative.source_frame(1, false), i32::MAX);
    }

    #[test]
    fn equal_minimum_factors_cancel_before_multiplication() {
        let timing = Timing::new(24, 1, false, i64::MIN, i64::MIN);
        assert_eq!((timing.fps_num, timing.fps_den), (24, 1));
        assert_eq!((timing.frame_num, timing.frame_den), (1, 1));
    }

    #[test]
    fn unrepresentable_output_rate_or_frame_ratio_is_rejected() {
        let source = SourceInfo {
            fps_num: 24,
            fps_den: 1,
            width: 192,
            height: 128,
        };
        for input in [
            "{rate:{num:9223372036854775808,den:1}}",
            "{rate:{num:1,den:9223372036854775808}}",
            "{rate:{num:9223372036854775807,den:1}}",
            "{rate:{num:1,den:9223372036854775807,abs:true},scene:{mode:0}}",
        ] {
            let options = Options::from_value(&params::parse(input.as_bytes()).unwrap(), 0);
            assert!(options.validate_timing(0, &source).is_err(), "{input}");
            assert!(options.validate_timing(1, &source).is_err(), "{input}");
            let error = crate::smooth_engine::Engine::new(input, &source, &[])
                .err()
                .unwrap();
            assert!(error.contains("64-bit"), "{error}");
        }
    }
}
