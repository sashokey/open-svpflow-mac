import assert from "node:assert/strict";
import {test} from "node:test";
import {invalidSourceFixture, rendererFixture, smoother, smoothFixture, sourceFormat, submission} from "./webgpu.mts";

test("copy and interpolation retain the same frame when a decoder reuses its array", () => {
  const {device, gpu} = smoothFixture();
  const buffer = new Uint8Array(12).fill(42);
  gpu.uploadSource(0, buffer);
  gpu.uploadSource(1, buffer.fill(87));
  gpu.encode({prepare_gpu: () => 0}, 0, device.createCommandEncoder());
  assert.deepEqual(gpu.output, new Uint8Array(12).fill(42));
  assert.equal(device.textures[0]?.luma?.[0], 42);
});

test("luma conversion is lazy, cached across renders and released with its source", () => {
  const {device, gpu} = smoothFixture();
  for (const k of [0, 1]) gpu.uploadSource(k, new Uint8Array(12));
  const luma = () => device.textures.filter(texture => texture.format === "r32float");
  const conversions = () => device.commands.filter(command => command.name === "linear_luma");
  gpu.encode(smoother(false), 1, device.createCommandEncoder());
  assert.equal(conversions().length, 0);
  assert.equal(luma().length, 0);
  for (let i = 0; i < 2; i++) gpu.encode(smoother(true), 1, device.createCommandEncoder());
  assert.equal(conversions().length, 2);
  assert.equal(luma().length, 2);
  assert.equal(sourceFormat(device.commands.at(-3)), "r32float");
  assert.equal(sourceFormat(device.commands.at(-2)), "r8unorm");
  gpu.forgetBefore(1);
  const [first, second] = luma();
  assert.ok(first && second);
  assert.equal(first.destroyed, true);
  assert.equal(second.destroyed, undefined);
  gpu.uploadSource(2, new Uint8Array(12));
  gpu.forgetBefore(3);
  assert.ok(device.textures.filter(t => t.format === "r8unorm").every(t => t.destroyed));
});

test("both source types are checked before changing either GPU buffer", () => {
  const renderer = invalidSourceFixture();
  assert.throws(() => renderer.uploadSources(new Uint8Array(12).fill(9), new Uint16Array(12)), /invalid source buffer/);
  assert.equal(renderer.source0[0], 0);
});

test("all mask-dependent modes check missing and empty uploads before dispatch", async () => {
  for (const mode of [21, 22, 23]) {
    const {renderer, device} = rendererFixture();
    await assert.rejects(submission(renderer.render(mode, true, false)), /requires masks/);
    renderer.uploadMasks();
    await assert.rejects(submission(renderer.render(mode, true, false)), /requires masks/);
    assert.equal(device.commands.length, 0);
    renderer.uploadMasks(new Uint8Array(4));
    assert.equal(await submission(renderer.render(mode, true, false)), null);
    assert.equal(device.commands.length, 1);
  }
  const {renderer} = rendererFixture();
  assert.equal(await submission(renderer.render(11, true, false)), null);
});

test("the blend uniform contains only frame geometry and lookup switches", async () => {
  const {renderer} = rendererFixture();
  assert.equal(renderer.blendUniform.byteLength, 32);
  assert.doesNotMatch(renderer.blendPipeline.module.code, /chroma_cos|chroma_sin|brightness|contrast|coring/);
  renderer.beginBatch(1);
  const frame = await submission(renderer.finishBatch(new Float32Array([1]), true, {
    hue: 0, contrast: 1, brightness: 1, saturation: 1, enabled: true, coring: true,
  }));
  assert.ok(frame instanceof Uint8Array && frame.length === 12);
  assert.deepEqual([...new Uint32Array(renderer.blendUniform.buffer)], [12, 8, 2, 3, 1, 1, 1, 0]);
  assert.equal(new Uint32Array(renderer.lumaLut.buffer)[0], 16);
});
