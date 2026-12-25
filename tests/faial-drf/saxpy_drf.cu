// SPDX-License-Identifier: MIT
// Minimal data-race-free CUDA kernel for Faial smoke verification.
__global__ void saxpy_drf(int n, float a, const float *x, float *y) {
  int i = blockIdx.x * blockDim.x + threadIdx.x;
  if (i < n) {
    y[i] = a * x[i] + y[i];
  }
}
