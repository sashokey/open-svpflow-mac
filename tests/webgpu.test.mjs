import assert from "node:assert/strict";
import {test} from "node:test";
import {pathToFileURL} from "node:url";
import {join} from "node:path";

const modulePath = join(process.env.OPEN_SVPFLOW_ENGINE, "crates/svpflow-wasm/webgpu.js");
const {SmoothGpu, WebGpuRenderer} = await import(pathToFileURL(modulePath));

globalThis.GPUShaderStage = {COMPUTE: 1};
globalThis.GPUBufferUsage = {UNIFORM: 1, COPY_DST: 2, COPY_SRC: 4, STORAGE: 8, MAP_READ: 16};
globalThis.GPUTextureUsage = {TEXTURE_BINDING: 1, COPY_DST: 2, STORAGE_BINDING: 4};

const size = {width: 4, height: 2};

function recordingDevice() {
  const commands = [];
  const textures = [];
  const queue = {
    writeTexture({texture, origin}, data) {
      if (!origin) texture.luma = data.slice(0, 8);
    },
    writeBuffer(buffer, offset, data) {
      buffer.set(new Uint8Array(data.buffer, data.byteOffset, data.byteLength), offset);
    },
    submit() {},
  };
  return {
    commands, textures, queue,
    createBuffer: ({size}) => new Uint8Array(size),
    createTexture({format}) {
      const texture = {format, createView: () => texture, destroy() { this.destroyed = true; }};
      textures.push(texture);
      return texture;
    },
    createShaderModule: options => options,
    createBindGroup: ({entries}) => entries,
    createBindGroupLayout: options => options,
    createPipelineLayout: options => options,
    createComputePipeline: ({compute}) => ({...compute, getBindGroupLayout: () => ({})}),
    createCommandEncoder() {
      return {
        beginComputePass() {
          let pipeline, bindings;
          return {
            setPipeline(value) { pipeline = value; },
            setBindGroup(index, entries) { bindings = entries; },
            dispatchWorkgroups() { commands.push({name: pipeline.entryPoint, bindings}); },
            end() {},
          };
        },
        finish() {},
      };
    },
  };
}

function smoother(linear) {
  const parameters = new Int32Array(66);
  for (const plane of [0, 1, 2]) {
    const start = plane * 22;
    parameters.set([11, plane ? 2 : 4, plane ? 1 : 2], start);
    parameters[start + 12] = Number(linear && plane === 0);
  }
  return {
    prepare_gpu: () => -1, plan: () => [0, 1], gpu_grid: () => [1, 1],
    gpu_base: () => new Uint16Array(4), gpu_ext: () => [], gpu_mask: () => [],
    gpu_linear: () => linear, gpu_params: () => new Uint8Array(parameters.buffer),
  };
}

test("copy and interpolation retain the same frame when a decoder reuses its array", () => {
  const device = recordingDevice();
  const gpu = new SmoothGpu(device, "", size);
  const buffer = new Uint8Array(12).fill(42);
  gpu.uploadSource(0, buffer);
  gpu.uploadSource(1, buffer.fill(87));
  gpu.encode({prepare_gpu: () => 0}, 0, device.createCommandEncoder());
  assert.deepEqual(gpu.output, new Uint8Array(12).fill(42));
  assert.equal(device.textures[0].luma[0], 42);
});

test("luma conversion is lazy, cached across renders and released with its source", () => {
  const device = recordingDevice();
  const gpu = new SmoothGpu(device, "", size);
  for (const k of [0, 1]) gpu.uploadSource(k, new Uint8Array(12));
  const luma = () => device.textures.filter(texture => texture.format === "r32float");
  const conversions = () => device.commands.filter(command => command.name === "linear_luma");
  gpu.encode(smoother(false), 1, device.createCommandEncoder());
  assert.equal(conversions().length, 0);
  assert.equal(luma().length, 0);
  for (let i = 0; i < 2; i++) gpu.encode(smoother(true), 1, device.createCommandEncoder());
  assert.equal(conversions().length, 2);
  assert.equal(luma().length, 2);
  assert.equal(device.commands.at(-3).bindings[1].resource.format, "r32float");
  assert.equal(device.commands.at(-2).bindings[1].resource.format, "r8unorm");
  gpu.forgetBefore(1);
  assert.equal(luma()[0].destroyed, true);
  assert.equal(luma()[1].destroyed, undefined);
  gpu.uploadSource(2, new Uint8Array(12));
  gpu.forgetBefore(3);
  assert.ok(device.textures.filter(t => t.format === "r8unorm").every(t => t.destroyed));
});

test("both source types are checked before changing either GPU buffer", () => {
  const renderer = new WebGpuRenderer(recordingDevice(), {...size, blockWidth: 2, blockHeight: 2, gridWidth: 2, gridHeight: 1});
  assert.throws(() => renderer.uploadSources(new Uint8Array(12).fill(9), new Uint16Array(12)), /invalid source buffer/);
  assert.equal(renderer.source0[0], 0);
});

function rendererFixture() {
  const device = recordingDevice();
  device.queue.onSubmittedWorkDone = async () => {};
  const renderer = new WebGpuRenderer(device, {...size, blockWidth: 2, blockHeight: 2, gridWidth: 2, gridHeight: 1});
  renderer.uploadSources(new Uint8Array(12), new Uint8Array(12));
  renderer.uploadMotion(new Uint16Array(16));
  return {renderer, device};
}

test("all mask-dependent modes check missing and empty uploads before dispatch", async () => {
  for (const mode of [21, 22, 23]) {
    const {renderer, device} = rendererFixture();
    await assert.rejects(renderer.render(mode, true, false), /requires masks/);
    renderer.uploadMasks();
    await assert.rejects(renderer.render(mode, true, false), /requires masks/);
    assert.equal(device.commands.length, 0);
    renderer.uploadMasks(new Uint8Array(4));
    await renderer.render(mode, true, false);
    assert.equal(device.commands.length, 1);
  }
  const {renderer} = rendererFixture();
  await renderer.render(11, true, false);
});

test("the blend uniform contains only frame geometry and lookup switches", async () => {
  const {renderer, device} = rendererFixture();
  assert.equal(renderer.blendUniform.byteLength, 32);
  assert.doesNotMatch(renderer.blendPipeline.module.code, /chroma_cos|chroma_sin|brightness|contrast|coring/);
  const encoder = device.createCommandEncoder();
  encoder.copyBufferToBuffer = () => {};
  device.createCommandEncoder = () => encoder;
  globalThis.GPUMapMode = {READ: 1};
  renderer.readback.mapAsync = async () => {};
  renderer.readback.getMappedRange = () => renderer.readback.buffer;
  renderer.readback.unmap = () => {};
  renderer.beginBatch(1);
  await renderer.finishBatch(new Float32Array([1]), true, {
    hue: 0, contrast: 1, brightness: 1, saturation: 1, enabled: true, coring: true,
  });
  assert.deepEqual([...new Uint32Array(renderer.blendUniform.buffer)], [12, 8, 2, 3, 1, 1, 1, 0]);
  assert.equal(new Uint32Array(renderer.lumaLut.buffer)[0], 16);
});
