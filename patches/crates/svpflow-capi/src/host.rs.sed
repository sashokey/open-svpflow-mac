263,268d
306d
516i\
    @{crates/svpflow2/src/gpu/vram.rs:28}
731i\
@{crates/svpflow-capi/src/host.rs:731:0:32}fill@{crates/svpflow-capi/src/host.rs:731:36:53}
731d
870,894d
942i\
@{crates/svpflow-capi/src/host.rs:942:0:41}fill@{crates/svpflow-capi/src/host.rs:942:45:62}
942d
1186i\
impl Plugin {\
    fn load@{crates/svpflow-capi/src/host.rs:1187:14:50}, name@{crates/svpflow-wasm/src/lib.rs:54:56:74}(Self, PluginInit@{crates/svpflow1/src/analyse/gpu.rs:480:64:76}\
        @{crates/svpflow-capi/src/host.rs:1192}\
        @{crates/svpflow-capi/src/host.rs:1193}@{crates/svpflow-capi/src/host.rs:1194:20:92}\
        @{crates/svpflow-capi/src/host.rs:1195}\
            @{crates/svpflow-capi/src/host.rs:1196}\
        @{crates/svpflow-capi/src/host.rs:1197}\
            @{crates/svpflow-capi/src/host.rs:1198}\
    @{crates/svpflow-capi/src/host.rs:490:0:14} = Self {\
            set:@{crates/svpflow-capi/src/host.rs:1210:28:64}@{crates/svpflow-capi/src/host.rs:1201:86:99}\
                @{crates/svpflow-capi/src/host.rs:22}\
@{crates/svpflow-capi/src/host.rs:1206:4:42},\
            stop:@{crates/svpflow-capi/src/host.rs:1210:28:64}stop\\0") }\
                @{crates/svpflow-capi/src/host.rs:22}\
@{crates/svpflow-capi/src/host.rs:1206:4:42},\
            mask:@{crates/svpflow-capi/src/host.rs:1207:26:72}\
                @{crates/svpflow-capi/src/host.rs:22}\
@{crates/svpflow-capi/src/host.rs:1206:4:42},\
            unmask:@{crates/svpflow-capi/src/host.rs:1210:28:76}\
                @{crates/svpflow-capi/src/host.rs:22}\
@{crates/svpflow-capi/src/host.rs:1206:4:42},\
            @{crates/svpflow2/src/gpu/vram.rs:86}\
        };\
        Ok((plugin, init))\
    }\
}\
\
fn load_functions(\
    @{crates/svpflow-capi/src/host.rs:1187:15:50},\
@{crates/svpflow-capi/src/lib.rs:479:0:12}@{crates/svpflow-capi/src/host.rs:622:15:49} String> {\
@{crates/svpflow-capi/src/host.rs:1188:4:35}@{crates/svpflow-capi/src/host.rs:1180:49:77}@{crates/svpflow-capi/src/host.rs:1582:40:59}\
    let mu@{crates/svpflow-capi/src/host.rs:490:6:73}\
@{crates/svpflow-capi/src/lib.rs:744:16:33}unctions)@{crates/svpflow-capi/src/host.rs:1189:21:37}() {\
@{crates/svpflow-capi/src/host.rs:874:4:22}functions);\
    }\
@{crates/svpflow1/src/analyse/metric.rs:859:0:12}ed = [\
        Plugin::load(directory,@{crates/svpflow1/Cargo.toml:11:6:20})?,\
        Plugin::load(directory@{crates/svpflow-capi/src/host.rs:1191:38:53})?,\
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
@{crates/svpflow-capi/src/host.rs:1189:0:24}load_functions(directory)?;
1188,1228d
1238i\
            @{crates/svpflow2/src/nvof.rs:270}
1238d
1256d
1510i\
@{crates/svpflow-capi/src/host.rs:1443:0:31}delete_key@{crates/svpflow-host/src/vs4.rs:481:36:65}@{crates/svpflow-capi/src/host.rs:1489}\
    @{crates/svpflow-capi/src/host.rs:1516}\
    @{crates/svpflow-capi/src/host.rs:1517}\
    let before =@{crates/svpflow-capi/src/host.rs:1519:7:19}len();\
    @{crates/svpflow-capi/src/host.rs:1519}\
@{crates/svpflow-core/src/renderer.rs:2190:4:20}p.@{crates/svpflow2/src/peel.rs:792:23:36}!= before)\
}\

1630i\
@{crates/svpflow-capi/src/host.rs:1622:0:27}DELETE_KEY, prop_delete_key@{crates/svpflow-capi/src/host.rs:1610:48:72}
$a\
\
#[cfg(test)]\
mod tests {\
@{crates/svpflow-core/src/renderer.rs:2147:0:15}Host;\
    use@{crates/svpflow1/build.rs:11:17:33};\
\
    #[test]\
    fn plugin_load_retries_with_the_new_directory_after_failure(@{crates/svpflow1/src/analyse_filter.rs:225:0:25}\
        for directory in ["missing-plugins-first", "missing-plugins-second"] {\
@{crates/svpflow-capi/src/host.rs:1193:4:27}Path::new(env!@{crates/svpflow1/build.rs:10:31:53}).join(directory);\
            let@{crates/svpflow-capi/src/lib.rs:217:7:20} Host::new(Some(&path)) else {\
@{crates/svpflow-core/src/params.rs:120:8:44}Loaded plugins from missing directory {directory}"));\
            };\
@{crates/svpflow-core/src/smooth.rs:3044:0:20}error.contains(directory), "{error}");\
        }\
        @{crates/svpflow-core/src/params.rs:247}\
    }\
}
