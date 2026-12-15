export {};

declare global {
  const GPUShaderStage: {readonly COMPUTE: number};
  const GPUBufferUsage: {
      readonly UNIFORM: number;
      readonly COPY_DST: number;
      readonly COPY_SRC: number;
      readonly STORAGE: number;
      readonly MAP_READ: number;
  };
  const GPUTextureUsage: {
      readonly TEXTURE_BINDING: number;
      readonly COPY_DST: number;
      readonly STORAGE_BINDING: number;
  };
  const GPUMapMode: {readonly READ: number};

  interface FrameSize {
      width: number;
      height: number;
  }

  interface RendererConfig extends FrameSize {
      blockWidth: number;
      blockHeight: number;
      gridWidth: number;
      gridHeight: number;
      originX?: number;
      originY?: number;
      chromaYDivisor?: number;
      sourceStep?: number;
      scale?: number;
  }

  interface StoredFrame {
      texture: GPUTexture;
      frame: Uint8Array;
      linear: GPUTexture | null;
  }

  interface Grading {
      enabled: boolean;
      coring: boolean;
      brightness: number;
      contrast: number;
      saturation: number;
      hue: number;
  }

  interface MotionPlan {
      prepare_gpu(frame: number): number;
      plan(frame: number): Int32Array;
      gpu_grid(): Uint32Array;
      gpu_linear(): boolean;
      gpu_base(): Uint16Array;
      gpu_ext(): Uint16Array;
      gpu_mask(): Uint8Array;
      gpu_params(): Uint8Array;
  }
}
