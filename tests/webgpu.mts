import assert from "node:assert/strict";
import {join} from "node:path";
import {pathToFileURL} from "node:url";
import {isPromise, isUint8Array} from "node:util/types";
import type {} from "../checks/webgpu/api.d.ts";

interface GpuFlags {
  GPUShaderStage: typeof GPUShaderStage;
  GPUBufferUsage: typeof GPUBufferUsage;
  GPUTextureUsage: typeof GPUTextureUsage;
  GPUMapMode: typeof GPUMapMode;
}

const size: FrameSize = {width: 4, height: 2};
const geometry: RendererConfig = {...size, blockWidth: 2, blockHeight: 2, gridWidth: 2, gridHeight: 1};
const flags: GpuFlags = {
  GPUShaderStage: {COMPUTE: 1},
  GPUBufferUsage: {UNIFORM: 1, COPY_DST: 2, COPY_SRC: 4, STORAGE: 8, MAP_READ: 16},
  GPUTextureUsage: {TEXTURE_BINDING: 1, COPY_DST: 2, STORAGE_BINDING: 4},
  GPUMapMode: {READ: 1},
};
Object.assign(globalThis, flags);

interface Texture {
  format: GPUTextureFormat;
  luma?: Uint8Array;
  destroyed?: boolean;
  createView(): Texture;
  destroy(): void;
}

interface Pipeline {
  entryPoint: string;
  module: GPUShaderModuleDescriptor;
  constants?: GPUProgrammableStage["constants"];
}

type PipelineLayout = {bindGroupLayouts: GPUBindGroupLayoutDescriptor[]};
type Binding = {binding: number, resource: Texture | {buffer: Uint8Array}};
type Command = {name: string, bindings: Binding[]};

function computePass(commands: Command[]) {
  let pipeline: Pipeline | undefined;
  let bindings: Binding[] | undefined;
  return {
    setPipeline(value: Pipeline) { pipeline = value; },
    setBindGroup(index: number, entries: Binding[]) {
      assert.equal(index, pipeline?.entryPoint === "linear_luma" ? 1 : 0);
      bindings = entries;
    },
    dispatchWorkgroups(_x: number, _y?: number) {
      assert.ok(pipeline && bindings);
      commands.push({name: pipeline.entryPoint, bindings});
    },
    end() {},
  };
}

function createBuffer({size, usage}: GPUBufferDescriptor) {
  const buffer = new Uint8Array(size);
  if (!(usage & flags.GPUBufferUsage.MAP_READ)) return buffer;
  return Object.assign(buffer, {
    async mapAsync(_mode: GPUMapModeFlags) {},
    getMappedRange: () => buffer.buffer,
    unmap() {},
  });
}

function recordingDevice() {
  const commands: Command[] = [];
  const textures: Texture[] = [];
  const queue = {
    writeTexture(
      {texture, origin}: {texture: Texture, origin?: [number, number]},
      data: Uint8Array | Float32Array, _layout: GPUTexelCopyBufferLayout, _size: [number, number] | Uint32Array,
    ) {
      if (!origin && data instanceof Uint8Array) texture.luma = data.slice(0, size.width * size.height);
    },
    writeBuffer(buffer: Uint8Array, offset: number, data: Uint8Array | Uint32Array | Int32Array | Float32Array) {
      buffer.set(new Uint8Array(data.buffer, data.byteOffset, data.byteLength), offset);
    },
    submit(_buffers: {commands: Command[]}[]) {},
    async onSubmittedWorkDone() {},
  };
  return {
    commands, textures, queue, createBuffer,
    createTexture({format}: GPUTextureDescriptor) {
      const texture: Texture = {format, createView: () => texture, destroy() { this.destroyed = true; }};
      textures.push(texture);
      return texture;
    },
    createShaderModule: (options: GPUShaderModuleDescriptor) => options,
    createBindGroup: ({entries}: {entries: Binding[], layout: GPUBindGroupLayoutDescriptor}) => entries,
    createBindGroupLayout: (options: GPUBindGroupLayoutDescriptor) => options,
    createPipelineLayout: (options: PipelineLayout) => options,
    createComputePipeline: ({compute}: {compute: Pipeline, layout: PipelineLayout | "auto"}) => ({
      ...compute, getBindGroupLayout: (_index: number): GPUBindGroupLayoutDescriptor => ({entries: []}),
    }),
    createCommandEncoder() {
      return {
        beginComputePass: () => computePass(commands),
        copyBufferToBuffer(_source: Uint8Array, _start: number, _target: Uint8Array, _offset: number, _size: number) {},
        finish: () => ({commands}),
      };
    },
  };
}

export function sourceFormat(command: Command | undefined) {
  const resource = command?.bindings[1]?.resource;
  assert.ok(resource && "format" in resource);
  return resource.format;
}

type Device = ReturnType<typeof recordingDevice>;
type Encoder = ReturnType<Device["createCommandEncoder"]>;

interface Engine {
  SmoothGpu: new (device: Device, shader: string, dimensions: FrameSize) => unknown;
  WebGpuRenderer: new (device: Device, dimensions: RendererConfig) => unknown;
}

function hasPrototype(value: unknown) {
  return typeof value === "function" && Object.hasOwn(value, "prototype");
}

function isEngine(value: unknown): value is Engine {
  return typeof value === "object" && value !== null &&
    "SmoothGpu" in value && hasPrototype(value.SmoothGpu) &&
    "WebGpuRenderer" in value && hasPrototype(value.WebGpuRenderer);
}

async function loadEngine() {
  const root = process.env["OPEN_SVPFLOW_ENGINE"];
  assert.ok(root, "Missing OPEN_SVPFLOW_ENGINE");
  const path = join(root, "crates/svpflow-wasm/webgpu.js");
  const engine: unknown = await import(pathToFileURL(path).href);
  assert.ok(isEngine(engine), "Invalid WebGPU exports");
  return engine;
}

const engine = await loadEngine();

interface Interpolation extends MotionPlan {
  prepare_gpu(frame: number): -1;
}

export function smoother(linear: boolean): Interpolation {
  const parameters = new Int32Array(66);
  for (const plane of [0, 1, 2]) {
    const start = plane * 22;
    parameters.set([11, plane ? 2 : 4, plane ? 1 : 2], start);
    parameters[start + 12] = Number(linear && plane === 0);
  }
  return {
    prepare_gpu: () => -1, plan: () => new Int32Array([0, 1, 0, 1]), gpu_grid: () => new Uint32Array([1, 1]),
    gpu_base: () => new Uint16Array(4), gpu_ext: () => new Uint16Array(), gpu_mask: () => new Uint8Array(),
    gpu_linear: () => linear, gpu_params: () => new Uint8Array(parameters.buffer),
  };
}

interface SmoothGpu {
  output: Uint8Array;
  uploadSource(index: number, frame: Uint8Array): void;
  encode(plan: Interpolation | {prepare_gpu(frame: number): 0}, frame: number, encoder: Encoder): void;
  forgetBefore(index: number): void;
}

function isSmoothGpu(value: unknown): value is SmoothGpu {
  return typeof value === "object" && value !== null &&
    "output" in value && isUint8Array(value.output) &&
    "uploadSource" in value && typeof value.uploadSource === "function" &&
    "encode" in value && typeof value.encode === "function" &&
    "forgetBefore" in value && typeof value.forgetBefore === "function";
}

export function smoothFixture() {
  const device = recordingDevice();
  const gpu = new engine.SmoothGpu(device, "", size);
  assert.ok(isSmoothGpu(gpu), "Invalid WebGPU smoother");
  return {device, gpu};
}

interface Renderer<SecondSource extends Uint8Array | Uint16Array = Uint8Array> {
  source0: Uint8Array;
  blendUniform: Uint8Array;
  lumaLut: Uint8Array;
  blendPipeline: {module: {code: string}};
  uploadSources(first: Uint8Array, second: SecondSource): void;
  uploadMotion(motion: Uint16Array): void;
  uploadMasks(masks?: Uint8Array): void;
  render(mode: number, interpolate: boolean, readback: boolean): unknown;
  beginBatch(count: number): void;
  finishBatch(weights: Float32Array, bright: boolean, grading: Grading): unknown;
}

function isBlendPipeline(value: unknown): value is Renderer["blendPipeline"] {
  return typeof value === "object" && value !== null &&
    "module" in value && typeof value.module === "object" && value.module !== null &&
    "code" in value.module && typeof value.module.code === "string";
}

function isRenderer(value: unknown): value is Renderer<Uint8Array | Uint16Array> {
  return typeof value === "object" && value !== null &&
    "source0" in value && isUint8Array(value.source0) &&
    "blendUniform" in value && isUint8Array(value.blendUniform) &&
    "lumaLut" in value && isUint8Array(value.lumaLut) &&
    "blendPipeline" in value && isBlendPipeline(value.blendPipeline) &&
    "uploadSources" in value && typeof value.uploadSources === "function" &&
    "uploadMotion" in value && typeof value.uploadMotion === "function" &&
    "uploadMasks" in value && typeof value.uploadMasks === "function" &&
    "render" in value && typeof value.render === "function" &&
    "beginBatch" in value && typeof value.beginBatch === "function" &&
    "finishBatch" in value && typeof value.finishBatch === "function";
}

function newRenderer() {
  const device = recordingDevice();
  const renderer = new engine.WebGpuRenderer(device, geometry);
  assert.ok(isRenderer(renderer), "Invalid WebGPU renderer");
  return {device, renderer};
}

export function invalidSourceFixture(): Renderer<Uint16Array> {
  return newRenderer().renderer;
}

export function rendererFixture() {
  const fixture: {renderer: Renderer, device: Device} = newRenderer();
  fixture.renderer.uploadSources(new Uint8Array(12), new Uint8Array(12));
  fixture.renderer.uploadMotion(new Uint16Array(16));
  return fixture;
}

export function submission(result: unknown) {
  assert.ok(isPromise(result), "Invalid WebGPU submission");
  return result;
}
