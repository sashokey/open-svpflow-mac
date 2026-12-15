23,26d
120d
129s~^(.{43}).{38}$~\1~
212i\
  @{crates/svpflow-wasm/webgpu.js:212:2:46}
212,213d
300i\
    this.maskPlanes = 0;
336s~^(.{51}).{2}(.{60})$~\132\2~
351s~^(.{40})(.{130})$~\1 || !(source1 instanceof Uint8Array)\2~
408i\
    const gradingKey = grading.enabled ? JSON.stringify(grading) : null;
408,409d
415i\
      @{crates/svpflow-wasm/webgpu.js:408}
426i\
    const params = new Uint32Array([\
      this.outputLength, this.outputYLength, @{crates/svpflow-wasm/webgpu.js:427:50:74} this.outputBytes / 4,\
      this.batchCount, Number(!!bright), Number(!!grading.enabled), 0,\
    ]);
426,428d
521i\
    const storedFrame = new Uint8Array(frame);
524s~^(.{34}).{5}(.{41})$~\1storedFrame\2~
525s~^(.{55}).{5}(.{83})$~\1storedFrame\2~
526s~^(.{63}).{5}(.{77})$~\1storedFrame\2~
527i\
    @{crates/svpflow-wasm/webgpu.js:538:4:34}frame: storedFrame, linear: null});\
  }\
\
  #linearLuma(source) {\
    if (source.linear) return source.linear;\
    @{crates/svpflow-wasm/webgpu.js:520}
532s~^(.{29})(.{22})$~\1source.\2~
537i\
    @{crates/svpflow-wasm/webgpu.js:467}\
    source.linear = linear;\
    return linear;
537,538d
545s~^(.{19})(.{11})$~\1?\2~
593i\
    const firstLuma = linear ? this.#linearLuma(current) : current.texture;\
    const secondLuma = linear ? this.#linearLuma(next) : next.texture;
610i\
      const uniform = @{crates/svpflow-wasm/webgpu.js:610:36:54};\
      if (!uniform) throw new RangeError("missing plane uniform");
610s~^(.{36}).{18}(.{12})$~\1uniform\2~
611i\
      const first = plane === 0 ? firstLuma : current.texture;\
      const second = plane === 0 ? secondLuma : next.texture;
611d
614s~^(.{40}).{18}(.{3})$~\1uniform\2~
615s~^(.{31}).{15}(.{15})$~\1first\2~
616s~^(.{32}).{11}(.{15})$~\1econd\2~
