432i\
    fn luma_table(&self, field: &VectorField) -> &[u8; 511] {\
        self.luma_table.get_or_init(|| field.luma_table(self.options.scene_luma()))\
    }\
\
    @{crates/svpflow2/src/reference.rs:432:4:39}@{crates/svpflow1/src/analyse/field.rs:2527}
432d
434i\
        let (_, class@{crates/svpflow2/src/reference.rs:434:29:57})| *k == frame)?;
434,435d
439s~^(.{50}).{13}(.{3})$~\1\2~
441s~^(.{38}).{3}(.{17})$~\1\2~
447s~^(.{36}).{15}(.{3})$~\1\2~
546i\
@{crates/svpflow-core/src/renderer.rs:3240:0:18}luma), Some(chroma_u), Some(chroma_v)) =
546d
552i\
        @{crates/svpflow2/src/reference.rs:553:8:36}crate::gpu::RenderFrame {\
            sources: [@{crates/svpflow2/src/reference.rs:554:12:36} next.sources(linear)],\
    @{crates/svpflow1/src/analyse/pyramid.rs:84:0:18}@{crates/svpflow-core/src/smooth.rs:999:13:25}_u, chroma_v],\
            @{crates/svpflow2/src/reference.rs:497}\
            motion: crate::gpu::MotionField {\
                key: motion_key,\
                @{crates/svpflow2/src/peel.rs:485}\
                    @{crates/svpflow2/src/reference.rs:566}\
                    @{crates/svpflow2/src/reference.rs:567}\
                ),\
                vectors: motions,\
                @{crates/svpflow2/src/reference.rs:569}\
                @{crates/svpflow2/src/reference.rs:570}\
                @{crates/svpflow2/src/reference.rs:573}\
            },
552,570d
572i\
            layer: layer.map(std::convert::AsRef::as_ref),\
            fast: @{crates/svpflow2/src/reference.rs:574:12:59}\
        });
572,575d
581i\
        let position = frame::FramePosition::new(timing, frame, n);\
@{crates/svpflow2/src/core.rs:787:0:75}&position) };
581,583d
595s~^(.{8}).{7}(.{6}).{10}(.{13}).{2}$~\1\2:\3,~
627i\
            let mut luma = vec![0; shape.blocks()];\
            field.avg_luma(&mut luma, self.luma_table(field));\
            @{crates/svpflow2/src/reference.rs:627:12:48}&luma, &mut map);
627d
900,901d
904s~^(.{10}).{4}(.{29})$~\1\2~
908i\
            @{crates/svpflow2/src/reference.rs:1126}\
                @{crates/svpflow2/src/reference.rs:913}\
                Some(field.quality_from_table(&limits, self.luma_table(&field)))\
            };
911i\
                return cell.get_or_init(|| compute().map(std::sync::Arc::new))\
                    .as_deref().copied().unwrap_or(3);
911,924d
926s~^(.{54}).{11}(.{3})$~\1\2~
929s~^(.{21}).{5}(.{4}).{6}(.{8})$~\1class\2compute(\3~
932i\
            @{crates/svpflow2/src/reference.rs:934:12:39});
932,934d
937s~^(.{72}).{5}(.{9})$~\1\2~
999s~^(.{24}).{8}(.{7}).{2}$~\1\2,~
1026s~^(.{16}).{8}(.{7}).{2}$~\1\2,~
1058i\
                #[cfg(debug_assertions)]
1092s~^(.{8}).{7}(.{6}).{10}(.{13}).{2}$~\1\2:\3,~
1244s~^(.{24}).{7}(.{6}).{2}$~\1\2,~
1360s~^(.{75}).{7}(.{7}).{1}(.{3})$~\1\2\3~
1366i\
        let position = frame::FramePosition::new(timing, frame, n);\
@{crates/svpflow2/src/core.rs:787:0:75}&position) };
1366,1368d
1627s~^(.{52}).{21}$~\1)~
