1i\
@{crates/svpflow-core/src/smooth.rs:123}\
    @{crates/svpflow-core/src/smooth.rs:124}\
    @{crates/svpflow-core/src/metadata.rs:71}\
    @{crates/svpflow-core/src/metadata.rs:72}\
    @{crates/svpflow-core/src/metadata.rs:73}\
    @{crates/svpflow-core/src/metadata.rs:74}\
}
$a\
@{crates/svpflow-core/src/smooth_options.rs:861}\
    pub(crate) fn classify(&self, samples: impl IntoIterator<Item = (i32, u8)>) -> i32 {\
        @{crates/svpflow-core/src/metadata.rs:395}\
        @{crates/svpflow-core/src/metadata.rs:396}\
        @{crates/svpflow-core/src/metadata.rs:397}\
        @{crates/svpflow-core/src/metadata.rs:398}\
        for (sad, luma) in samples {\
            let score = @{crates/svpflow-core/src/smooth.rs:259:31:78}\
            if score < self.zero {\
                @{crates/svpflow1/src/super_build.rs:108}\
            }\
            @{crates/svpflow-core/src/smooth.rs:283}\
            if score >= self.scene {\
                @{crates/svpflow-core/src/metadata.rs:407}\
            } else if score >= self.m2 {\
                @{crates/svpflow-core/src/metadata.rs:409}\
            } else if score >= self.m1 {\
                @{crates/svpflow-core/src/metadata.rs:411}\
            }\
        }\
        let required = self@{crates/svpflow-core/src/smooth.rs:292:29:68}\
        @{crates/svpflow-core/src/metadata.rs:415}\
            3\
        @{crates/svpflow-core/src/metadata.rs:417}\
            2\
        @{crates/svpflow-core/src/params.rs:8}\
            @{crates/svpflow-core/src/metadata.rs:420}\
        }\
    }\
}
