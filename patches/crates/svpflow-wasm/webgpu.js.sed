23,26d
120d
129s~^(.{43}).{38}$~\1~
212i\
  @{crates/svpflow-wasm/webgpu.js:212:2:46}
212,213d
300i\
    this.maskPlanes = 0;
336s~^(.{51}).{2}(.{60})$~\132\2~
351i\
    if (![source0, source1].every(frame => frame instanceof Uint8Array && frame.length === this.sourceLength)) {\
      @{crates/svpflow-wasm/webgpu.js:351:122:170}\
    }
351d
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
    frame = new Uint8Array(frame);
527i\
    @{crates/svpflow-wasm/webgpu.js:538:4:34}frame, linear: null});\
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
    const lumaSources = linear ? [this.#linearLuma(current), this.#linearLuma(next)] : [current.texture, next.texture];
611i\
      const [first, second] = plane === 0 ? lumaSources : [current.texture, next.texture];
611d
615s~^(.{31}).{15}(.{15})$~\1first\2~
616s~^(.{32}).{11}(.{15})$~\1econd\2~
