86d
90s~^(.{30}).{8}(.{9}).{1}(.{7}).{2}(.{4})(.{20})$~\1check\2\3.validate(\4)\5~
96i\
        && !unsafe {\
            check_options(\
                @{crates/svpflow2/src/filter.rs:209:8:59},\
                @{crates/svpflow2/src/filter.rs:61}\
                @{crates/svpflow2/src/filter.rs:700}\
            )\
        }
96d
98i\
        @{crates/svpflow2/src/filter.rs:212}
127i\
    @{crates/svpflow2/src/filter.rs:501}\
        let result = data\
            @{crates/svpflow2/src/reference.rs:487}\
            .validate(0)\
            .and_then(|()| @{crates/svpflow2/src/filter.rs:222:10:68});\
        if !unsafe { check_options(result, output, vsapi) } {\
            @{crates/svpflow2/src/filter.rs:128}\
            @{crates/svpflow2/src/filter.rs:125}\
        }
127,129d
177i\
unsafe fn check_options(\
    result: Result<(), options::ValidateError>,
177,179d
183i\
    let message = match result {\
        Ok(()) => return true,\
        @{crates/svpflow2/src/filter.rs:185:8:45}strings::ERR_ALGO,\
        @{crates/svpflow2/src/filter.rs:189:8:50}strings::ERR_SCENE_MODE,\
        @{crates/svpflow2/src/filter.rs:193:8:54}@{crates/svpflow2/src/filter.rs:194:46:74},\
        @{crates/svpflow2/src/filter.rs:185:8:36}RateOverflow) => strings::ERR_RATE_OVERFLOW,\
    };\
    @{crates/svpflow2/src/filter.rs:1023}\
    @{crates/svpflow2/src/filter.rs:187}
183,228d
259,272d
402i\
    #[cfg(debug_assertions)]
436i\
        luma_table: std::sync::OnceLock::new(),
441i\
        #[cfg(debug_assertions)]
