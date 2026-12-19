392i\
@{crates/svpflow2/src/hdr.rs:30:0:17}@{crates/svpflow-core/src/metadata.rs:399:26:65}\
        .map(|@{crates/svpflow-core/src/metadata.rs:399:8:23}| (@{crates/svpflow-core/src/metadata.rs:401:20:46}, @{crates/svpflow-core/src/metadata.rs:400:29:43}));\
@{crates/svpflow-core/src/smooth_options.rs:517:4:19}classifier().classify(samples)\
}\
\
impl@{crates/svpflow-core/src/metadata.rs:68:10:28}\
    fn classifier(@{crates/svpflow2/src/vs.rs:4:15:31}scene::@{crates/svpflow-core/src/smooth_options.rs:872:5:18}\
@{crates/svpflow2/src/abi.rs:85:4:20}cene::@{crates/svpflow-core/src/smooth_options.rs:872:5:18}\
    @{crates/svpflow-core/src/smooth.rs:932:0:17}elf.blocks_pct,\
            zero: self.zero,\
            m1: self.m1,\
            m2: self.m2,\
            scen@{crates/svpflow-core/src/smooth_options.rs:398:21:34},
392,403d
405,420d
703i\
pub(crate)@{crates/svpflow2/src/core.rs:3550:6:23}_components(pack@{crates/svpflow2/src/light.rs:23:22:34}(i16, i16) {\
    let [y0, y1, x0, x1] = pack@{crates/svpflow-core/src/metadata.rs:714:25:42}\
@{crates/svpflow-core/src/renderer.rs:1827:8:20}@{crates/svpflow-core/src/metadata.rs:716:15:36}y0, y1]);\
@{crates/svpflow-core/src/renderer.rs:1826:8:20}@{crates/svpflow-core/src/metadata.rs:716:15:36}x0, x@{crates/svpflow-core/src/smooth.rs:1808:46:63}i16::from(dy < 0));\
    @{crates/svpflow-core/src/renderer.rs:1834}\
}\

713i\
@{crates/svpflow-core/src/renderer.rs:1833:4:27}@{crates/svpflow-core/src/metadata.rs:297:7:20}_components(raw0);
713,714d
716i\
            dx,\
            dy,
716,717d
$a\
\
#[cfg(test)]\
mod tests {\
@{crates/svpflow-core/src/renderer.rs:2147:0:15}*;\
\
    #[test]\
@{crates/svpflow2/src/core.rs:2506:0:14}ins_match_all_threshold_boundaries() {\
@{crates/svpflow-core/src/smooth_options.rs:740:0:26}@{crates/svpflow-core/src/metadata.rs:68:16:28}\
    @{crates/svpflow-core/src/smooth_options.rs:630:0:20}50,\
    @{crates/svpflow-core/src/smooth_options.rs:631:0:22}0,\
            @{crates/svpflow-core/src/smooth_options.rs:878}\
            zero: 10,\
            m1: 20,\
            m2: 30,\
            scene: 40,\
        };\
@{crates/svpflow2/src/gpu/blend.rs:585:4:24}@{crates/svpflow-core/src/metadata.rs:164:19:38}: 2, height: 1 };\
        for (score, expected) in [(9, 3), (10, 0), (19, 0), (20, 1), (30, 2), (40, 3)] {\
@{crates/svpflow2/src/core.rs:628:8:34}[@{crates/svpflow-core/src/metadata.rs:715:21:36} score, ..@{crates/svpflow2/src/nvof.rs:1062:36:60} }; 2];\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}@{crates/svpflow-core/src/metadata.rs:357:7:22}&vectors, &[255; 2], shape, limits), expected);\
@{crates/svpflow-core/src/smooth.rs:2458:8:30}s = [(@{crates/svpflow-core/src/metadata.rs:401:27:46}, 255); 2];\
@{crates/svpflow-core/src/smooth.rs:2348:4:27}limits.classifier().classify(samples), expected);\
        }\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}limits.classifier().classify([]), 3);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}limits.classifier().classify([(10, 0), (10, 0)]), 3);\
    }\
\
    #[test]\
    fn@{crates/svpflow2/src/core.rs:3500:7:22}_preserves_signed_low_wire_format() {\
@{crates/svpflow1/src/analyse_filter.rs:492:4:23}@{crates/svpflow2/src/filter.rs:491:23:56}(40, 4, 0);\
@{crates/svpflow2/src/core.rs:628:12:34}[\
            (-8, -4),\
            (8, -4),\
            (0, -1),\
            (8, 4),\
            (i16::MIN, i16::MIN),\
            (i16::MIN, i16::MAX),\
            (i16::MAX, i16::MIN),\
            (i16::MAX, i16::MAX),\
            @{crates/svpflow1/src/portable.rs:122}\
            (-8, 4),\
        ]\
@{crates/svpflow-core/src/still.rs:78:8:32}@{crates/svpflow-core/src/metadata.rs:715:21:36}\
            dx,\
            dy,\
@{crates/svpflow2/src/nvof.rs:949:0:20}x0012_3456,\
            luma: 0xAB,\
        });\
@{crates/svpflow1/src/analyse_filter.rs:191:12:33}@{crates/svpflow-core/src/metadata.rs:668:6:29}data, Some(&vectors), &vectors);\
@{crates/svpflow-core/src/smooth.rs:202:0:23}[\
            0xFFF7_FFFC,\
            0x0007_FFFC,\
            0xFFFF_FFFF,\
            0x0008_0004,\
            0x7FFF_8000,\
            0x8000_7FFF,\
            0x7FFE_8000,\
            0x7FFF_7FFF,\
            0,\
            0xFFF8_0004,\
        ];\
@{crates/svpflow2/src/gpu.rs:1381:0:22}[0x44, 0x98] {\
@{crates/svpflow2/src/gpu/layer.rs:305:0:26}cked) in expected@{crates/svpflow1/src/analyse/gpu_chain.rs:1017:56:82}\
@{crates/svpflow-core/src/smooth.rs:2348:0:27}@{crates/svpflow-core/src/metadata.rs:711:19:34}&@{crates/svpflow-core/src/metadata.rs:705:22:37} + index * 8),@{crates/svpflow1/src/analyse/recalc.rs:285:15:28});\
@{crates/svpflow-core/src/smooth.rs:2348:0:27}\
                   @{crates/svpflow-core/src/metadata.rs:711:18:34}&@{crates/svpflow-core/src/metadata.rs:705:22:37} + index * 8 + 4),\
                    Some(0xAB12_3456)\
                );\
            }\
        }\
    }\
\
    #[test]\
    fn@{crates/svpflow2/src/core.rs:3500:7:22}_roundtrips_signed_components(@{crates/svpflow-core/src/smooth_options.rs:244:64:78}@{crates/svpflow2/src/blend.rs:66:16:33}\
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
@{crates/svpflow2/src/core.rs:729:4:26}@{crates/svpflow-core/src/metadata.rs:297:7:22}&@{crates/svpflow2/src/peel.rs:691:29:42}.flags, data.grid@{crates/svpflow-core/src/metadata.rs:677:38:51}\
@{crates/svpflow-wasm/src/lib.rs:364:0:20}Failed to decode the@{crates/svpflow-wasm/src/lib.rs:565:35:51})?;\
@{crates/svpflow2/src/gpu/blend.rs:820:4:20}onents = |vectors: @{crates/svpflow-core/src/metadata.rs:45:24:42}| {\
            @{crates/svpflow-wasm/src/lib.rs:597}\
                @{crates/svpflow-core/src/layer.rs:346}\
    @{crates/svpflow2/src/core.rs:1237:0:24}| (vector.dx, vector.dy,@{crates/svpflow-wasm/src/lib.rs:602:22:36} @{crates/svpflow-core/src/metadata.rs:736:30:42})\
                @{crates/svpflow1/src/analyse/gpu.rs:470}\
        };\
@{crates/svpflow2/src/core.rs:1234:0:40}ok_@{crates/svpflow-core/src/params.rs:234:31:43}previous@{crates/svpflow-wasm/src/lib.rs:507:40:52}\
@{crates/svpflow2/src/core.rs:1235:0:38}ok_@{crates/svpflow-core/src/params.rs:234:31:43}current@{crates/svpflow-wasm/src/lib.rs:507:40:52}\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}component@{crates/svpflow-wasm/src/lib.rs:593:23:36}expected);\
@{crates/svpflow-core/src/smooth.rs:2348:8:27}\
            components(current),\
            expec@{crates/svpflow2/src/nvof.rs:574:30:45}@{crates/svpflow-core/src/params.rs:161}@{crates/svpflow2/src/gpu/blend.rs:1230:24:44}\
        );\
        @{crates/svpflow-core/src/params.rs:247}\
    }\
}
