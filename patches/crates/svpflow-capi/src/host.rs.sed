263,268d
306d
516i\
    @{crates/svpflow2/src/gpu/vram.rs:28}
731s~^(.{32}).{4}(.{17})$~\1fill\2~
870,894d
942s~^(.{41}).{4}(.{17})$~\1fill\2~
1186i\
impl Plugin {\
    fn load@{crates/svpflow-capi/src/host.rs:1187:14:50}, name: &str) -> Result<(Self, PluginInit), String> {\
        @{crates/svpflow-capi/src/host.rs:1192}\
        let path = directory@{crates/svpflow-capi/src/host.rs:1194:20:92}\
        @{crates/svpflow-capi/src/host.rs:1195}\
            @{crates/svpflow-capi/src/host.rs:1196}\
        @{crates/svpflow-capi/src/host.rs:1197}\
            @{crates/svpflow-capi/src/host.rs:1198}\
        let plugin = Self {\
            set: @{crates/svpflow-capi/src/host.rs:1207:27:62}threads\\0") }\
                @{crates/svpflow-capi/src/host.rs:1202}\
                .map(|symbol| *symbol),\
            stop: @{crates/svpflow-capi/src/host.rs:1207:27:62}stop\\0") }\
                @{crates/svpflow-capi/src/host.rs:1202}\
                .map(|symbol| *symbol),\
            mask: @{crates/svpflow-capi/src/host.rs:1207:27:72}\
                @{crates/svpflow-capi/src/host.rs:1202}\
                .map(|symbol| *symbol),\
            unmask: @{crates/svpflow-capi/src/host.rs:1210:29:76}\
                @{crates/svpflow-capi/src/host.rs:1202}\
                .map(|symbol| *symbol),\
            @{crates/svpflow2/src/gpu/vram.rs:86}\
        };\
        Ok((plugin, init))\
    }\
}\
\
fn load_functions(\
    @{crates/svpflow-capi/src/host.rs:1187:15:50},\
) -> Result<@{crates/svpflow-capi/src/host.rs:622:15:49} String> {\
    @{crates/svpflow-capi/src/host.rs:1188:8:35}@{crates/svpflow-capi/src/host.rs:1180:49:77} = OnceLock::new();\
    let mu@{crates/svpflow-capi/src/host.rs:490:6:73}\
    if let Some(functions) = FUNCTIONS.get() {\
        return Ok(functions);\
    }\
    let loaded = [\
        Plugin::load(directory, "svpflow1_vs")?,\
        Plugin::load(directory, "svpflow2_vs")?,\
    ];\
    @{crates/svpflow-capi/src/host.rs:1190}\
    for (plugin, init) in loaded {\
        @{crates/svpflow-capi/src/host.rs:1199}\
        @{crates/svpflow-capi/src/host.rs:483}\
            @{crates/svpflow-capi/src/host.rs:1214}\
        }\
        plugins.push(plugin);\
    }\
    Ok(@{crates/svpflow-capi/src/host.rs:1189:24:49}functions))\
}\

1188i\
        let functions = load_functions(directory)?;
1188,1228d
1238s~^(.{21}).{44}$~\1,~
1256d
1510i\
@{crates/svpflow-capi/src/host.rs:1497:0:31}delete_key(map: Raw, key: *const c_char) -> i32 {\
    @{crates/svpflow-capi/src/host.rs:1516}\
    @{crates/svpflow-capi/src/host.rs:1517}\
    let before = map.values.len();\
    @{crates/svpflow-capi/src/host.rs:1519}\
    i32::from(map.values.len() != before)\
}\

1630i\
                (vs3::PROP_DELETE_KEY, prop_delete_key as *const () as usize),
$a\
\
#[cfg(test)]\
mod tests {\
    use super::Host;\
    use std::path::Path;\
\
    #[test]\
    fn plugin_load_retries_with_the_new_directory_after_failure(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        for directory in ["missing-plugins-first", "missing-plugins-second"] {\
            let path = Path::new(env!("CARGO_MANIFEST_DIR")).join(directory);\
            let@{crates/svpflow-capi/src/lib.rs:106:7:20} Host::new(Some(&path)) else {\
        @{crates/svpflow2/src/gpu.rs:2248:0:28}Loaded plugins from missing directory {directory}"));\
            };\
            assert!(error.contains(directory), "{error}");\
        }\
        @{crates/svpflow-core/src/params.rs:165}\
    }\
}
