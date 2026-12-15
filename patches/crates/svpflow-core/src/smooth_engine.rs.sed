20s~^(.{64}).{2}$~\1, ValidateError};~
164i\
    (class, luma.to_vec())
164,169d
183s~^(.{65}).{14}(.{13})$~\1\2~
595s~^(.{26}).{9}(.{3})$~\1\2~
645i\
        options\
            .validate(0)\
            .and_then(|()@{crates/svpflow-core/src/smooth_engine.rs:645:41:77})\
            .map_err(|error| match error {\
                ValidateError::RateOverflow => "frame rate or ratio exceeds 64-bit limits",\
                _ => @{crates/svpflow-core/src/smooth_engine.rs:646:23:47},\
            @{crates/svpflow2/src/gpu/layer.rs:498}
645,647d
826d
828s~^(.{33}).{3}(.{38}).{3}(.{15})$~\1\2\3~
834i\
            let table = self.@{crates/svpflow-core/src/smooth_engine.rs:161:16:75}\
            let class = field.quality_from_table(&self.limits, table);
834,835d
839s~^(.{39}).{8}(.{3})$~\1\2~
