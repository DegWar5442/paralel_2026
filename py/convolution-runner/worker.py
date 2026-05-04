# -*- coding: utf-8 -*-
import numpy as np
import scipy.ndimage
from parcs.server import Service, serve

FILTERS = {
    'blur': np.array([[1/9]*3]*3),
    'sharpen': np.array([[0, -1, 0], [-1, 5, -1], [0, -1, 0]]),
    'gaussian': np.array([[1, 2, 1], [2, 4, 2], [1, 2, 1]]) / 16,
}

class ConvolutionWorker(Service):
    def run(self):
        chunk_data = np.array(self.recv())
        filter_name = self.recv()
        is_first = self.recv()
        is_last = self.recv()
        kernel = FILTERS.get(filter_name, FILTERS['blur'])
        processed = np.zeros_like(chunk_data)
        for channel in range(3):
            processed[:, :, channel] = scipy.ndimage.convolve(
                chunk_data[:, :, channel], kernel, mode='reflect'
            )
        processed = np.clip(processed, 0, 255).astype(np.uint8)
        if not is_first:
            processed = processed[1:, :, :]
        if not is_last:
            processed = processed[:-1, :, :]
        self.send(processed.tolist())

serve(ConvolutionWorker())
