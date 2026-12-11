import assert from "node:assert/strict";
import {test} from "node:test";
import {SmoothGpu, WebGpuRenderer} from "../crates/svpflow-wasm/webgpu.js";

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

test("both source types are checked before changing either GPU buffer", () => {
  const renderer = new WebGpuRenderer(recordingDevice(), {...size, blockWidth: 2, blockHeight: 2, gridWidth: 2, gridHeight: 1});
  assert.throws(() => renderer.uploadSources(new Uint8Array(12).fill(9), new Uint16Array(12)), /invalid source buffer/);
  assert.equal(renderer.source0[0], 0);
});
