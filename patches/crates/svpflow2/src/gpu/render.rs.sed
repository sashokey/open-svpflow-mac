1i\
@{crates/svpflow-capi/src/host.rs:6:0:14}{null, null_mut};\
use@{crates/svpflow2/src/gpu/blend.rs:118:23:45};
$a\
@{crates/svpflow-core/src/renderer.rs:2147}\
@{crates/svpflow2/src/gpu/cover.rs:4:0:27}@{crates/svpflow2/src/gpu/layer.rs:5:5:22}Event@{crates/svpflow2/src/gpu/cover.rs:4:55:72}@{crates/svpflow2/src/gpu/blend.rs:9:27:55}\
    HostBuffers, HostTransfers@{crates/svpflow2/src/gpu/blend.rs:9:54:77}Pin@{crates/svpflow2/src/gpu/blend.rs:9:75:88}UV_PAIR_VARIANT, Unit,\
@{crates/svpflow1/src/analyse/chain.rs:39:8:20}air_supported,@{crates/svpflow2/src/gpu.rs:2181:23:35}, layer,\
};\
\
@{crates/svpflow1/src/analyse/field.rs:11:0:19}otionField<'a> {\
    pub@{crates/svpflow2/src/gpu.rs:1989:7:26}\
    @{crates/svpflow2/src/gpu/cover.rs:9}\
    @{crates/svpflow-core/src/layer.rs:89}\
@{crates/svpflow-core/src/smooth_options.rs:57:0:17}[@{crates/svpflow2/src/peel.rs:20:19:42} 4],\
@{crates/svpflow-core/src/smooth.rs:769:0:13}age: (&'a [u8], &'a [u8]),\
    pub@{crates/svpflow2/src/gpu.rs:1562:7:23}'a [u8], &'a [u8])>,\
    pub@{crates/svpflow2/src/gpu.rs:1608:7:23}'a Cover<'a>>,\
}\
\
@{crates/svpflow1/src/analyse/chain.rs:94:0:20}nderFrame<'a> {\
    pub@{crates/svpflow2/src/gpu/blend.rs:71:3:30}\
    pub outputs: [(&'a@{crates/svpflow2/src/reference.rs:619:61:76}; 3],\
    pub@{crates/svpflow2/src/gpu/blend.rs:769:7:34}\
@{crates/svpflow-core/src/layer.rs:176:0:22}Field<'a>,\
    pub@{crates/svpflow2/src/gpu.rs:1996:7:33}\
    pub@{crates/svpflow2/src/gpu.rs:1997:7:23}'a Layer>,\
    pub@{crates/svpflow2/src/gpu.rs:1999:7:25}\
}\
\
@{crates/svpflow1/src/analyse/gpu.rs:189:11:25}s {\
@{crates/svpflow-core/src/renderer.rs:2985:0:13}u32; 3],\
    @{crates/svpflow2/src/gpu.rs:1710}\
    paired: bool,\
}\
\
impl RenderFrame<'_> {\
@{crates/svpflow2/src/gpu.rs:1389:0:14}s(&self,@{crates/svpflow2/src/blend.rs:672:7:24}) -> Variants {\
@{crates/svpflow-wasm/src/smoother.rs:105:0:24}@{crates/svpflow1/src/analyse_filter.rs:137:22:34}\
@{crates/svpflow-capi/src/host.rs:1210:8:26}ed = self.@{crates/svpflow2/src/gpu.rs:2004:52:71}self.@{crates/svpflow2/src/gpu.rs:2004:71:87}\
@{crates/svpflow2/src/gpu.rs:4431:4:23}self.fast.1 && gpu@{crates/svpflow2/src/gpu.rs:2004:37:52}unmasked;\
@{crates/svpflow2/src/gpu.rs:2005:0:24}u@{crates/svpflow1/src/analyse/field.rs:2212:37:51}fast.0 >= 1) << 19@{crates/svpflow2/src/gpu.rs:1460:11:24}quad) << 20;\
@{crates/svpflow1/src/analyse/metric.rs:788:4:23}gpu.depth > 8;\
@{crates/svpflow-core/src/layer.rs:749:12:31}if fast_bits == 0 {\
@{crates/svpflow2/src/peel.rs:525:0:24}variant(&y, high)\
        @{crates/svpflow-capi/src/host.rs:207}\
@{crates/svpflow2/src/peel.rs:525:0:24}base_variant(&y, high)\
        };\
@{crates/svpflow2/src/gpu.rs:2001:0:20}if self@{crates/svpflow2/src/gpu/blend.rs:785:24:41}{\
            @{crates/svpflow2/src/gpu.rs:2013}\
        @{crates/svpflow-capi/src/host.rs:207}\
            0\
        };\
@{crates/svpflow1/src/analyse/field.rs:2728:4:23}base | gpu@{crates/svpflow2/src/gpu/blend.rs:793:22:37}elf.still) | layer | fast_bits;\
        let [chroma_u, chroma_v] = if fast_bits == 0 {\
            [u, v].map(|params|@{crates/svpflow2/src/peel.rs:525:11:24}standalone_chroma_variant(lum@{crates/svpflow-core/src/renderer.rs:1557:63:75}high))\
        @{crates/svpflow-capi/src/host.rs:207}\
            [luma; 2]\
        };\
@{crates/svpflow-core/src/smooth.rs:2371:20:36}ed = cfg!(all(@{crates/svpflow-host/src/context.rs:5:31:59}@{crates/svpflow2/src/reference.rs:1822:53:71}\
            && fast_bits == 0\
            && chroma_pair_supported(gpu.depth, y, u, v)\
@{crates/svpflow2/src/core.rs:886:4:26}tion.area.is_none()\
            && unmasked\
            && gpu@{crates/svpflow2/src/gpu.rs:1756:14:29}\
            && self\
                .sources\
                @{crates/svpflow-capi/src/host.rs:166}\
                .all(|src| src[1].0 == src[2].0 && src[1].1 == src[2].1);\
        Variants {\
@{crates/svpflow1/src/portable.rs:187:0:21}@{crates/svpflow-core/src/smooth.rs:999:13:25}_u, chroma_v],\
            quad,\
            paired,\
        }\
    }\
\
    fn imag@{crates/svpflow-wasm/src/lib.rs:1166:18:32}fields: [ClMem; 3], images: &'a mut [ClMem; 8]) -> &'a [ClMem] {\
        images[@{crates/svpflow1/src/analyse/gpu.rs:2069:10:32}fields);\
        @{crates/svpflow2/src/core.rs:2910}\
@{crates/svpflow2/src/gpu.rs:2028:4:34}mask, _@{crates/svpflow2/src/gpu.rs:189:57:72} {\
            images[count] = mask;\
            @{crates/svpflow-host/src/alloc.rs:148}\
        }\
@{crates/svpflow2/src/gpu.rs:2038:4:33}self.layer {\
            @{crates/svpflow2/src/gpu.rs:2040}\
            let [@{crates/svpflow-wasm/src/smoother.rs:171:38:51}]@{crates/svpflow2/src/core.rs:365:24:38}s;\
            images[count..count + @{crates/svpflow-core/src/smooth.rs:2275:43:64}fit, cover, current[1].0, next[1].0]);\
            @{crates/svpflow2/src/reference.rs:1782}\
        }\
        &images[..count]\
    }\
\
    fn waits(&sel@{crates/svpflow2/src/gpu.rs:1896:45:65}\
@{crates/svpflow2/src/gpu.rs:2027:4:28}GpuContext@{crates/svpflow2/src/gpu.rs:2027:32:48}elf@{crates/svpflow2/src/gpu/blend.rs:682:48:64}self@{crates/svpflow2/src/gpu/blend.rs:682:69:85}\
@{crates/svpflow2/src/gpu.rs:2028:4:34}_, ready@{crates/svpflow2/src/gpu.rs:189:57:72}\
            &&@{crates/svpflow2/src/gpu/blend.rs:684:28:45}\
        {\
            @{crates/svpflow2/src/gpu.rs:2035}\
        }\
        @{crates/svpflow2/src/gpu.rs:1903}\
    }\
}\
\
enum Uploads<'a> {\
    Recording(@{crates/svpflow1/src/analyse/gpu.rs:862:47:59}a, Unit>),\
    Submitted(HostBuffers),\
    Complete,\
}\
\
@{crates/svpflow-core/src/smooth.rs:15:0:13}Pass<'a> {\
    gpu@{crates/svpflow2/src/gpu.rs:760:7:24}\
    @{crates/svpflow2/src/gpu.rs:146}\
    uploads: Uploads<'a>,\
   @{crates/svpflow2/src/gpu.rs:2192:21:46},\
   @{crates/svpflow2/src/gpu.rs:2067:19:40},\
    pin:@{crates/svpflow2/src/gpu.rs:1906:64:76},\
}\
\
@{crates/svpflow-capi/src/host.rs:127:0:14}RenderPass<'_> {\
    @{crates/svpflow-capi/src/host.rs:128}\
        match &mut@{crates/svpflow2/src/reference.rs:566:39:52} {\
            Uploads::Recording(unit) => self.gpu.finish_render_queue(unit),\
            Uploads::Submitted(buffers) => {\
@{crates/svpflow1/src/analyse/gpu.rs:1091:0:26}rain_@{crates/svpflow2/src/peel.rs:180:39:52}@{crates/svpflow1/src/analyse/gpu.rs:1143}@{crates/svpflow1/src/analyse/gpu.rs:927:21:43}s));\
            }\
            Uploads::Complete => {}\
        }\
@{crates/svpflow1/src/analyse/field.rs:2039:0:23}@{crates/svpflow2/src/gpu.rs:972:32:49}\
@{crates/svpflow1/src/analyse/gpu.rs:1292:8:56}self.@{crates/svpflow2/src/gpu.rs:2133:36:48} };\
        }\
@{crates/svpflow2/src/reference.rs:70:0:19}t_dst(self.dst);\
@{crates/svpflow2/src/gpu.rs:2160:12:39}self.pin.take() {\
@{crates/svpflow1/src/analyse/gpu.rs:1583:0:22}@{crates/svpflow2/src/gpu.rs:2161:30:42}\
        }\
    }\
}\
\
@{crates/svpflow2/src/gpu.rs:445}\
@{crates/svpflow1/src/analyse/field.rs:815:0:20}nder@{crates/svpflow2/src/core.rs:2385:24:38}mut frame: RenderFrame<'_>@{crates/svpflow1/src/analyse/gpu_chain.rs:837:71:88}\
        frame.layer = frame.@{crates/svpflow2/src/gpu.rs:2001:20:35}ayer| !layer@{crates/svpflow2/src/gpu.rs:2001:39:52}\
        @{crates/svpflow2/src/gpu.rs:2002}\
@{crates/svpflow2/src/gpu.rs:2003:0:36}frame.motion.@{crates/svpflow2/src/gpu.rs:2003:36:48}\
@{crates/svpflow-core/src/smooth_engine.rs:836:4:22}eue_failed() {\
            @{crates/svpflow-core/src/metadata.rs:307}\
        }\
@{crates/svpflow2/src/gpu/blend.rs:791:4:23}s = frame.variants(self);\
@{crates/svpflow2/src/gpu.rs:563:4:22}@{crates/svpflow2/src/gpu.rs:1611:13:70}s.planes[0])?;\
@{crates/svpflow-core/src/layer.rs:721:12:30}self\
            @{crates/svpflow2/src/gpu.rs:2053}\
            @{crates/svpflow-capi/src/host.rs:479}\
            @{crates/svpflow2/src/core.rs:723}\
            @{crates/svpflow2/src/gpu.rs:2056}\
@{crates/svpflow2/src/gpu.rs:2057:4:29}@{crates/svpflow2/src/gpu.rs:2057:39:59}\
        self.host_buffers.restore(&mut unit);\
@{crates/svpflow-core/src/smooth.rs:936:0:23}RenderPass {\
            @{crates/svpflow1/src/analyse/gpu.rs:851}\
        @{crates/svpflow1/src/analyse/gpu.rs:297:0:12}nit.queue,\
            uploads: Uploads::Recording(unit),\
            @{crates/svpflow-core/src/renderer.rs:371}\
           @{crates/svpflow2/src/gpu.rs:2067:19:33}@{crates/svpflow1/src/analyse/gpu_chain.rs:334}\
            pin: None,\
        };\
        pass.enqueue(&frame, &variants, kernel)?;\
        pass.read_back(&mut frame.outputs)\
    }\
\
    fn paired_kernel(\
        @{crates/svpflow-core/src/layer.rs:683}\
        @{crates/svpflow2/src/gpu.rs:1469}\
    @{crates/svpflow1/src/super_build.rs:229:0:12}RenderFrame<'_>,\
        fields: &[ClMem; 3],\
        v_mem: ClMem,\
    @{crates/svpflow2/src/gpu.rs:1609}\
@{crates/svpflow2/src/gpu/blend.rs:791:4:41}frame.params[1], false) | UV_PAIR_VARIANT;\
@{crates/svpflow2/src/gpu.rs:563:4:22}@{crates/svpflow2/src/gpu.rs:1611:13:73}\
@{crates/svpflow2/src/gpu.rs:1624:8:26}render_images(kernel, fields)?;\
        @{crates/svpflow-capi/src/host.rs:907}\
@{crates/svpflow2/src/gpu.rs:1717:0:39}ernel@{crates/svpflow2/src/gpu.rs:2029:43:80}v_@{crates/svpflow2/src/gpu.rs:2042:88:100}\
                @{crates/svpflow-host/src/hardware.rs:420}\
    @{crates/svpflow2/src/blend.rs:178:0:21}set_i32@{crates/svpflow2/src/gpu/blend.rs:718:22:34}frame.outputs[2].1)\
    @{crates/svpflow2/src/blend.rs:178:0:21}set_i32@{crates/svpflow2/src/gpu/blend.rs:1162:22:35}frame.params[2].offset_x)\
            {\
                @{crates/svpflow-core/src/metadata.rs:307}\
            }\
        }\
        @{crates/svpflow2/src/gpu.rs:1442}\
    }\
}\
\
fn readback_size(@{crates/svpflow1/src/analyse/gpu.rs:1372:12:30}@{crates/svpflow1/src/analyse/gpu.rs:704:73:94}\
@{crates/svpflow-core/src/layer.rs:192:0:15}length@{crates/svpflow-host/src/hardware.rs:425:32:46}try_fold(0, usize::checked_add)?;\
@{crates/svpflow2/src/frame.rs:541:0:20}size).ok()?;\
    Some(size)\
}\
\
fn check_outpu@{crates/svpflow-core/src/metadata.rs:177:37:65}tride: i32, bytes@{crates/svpflow2/src/light.rs:351:37:50}@{crates/svpflow2/src/gpu.rs:1734:66:90}\
@{crates/svpflow1/src/portable.rs:37:4:40}byt@{crates/svpflow-core/src/frame_math.rs:129:15:27}tride % bytes != 0 ||@{crates/svpflow2/src/still.rs:167:32:47} < width {\
        @{crates/svpflow-core/src/metadata.rs:307}\
    }\
@{crates/svpflow2/src/reference.rs:879:4:20}height - 1)@{crates/svpflow2/src/core.rs:3449:36:55} / bytes)?@{crates/svpflow-core/src/renderer.rs:3026:28:46} - 1)?;\
@{crates/svpflow-core/src/metadata.rs:414:0:16}@{crates/svpflow-core/src/renderer.rs:2897:22:42}last).ok()? + 1)@{crates/svpflow2/src/core.rs:724:16:45}bytes).ok()?)?;\
    @{crates/svpflow-core/src/smooth.rs:298:21:34}length@{crates/svpflow2/src/gpu.rs:1695:64:79}\
}\
\
#[test]\
fn output_buffers_require_visible_rows_and_signed_pixel_indices() {\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}check_output(4, 2, 8, 1, 12), Some(()));\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}check_output(4, 2, 8, 1, 11), None);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}check_output(4, 2, 8, 2, 16), Some(()));\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}check_output(4, 2, 7, 2, 16), None);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}check_output(4, 2, 3, 1, 16), None);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}check_output(0@{crates/svpflow1/src/analyse/metric.rs:764:24:36}), None);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}check_output(1, 0, 1, 1, 1), None);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}check_output(1, 2, -1, 1, 2), None);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}check_output(1, 2, i32::MAX, 1, usize::MAX), Some(()));\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}check_output(2, 2, i32::MAX, 1, usize::MAX), None);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}check_output(1, 3, i32::MAX, 1, usize::MAX), None);\
}\
\
#[test]\
fn readback_size_rejects_wrapping_or_unaddressable_buffers() {\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}readback_size([4, 3, 1]), Some(8));\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}readback_size([usize::MAX, 1, 1]), None);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}readback_size([1, 1, usize::MAX]), None);\
@{crates/svpflow-core/src/smooth.rs:2348:12:27}readback_size([isize::MAX@{crates/svpflow-core/src/frame_math.rs:146:21:38}1, 0]), None);\
}\
\
impl RenderPass<'_> {\
@{crates/svpflow1/src/analyse/gpu_chain.rs:264:0:14}(\
        @{crates/svpflow-core/src/smooth.rs:2306}\
    @{crates/svpflow1/src/super_build.rs:229:0:12}RenderFrame<'_>,\
@{crates/svpflow2/src/gpu.rs:2302:0:18}&Variants,\
        @{crates/svpflow2/src/gpu.rs:144}\
    @{crates/svpflow1/src/analyse/gpu.rs:1131}\
        let Uploads::Recording(unit)@{crates/svpflow1/src/analyse/gpu.rs:1916:19:33}ploads else {\
            @{crates/svpflow-core/src/metadata.rs:307}\
        };\
        @{crates/svpflow1/src/analyse/gpu.rs:396}\
@{crates/svpflow2/src/gpu.rs:992:4:27}gpu@{crates/svpflow2/src/gpu.rs:992:31:59}\
        for (params@{crates/svpflow-capi/src/host.rs:812:18:38} frame.param@{crates/svpflow1/src/analyse/gpu_chain.rs:314:37:51}frame.outputs) {\
            check_output@{crates/svpflow1/src/analyse/gpu.rs:1779:30:60}*stride, bytes,@{crates/svpflow1/src/super_build.rs:254:62:74}?;\
        }\
@{crates/svpflow2/src/gpu/blend.rs:874:4:33}@{crates/svpflow2/src/core.rs:3686:3:16}ields(unit, &frame.params[0], &frame.motion) }?;\
@{crates/svpflow-host/src/alloc.rs:134:0:20}age = [@{crates/svpflow2/src/gpu/layer.rs:105:32:44}8];\
@{crates/svpflow2/src/gpu.rs:1282:0:21}frame.images(fields, &mut storage);\
        gpu.bind_render_images(kernel, images)?;\
@{crates/svpflow1/src/analyse/mod.rs:155:4:24}data, _)) in self.@{crates/svpflow-capi/src/lib.rs:123:25:44}&frame.outputs) {\
@{crates/svpflow-capi/src/host.rs:484:0:21}gpu@{crates/svpflow2/src/gpu.rs:2059:20:35}slot,@{crates/svpflow1/src/super_build.rs:254:62:75}}?;\
        }\
@{crates/svpflow-core/src/smooth.rs:2371:20:36}ed@{crates/svpflow2/src/gpu.rs:1431:16:29}s.paired {\
            gpu.paired_kernel(unit, frame, &fields, self.dst[2].0)\
        @{crates/svpflow-capi/src/host.rs:207}\
            @{crates/svpflow-capi/src/host.rs:69}\
        };\
@{crates/svpflow2/src/reference.rs:780:4:26}paired.is_som@{crates/svpflow2/src/filter.rs:915:29:49};\
@{crates/svpflow2/src/gpu.rs:1814:4:24}frame.waits();\
@{crates/svpflow1/src/analyse/field.rs:1034:4:29}kernel;\
@{crates/svpflow1/src/analyse/field.rs:583:4:24}=last {\
@{crates/svpflow2/src/core.rs:544:8:34}ir) = paired@{crates/svpflow-core/src/renderer.rs:750:20:33} == 1) {\
@{crates/svpflow1/src/analyse/field.rs:1088:4:29}pair;\
@{crates/svpflow-capi/src/host.rs:590:0:22}i > 0 && variants.planes[i] != variants.planes[i - 1] {\
@{crates/svpflow1/src/analyse/field.rs:1088:4:29}gpu@{crates/svpflow2/src/gpu.rs:1611:20:70}s.planes[i])?;\
                gpu.bind_render_images(active, images)?;\
            }\
            @{crates/svpflow-capi/src/host.rs:907}\
                gpu@{crates/svpflow2/src/gpu.rs:2069:16:31}\
                    self.queue,\
                    active,\
                    self.dst[i].0,\
                    frame.outputs[i].1 / bytes,\
                    frame.params[i],\
                   @{crates/svpflow1/src/analyse/mod.rs:581:16:29}s[0][i],\
                   @{crates/svpflow1/src/analyse/mod.rs:581:16:29}s[1][i],\
                    if i@{crates/svpflow2/src/gpu/blend.rs:750:28:58}\
                    if i == last {\
@{crates/svpflow1/src/analyse/gpu.rs:587:0:33}self.kernel_done\
                    @{crates/svpflow-capi/src/host.rs:207}\
                        @{crates/svpflow1/src/analyse/gpu_chain.rs:192}\
                    },\
    @{crates/svpflow2/src/gpu.rs:1427:0:25}quad,\
                )\
            }?;\
        }\
@{crates/svpflow1/src/super_filter.rs:181:4:22}gpu.note((@{crates/svpflow1/src/analyse/gpu.rs:1335:23:42}queue)) }@{crates/svpflow2/src/gpu/cover.rs:118:15:44}\
    }\
\
    fn read_back(mut self, output@{crates/svpflow-core/src/smooth.rs:1289:13:28}[u8], i32); 3]@{crates/svpflow1/src/analyse/gpu_chain.rs:837:71:88}\
        let Uploads::Recording(unit)@{crates/svpflow1/src/analyse/gpu.rs:1916:19:33}ploads else {\
            @{crates/svpflow-core/src/metadata.rs:307}\
        };\
@{crates/svpflow1/src/analyse/gpu.rs:1404:4:23}readback_size(outpu@{crates/svpflow2/src/peel.rs:334:23:41}|(data, _)@{crates/svpflow-host/src/context.rs:498:13:25}@{crates/svpflow1/src/analyse/gpu.rs:655}\
        self.pi@{crates/svpflow1/src/analyse/gpu.rs:1922:14:36}take_pin(unit.xfer, size) };\
@{crates/svpflow2/src/gpu/blend.rs:357:4:24}s = HostTransfers::new(self.gpu, unit.xfer);\
        @{crates/svpflow1/src/super_build.rs:59}\
@{crates/svpflow2/src/gpu.rs:2119:4:25}output, _)) in output@{crates/svpflow1/src/analyse/field.rs:2680:40:66}\
@{crates/svpflow2/src/gpu.rs:2127:4:36}self.pin {\
@{crates/svpflow2/src/gpu.rs:2128:4:33}@{crates/svpflow-capi/src/host.rs:907}@{crates/svpflow2/src/gpu.rs:2128:32:52} },\
                @{crates/svpflow2/src/gpu.rs:2129}\
            };\
            @{crates/svpflow2/src/gpu.rs:2131}\
            @{crates/svpflow1/src/analyse/gpu.rs:555}\
@{crates/svpflow1/src/analyse/gpu.rs:1091:0:25}note(@{crates/svpflow1/src/analyse/gpu_chain.rs:807:16:48}\
                    unit.xfer,\
                    self.dst[index].0,\
                    @{crates/svpflow1/src/analyse/gpu.rs:1049}\
                    0,\
                    @{crates/svpflow2/src/gpu.rs:2142}\
                    @{crates/svpflow2/src/gpu.rs:2143}\
@{crates/svpflow1/src/analyse/gpu_chain.rs:1028:0:31}ndex == 0),\
@{crates/svpflow2/src/gpu/blend.rs:750:0:35}\
@{crates/svpflow2/src/gpu.rs:934:4:41}elf.@{crates/svpflow2/src/gpu.rs:2133:36:55}\
                    @{crates/svpflow-capi/src/host.rs:207}\
                        null()\
                    },\
@{crates/svpflow1/src/analyse/gpu.rs:690:0:30}reads.events[index]).cast(),\
                ))\
            };\
            @{crates/svpflow1/src/analyse/gpu_chain.rs:1041}\
                @{crates/svpflow-core/src/metadata.rs:307}\
            }\
        }\
@{crates/svpflow1/src/analyse/gpu.rs:1232:8:27}s = Uploads::Submitted(unit.take_host_buffers());\
        reads.wait(@{crates/svpflow2/src/gpu.rs:1714:37:54}\
        if let Uploads::Submitted(held)@{crates/svpflow1/src/analyse/gpu_chain.rs:287:17:49}ploads, Uploads::Complete)\
@{crates/svpflow1/src/analyse/field.rs:901:0:21}gpu.queue_failed()\
        {\
@{crates/svpflow1/src/analyse/gpu.rs:1583:0:21}host_buffers.recycle(held);\
        }\
@{crates/svpflow2/src/gpu.rs:2160:12:39}&self.pin {\
            @{crates/svpflow2/src/gpu.rs:2179}\
@{crates/svpflow-core/src/smooth.rs:433:0:20}put, _) in outputs {\
                @{crates/svpflow-capi/src/host.rs:907}\
                    @{crates/svpflow2/src/gpu.rs:2181}\
                    @{crates/svpflow2/src/gpu.rs:2182}\
                }\
            }\
        }\
        @{crates/svpflow-host/src/avs.rs:508}\
    }\
}
