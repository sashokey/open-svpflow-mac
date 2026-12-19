1683i\
                recalc_slots(plan.slots)?,
1683d
2033i\
@{crates/svpflow1/src/analyse/gpu.rs:2033:0:38}try_update(
2033d
2091i\
}\
\
fn recalc_slots(@{crates/svpflow-core/src/metadata.rs:703:48:72}i64> {\
    const @{crates/svpflow2/src/nvof.rs:37:12:30}50;\
@{crates/svpflow1/src/analyse/params.rs:305:4:17}CAPACITY@{crates/svpflow-core/src/smooth_engine.rs:223:39:52}ount) {\
        @{crates/svpflow-core/src/metadata.rs:307}\
    }\
    i64@{crates/svpflow-capi/src/lib.rs:113:27:45}ok()\
}\
\
#[test]\
fn recalc_slots_include_predictor_and_radius_three() {\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}recalc_slots(0), None);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}recalc_slots(49), Some(49));\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}recalc_slots(1 + 7 * 7), Some(50));\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}recalc_slots(51), None);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}recalc_slots(1 + 9 * 9), None);
2423d
2428,2429d
2432i\
@{crates/svpflow1/src/analyse/gpu.rs:2432:0:118}vx@{crates/svpflow1/src/analyse/gpu.rs:2432:120:161}
2432d
2436i\
@{crates/svpflow1/src/analyse/gpu.rs:2436:0:35}vx, vy);
2436d
2470i\
@{crates/svpflow1/src/analyse/gpu.rs:2470:0:18}50
2470d
2632d
2637i\
        @{crates/svpflow1/src/analyse/gpu.rs:2583:0:23}@{crates/svpflow1/src/analyse/recalc.rs:467:39:57};\
@{crates/svpflow1/src/analyse/gpu.rs:2436:0:35}slot);
2637,2639d
2642i\
@{crates/svpflow1/src/analyse/gpu.rs:2440:0:36}slot);
2642d
