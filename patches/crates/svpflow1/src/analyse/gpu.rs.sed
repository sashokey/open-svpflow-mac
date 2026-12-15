1603i\
                recalc_slots(plan.slots)?,
1603d
1952s~^(.{38}).{5}(.{8})$~\1try\2~
2000i\
}\
\
fn recalc_slots(@{crates/svpflow-core/src/metadata.rs:703:48:72}i64> {\
    const @{crates/svpflow2/src/nvof.rs:37:12:30}50;\
@{crates/svpflow1/src/analyse/params.rs:291:4:17}CAPACITY@{crates/svpflow-core/src/smooth_engine.rs:223:39:52}ount) {\
        @{crates/svpflow-core/src/metadata.rs:307}\
    }\
    i64@{crates/svpflow-capi/src/lib.rs:85:27:45}ok()\
}\
\
#[test]\
fn recalc_slots_include_predictor_and_radius_three() {\
    assert_eq!(recalc_slots(0), None);\
    assert_eq!(recalc_slots(49), Some(49));\
    assert_eq!(recalc_slots(1 + 7 * 7), Some(50));\
    assert_eq!(recalc_slots(51), None);\
    assert_eq!(recalc_slots(1 + 9 * 9), None);
2332d
2337,2338d
2341s~^(.{118}).{2}(.{41})$~\1vx\2~
2345s~^(.{35}).{2}(.{6})$~\1vx\2~
2379s~[0-9]+$~50~
2541d
2546i\
                    int slot = row + (vx - min_x);\
                    int sad = LUMA(slot);
2546,2548d
2551s~^(.{36}).{20}$~\1slot);~
