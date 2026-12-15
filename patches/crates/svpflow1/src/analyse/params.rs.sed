235s~^(.{12}).{9}(.{9}).{15}$~\1wide_search\2wide_search,~
261i\
    wide_search: bool,
261d
482i\
        let bad_range @{crates/svpflow1/src/analyse/params.rs:364:25:62}bad", "range"], -24);\
        let bad_range =\
            i32::try_from(bad_range).map_err(|_| "SVAnalyse: invalid wide search range")?;
499s~^(.{12})(.{9}).{65}$~\1wide_search: \2 != 0,~
512s~^(.{16}).{16}$~\1wide_search {~
$a\
\
#[cfg(all(test@{crates/svpflow1/src/lib.rs:34:26:58}\
mod tests {\
    use super::{AnalyseParams, SuperParams};\
\
    #[test]\
    fn only_a_disabled_retry_allows_exact_search_to_skip_coarse_levels() {\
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
            let value = crate::params::parse(input.as_bytes()).unwrap();\
            @{crates/svpflow1/src/analyse_filter.rs:280:8:40}Some(&value), source, (1, 1)).unwrap();\
            assert_eq!(params.exact_floor(5), if range == 0 { 5 } else { 3 });\
        }\
    }\
}
