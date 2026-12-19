10i\
@{crates/svpflow-core/src/smooth_engine.rs:14:0:22}VectorData,@{crates/svpflow-core/src/metadata.rs:297:6:20}_components};\
@{crates/svpflow-core/src/smooth_options.rs:14:0:15}scene::SceneLimits;
10d
121,128d
273i\
        self.classify_luma@{crates/svpflow2/src/reference.rs:718:29:52}@{crates/svpflow1/src/analyse/gpu.rs:2063:19:36}\
    }\
\
    @{crates/svpflow-core/src/layer.rs:23}\
@{crates/svpflow-core/src/smooth.rs:255:0:19}from@{crates/svpflow-core/src/smooth.rs:220:15:27}@{crates/svpflow-core/src/smooth.rs:272:40:64}@{crates/svpflow-core/src/smooth.rs:228:43:62}-> i32 {\
@{crates/svpflow-wasm/src/smoother.rs:194:0:24}@{crates/svpflow-core/src/smooth.rs:187:27:42}@{crates/svpflow-core/src/smooth.rs:233:12:31}.map(|@{crates/svpflow-core/src/smooth.rs:249:29:43}\
           @{crates/svpflow-core/src/smooth.rs:236:18:72}\
        });\
        self.classify_luma@{crates/svpflow-core/src/smooth_engine.rs:163:29:50}\
    }\
\
   @{crates/svpflow-core/src/metadata.rs:357:3:16}luma(\
        @{crates/svpflow-core/src/layer.rs:683}\
        @{crates/svpflow-core/src/smooth.rs:446}\
        @{crates/svpflow-core/src/smooth_engine.rs:157}\
        luma:@{crates/svpflow2/src/blend.rs:164:31:53}u8>,\
    @{crates/svpflow-capi/src/host.rs:1489}\
@{crates/svpflow-core/src/smooth.rs:259:4:21}s =@{crates/svpflow-core/src/smooth.rs:278:30:57}map(|vector| vector.sad);\
        limits.classify(scores@{crates/svpflow-core/src/smooth.rs:278:56:72}@{crates/svpflow-core/src/smooth.rs:146:20:39}))
273,299d
485i\
@{crates/svpflow1/src/analyse/field.rs:361:4:25}@{crates/svpflow-core/src/metadata.rs:297:7:20}_components(packed);
486i\
            x,\
            y,
486,487d
$a\
\
#[cfg(test)]\
mod tests {\
@{crates/svpflow-core/src/renderer.rs:2147:0:15}*;\
    @{crates/svpflow-core/src/smooth_engine.rs:14:0:22}@{crates/svpflow-wasm/src/lib.rs:12:35:49}@{crates/svpflow-core/src/metadata.rs:668:6:28}};\
\
    #[test]\
@{crates/svpflow2/src/reference.rs:251:0:13}updates_from_signed@{crates/svpflow-core/src/metadata.rs:668:13:29}) {\
@{crates/svpflow1/src/analyse_filter.rs:492:4:23}@{crates/svpflow2/src/filter.rs:491:23:56}(40, 4, 0);\
@{crates/svpflow-core/src/smooth.rs:202:0:23}[\
            (-8, -4, 1, 2),\
            (8, -4, 0x0012_3456, 127),\
            (0, -1,@{crates/svpflow2/src/nvof.rs:998:37:50} 255),\
            (8, 4, 0, 0),\
            (i16::MIN, i16::MIN, 7, 19),\
            (i16::MIN, i16::MAX, 13, 23),\
            (i16::MAX, i16::MIN, 17, 29),\
            (i16::MAX, i16::MAX, 31, 37),\
            (0, 0, 41, 43),\
            (-8, 4, 47, 53),\
        ];\
@{crates/svpflow2/src/core.rs:1234:0:23}expected@{crates/svpflow-core/src/still.rs:78:16:29}, score, luma)|@{crates/svpflow-core/src/metadata.rs:36:10:26}\
            dx,\
            dy,\
            score,\
            @{crates/svpflow-core/src/metadata.rs:435}\
        });\
@{crates/svpflow2/src/frame.rs:210:4:23}@{crates/svpflow1/src/analyse_filter.rs:335:22:34}revious@{crates/svpflow1/src/analyse/gpu.rs:2063:19:35}.rev@{crates/svpflow-host/src/hardware.rs:144:51:64}\
@{crates/svpflow1/src/analyse_filter.rs:191:12:33}@{crates/svpflow-core/src/metadata.rs:668:6:29}data, Some(&previous), &current);\
    @{crates/svpflow2/src/peel.rs:130:0:59}&data));\
@{crates/svpflow-core/src/smooth.rs:3044:4:20}@{crates/svpflow2/src/reference.rs:500:16:29}&payload));\
    @{crates/svpflow-core/src/metadata.rs:708:0:27}new();\
       @{crates/svpflow2/src/reference.rs:1280:46:67}&mut vectors);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}\
            @{crates/svpflow-core/src/smooth.rs:1245}\
            [\
                -8, -4, 8, -4, 0, -1, 8, 4, i16::MIN, i16::MIN, i16::MIN, i16::MAX,\
                i16::MAX, i16::MIN, i16::MAX, i16::MAX, 0, 0, -8, 4, -8, 4, 0, 0,\
                i16::MAX, i16::MAX, i16::MAX, i16::MIN, i16::MIN, i16::MAX, i16::MIN,\
                i16::MIN, 8, 4, 0, -1, 8, -4, -8, -4,\
            ]\
        );\
@{crates/svpflow2/src/reference.rs:798:4:21}s@{crates/svpflow-core/src/smooth.rs:151:17:43}\
            @{crates/svpflow-core/src/smooth.rs:152}\
    @{crates/svpflow2/src/core.rs:1237:0:24}| (vector.sad, @{crates/svpflow-core/src/metadata.rs:736:30:42})\
                @{crates/svpflow1/src/analyse/gpu.rs:470}\
        };\
@{crates/svpflow1/src/analyse_filter.rs:295:0:21}extras = [\
            @{crates/svpflow1/src/analyse/field.rs:1651}\
            (0x0012_3456, 127),\
            (@{crates/svpflow2/src/nvof.rs:998:38:50} 255),\
            @{crates/svpflow1/src/portable.rs:122}\
            (7, 19),\
            (13, 23),\
            (17, 29),\
            (31, 37),\
            (41, 43),\
            (47, 53),\
        ];\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}extras(&field.backward), expected_extras);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}\
            extras(&field.forward),\
            expected_extra@{crates/svpflow-host/src/hardware.rs:425:32:46}rev()@{crates/svpflow2/src/gpu/blend.rs:1230:24:44}\
        );\
    }\
}
