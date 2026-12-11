pub struct SceneLimits {
    pub blocks: i32,
    pub zero: i32,
    pub m1: i32,
    pub m2: i32,
    pub scene: i32,
}

impl SceneLimits {
    pub(crate) fn classify(&self, samples: impl IntoIterator<Item = (i32, u8)>) -> i32 {
        let mut considered = 0;
        let mut scene_count = 0;
        let mut m2_count = 0;
        let mut m1_count = 0;
        for (sad, luma) in samples {
            let score = sad.wrapping_mul(255) / i32::from(luma.max(1));
            if score < self.zero {
                continue;
            }
            considered += 1;
            if score >= self.scene {
                scene_count += 1;
            } else if score >= self.m2 {
                m2_count += 1;
            } else if score >= self.m1 {
                m1_count += 1;
            }
        }
        let required = self.blocks.wrapping_mul(considered) / 100;
        if required <= scene_count {
            3
        } else if required <= scene_count + m2_count {
            2
        } else {
            i32::from(required <= scene_count + m2_count + m1_count)
        }
    }
}
