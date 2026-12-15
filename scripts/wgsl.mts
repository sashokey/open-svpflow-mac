import {readFileSync, writeFileSync} from "node:fs";
import {createRequire} from "node:module";

interface Dawn {
  create(options: ["backend=null"]): unknown;
  globals: {GPU: typeof GPU};
}

function isDawn(binding: unknown): binding is Dawn {
  return typeof binding === "object" && binding !== null
    && "create" in binding && typeof binding.create === "function"
    && "globals" in binding && typeof binding.globals === "object" && binding.globals !== null
    && "GPU" in binding.globals && typeof binding.globals.GPU === "function";
}

async function validator(path: string): Promise<{gpu: GPU, device: GPUDevice}> {
  const binding: unknown = createRequire(import.meta.url)(path);
  if (!isDawn(binding)) throw new Error("Invalid Dawn binding");
  const gpu = binding.create(["backend=null"]);
  if (!(gpu instanceof binding.globals.GPU)) throw new Error("Invalid Dawn GPU");
  const adapter = await gpu.requestAdapter();
  if (!adapter) throw new Error("Missing Dawn null adapter");
  return {gpu, device: await adapter.requestDevice()};
}

async function check(device: GPUDevice, entryPoint: string, code: string) {
  device.pushErrorScope("validation");
  const module = device.createShaderModule({code});
  const {messages} = await module.getCompilationInfo();
  const error = await device.popErrorScope();
  if (error) throw new Error(error.message);
  const warnings = messages.map(({type, message, lineNum, linePos}) => {
    if (type !== "warning") throw new Error(`${type}: ${message}`);
    return {message, lineNum, linePos};
  });
  await device.createComputePipelineAsync({layout: "auto", compute: {module, entryPoint}});
  return {entryPoint, warnings};
}

const [path, entryPoint] = process.argv.slice(2);
if (!path || !entryPoint) throw new Error("Expected Dawn binding and WGSL entry point");
const context = await validator(path);
try {
  const report = await check(context.device, entryPoint, readFileSync(0, "utf8"));
  writeFileSync("wgsl.json", JSON.stringify(report), {flag: "wx"});
} finally {
  context.device.destroy();
}
