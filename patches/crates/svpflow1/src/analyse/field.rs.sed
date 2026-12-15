81s~^(.{15}).{9}(.{7})$~\1wide_search\2~
221i\
    @{crates/svpflow1/src/analyse/field.rs:1628}
279i\
            @{crates/svpflow-core/src/smooth.rs:135}
617s~^(.{17}).{33}(.{20})$~\1wide_search \&=\2~
685i\
        let wide_search =\
            settings.wide_search @{crates/svpflow1/src/analyse/field.rs:685:43:97}\
        @{crates/svpflow1/src/analyse/field.rs:686:8:54}wide_search))
685,686d
834i\
    fn block_search<'a>(\
        @{crates/svpflow1/src/analyse/field.rs:670}\
        src: &LevelFrame<'a>,\
        @{crates/svpflow1/src/analyse/field.rs:839:8:32}a>,\
        @{crates/svpflow1/src/analyse/field.rs:840}\
        @{crates/svpflow1/src/analyse/field.rs:841}\
    ) -> BlockSearch<'a> {\
        BlockSearch {\
            @{crates/svpflow1/src/analyse/field.rs:867}\
            @{crates/svpflow1/src/analyse/field.rs:868}\
            @{crates/svpflow1/src/analyse/field.rs:869}\
            @{crates/svpflow1/src/analyse/field.rs:870}\
            @{crates/svpflow1/src/analyse/field.rs:871}\
            @{crates/svpflow1/src/analyse/field.rs:872}\
            adaptive_radius: settings.search_param < 0 || (setting@{crates/svpflow1/src/analyse/field.rs:2401:26:60}!= 0),\
            @{crates/svpflow1/src/analyse/field.rs:874}\
            @{crates/svpflow1/src/analyse/field.rs:875}\
            @{crates/svpflow1/src/analyse/field.rs:876}\
            shape:@{crates/svpflow1/src/analyse/field.rs:1823:48:60}\
            @{crates/svpflow1/src/analyse/field.rs:878}\
            @{crates/svpflow1/src/analyse/field.rs:879}\
            @{crates/svpflow1/src/analyse/field.rs:880}\
            @{crates/svpflow1/src/analyse/field.rs:881}\
            @{crates/svpflow1/src/analyse/field.rs:882}\
            @{crates/svpflow1/src/analyse/field.rs:883}\
            @{crates/svpflow1/src/analyse/field.rs:884}\
            @{crates/svpflow1/src/analyse/field.rs:885}\
            @{crates/svpflow1/src/analyse/field.rs:886}\
            @{crates/svpflow1/src/analyse/field.rs:887}\
            @{crates/svpflow1/src/analyse/field.rs:888}\
            @{crates/svpflow1/src/analyse/field.rs:889}\
            @{crates/svpflow1/src/analyse/field.rs:890}\
            @{crates/svpflow1/src/analyse/field.rs:891}\
            @{crates/svpflow1/src/analyse/field.rs:892}\
            @{crates/svpflow1/src/analyse/field.rs:893}\
        }\
    }\

866i\
        let mut ctx = self.block_search(src, reference, settings, global);
866,894d
1095d
1097,1099d
1106i\
                            let mut local = self.block_search(src, reference, settings, global);
1106,1134d
1905,1908d
1915s~^(.{40}).{5}(.{7})$~\1v\2~
1923s~^(.{32}).{5}(.{7})$~\1v\2~
1954i\
        @{crates/svpflow1/src/analyse/field.rs:2143}
1954,1955d
1957i\
                @{crates/svpflow1/src/analyse/field.rs:1963}
1957,1964d
2129d
2148d
2155i\
@{crates/svpflow-core/src/smooth.rs:2284:4:33}@{crates/svpflow1/src/analyse/field.rs:2159:30:70}vx);\
        @{crates/svpflow1/src/analyse/planes.rs:88:0:26}y@{crates/svpflow1/src/analyse/planes.rs:88:30:45}luma_span) else {\
                    @{crates/svpflow-capi/src/host.rs:710}\
                };
2155,2160d
2469s~^(.{25}).{9}(.{40})$~\1wide_search\2~
$a\
\
#[cfg(all(test@{crates/svpflow1/src/lib.rs:34:26:58}\
mod search_tests {\
    use super::*;\
    use crate::analyse::{AnalyseParams, SuperParams};\
    use crate::super_opts::SuperOpts;\
\
    fn parameters(search@{crates/svpflow-wasm/src/lib.rs:54:56:74}@{crates/svpflow1/src/analyse/pyramid.rs:4:20:37}ring> {\
        let input = format!("{{block:{{w:8,h:8}},main:{{search:{search}}}}}");\
@{crates/svpflow-capi/src/lib.rs:266:4:26}@{crates/svpflow1/src/analyse/params.rs:2:4:19}parse(input@{crates/svpflow1/src/portable.rs:40:43:57}\
@{crates/svpflow1/src/analyse_filter.rs:477:4:20}@{crates/svpflow1/src/portable.rs:41:16:39}None, 64, 64)?@{crates/svpflow1/src/super_filter.rs:91:20:33}\
       @{crates/svpflow1/src/portable.rs:230:19:55}@{crates/svpflow1/src/analyse_filter.rs:279:27:47}data)?, (1, 1))\
    }\
\
    fn pruned_row(len@{crates/svpflow-core/src/params.rs:257:37:56}Mv, String> {\
@{crates/svpflow-core/src/renderer.rs:481:4:25}parameters("{}")?;\
        let stage = &params.stages[0];\
        let field = stage.field(0, 1, (1, 1), false, FastOpts::default());\
        let settings = stage.settings(&params, 0, false);\
    @{crates/svpflow2/src/hdr.rs:36:0:22}[16; 16]; 8];\
@{crates/svpflow1/src/analyse/recalc.rs:509:4:28}pixels {\
            row[3..11].fill(0);\
        }\
        let y =@{crates/svpflow1/src/analyse/chain.rs:334:14:30}&pixel@{crates/svpflow-core/src/layer.rs:364:69:85}[..len], 0, 16, 16, 8, 1);\
        let uv = PlaneView::new(&[0; 32], 0, 8, 8, 4, 1);\
        let reference = LevelFrame { y, u: uv, v: uv };\
        let mut ctx = field.block_search(&reference, &reference, &settings, Mv::default());\
        ctx.state.pos = [4, 2, 2];\
        ctx.state.bounds = Bounds {\
            min_x: -3,\
            max_x: 4,\
            min_y: 0,\
            max_y: 1,\
        };\
        ctx.state.min_cost = 2;\
        ctx.state.lambda = 256;\
        ctx.exhaustive(3);\
        Ok(@{crates/svpflow1/src/analyse/field.rs:1008:27:41})\
    }\
\
    #[test]\
@{crates/svpflow-core/src/smooth.rs:589:0:12}full_pixel_search_preserves_coordinates_after_pruning(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        assert_eq!(pruned_row(128)?, Mv::new(-1, 0, 0));\
        @{crates/svpflow-core/src/params.rs:161}\
    }\
\
    #[test]\
    fn scalar_full_pixel_search_preserves_coordinates_after_pruning(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        assert_eq!(pruned_row(123)?, Mv::new(-1, 0, 0));\
        @{crates/svpflow-core/src/params.rs:161}\
    }\
\
    fn retry_poor_match(rang@{crates/svpflow-core/src/smooth_options.rs:230:30:48}Mv, String> {\
        let search = format!("{{distance:1,coarse:{{bad:{{range:{range}}}}}}}");\
@{crates/svpflow-core/src/renderer.rs:481:4:25}parameters(&search)?;\
        let stage = &params.stages[0];\
        let field = stage.field(0, 1, (1, 1), false, FastOpts::default());\
        @{crates/svpflow1/src/analyse/chain.rs:266:12:46}&params, 0, false);\
        @{crates/svpflow1/src/analyse/field.rs:621}\
    @{crates/svpflow2/src/hdr.rs:36:0:22}[16; 32]; 8];\
@{crates/svpflow1/src/analyse/recalc.rs:509:4:28}pixels {\
            row[11..19].fill(1);\
            row[22..30].fill(0);\
        }\
        let uv = PlaneView::new(&[0; 64], 0, 16, 16, 4, 1);\
        let source = LevelFrame {\
            y: PlaneView::new(&[0; 256], 0, 32, 32, 8, 1),\
            u: uv,\
            v: uv,\
        };\
        let reference = LevelFrame {\
@{crates/svpflow1/src/analyse/chain.rs:334:0:30}pixel@{crates/svpflow-core/src/layer.rs:364:69:85}, 0, 32, 32, 8, 1),\
            ..source\
        };\
        let mut ctx = field.block_search(&source, &reference, &settings, Mv::default());\
        @{crates/svpflow1/src/analyse/field.rs:1242}\
            min_x: -4,\
            max_x: 21,\
            min_y: 0,\
            max_y: 1,\
        };\
        ctx.state = BlockState {\
            index: Some(2),\
            origin: [4, 2, 2],\
            pos: [4, 2, 2],\
            @{crates/svpflow1/src/analyse/field.rs:1259}\
            @{crates/svpflow1/src/analyse/field.rs:1260}\
            sad_limit: 1,\
            search_param: 1,\
            ..BlockState::default()\
        };\
        ctx.search_block(false, Mv::UNSET, &[]);\
        Ok(@{crates/svpflow1/src/analyse/field.rs:1008:27:41})\
    }\
\
    #[test]\
    fn zero_range_disables_the_second_search(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        assert_eq!(retry_poor_match(0)?, Mv::new(1, 0, 784));\
        @{crates/svpflow-core/src/params.rs:161}\
    }\
\
    #[test]\
    fn nonzero_ranges_use_the_same_local_retry_as_release_1_24_1(@{crates/svpflow1/src/analyse_filter.rs:222:0:25}\
        for range in [-24, 24, -1, 1, i32::MIN, i32::MAX] {\
            assert_eq!(retry_poor_match(range)?, Mv::new(7, 0, 64), "range {range}");\
        }\
        @{crates/svpflow-core/src/params.rs:161}\
    }\
}
