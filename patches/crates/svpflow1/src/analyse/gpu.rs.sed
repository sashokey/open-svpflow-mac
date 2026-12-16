1595i\
                recalc_slots(plan.slots)?,
1595d
1944s~^(.{38}).{5}(.{8})$~\1try\2~
1992i\
}\
\
fn recalc_slots(@{crates/svpflow-core/src/metadata.rs:703:48:72}i64> {\
    const @{crates/svpflow2/src/nvof.rs:37:12:30}50;\
@{crates/svpflow1/src/analyse/params.rs:291:4:17}CAPACITY@{crates/svpflow-core/src/smooth_engine.rs:223:39:52}ount) {\
        @{crates/svpflow-core/src/metadata.rs:307}\
    }\
    i64@{crates/svpflow-capi/src/lib.rs:86:27:45}ok()\
}\
\
#[test]\
fn recalc_slots_include_predictor_and_radius_three() {\
    assert_eq!(recalc_slots(0), None);\
    assert_eq!(recalc_slots(49), Some(49));\
    assert_eq!(recalc_slots(1 + 7 * 7), Some(50));\
    assert_eq!(recalc_slots(51), None);\
    assert_eq!(recalc_slots(1 + 9 * 9), None);
2324d
2329,2330d
2333s~^(.{118}).{2}(.{41})$~\1vx\2~
2337s~^(.{35}).{2}(.{6})$~\1vx\2~
2371s~[0-9]+$~50~
2533d
2538i\
                    int slot = row + (vx - min_x);\
                    int sad = LUMA(slot);
2538,2540d
2543s~^(.{36}).{20}$~\1slot);~
