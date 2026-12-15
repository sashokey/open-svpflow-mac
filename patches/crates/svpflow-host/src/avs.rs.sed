141i\
    prop_delete_key@{crates/svpflow-host/src/avs.rs:141:16:44}@{crates/svpflow-capi/src/host.rs:84}
387i\
}\
\
@{crates/svpflow-host/src/avs.rs:373:0:31}delete_key(map: Raw, key: *const c_char) -> i32 {\
    @{crates/svpflow-host/src/avs.rs:405}\
        @{crates/svpflow-capi/src/host.rs:1434}\
        let before = args.values.len();\
        args@{crates/svpflow-capi/src/host.rs:1436:11:62}\
        return i32::from(args.values.len() != before);\
    }\
    @{crates/svpflow-host/src/avs.rs:400:16:40}delete_key)(env(), map, key) }
755i\
                (vs3::PROP_DELETE_KEY, prop_delete_key as *const () as usize),
