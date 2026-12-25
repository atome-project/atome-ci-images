// SPDX-License-Identifier: MIT
// Intentionally racy CUDA kernel used to prove non-decoy Faial DRF detection.
__global__ void racy_race(float *out) {
  out[0] = (float)threadIdx.x;
}
