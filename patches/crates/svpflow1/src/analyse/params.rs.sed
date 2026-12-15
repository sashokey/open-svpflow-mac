235i\
            wide_search@{crates/svpflow1/src/analyse/params.rs:235:21:45}
235d
267i\
fn wide_search_range(int: impl FnOnce(&[&str], i64) -> i64) -> Result<i32, String> {\
    let bad_range @{crates/svpflow1/src/analyse/params.rs:364:25:62}bad", "range"], -24);\
    i32::try_from(bad_range).map_err(|_| "SVAnalyse: invalid wide search range".to_owned())\
}\

499i\
@{crates/svpflow1/src/analyse/params.rs:235:0:22} wide_search_range(int)?,
499d
$a\
\
#[cfg(all(test@{crates/svpflow1/src/lib.rs:34:26:58}\
mod tests {\
    use super::{AnalyseParams, SuperParams};\
\
    #[test]\
    fn only_a_disabled_retry_allows_exact_search_to_skip_coarse_levels(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        let source = SuperParams {\
            width: 640,\
            height: 360,\
            levels: 6,\
            pel: 2,\
            gpu: 0,\
            @{crates/svpflow-host/src/avs.rs:598}\
            @{crates/svpflow1/src/analyse/mod.rs:178}\
            custom_scale: false,\
            @{crates/svpflow1/src/half.rs:179}\
        };\
        for range in [0, 24, -24, 5, -12, i32::MIN, i32::MAX] {\
            let input = format!("{{main:{{search:{{coarse:{{bad:{{range:{range}}}}}}}}}}}");\
@{crates/svpflow2/src/light.rs:332:8:33}@{crates/svpflow1/src/analyse/params.rs:2:5:19}parse(input@{crates/svpflow1/src/portable.rs:40:43:57}\
    @{crates/svpflow1/src/analyse_filter.rs:280:0:40}Some(&value), source, (1, 1))?;\
            assert_eq!(params.exact_floor(5), if range == 0 { 5 } else { 3 });\
        }\
        @{crates/svpflow-core/src/params.rs:161}\
    }\
}
