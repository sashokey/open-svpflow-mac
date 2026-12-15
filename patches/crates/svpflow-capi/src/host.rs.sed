259,264d
302d
503i\
    @{crates/svpflow2/src/gpu/vram.rs:28}
712s~^(.{32}).{4}(.{17})$~\1fill\2~
826,850d
898s~^(.{41}).{4}(.{17})$~\1fill\2~
1104i\
impl Plugin {\
    fn load@{crates/svpflow-capi/src/host.rs:1105:14:50}, name: &str) -> Result<(Self, PluginInit), String> {\
        @{crates/svpflow-capi/src/host.rs:1110}\
        let path = directory@{crates/svpflow-capi/src/host.rs:1112:20:92}\
        @{crates/svpflow-capi/src/host.rs:1113}\
            @{crates/svpflow-capi/src/host.rs:1114}\
        @{crates/svpflow-capi/src/host.rs:1115}\
            @{crates/svpflow-capi/src/host.rs:1116}\
        let plugin = Self {\
            set: @{crates/svpflow-capi/src/host.rs:1125:27:62}threads\\0") }\
                @{crates/svpflow-capi/src/host.rs:1120}\
                .map(|symbol| *symbol),\
            stop: @{crates/svpflow-capi/src/host.rs:1125:27:62}stop\\0") }\
                @{crates/svpflow-capi/src/host.rs:1120}\
                .map(|symbol| *symbol),\
            mask: @{crates/svpflow-capi/src/host.rs:1125:27:72}\
                @{crates/svpflow-capi/src/host.rs:1120}\
                .map(|symbol| *symbol),\
            unmask: @{crates/svpflow-capi/src/host.rs:1128:29:76}\
                @{crates/svpflow-capi/src/host.rs:1120}\
                .map(|symbol| *symbol),\
            @{crates/svpflow2/src/gpu/vram.rs:86}\
        };\
        Ok((plugin, init))\
    }\
}\
\
fn load_functions(\
    @{crates/svpflow-capi/src/host.rs:1105:15:50},\
) -> Result<@{crates/svpflow-capi/src/host.rs:603:15:49} String> {\
    @{crates/svpflow-capi/src/host.rs:1106:8:35}@{crates/svpflow-capi/src/host.rs:1098:49:77} = OnceLock::new();\
    let mu@{crates/svpflow-capi/src/host.rs:477:6:73}\
    if let Some(functions) = FUNCTIONS.get() {\
        return Ok(functions);\
    }\
    let loaded = [\
        Plugin::load(directory, "svpflow1_vs")?,\
        Plugin::load(directory, "svpflow2_vs")?,\
    ];\
    @{crates/svpflow-capi/src/host.rs:1108}\
    for (plugin, init) in loaded {\
        @{crates/svpflow-capi/src/host.rs:1117}\
        @{crates/svpflow-capi/src/host.rs:470}\
            @{crates/svpflow-capi/src/host.rs:1132}\
        }\
        plugins.push(plugin);\
    }\
    Ok(@{crates/svpflow-capi/src/host.rs:1107:24:49}functions))\
}\

1106i\
        let functions = load_functions(directory)?;
1106,1146d
1156s~^(.{21}).{44}$~\1,~
1174d
1427i\
@{crates/svpflow-capi/src/host.rs:1414:0:31}delete_key(map: Raw, key: *const c_char) -> i32 {\
    @{crates/svpflow-capi/src/host.rs:1433}\
    @{crates/svpflow-capi/src/host.rs:1434}\
    let before = map.values.len();\
    @{crates/svpflow-capi/src/host.rs:1436}\
    i32::from(map.values.len() != before)\
}\

1547i\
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
            let@{crates/svpflow-capi/src/lib.rs:105:7:20} Host::new(Some(&path)) else {\
        @{crates/svpflow2/src/gpu.rs:2255:0:28}Loaded plugins from missing directory {directory}"));\
            };\
            assert!(error.contains(directory), "{error}");\
        }\
        @{crates/svpflow-core/src/params.rs:161}\
    }\
}
