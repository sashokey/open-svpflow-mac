17i\
    Integer(i64),
25i\
            Some(Self::Integ@{crates/svpflow-core/src/params.rs:25:27:57}),
37i\
            Some(Self::Integ@{crates/svpflow-core/src/params.rs:48:27:54}
46i\
    @{crates/svpflow2/src/still.rs:113}
48i\
            Some(Self::Integ@{crates/svpflow-core/src/params.rs:48:27:52} as f64),
356i\
        if let Ok(value) = text.parse::<i64>()\
            && !(negative && value == 0)\
        {\
            return Ok(Value::Integer(value));\
        }
$a\
\
#[cfg(test)]\
mod tests {\
    use super::parse;\
    use crate::smooth_options::Options;\
\
    #[test]\
    fn integer_literals_keep_all_signed_bits() {\
        for expected in [\
            i64::MIN,\
            -9_007_199_254_740_993,\
            9_007_199_254_740_993,\
            i64::MAX,\
        ] {\
            let value = parse(expected.to_string().as_bytes()).unwrap();\
            assert_eq!(value.int_at(&[]), Some(expected));\
        }\
    }\
\
    #[test]\
    fn large_debug_flags_keep_the_requested_render_path_and_level() {\
        let value = parse(b"{debug:{flags:9007199254740993}}").unwrap();\
        assert!(!Options::from_value(&value, 0).reference_supported());\
        let value = parse(b"{debug:{flags:9223372036854775807}}").unwrap();\
        assert_eq!(Options::from_value(&value, 0).reference().level, 3);\
    }\
\
    #[test]\
    fn numeric_coercions_preserve_boolean_float_and_fractional_options() {\
        @{crates/svpflow1/src/super_build.rs:377}\
            parse(b"{zero:0,negative:-4,ratio:-3.75,rate:2e2,overflow:9223372036854775808}")\
                .unwrap();\
        assert_eq!(value.bool_at(&["zero"]), Some(false));\
        assert_eq!(value.bool_at(&["negative"]), Some(true));\
        assert_eq!(value.float_at(&["negative"]), Some(-4.0));\
        assert_eq!(value.int_at(&["ratio"]), Some(-3));\
        assert_eq!(value.int_at(&["rate"]), Some(200));\
        assert_eq!(value.int_at(&["overflow"]), None);\
    }\
}
